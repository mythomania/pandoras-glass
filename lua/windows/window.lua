-- window.window on Windows. Where Windows does what a compositor does elsewhere, such as repeating keys and placing the list of an input method, nothing is done here.
--
--   window.open(sys, opts, where) -> a window.window, or nil and why. sys: windows.native_window's System
--   window.problem_with(sys, where) -> why no window can be there, or nil
local bit = require("bit")
local desks = require("windows.window_events")
local input_methods = require("input.input_method")
local utf8 = require("unicode.utf8")
local panes = require("windows.native_window")
local passings = require("windows.data_exchange")
local placed = require("window.saved_position")
local places = require("window.window_role")
local popups = require("window.popup")
local popups_of = require("windows.popup")
local lists = require("draw.display_list")
local region = require("draw.region")
local texts_of = require("windows.buffer_strings")
local selections = require("window.data_exchange")
local win = require("c.win")
local windows = require("window.window")

--: local Pane = panes.Pane
--: local System = panes.System
--: local Popup = popups_of.Popup
--: local Where = places.WindowRole
--: local Pinned = places.PinnedWindow
--: local Options = windows.WindowOptions
--: local Event = windows.WindowEvent
--: local Field = windows.FocusedTextField
--: local Icon = windows.DragIcon
--: local Offered = selections.DataSource
--: local Given = selections.DataOffer
--: local Heard = desks.Event
--: local Screen = desks.Screen
-- What a window can't have before a poll, or only from within one.
--: Queue = { events = List(Event), callbacks = List(Function({}, {})) }

local M = {}
local Window = {}
Window.__index = Window

-- How far a step of a wheel goes, in logical pixels: three lines, as Windows has it unless somebody changes it
local STEP = 48
-- The part of a screen that a window has at most, where the program chooses.
local MOST = 0.9
-- What lets a window come to the front: Windows asks for none, only that this program is the one that was just used, or was let by it (AllowSetForegroundWindow).
local TOKEN = "windows"
-- How long after a move or a change of the focus it's asked where it is (ms).
local PLACE_MS = 400
-- For places: what the name of a workspace means something to.
local DESKTOP = "Windows"
-- Windows needs a moment to notice a new window, and only then puts it on another desktop: how often it's tried, and for how long (ms).
local EACH_MS, NOTICED_MS = 30, 1000

-- https://learn.microsoft.com/en-us/windows/win32/inputdev/virtual-key-codes
local NAMES = {
	[0x08] = "backspace", [0x09] = "tab", [0x0D] = "enter", [0x1B] = "escape", [0x20] = "space", [0x21] = "page_up", [0x22] = "page_down", [0x23] = "end", [0x24] = "home",
	[0x25] = "left", [0x26] = "up", [0x27] = "right", [0x28] = "down", [0x2D] = "insert", [0x2E] = "delete", [0x5D] = "menu",
}
for i = 1, 24 do NAMES[0x6F + i] = "f" .. i end

-- As win_window_grab has them.
local EDGES = { w = 1, e = 2, n = 3, nw = 4, ne = 5, s = 6, sw = 7, se = 8 }
local KEPT = { left = 1, top = 2, right = 3, bottom = 4 } --: is(KEPT, Map(String, Number))

-- window.saved_position counts in logical pixels of all screens. Here each screen has a density of its own, so all are given in those of the screen that it's about, `on`.
local function seen_from(on, screens)
	--: is(on, Screen); is(screens, List(Screen))
	--: returns(List(placed.MonitorGeometry), Optional(placed.MonitorGeometry))
	local all, own, scale = {}, nil, on.scale --: is(all, List(placed.MonitorGeometry)); is(own, Optional(placed.MonitorGeometry))
	for i, one in ipairs(screens) do
		local a, f = one.all, one.free
		local new = { name = one.name, monitor_description = one.about, x = a.x / scale, y = a.y / scale, width = a.width / scale, height = a.height / scale, work_area = { x = f.x / scale, y = f.y / scale, width = f.width / scale, height = f.height / scale }, is_active = i == 1 }
		--: is(new, placed.MonitorGeometry)
		all[i] = new
		if one.name == on.name then own = new end
	end
	return all, own
end

local function push(queue, event)
	--: is(queue, Queue)
	--: is(event, Event)
	--: returns()
	queue.events[#queue.events + 1] = event
end

-- The shapes that Windows has, by the names of CSS; it has the arrow for what isn't here.
local function shapes_of(c)
	--: is(c, win.Library)
	--: returns(Map(String, Number))
	local list = {
		context_menu = c.WIN_POINTER_ARROW, help = c.WIN_POINTER_HELP, pointer = c.WIN_POINTER_HAND, progress = c.WIN_POINTER_PROGRESS, wait = c.WIN_POINTER_WAIT, cell = c.WIN_POINTER_CROSS,
		crosshair = c.WIN_POINTER_CROSS, text = c.WIN_POINTER_TEXT, vertical_text = c.WIN_POINTER_TEXT, move = c.WIN_POINTER_MOVE, no_drop = c.WIN_POINTER_NOT_ALLOWED,
		not_allowed = c.WIN_POINTER_NOT_ALLOWED, grab = c.WIN_POINTER_HAND, grabbing = c.WIN_POINTER_HAND, e_resize = c.WIN_POINTER_LEFT_RIGHT, w_resize = c.WIN_POINTER_LEFT_RIGHT,
		ew_resize = c.WIN_POINTER_LEFT_RIGHT, col_resize = c.WIN_POINTER_LEFT_RIGHT, n_resize = c.WIN_POINTER_UP_DOWN, s_resize = c.WIN_POINTER_UP_DOWN, ns_resize = c.WIN_POINTER_UP_DOWN,
		row_resize = c.WIN_POINTER_UP_DOWN, nw_resize = c.WIN_POINTER_FALLING, se_resize = c.WIN_POINTER_FALLING, nwse_resize = c.WIN_POINTER_FALLING, ne_resize = c.WIN_POINTER_RISING,
		sw_resize = c.WIN_POINTER_RISING, nesw_resize = c.WIN_POINTER_RISING, all_scroll = c.WIN_POINTER_MOVE,
	}
	--: is(list, Map(String, Number))
	return list
end

function M.problem_with(sys, where)
	--: is(sys, System); is(where, Where)
	--: returns(Optional(String))
	if where.discriminator == "pinned" and where.keyboard_focus_mode == "all" then return "Windows doesn't let a window keep the keyboard while another one is clicked" end
	return places.find_validation_error(where)
end

function M.open(sys, opts, where)
	--: is(sys, System); is(opts, Options); is(where, Optional(Where))
	--: returns(Optional(Window), Optional(String))
	local there = where or places.ORDINARY --: is(there, Where)
	local problem = M.problem_with(sys, there)
	if problem then return nil, problem end
	local queue = { events = {}, callbacks = {} } --: is(queue, Queue)
	local function later(fn)
		--: is(fn, Function({}, {}))
		queue.callbacks[#queue.callbacks + 1] = fn
	end
	--: is(later, passings.Later)
	local fingers = opts.should_report_touch_events and sys.c.WIN_FINGERS or 0
	-- logical_w, logical_h: how large it is or, while it's pinned or fills the screen, was as an ordinary one. place: where it is, as far as the program knows; nil: it's new. to_desktop: it's hidden until it's on that virtual desktop. look_at_place: runs some time after it may have been moved. keyboard_on: the number of the pane that has the keyboard. icon: what goes along with
	-- something dragged. is_composing: whether an input method shows something that isn't done. kept: the place that a bar got, and what the screen was like then
	local hear = function() end --: is(hear, Function({ String, Popup }, {}))
	local above = popups_of(sys, fingers, function(what, popup) hear(what, popup) end, later)
	local self = setmetatable({ sys = sys, opts = opts, queue = queue, later = later, fingers = fingers, shapes = shapes_of(sys.c), window_role = there, title = opts.title, pane = nil, popups = above,
		device_width = opts.width, device_height = opts.height, scale = 1, logical_w = opts.width, logical_h = opts.height, uses_client_side_decorations = opts.is_undecorated_and_transparent or false, needs_client_side_resize_edges = false, lacks_key_release_events = true, is_size_determined_by_desktop = false, can_blur = false, is_maximized = false, place = opts.session and opts.session.saved_placement, to_desktop = nil, look_at_place = nil, is_waiting_for_screen = false, disconnect_reason = nil, shape = sys.c.WIN_POINTER_ARROW,
		focused = false, keyboard_on = nil, field = nil, is_composing = false, icon = nil, screen_then = nil, last_on = nil, taking = nil, is_sized = false, keeps_shape = false, is_closed = false, tag = nil, shifting = nil, origin = nil }, Window)
	--: is(self.tag, Optional(String)); is(self.shifting, Optional(windows.PinnedWindowOrigin)); is(self.origin, Optional(windows.PinnedWindowOrigin))
	--: is(self.pane, Optional(Pane)); is(self.keyboard_on, Optional(Number)); is(self.field, Optional(Field)); is(self.icon, Optional(Pane)); is(self.disconnect_reason, Optional(String))
	--: is(self.screen_then, Optional(String)); is(self.last_on, Optional(Screen)); is(self.place, Optional(placed.WindowPlacement)); is(self.to_desktop, Optional(String)); is(self.look_at_place, Optional(Function({}, {}))); is(self.taking, Optional(List(lists.LogicalRect)))
	local function tell(what, popup)
		--: is(what, String); is(popup, Popup)
		--: returns()
		if what == "open" then
			sys.c.win_window_pointer(popup.pane.window, self.shape)
			sys.desk.own(popup.pane.number, function(event) self:happened(event, popup.pane, popup) end)
			-- The keyboard is in another program, so that a press there wouldn't be told.
			if popup.grab and not self.focused then sys.c.win_window_take_keyboard(popup.pane.window) end
		elseif what == "gone" then
			if self.keyboard_on == popup.pane.number then self.keyboard_on = nil end
		elseif what == "resize" then push(queue, { discriminator = "resize", device_width = popup.device_width, device_height = popup.device_height, popup = popup })
		elseif what == "popup_closed" then push(queue, { discriminator = "popup_closed", popup = popup }) end
	end
	hear = tell
	local size = opts.compute_initial_size
	if size then self.logical_w, self.logical_h = size(self:get_available_size()) end
	local why = self:take_place()
	if why then return nil, why end
	sys.windows[self] = function() self:screens_changed() end
	return self, nil
end

-- Where it is -------------------------------------------------------------------

-- Returns why there is no window, or nil.
function Window:take_place()
	--: returns(Optional(String))
	local where, sys, opts = self.window_role, self.sys, self.opts
	local c = sys.c
	local looks = self.fingers + (opts.is_undecorated_and_transparent and c.WIN_CLEAR or 0)
	if where.discriminator == "ordinary" then looks = looks + (opts.is_undecorated_and_transparent and 0 or c.WIN_FRAMED)
	else
		self.is_waiting_for_screen = not self:screen_for(where)
		if self.is_waiting_for_screen then return nil end
		looks = looks + c.WIN_PINNED + ((where.level == "above windows" or where.level == "above all") and c.WIN_TOPMOST or c.WIN_BOTTOM)
			+ (where.keyboard_focus_mode == "never" and c.WIN_NO_KEYBOARD or 0)
	end
	local pane, why = panes(sys, looks, nil, self.title)
	if not pane then return why or "no window" end
	self.pane, self.popups.root, self.screen_then = pane, pane, nil
	self.tag = where.discriminator == "ordinary" and tostring(pane.number) or nil
	sys.desk.own(pane.number, function(event) self:happened(event, pane, nil) end)
	c.win_window_pointer(pane.window, self.shape)
	if where.discriminator == "ordinary" then
		local size = opts.compute_initial_size
		if size and not self.is_sized then self.logical_w, self.logical_h = size(self:get_available_size()) end
		self.is_sized = true
		if not self:be_where_it_was() then
			self:be_so_large(self.logical_w, self.logical_h)
			self:be_in_sight()
		end
		self:tell_least()
	else self:lie(where) end
	self:measure(true)
	self:apply_input_region()
	local field = self.field
	if field then self:set_focused_text_field(field) end
	return nil
end

-- Returns whether there is such a place.
function Window:be_where_it_was()
	--: returns(Boolean)
	local pane, place, screens = self.pane, self.place, self.sys.desk.screens()
	local first = screens[1]
	if not pane or not place or not first then return false end
	local all = seen_from(first, screens)
	local wanted, on = placed.find_screen(place, all), first
	for _, one in ipairs(screens) do if wanted and one.name == wanted.name then on = one end end
	local from_it, own = seen_from(on, screens)
	if not own then return false end
	local box, scale = placed.compute_target_box(place, from_it, own), on.scale
	-- The second time counts: with the first it can come to a screen with another density, and Windows gives it another size for that.
	for _ = 1, 2 do pane:put(box.x * scale, box.y * scale, box.width * scale, box.height * scale) end
	pane:look()
	local desktop = placed.adapt_to_desktop(place, DESKTOP).workspace
	if desktop and self.sys.c.win_window_hide(pane.window, 1) then self.to_desktop = desktop end
	return true
end

-- Once Windows has noticed it. The desktop that is shown stays, and `restored` says if it's another one.
function Window:go_to_desktop()
	local desktop, sys = self.to_desktop, self.sys
	if not desktop then return end
	self.to_desktop = nil
	local c, stop = sys.c, sys.now_ms() + NOTICED_MS
	local take = texts_of(c, sys.memory).take
	local function try()
		local pane, session = self.pane, self.opts.session
		if not pane or self.is_closed then return end
		local now = take(function(room) return c.win_window_desktop(pane.window, room) end)
		if not now and sys.now_ms() < stop then return sys.turns.wake(try, sys.now_ms() + EACH_MS) end
		-- If that desktop is gone, it's on the one that is shown.
		if now and now ~= desktop then c.win_window_to_desktop(pane.window, desktop) end
		c.win_window_hide(pane.window, 0)
		if session and c.win_window_is_on_desktop(pane.window) == 0 then
			local number = c.win_desktop_number(desktop)
			session.on_placement_restored(number > 0 and ("%d"):format(number) or "?")
		end
		self:may_have_moved()
	end
	try()
end

-- Windows says of each move, but not of another desktop.
function Window:may_have_moved()
	if not self.opts.session or self.to_desktop then return end
	local look = self.look_at_place or function() self:report_placement_change() end
	self.look_at_place = look
	self.sys.turns.wake(look, self.sys.now_ms() + PLACE_MS)
end

function Window:report_placement_change()
	local pane, session, desk, c = self.pane, self.opts.session, self.sys.desk, self.sys.c
	if not pane or not session or self.is_closed or self.to_desktop or self.window_role.discriminator ~= "ordinary" then return end
	pane:look()
	local on = desk.screen_at(pane.x + pane.w / 2, pane.y + pane.h / 2)
	-- While it fills the screen or is minimized, it isn't where it belongs.
	if not on or pane.state ~= 0 then return end
	local screens, own = seen_from(on, desk.screens())
	if not own then return end
	local desktop = texts_of(c, self.sys.memory).take(function(room) return c.win_window_desktop(pane.window, room) end)
	local box = { x = pane.x / on.scale, y = pane.y / on.scale, width = pane.w / on.scale, height = pane.h / on.scale } --: is(box, lists.LogicalRect)
	local place = placed.placement_from_box(box, screens, own, { desktop_name = DESKTOP, workspace = desktop, is_floating = true, is_sticky = false })
	if placed.is_same_placement(place, self.place) then return end
	self.place = place
	session.on_placement_changed(place)
end

function Window:tell_least()
	local pane, opts = self.pane, self.opts
	if pane and self.window_role.discriminator == "ordinary" then
		self.sys.c.win_window_least(pane.window, math.ceil((opts.min_width or 0) * pane.scale), math.ceil((opts.min_height or 0) * pane.scale))
	end
end

-- An ordinary one, in logical pixels; no larger than there is room on its screen.
function Window:be_so_large(w, h)
	--: is(w, Number); is(h, Number)
	--: returns()
	local pane = self.pane
	if not pane then return end
	local wide, high = w * pane.scale, h * pane.scale
	local screen = self.sys.desk.screen_at(pane.x + pane.w / 2, pane.y + pane.h / 2)
	if screen then wide, high = math.min(wide, screen.free.width - (pane.outer_w - pane.w)), math.min(high, screen.free.height - (pane.outer_h - pane.h)) end
	pane:put(pane.x, pane.y, wide, high)
end

-- Windows chose the place for another size, so part of it could lie beside the screen or below the taskbar.
function Window:be_in_sight()
	local pane = self.pane
	if not pane then return end
	pane:look()
	local screen = self.sys.desk.screen_at(pane.x + pane.w / 2, pane.y + pane.h / 2)
	if not screen or self.place then return end
	local free, right, bottom = screen.free, (pane.outer_w - pane.w) / 2, (pane.outer_w - pane.w) / 2
	local x, y = math.max(free.x, math.min(pane.x, free.x + free.width - pane.w - right)), math.max(free.y, math.min(pane.y, free.y + free.height - pane.h - bottom))
	if x ~= pane.x or y ~= pane.y then pane:put(x, y, pane.w, pane.h) end
end

function Window:get_available_size()
	--: returns(Optional(Number), Optional(Number))
	local pane = self.pane
	local screen = pane and self.sys.desk.screen_at(pane.x + pane.w / 2, pane.y + pane.h / 2) or self.sys.desk.screens()[1]
	if not screen then return nil, nil end
	return math.floor(screen.free.width / screen.scale * MOST), math.floor(screen.free.height / screen.scale * MOST)
end

-- Popups are fitted to one monitor here.
function Window:get_available_popup_size(_)
	--: is(_, Boolean)
	--: returns(Optional(Number), Optional(Number))
	return self:get_available_size()
end

-- Windows shows the desktop of a window that comes to the front.
function Window:switch_to_window()
	local pane = self.pane
	if pane then self.sys.c.win_window_take_keyboard(pane.window) end
end
function Window:set_pinned_gaps(left, top)
	--: is(left, Number); is(top, Number)
	--: returns()
	local to = { left = left, top = top } --: is(to, windows.PinnedWindowOrigin)
	self.shifting = to
end

-- Before the picture is presented, which takes it there.
function Window:shift_now()
	local to, where, pane = self.shifting, self.window_role, self.pane
	self.shifting = nil
	if not to or not pane or where.discriminator == "ordinary" then return end
	local screen, old = self:screen_for(where), where.gaps
	if not screen or old and old.left == to.left and old.top == to.top then return end
	-- Then it stays there, too, when screens or bars change.
	self.window_role = { discriminator = "pinned", level = where.level, edges = where.edges, gaps = { top = to.top, right = old and old.right or 0, bottom = old and old.bottom or 0, left = to.left }, width = where.width,
		height = where.height, reserved_space_mode = where.reserved_space_mode, screen = where.screen, keyboard_focus_mode = where.keyboard_focus_mode }
	local area = where.reserved_space_mode.discriminator == "ignores" and screen.all or screen.free
	self.sys.c.win_window_shift(pane.window, math.floor(area.x + to.left * screen.scale + 0.5), math.floor(area.y + to.top * screen.scale + 0.5))
end

function Window:list_visible_popups()
	--: returns(List(windows.VisiblePopup))
	local all, scale = {}, self.scale --: is(all, List(windows.VisiblePopup))
	for _, popup in ipairs(self.popups.list) do
		local list, m = popup.pane.shown, popup.margin
		if list then
			local x, y = popup:get_position()
			all[#all + 1] = { has_grab = popup.grab, display_list = list, x = x / scale, y = y / scale,
				box = { x = (x + m.left) / scale, y = (y + m.top) / scale, width = (popup.device_width - m.left - m.right) / scale, height = (popup.device_height - m.top - m.bottom) / scale } }
		end
	end
	return all
end

function Window:get_unconstrained_size()
	--: returns(Number, Number)
	return self.logical_w, self.logical_h
end

-- Nobody but the program keeps where it was.
function Window:discard_saved_position() end

function Window:create_activation_token()
	--: returns(Optional(String))
	return TOKEN
end

function Window:request_activation(token)
	--: is(token, String)
	--: returns()
	local pane = self.pane
	if pane and token == TOKEN and self.window_role.discriminator == "ordinary" then self.sys.c.win_window_take_keyboard(pane.window) end
end

function Window:screen_for(where)
	--: is(where, Pinned)
	--: returns(Optional(Screen))
	local list = self.sys.desk.screens()
	if where.screen then
		for _, one in ipairs(list) do
			if one.name == where.screen then return one end
		end
		return nil
	end
	local last = self.last_on
	for _, one in ipairs(list) do
		if last and one.name == last.name then return one end
	end
	return list[1]
end

-- Puts it where it's pinned to, also again after the screen changed.
function Window:lie(where)
	--: is(where, Pinned)
	--: returns()
	local pane, screen, c = self.pane, self:screen_for(where), self.sys.c
	if not pane or not screen then return end
	self.last_on = screen
	local scale, edges, room = screen.scale, where.edges, where.reserved_space_mode
	local gaps = where.gaps or { top = 0, right = 0, bottom = 0, left = 0 }
	local by_edge = { top = gaps.top, right = gaps.right, bottom = gaps.bottom, left = gaps.left } --: is(by_edge, Map(String, Number))
	local area = room.discriminator == "ignores" and screen.all or screen.free
	local wide, high = math.ceil((where.width or self.logical_w) * scale), math.ceil((where.height or self.logical_h) * scale)
	local edge = room.discriminator == "keeps free" and places.find_reservable_edge(where)
	if edge and room.discriminator == "keeps free" then
		local is_flat = edge == "top" or edge == "bottom"
		local thick = math.ceil((room.reserved_size or (is_flat and high or wide) / scale) * scale + (by_edge[edge] ?? 0) * scale)
		-- Others move for a bar, which changes what is free, which is told to all bars: it's only asked for again if something else did.
		pane:put(screen.all.x, screen.all.y, wide, high)
		local place = self.sys.memory.Doubles(c.WIN_PLACE)
		local ok = c.win_window_keep_free(pane.window, KEPT[edge] ?? 0, thick, place)
		area = ok and { x = place:get(0), y = place:get(1), width = place:get(2), height = place:get(3) } or screen.all
	else c.win_window_keep_free(pane.window, 0, 0, self.sys.memory.Doubles(c.WIN_PLACE)) end
	local function along(from, size, own, is_low, is_high, low_gap, high_gap)
		--: is(from, Number); is(size, Number); is(own, Number); is(is_low, Boolean); is(is_high, Boolean); is(low_gap, Number); is(high_gap, Number)
		--: returns(Number, Number)
		if is_low and is_high then return from + low_gap * scale, math.max(1, size - (low_gap + high_gap) * scale) end
		if is_low then return from + low_gap * scale, own end
		if is_high then return from + size - own - high_gap * scale, own end
		return from + (size - own) / 2, own
	end
	local x, w = along(area.x, area.width, wide, edges.left, edges.right, gaps.left, gaps.right)
	local y, h = along(area.y, area.height, high, edges.top, edges.bottom, gaps.top, gaps.bottom)
	pane:put(x, y, w, h)
	self.screen_then = self:screen_now()
end

-- All that matters to something pinned, as a text.
function Window:screen_now()
	local parts = {}
	--: is(parts, List(String))
	for _, one in ipairs(self.sys.desk.screens()) do
		parts[#parts + 1] = table.concat({ one.name, one.scale, one.all.x, one.all.y, one.all.width, one.all.height, one.free.x, one.free.y, one.free.width, one.free.height }, " ")
	end
	return table.concat(parts, "\n")
end

-- Screens or bars changed.
function Window:screens_changed()
	local where = self.window_role
	if self.is_closed or where.discriminator == "ordinary" or self:screen_now() == self.screen_then then return end
	if self.is_waiting_for_screen then
		self:take_place()
	elseif not self:screen_for(where) then
		self:leave_place()
		self.is_waiting_for_screen = true
	else
		self:lie(where)
		self:measure(false)
	end
end

function Window:leave_place()
	local pane = self.pane
	self.popups:close(true)
	self.keyboard_on, self.is_composing = nil, false
	self:settle()
	push(self.queue, { discriminator = "pointer_leave" })
	self.pane, self.popups.root, self.tag = nil, nil, nil
	if pane then pane:close() end
end

function Window:find_role_error(where)
	--: is(where, Where)
	--: returns(Optional(String))
	return M.problem_with(self.sys, where)
end

function Window:set_window_role(where)
	--: is(where, Where)
	--: returns(Boolean, Optional(String))
	local why = M.problem_with(self.sys, where)
	if why then return false, why end
	local old = self.window_role
	if old.discriminator == "ordinary" and where.discriminator == "ordinary" then return true, nil end
	self.window_role = where
	if self.pane and old.discriminator == "pinned" and where.discriminator == "pinned" and old.level == where.level and old.keyboard_focus_mode == where.keyboard_focus_mode and self:screen_for(where) then
		self:lie(where)
		self:measure(false)
		return true, nil
	end
	self:leave_place()
	why = self:take_place()
	return why == nil, why
end

-- Tells what about its size is new. is_first: there's another pane, so everything has to be drawn
function Window:measure(is_first)
	--: is(is_first, Boolean)
	--: returns()
	local pane = self.pane
	if not pane then return end
	local is_new = pane:look() or is_first
	-- One that is minimized comes back as it was.
	if pane.state ~= 1 then
		local is_full = pane.state == 2
		if is_full ~= self.is_size_determined_by_desktop then push(self.queue, { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }) end
		self.is_maximized, self.is_size_determined_by_desktop = is_full, is_full
	end
	if pane.scale ~= self.scale then
		self.scale, is_new = pane.scale, true
		push(self.queue, { discriminator = "scale", scale = pane.scale })
	end
	if not is_new and pane.w == self.device_width and pane.h == self.device_height then return end
	self.device_width, self.device_height = pane.w, pane.h
	local is_ordinary = self.window_role.discriminator == "ordinary"
	if is_ordinary and pane.state == 0 then self.logical_w, self.logical_h = pane.w / pane.scale, pane.h / pane.scale end
	push(self.queue, { discriminator = "resize", device_width = pane.w, device_height = pane.h })
end

function Window:resize(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Boolean)
	local where, pane = self.window_role, self.pane
	if where.discriminator == "pinned" then
		self.logical_w, self.logical_h = w, h
		self:lie(where)
		self:measure(false)
		return false
	end
	if not pane or pane.state ~= 0 then return false end
	self:be_so_large(w, h)
	self:measure(false)
	return true
end

function Window:move_and_resize(within, cannot)
	--: is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
	--: returns()
	local pane = self.pane
	if not pane or pane.state ~= 0 or self.window_role.discriminator ~= "ordinary" then return cannot() end
	local screen, scale = self.sys.desk.screen_at(pane.x + pane.w / 2, pane.y + pane.h / 2), pane.scale
	if not screen then return cannot() end
	local free = screen.free
	local box = within({ x = (free.x - pane.x) / scale, y = (free.y - pane.y) / scale, width = (free.width - (pane.outer_w - pane.w)) / scale, height = (free.height - (pane.outer_h - pane.h)) / scale })
	if not box then return end
	pane:put(pane.x + box.x * scale, pane.y + box.y * scale, box.width * scale, box.height * scale)
	self:measure(false)
end

function Window:open_popup(place)
	--: is(place, popups.PopupPlacement)
	return self.popups:open(nil, place)
end

function Window:set_title(title)
	--: is(title, String)
	--: returns()
	self.title = title
	local pane = self.pane
	if pane then self.sys.c.win_window_name(pane.window, title) end
end

function Window:apply_input_region()
	--: returns()
	local pane, rects = self.pane, self.taking
	if not pane then return end
	local count, scale = rects and #rects or 0, pane.scale
	local places = self.sys.memory.Doubles(count * 4)
	for index, one in ipairs(rects or {}) do
		local left, top = math.floor(one.x * scale), math.floor(one.y * scale)
		for at, value in ipairs({ left, top, math.ceil((one.x + one.width) * scale) - left, math.ceil((one.y + one.height) * scale) - top }) do places:set(index * 4 - 5 + at, value) end
	end
	self.sys.c.win_window_takes(pane.window, places, rects and 0 or 1)
end

function Window:set_input_region(rects)
	--: is(rects, List(lists.LogicalRect))
	--: returns()
	self.taking = rects
	self:apply_input_region()
end

function Window:reset_input_region()
	--: returns()
	self.taking = nil
	self:apply_input_region()
end

-- Windows draws nothing around a window that is clear, and one that it draws something around is asked for as such.
function Window:set_borderless(whether)
	--: is(whether, Boolean)
	--: returns()
	return
end

-- Also when the keyboard makes it larger, from the menu of the window. One that fills the screen or half of it has the shape of that.
function Window:set_aspect_ratio_lock(whether)
	--: is(whether, Boolean)
	--: returns()
	local pane = self.pane
	if self.keeps_shape == whether or not pane then return end
	self.keeps_shape = whether
	self.sys.c.win_window_shape(pane.window, whether and pane.w / pane.h or 0)
end

function Window:begin_move()
	local pane = self.pane
	if not pane or self.window_role.discriminator ~= "ordinary" then return false end
	self.sys.c.win_window_grab(pane.window, 0)
	return true
end

function Window:begin_resize(edge, shape)
	--: is(edge, windows.ResizeEdge)
	--: is(shape, Optional(Number))
	--: returns()
	local own, pane = EDGES[edge] or error("a window has no edge " .. edge), self.pane
	if not pane or self.window_role.discriminator ~= "ordinary" then return end
	-- Windows asks for each step at once, on another thread, so it's told beforehand what `fit` would make of any.
	self.sys.c.win_window_shape(pane.window, shape or 0)
	self.sys.c.win_window_grab(pane.window, own)
end

function Window:toggle_maximized()
	--: returns()
	self:set_maximized(not self.is_maximized)
end

function Window:set_maximized(is_maximized)
	--: is(is_maximized, Boolean)
	--: returns()
	local pane = self.pane
	if not pane or self.window_role.discriminator ~= "ordinary" then return end
	self.sys.c.win_window_fill(pane.window, is_maximized and 1 or 0)
	self:measure(false)
end

function Window:show_window_menu(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local pane = self.pane
	if pane and self.window_role.discriminator == "ordinary" then self.sys.c.win_window_menu(pane.window, math.floor(x), math.floor(y)) end
end

-- What happened ---------------------------------------------------------------------

-- For what is pinned: its gaps when the pointer was there, if they are others than before.
function Window:new_origin(n)
	--: is(n, List(Number))
	--: returns(Optional(windows.PinnedWindowOrigin))
	local where, screen, old = self.window_role, self.last_on, self.origin
	if where.discriminator == "ordinary" or not screen then return nil end
	local area = where.reserved_space_mode.discriminator == "ignores" and screen.all or screen.free
	local new = { left = ((n[5] or 0) - area.x) / screen.scale, top = ((n[6] or 0) - area.y) / screen.scale } --: is(new, windows.PinnedWindowOrigin)
	if old and old.left == new.left and old.top == new.top then return nil end
	self.origin = new
	return new
end

function Window:happened(event, pane, popup)
	--: is(event, Heard); is(pane, Pane); is(popup, Optional(Popup))
	--: returns()
	local c, queue, kind, n, time = self.sys.c, self.queue, event.kind, event.numbers, event.time
	local x, y = n[1] or 0, n[2] or 0
	local shift, ctrl, alt, super = event.shift, event.ctrl, event.alt, event.super
	if not popup and (kind == c.WIN_MOVED or kind == c.WIN_BUTTON or kind == c.WIN_WHEEL) then
		local new = self:new_origin(n)
		-- It lies elsewhere since the pointer moved.
		if new and kind ~= c.WIN_MOVED then push(queue, { discriminator = "pointer_move", x = x, y = y, time_ms = time, origin = new }) end
	end
	if kind == c.WIN_MOVED then push(queue, { discriminator = "pointer_move", x = x, y = y, time_ms = time, popup = popup, origin = not popup and self.origin or nil })
	elseif kind == c.WIN_LEFT then push(queue, { discriminator = "pointer_leave", popup = popup })
	elseif kind == c.WIN_BUTTON then
		push(queue, { discriminator = "pointer_button", button = n[3] or 1, is_pressed = n[4] == 1, x = x, y = y, time_ms = time, is_shift_pressed = shift, is_ctrl_pressed = ctrl, is_alt_pressed = alt, is_super_pressed = super, popup = popup })
	elseif kind == c.WIN_WHEEL then
		local across, down = n[3] or 0, n[4] or 0
		local is_whole = across % 1 == 0 and down % 1 == 0
		push(queue, { discriminator = "scroll", x = x, y = y, delta_x = across * STEP * self.scale, delta_y = down * STEP * self.scale, steps_x = across ~= 0 and across or nil, steps_y = down ~= 0 and down or nil,
			-- Windows doesn't say what it was. Only a wheel makes whole steps each time.
			source = is_whole and "wheel" or nil, time_ms = time, popup = popup })
	elseif kind == c.WIN_FINGER then self:finger(event, popup)
	elseif kind == c.WIN_KEY then self:key(event)
	elseif kind == c.WIN_IME then self:composed(event)
	elseif kind == c.WIN_FRAME then
		pane:framed()
		if not popup then self:go_to_desktop() end
		push(queue, { discriminator = "frame", popup = popup })
	elseif kind == c.WIN_FOCUSED then
		if n[1] == 1 then self.keyboard_on = pane.number elseif self.keyboard_on == pane.number then self.keyboard_on = nil end
		self:may_have_moved()
	elseif kind == c.WIN_PRESSED_ELSEWHERE then self.popups:pressed_elsewhere()
	elseif kind == c.WIN_DRAGGED_OVER then
		local what, given = self.sys.passing.over(event, self.later)
		if what and given then push(queue, { discriminator = "drag", drag_phase = what, data_offer = given, x = x, y = y, popup = popup }) end
	elseif popup then
		if kind == c.WIN_SIZED then popup:measure() end
	elseif kind == c.WIN_SIZED then
		self:measure(false)
		self.popups:follow()
		self:may_have_moved()
	elseif kind == c.WIN_SCALED then
		self:measure(false)
		self:apply_input_region()
		self:tell_least()
	elseif kind == c.WIN_WENT then
		pane:look()
		self.popups:follow()
		self:may_have_moved()
	elseif kind == c.WIN_CLOSED then push(queue, { discriminator = "close" }) end
end

function Window:finger(event, popup)
	--: is(event, Heard); is(popup, Optional(Popup))
	--: returns()
	local n, queue, time = event.numbers, self.queue, event.time
	local x, y, id, what = n[1] or 0, n[2] or 0, n[3] or 0, n[4]
	if what == 0 then
		push(queue, { discriminator = "touch_down", id = id, x = x, y = y, time_ms = time, is_shift_pressed = event.shift, is_ctrl_pressed = event.ctrl, is_alt_pressed = event.alt, is_super_pressed = event.super, popup = popup })
	elseif what == 1 then push(queue, { discriminator = "touch_move", id = id, x = x, y = y, time_ms = time, popup = popup })
	elseif what == 2 then
		push(queue, { discriminator = "touch_up", id = id, x = x, y = y, time_ms = time, is_shift_pressed = event.shift, is_ctrl_pressed = event.ctrl, is_alt_pressed = event.alt, is_super_pressed = event.super, popup = popup })
	else push(queue, { discriminator = "touch_cancel", id = id, popup = popup }) end
end

function Window:key(event)
	--: is(event, Heard)
	--: returns()
	local code, base = event.numbers[1] or 0, event.numbers[2] or 0
	local key, text = NAMES[code] or base > 0 and utf8.encode_code_point(base):lower() or nil, event.text ~= "" and event.text or nil
	if not key and not text then return end
	push(self.queue, { discriminator = "key", key_name = key, text = text, time_ms = event.time, is_shift_pressed = event.shift, is_ctrl_pressed = event.ctrl, is_alt_pressed = event.alt, is_super_pressed = event.super,
		is_repeat = event.numbers[3] == 1 or nil })
end

function Window:composed(event)
	--: is(event, Heard)
	--: returns()
	local n, text = event.numbers, event.text
	local done, open, caret, from, to = n[1] or -1, n[2] or -1, n[3] or -1, n[4] or 0, n[5] or 0
	if not self.field or done < 0 and open < 0 and not self.is_composing then return end
	self.is_composing = open >= 0
	local start, preedit = math.max(done, 0), nil
	--: is(preedit, Optional(input_methods.InputMethodPreedit))
	if open >= 0 then
		local segments = {}
		--: is(segments, List(input_methods.PreeditSegment))
		local function part(first, last, style)
			--: is(first, Number); is(last, Number); is(style, String)
			--: returns()
			if last > first then segments[#segments + 1] = { start_byte = first, end_byte = last, style = style } end
		end
		if to > from then
			part(0, from, "underline")
			part(from, to, "highlight")
			part(to, open, "underline")
		else part(0, open, "underline") end
		preedit = { text = text:sub(start + 1), cursor_start_byte = caret >= 0 and caret or nil, cursor_end_byte = caret >= 0 and caret or nil, segments = segments }
	end
	push(self.queue, { discriminator = "ime", preedit = preedit, committed_text = done > 0 and text:sub(1, done) or nil })
end

-- Whether it has the keyboard, once it's known whether another window of it got it.
function Window:settle()
	local has = self.keyboard_on ~= nil
	if has == self.focused then return end
	self.focused = has
	push(self.queue, { discriminator = "focus", is_window_focused = has })
end

-- What it's asked for ------------------------------------------------------------------

function Window:get_pressed_modifiers()
	--: returns(selections.PressedModifiers)
	local held = self.sys.c.win_modifiers()
	return { is_shift_pressed = bit.band(held, 1) ~= 0, is_ctrl_pressed = bit.band(held, 2) ~= 0, is_alt_pressed = bit.band(held, 4) ~= 0, is_super_pressed = bit.band(held, 8) ~= 0 }
end

function Window:get_next_poll_deadline_ms()
	--: returns(Optional(Number))
	return nil
end

-- What lies behind it is blurred by nobody here, and can_blur says so.
function Window:set_background_blur()
	--: returns(Boolean)
	return false
end

local function show_pointer(self, shape)
	--: is(self, Window); is(shape, Number)
	--: returns()
	if shape == self.shape then return end
	self.shape = shape
	local c, pane = self.sys.c, self.pane
	if pane then c.win_window_pointer(pane.window, shape) end
	for _, popup in ipairs(self.popups.list) do c.win_window_pointer(popup.pane.window, shape) end
end

function Window:set_cursor_shape(shape)
	--: is(shape, windows.MouseCursorShape)
	--: returns()
	show_pointer(self, self.shapes[shape] or self.sys.c.WIN_POINTER_ARROW)
end

function Window:hide_cursor() show_pointer(self, self.sys.c.WIN_POINTER_NONE) end

function Window:set_focused_text_field(state)
	--: is(state, Optional(Field))
	--: returns()
	local pane, x, y = self.pane, 0, 0
	self.field = state
	if not state then self.is_composing = false end
	if not pane then return end
	local popup = state and state.popup and self.popups:own(state.popup)
	if popup then x, y = popup:get_position() end
	local r = state and state.caret_rect or { x = 0, y = 0, width = 0, height = 0 }
	self.sys.c.win_window_typing(pane.window, state and state.purpose ~= "password" and 1 or 0, math.floor(x + r.x), math.floor(y + r.y), math.ceil(r.width), math.ceil(r.height))
end

function Window:read_clipboard_text(which, fn)
	--: is(which, selections.SelectionName); is(fn, Function({ Optional(String) }, {}))
	local given = self.sys.passing.given(which, self.later)
	if given then return selections.read_text(given, fn) end
	self.later(function() fn(nil) end)
end

function Window:set_data_source(which, offered)
	--: is(which, selections.SelectionName); is(offered, Offered)
	--: returns()
	self.sys.passing.offer(which, offered)
end

function Window:clear_selection(selection_name)
	--: is(selection_name, selections.SelectionName)
	--: returns()
	self.sys.passing.offer(selection_name, nil)
end

function Window:get_data_offer(which)
	--: is(which, selections.SelectionName)
	--: returns(Optional(Given))
	return self.sys.passing.given(which, self.later)
end

function Window:start_drag(offered, icon, popup)
	--: is(offered, Offered); is(icon, Optional(Icon)); is(popup, Optional(popups.Popup))
	--: returns(Boolean)
	if self.icon then return false end
	local sys = self.sys
	local c = sys.c
	local along = icon and panes(sys, c.WIN_THROUGH + c.WIN_CLEAR, nil, "") or nil
	if along and icon then
		along:put(-32000, -32000, icon.width * self.scale, icon.height * self.scale)
		along:look()
	end
	if not sys.passing.drag(offered, along and along.window, function()
		if along then along:close() end
		self.icon = nil
	end) then
		if along then along:close() end
		return false
	end
	self.icon = along
	if along and icon then along:show(icon.display_list, {}) end
	return true
end

function Window:can_draw_frame()
	local pane = self.pane
	return pane ~= nil and pane:ready()
end

function Window:present_frame(list, changed)
	--: is(list, lists.DisplayList); is(changed, List(region.PixelBounds))
	--: returns()
	local pane = self.pane
	if not pane then return end
	self:shift_now()
	pane:show(list, changed)
end

function Window:poll(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(List(Event))
	local sys, queue = self.sys, self.queue
	local stop = timeout_ms >= 0 and sys.now_ms() + timeout_ms or nil
	local function is_empty() return #queue.events == 0 and #queue.callbacks == 0 end
	while is_empty() do
		local left = stop and math.max(0, math.ceil(stop - sys.now_ms())) or -1
		local served = sys.turns.wait(left)
		self:settle()
		if served or left == 0 then break end
	end
	sys.turns.wait(0)
	self:settle()
	local callbacks = queue.callbacks
	queue.callbacks = {}
	for _, fn in ipairs(callbacks) do fn() end
	local events = queue.events
	queue.events = {}
	return events
end

function Window:close()
	if self.is_closed then return end
	self.is_closed = true
	local sys, pane, icon = self.sys, self.pane, self.icon
	local look = self.look_at_place
	if look then sys.turns.wake(look, nil) end
	self.popups:close(false)
	if icon then icon:close() end
	if pane then pane:close() end
	self.pane, self.popups.root = nil, nil
	sys.windows[self] = nil
	if next(sys.windows) == nil then sys.passing.leave() end
end
--: extends(Window, windows.Window)

return M
