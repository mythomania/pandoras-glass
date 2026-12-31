-- The menu of a whole window, in a separate popup, because a window can be smaller than its menu and would cut it off.
--
--   popped.open(options) -> popped, or nil and an error
--   popped:event(e) -> whether the menu handled it. Must get each event of the window before anything else
--   popped:show(): draws if something changed; popped:is_drawn(); popped:next_ms() -> the time until it has something to do in ms, or nil
--   popped.gone: whether an item was chosen or the menu was closed; popped:close()
local controls = require("ui.control")
local elements = require("ui.elements")
local inputs = require("ui.input")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local popups = require("window.popup")
local shown = require("ui.window_renderer")
local things = require("ui.page_description")
local tree = require("ui.element_tree")
local windows = require("window.window")

local ceil = math.ceil

-- Larger than any menu, for measuring its size (logical pixels).
local ROOM = 4000

--: local Popup = popups.Popup
-- place: where in the window it opens, in device pixels.
--: Options = {
--:   win = windows.Window, person = elements.UserPreferences, now_ms = Function({}, { Number }), look = looks.Sheet, name = String,
--:   items = Function({}, { List(things.Item) }), place = popups.Rect,
--: }

local Popped = {}
Popped.__index = Popped

-- Finds the node of the menu.
local function menu_in(node)
	--: is(node, tree.Node)
	--: returns(Optional(tree.Node))
	local is = node.el.control
	if is and is.role == "menu" then return node end
	for _, child in ipairs(node.nodes) do
		local found = menu_in(child)
		if found then return found end
	end
	return nil
end

-- The same look, but without a background behind the menu.
local function bare(sheet)
	--: is(sheet, looks.Sheet)
	--: returns(looks.Sheet)
	local out = {}
	--: is(out, looks.Sheet)
	for name, rule in pairs(sheet) do out[name] = rule end
	out.page = looks.merge_rules(sheet.page, { fill = looks.NONE, padding_inline_rem = 0, padding_block_rem = 0 })
	out.top, out.group = {}, {}
	return looks.sheet(out)
end
local bared = weak_map()
--: is(bared, Map(looks.Sheet, looks.Sheet))

local function open(o)
	--: is(o, Options)
	local kept, win = keeping.new(nil), o.win
	local look = bared[o.look] or bare(o.look)
	bared[o.look] = look
	local page = { title = o.name, style_sheet = look, top = {}, main = { discriminator = "group", key = "all", label = o.name, menu = o.items, children = {
		{ discriminator = "text", key = "room", text = " " } } } }
	--: is(page, things.Page)
	local ui = tree.new({ opens = true, person = o.person, kept = kept,
		root = shown.new({ person = o.person, ui_state = kept, page = function() return page end }), w = ROOM, h = ROOM, scale = win.scale })
	ui:update()
	local input = inputs.new(ui, o.now_ms, { set = function() end, get = function(_, fn) fn(nil) end })
	-- Opened with the key, because the menu's position is determined by the popup, not by a pointer.
	input:key({ key_name = "menu", text = nil, is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false, is_repeat = false, time_ms = o.now_ms() })
	ui:update()
	local menu = menu_in(ui.root)
	if not menu then
		ui:close()
		return nil, "there is nothing in the menu"
	end
	local _, _, w, h = tree.box_of(menu)
	local popup, error_message = win:open_popup({ rect = o.place, w = ceil(w * win.scale), h = ceil(h * win.scale), anchor = "top_left",
		gravity = "bottom_right", constraint_adjustments = { "flip_x", "flip_y", "slide_x", "slide_y" }, grab = true, is_translucent = true })
	if not popup then
		ui:close()
		return nil, error_message
	end
	ui:resize(ceil(w), ceil(h), win.scale)
	return setmetatable({ ui = ui, input = input, popup = popup, win = win, kept = kept, now_ms = o.now_ms, gone = false }, Popped)
end

function Popped:event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	local popup, input = self.popup, self.input
	if self.gone then return false end
	if e.discriminator == "popup_done" and e.popup == popup then
		self.gone = true
	elseif e.discriminator == "key" then
		local key = { key_name = e.key, text = e.text, is_shift_pressed = e.shift, is_ctrl_pressed = e.ctrl, is_alt_pressed = e.alt, is_super_pressed = e.is_super_pressed, is_repeat = e["repeat"] or false, time_ms = e.time_ms }
		--: is(key, controls.Key)
		input:key(key)
	elseif e.discriminator == "resize" and e.popup == popup then
		self.ui:resize(popup.w / popup.scale, popup.h / popup.scale, popup.scale)
	elseif e.discriminator == "pointer_move" and e.popup == popup then
		input:move(e.x / popup.scale, e.y / popup.scale)
	elseif e.discriminator == "pointer_leave" and e.popup == popup then
		input:leave()
	elseif e.discriminator == "pointer_button" then
		if e.popup ~= popup then
			-- A press outside only closes the menu.
			self.gone = self.gone or e.is_pressed
		elseif e.button == 1 and e.is_pressed then
			local how = { device = "mouse", shift = e.shift, ctrl = e.ctrl, alt = e.alt, time = e.time_ms }
			--: is(how, inputs.How)
			input:down(e.x / popup.scale, e.y / popup.scale, "left", how)
		elseif e.button == 1 then
			input:up(e.x / popup.scale, e.y / popup.scale)
		end
	else
		return (e.discriminator == "scale" or e.discriminator == "frame") and e.popup == popup
	end
	self.ui:update()
	if not menu_in(self.ui.root) then self.gone = true end
	return true
end

function Popped:show()
	local popup, ui = self.popup, self.ui
	if self.gone or not popup:can_draw_frame() then return end
	ui:update()
	if not ui.hub.stale then return end
	local list, changed = ui:frame()
	if list then popup:present_frame(list, changed) end
	self.input:hover()
end

function Popped:is_drawn() return self.gone or not (self.ui.hub.stale and self.popup:can_draw_frame()) end

function Popped:next_ms() return self.kept:get_timer_queue():run_due_timers(self.now_ms()) end

function Popped:close()
	self.ui:close()
	self.popup:close()
end

return { open = open, Popped = Popped }
