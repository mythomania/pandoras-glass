-- Something that belongs to a window and is shown beside or over it, possibly outside of its bounds: a separate popup that is as large as its content. It doesn't receive keys from the system, because the window has the keyboard focus;
-- the caller passes on the keys that are meant for it.
--
--   near.open(options) -> near, or nil and an error. options:
--     root: the content. kept: its ui.persistent_state. copy_text(which, text): as in ui.window's Inside. place: the position, as for open_popup in window.window, without a size
--       It's never larger than the window's room() on its screen: the content is laid out in that width, and what is still beyond it is cut off. Content that can be longer
--       has to scroll by itself, as ui.chooser's panel does. The compositor may always slide it to keep it on the screen, whatever the place's `adjust` says
--       passes: the pointer goes to what is below it
--     pointer(what, x, y, e) -> whether the event was handled: called for pointer events before the content gets them: "enter", "move", "leave", "press", "release". x, y: from the window's top left corner, in
--       logical pixels. cursor(shape): called when the pointer's shape changes
--   near:event(e) -> whether the event was for it. near:key(e) -> whether the content handled it. near:give_up(): as ui.input's. near:ime(e). near:field() -> the field in it that has the focus, as in ui.input
--     backdrop(): what is done to what lies behind its backgrounds (elements' ground). near:backs(out): adds where they lie over the window, as backdrop.backdrop_renderer has it
--   near:box() -> where it is, in device pixels from the window's top left corner; nil: the compositor hasn't said yet
--   near:lead(by): this much after its end belongs to it when it's fitted to the screen, but is empty and lets the pointer through (logical pixels): for what follows it.
--     With it, it's never wider than room(): what follows and has no room there is fitted to the screen by itself
--   near:is_placed() -> whether box() answers the place it has now: not while the compositor still has to say where a moved one is
--   near:put(place): moves it. near:show(): draws if something changed. near:is_drawn(). near:next_ms(). near:close()
--   near:hold(is_held): while held it keeps the width it has, whatever its content would take: wider content is cut off at its end, and narrower content leaves the rest empty
--   near.gone: whether the compositor has closed it
local behinds = require("backdrop.backdrop_renderer")
local effects = require("backdrop.effects")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local inputs = require("ui.input")
local kinds = require("backdrop.effect_interface")
local keeping = require("ui.persistent_state")
local popups = require("window.popup")
local tree = require("ui.element_tree")
local windows = require("window.window")

local M = {}

local ceil, max, min = math.ceil, math.max, math.min

-- Larger than any content, for measuring its preferred size (logical pixels).
local ROOM = 4000
-- What a step of a wheel scrolls, in logical pixels.
local STEP = 60
local BUTTONS = { "left", "middle", "right" }
-- A compositor that hasn't said for this long where a moved one is, is taken not to say it (ms).
local UNANSWERED_MS = 300
--: is(BUTTONS, List(String))

--: AttachedPopupPlacement = {
--:   rect = popups.Rect, anchor = String, gravity = String, dx = Optional(Number), dy = Optional(Number),
--:   constraint_adjustments = Optional(List(String)), is_pointer_transparent = Optional(Boolean),
--: }
--: Pointer = Function({ String, Number, Number, windows.WindowEvent }, { Boolean })
--: Options = {
--:   backdrop = Function({}, { List(kinds.Effect) }), copy_text = Function({ String, String }, {}), win = windows.Window,
--:   person = elements.UserPreferences, now_ms = Function({}, { Number }), ui_state = keeping.UiState,
--:   root = Function({ String }, { elements.Element }), placement = AttachedPopupPlacement, cursor = Function({ String }, {}),
--:   pointer = Optional(Pointer),
--: }

-- How far one step of a wheel scrolls (logical pixels), as in ui.window.
local STEP = 108

local Near = {}
Near.__index = Near

-- What the place allows, and sliding: without it, a popup with no room on either side of its anchor would reach off the screen.
local function sliding(adjust)
	--: is(adjust, Optional(List(String)))
	--: returns(List(String))
	local out, has_x, has_y = {}, false, false --: is(out, List(String))
	for i, name in ipairs(adjust or {}) do
		out[i], has_x, has_y = name, has_x or name == "slide_x", has_y or name == "slide_y"
	end
	if not has_x then out[#out + 1] = "slide_x" end
	if not has_y then out[#out + 1] = "slide_y" end
	return out
end

local function whole_place(place, w, h, after)
	--: is(place, AttachedPopupPlacement); is(w, Number); is(h, Number); is(after, Number)
	--: returns(popups.PopupPlacement)
	return { reserved_right_px = ceil(after), rect = place.rect, w = max(1, ceil(w)) + ceil(after), h = max(1, ceil(h)), anchor = place.anchor, gravity = place.gravity, dx = place.dx, dy = place.dy, constraint_adjustments = sliding(place.constraint_adjustments), is_pointer_transparent = place.is_pointer_transparent, grab = false, is_translucent = true }
end

function M.open(o)
	--: is(o, Options)
	--: returns(Optional(Near), Optional(String))
	local win = o.win
	local wants = { w = 1, h = 1 }
	-- w: the width it's held at (logical pixels).
	local held = { w = nil } --: is(held, { w = Optional(Number) })
	-- Gives the content its preferred size regardless of the available space.
	local arrange = { measure_intrinsic_widths = function(children)
		local child = children.get_child(1)
		return child:measure_intrinsic_widths()
	end, place_children = function(children, room)
		local child = children.get_child(1)
		local _, width = child:measure_intrinsic_widths()
		local _, h = child:measure(width, nil)
		child:set_position(0, 0)
		return room.width, room.height or h
	end } --: is(arrange, elements.LayoutManager)
	-- Saves the content's preferred size for the popup. What a held one has beyond its width would lie in the room after it, which belongs to what follows.
	local cut = { measure_intrinsic_widths = function(children) return children.get_child(1):measure_intrinsic_widths() end, place_children = function(children, room)
		local child = children.get_child(1)
		local narrow, width = child:measure_intrinsic_widths()
		-- Logical pixels of the window, which are the popup's.
		local most_w, most_h = win:get_available_size()
		if most_w then width = max(narrow, min(width, most_w)) end
		local w, h = child:measure(width, nil)
		child:set_position(0, 0)
		wants.w, wants.h = min(max(w, width), most_w or math.huge), min(h, most_h or math.huge)
		return held.w or room.width, room.height or h
	end } --: is(cut, elements.LayoutManager)
	local inner = { discriminator = "group", layout_manager = cut, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { elements.create_part("near", o.root) } } --: is(inner, elements.Element)
	local ui = tree.new({ opens = false, person = o.person, kept = o.ui_state, w = ROOM, h = ROOM, scale = win.scale,
		root = function() return { discriminator = "group", layout_manager = arrange, children = { inner } } end })
	ui:update()
	local popup, error_message = win:open_popup(whole_place(o.placement, wants.w * win.scale, wants.h * win.scale, 0))
	if not popup then
		-- What it has read would go on telling it, and keep the whole window.
		ui:close()
		return nil, error_message
	end
	local input = inputs.new(ui, o.now_ms, { set = o.copy_text, get = function(which, fn) win:read_clipboard_text(which, fn) end })
	ui:resize(max(1, ceil(wants.w)), max(1, ceil(wants.h)), win.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, win = win, o = o, wants = wants, w = wants.w, h = wants.h, place = o.placement, after = 0, put_ms = o.now_ms(), is_closed = false, is_inside = false, held = held }, Near)
end

local function show_cursor(self)
	--: is(self, Near)
	--: returns()
	self.o.cursor(self.input:cursor())
end

function Near:event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	local popup, input, tell = self.popup, self.input, self.o.pointer
	if self.is_closed or e.discriminator == "key" or e.discriminator == "key_up" or e.discriminator == "modifier" or e.discriminator == "ime" or e.discriminator == "close" or e.discriminator == "focus" or e.discriminator == "decoration" then return false end
	-- Drags and touches are handled elsewhere, wherever they are.
	if e.discriminator == "drag" or e.discriminator == "touch_down" or e.discriminator == "touch_move" or e.discriminator == "touch_up" or e.discriminator == "touch_cancel" then return false end
	if e.popup ~= popup then return false end
	local left, top = popup:get_position()
	local function told(what, x, y)
		--: is(what, String); is(x, Number); is(y, Number)
		--: returns(Boolean)
		return tell ~= nil and tell(what, (left + x) / self.win.scale, (top + y) / self.win.scale, e)
	end
	if e.discriminator == "popup_done" then self.is_closed = true
	elseif e.discriminator == "resize" then self.ui:resize(popup.w / popup.scale, popup.h / popup.scale, popup.scale)
	elseif e.discriminator == "pointer_move" then
		local is_new = not self.is_inside
		self.is_inside = true
		if is_new then told("enter", e.x, e.y) end
		if not told("move", e.x, e.y) then
			input:move(e.x / popup.scale, e.y / popup.scale)
			show_cursor(self)
		end
	elseif e.discriminator == "pointer_leave" then
		self.is_inside = false
		told("leave", 0, 0)
		input:leave()
	elseif e.discriminator == "pointer_button" then
		if told(e.is_pressed and "press" or "release", e.x, e.y) then return true end
		local x, y, name = e.x / popup.scale, e.y / popup.scale, BUTTONS[e.button]
		local how = { device = "mouse", shift = e.shift, ctrl = e.ctrl, alt = e.alt, time = e.time_ms } --: is(how, inputs.How)
		if name and e.is_pressed then input:down(x, y, name, how) elseif name then input:up(x, y, name) end
	elseif e.discriminator == "scroll" then
		input:wheel(e.x / popup.scale, e.y / popup.scale, e.steps_y and e.steps_y * STEP or e.dy / popup.scale, e.steps_x and e.steps_x * STEP or e.dx / popup.scale)
	else return true end
	return true
end

function Near:key(e)
	--: is(e, controls.Key)
	return self.input:key(e)
end

function Near:cancel_selection_frame_or_painting()
	--: returns(Boolean)
	return self.input:cancel_selection_frame_or_painting()
end

function Near:field()
	--: returns(Optional(fields.Field), Number, Number)
	local field, x, y = self.input:field()
	return field, x, y
end

function Near:box()
	--: returns(Optional(popups.Rect))
	local popup = self.popup
	if self.is_closed or not popup:can_draw_frame() then return nil end
	local x, y = popup:get_position()
	return { x = x, y = y, w = ceil(self.w * self.win.scale), h = popup.h }
end

function Near:backs(out)
	--: is(out, List(behinds.BackdropArea))
	--: returns()
	local popup, wanted = self.popup, self.o.backdrop()
	if self.is_closed or #wanted == 0 or not popup:can_draw_frame() then return end
	local left, top, scale = 0, 0, self.win.scale
	left, top = popup:get_position()
	for _, one in ipairs(self.ui:grounds()) do
		out[#out + 1] = { x = left / scale + one.x, y = top / scale + one.y, width = one.w, height = one.h, corner_radius_px = min(one.round, one.w / 2, one.h / 2), effects = wanted }
	end
end

function Near:set_placement(place)
	--: is(place, AttachedPopupPlacement)
	--: returns()
	self.place, self.put_ms = place, self.o.now_ms()
	local after, most = self.after, self.win:get_available_size()
	if most then after = max(0, min(after, most - self.w)) end
	self.popup:move(whole_place(place, self.w * self.win.scale, self.h * self.win.scale, after * self.win.scale))
end

function Near:is_placed()
	--: returns(Boolean)
	if self.is_closed or not self.popup:can_draw_frame() then return false end
	return self.popup:is_placed() or self.o.now_ms() - self.put_ms >= UNANSWERED_MS
end

function Near:hold(is_held)
	--: is(is_held, Boolean)
	--: returns()
	self.held.w = is_held and self.w or nil
end

function Near:lead(by)
	--: is(by, Number)
	--: returns()
	if self.is_closed or self.after == by then return end
	self.after = by
	self:set_placement(self.place)
end

function Near:draw_if_changed()
	local popup, ui = self.popup, self.ui
	if self.is_closed or not popup:can_draw_frame() then return end
	ui:update()
	local w = self.held.w or self.wants.w
	if w ~= self.w or self.wants.h ~= self.h then
		self.w, self.h = w, self.wants.h
		self:set_placement(self.place)
	end
	local parts = {} --: is(parts, List(popups.RoundedRect))
	if effects.asks_blur(self.o.backdrop()) then
		for i, one in ipairs(ui:grounds()) do parts[i] = { x = one.x, y = one.y, w = one.w, h = one.h, corner_radius_px = one.round } end
	end
	if popup:set_background_blur(parts) then ui.hub.stale = true end
	local list, changed = ui:frame()
	if not list then return end
	popup:present_frame(list, changed)
	self.input:hover()
	-- Another element may lie under the pointer now.
	if self.is_inside then show_cursor(self) end
end

function Near:is_drawn() return self.is_closed or not (self.ui.hub.stale and self.popup:can_draw_frame()) end

function Near:next_ms() return self.ui:run_timers(self.o.now_ms()) end

function Near:close()
	self.is_closed = true
	self.ui:close()
	self.popup:close()
end

M.Near = Near

return M
