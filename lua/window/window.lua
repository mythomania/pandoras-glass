-- A window on a Wayland compositor (xdg-shell, or wlr-layer-shell where it is
-- pinned to the screen), spoken to over the wire protocol directly.
--
--   window.problem_with(socket, close_fd, where) -> why no window can be there, or nil;
--     socket: a new connection to the compositor, which it closes
--   window.open(system, opts, where) -> window, or nil and why
--     where: window.places' Where; nil: an ordinary one
--     system, what the window uses of the system:
--       socket: a connection to the compositor (linux.sockets)
--       descriptors: linux.descriptors
--       memory: bind.memory
--       now_ms()
--       log(message)
--       read_keymap(text) -> keyboard, or nil and why (input.keyboard)
--       cursor_image(shape, scale) -> image or nil (window.cursor_theme)
--       input_method(callbacks) -> an input method (input.input_method)
--         for a compositor without text-input-v3
--     opts: { title, app_id, shm_name (names the shared memory in
--       /proc/<pid>/fd), width, height, min_width, min_height (logical
--       pixels; the least size may be left out), touch (true: fingers come as
--       touch events; without it, some compositors make a pointer of them),
--       bare (true: no title bar and borders of the compositor's, and what is
--       behind shows where the picture isn't opaque), floats (true: it would
--       like to lie over others and not beside them. Nothing in xdg-shell
--       says so, but tiling compositors take it from a window that can't be
--       resized, so it can't until it is shown) }
--
-- Fields:
--   w, h: the size in device pixels; scale: device pixels per logical pixel
--     (a multiple of 1/120)
--   csd: true when the compositor draws no title bar and borders, so the
--     program must draw its own and offer moving, resizing and closing
--
--   where: where it is, by window.places
--   is_waiting: whether it's pinned to a screen that isn't there, and is shown
--     once it is. ready() is false until then
--
-- Methods:
--   put(where) -> whether it can, and why not: from now on it's there. What it
--     shows has to be drawn again after a "resize"; its popups are closed, and
--     the keyboard, pointer and fingers leave it, unless it's only pinned in another way
--   problem_with(where) -> why it can't be there, or nil
--   poll(timeout_ms) -> events: what happened, waiting up to timeout_ms (-1:
--     without limit) for something to. It may return none early, when other
--     connections of the program were served meanwhile, as what they
--     brought may need showing.
--   ready() -> whether a frame can be drawn now. The compositor paces
--     frames; a "frame" event follows once it may have become true again.
--   buffer() -> the picture of the next frame, a draw.raster surface of
--     w x h pixels holding the last one presented (nothing in particular after a
--     resize), or nil when ready() is false.
--   present(rects): shows the surface buffer() gave, of which rects
--     ({ x0, y0, x1, y1 }, device pixels) were drawn.
--   resize(w, h) -> whether it did: false while the window is maximized,
--     fullscreen or tiled. Logical pixels.
--   set_title(title): what it's called from now on
--   begin_move(), begin_resize(edge): the pointer, whose button was just
--     pressed, moves the window or its edge: "n", "ne", "e", "se", "s",
--     "sw", "w" or "nw".
--   set_cursor(shape): shows the pointer over the window in shape, a name
--     of window.cursor_theme's NAMES, also when it was hidden.
--   hide_cursor(): until the next set_cursor.
--   set_text_input(state): what the input method is told of the focused text
--     field, or nil when none has focus (any preedit is then dropped):
--     { text (around the caret, or all), cursor, anchor (byte offsets in
--     text), rect = { x, y, w, h } (the caret, device pixels), multiline,
--     purpose ("normal", the default, or "password"), popup (that rect is
--     in, nil for the window) }.
--   set_clipboard(which, text): offers text as "clipboard" or "primary" (the
--     selection that middle click pastes) until another program takes it;
--     nil gives it up.
--   get_clipboard(which, fn): fn(text or nil) from within a poll.
--   offer(which, offered): the same as set_clipboard with anything
--     (window.selections' Offered)
--   picture() -> what is shown, as the draw.raster image of w x h pixels that was drawn last, which the next frame changes
--   given(which) -> what is there (window.selections' Given), or nil
--   drag(offered, icon, popup) -> whether it begins: the pointer, whose button is
--     still pressed, in that popup, or in the window if it's nil, takes that along to wherever it's let go. No event comes for
--     the button any more. icon: { w, h (logical pixels), draw(surface) }, or nil
--   open_popup(place) -> popup, or nil and why: a surface above the window,
--     which may reach beyond it. place, in the window's device pixels:
--       rect: { x, y, w, h }, what it belongs to in the window
--       w, h: how large it should be
--       anchor: which point of rect, "center" or a side or corner: "top",
--         "bottom", "left", "right", "top_left", "top_right", "bottom_left",
--         "bottom_right"
--       gravity: to which side of that point the popup lies, by the same names:
--         below a button and beginning at its left are anchor "bottom_left"
--         and gravity "bottom_right"
--       dx, dy: how much further right and down
--       adjust: what may be done where there's no room, a list of "flip_x",
--         "flip_y" (to the other side), "slide_x", "slide_y", "resize_x",
--         "resize_y"; tried in this order. Nothing by default.
--       grab: true for a menu: a press outside of the program closes it. It has to
--         answer a press of a button, key or finger, and belong to the window or
--         to the newest popup with a grab.
--       translucent: true if what is behind it shows where its picture isn't
--         opaque; the picture is wholly transparent at first, and
--         raster.clear makes it so again
--       margin: { top, right, bottom, left }, how much there is around it for a
--         shadow. It's translucent then. rect, w and h don't count it, and a press
--         there goes to what lies below.
--   close()
--
-- A popup:
--   w, h, scale, ready(), buffer(), present(rects): as the window's. ready() is
--     false until its first "resize", which says how large it is, with its
--     margin.
--   margin: { top, right, bottom, left } as it came out, in device pixels
--   position() -> x, y: its top-left from the window's, in the window's device
--     pixels
--   open_popup(place): one that belongs to it, with rect in it
--   move(place) -> whether it can: puts it elsewhere or gives it another
--     size, which a "resize" says; grab stays as it was. The compositor has to
--     have version 3 of xdg_wm_base.
--   close(): it and those in it; no event comes for them.
--   closed: whether it is, by close() or a "popup_done"
--
-- Events (positions in device pixels from the top-left of the window, or of the
-- popup in the field popup, which those of a popup have; time: when the
-- compositor says that it happened, however late the program reads it, in ms
-- from an unknown beginning, and from 0 again after 2^32):
--   { type = "resize", w, h }: everything needs drawing
--   { type = "scale", scale }: a resize follows
--   { type = "frame" }: ready() may have become true
--   { type = "close" }: the person asked to close the window, or the
--     connection ended, for the reason in the window's `dead`
--   { type = "decoration", csd }
--   { type = "focus", focused }: the window gained or lost the keyboard
--   { type = "drag", what, given, x, y }: something is dragged over the window or
--     a popup, from anywhere. what: "enter", "move", "leave" or "drop". given: as
--     window.selections has it: call take() after "enter" or "move", and done()
--     once after "drop"
--   { type = "popup_done", popup }: the compositor closed the popup; those in it
--     come before it
--   { type = "pointer_move", x, y, time (nil when the pointer only came in) },
--     { type = "pointer_leave" }
--   { type = "pointer_button", button (1 left, 2 middle, 3 right), down, x, y,
--     time, shift, ctrl, alt, super (modifiers held) }
--   { type = "scroll", x, y (the pointer), dx, dy (how far, right and down
--     positive), steps_x, steps_y (wheel steps, fractions for
--     high-resolution wheels; nil when the device has none), source
--     ("wheel", "finger", "continuous", "wheel_tilt" or nil), stop_x, stop_y
--     (true when fingers on a touchpad ended scrolling that way), time }
--   { type = "touch_down", id, x, y, time, shift, ctrl, alt, super }: a finger
--     touches; id is its number until it goes, and another's afterwards
--   { type = "touch_move", id, x, y, time }: also outside of the window or popup
--     that the finger came down on, whose it stays
--   { type = "touch_up", id, x, y, time, shift, ctrl, alt, super }
--   { type = "touch_cancel", id }: the finger is gone, and nothing was meant
--     by it, as the compositor took it for something of its own. Fingers that
--     move or go at the same time come from one poll.
--   { type = "key", key, text, time, shift, ctrl, alt, super, repeat }: a key
--     press, or a repeat of one (repeat true), whose time is when it was due.
--     One that an input method makes up has the time of the last real one
--     key: tab, enter, space, escape, backspace, delete, insert, left, right,
--       up, down, page_up, page_down, home, end, menu, f1..f24 for keys that
--       type no character (keypad keys as their main keyboard equivalents);
--       for one that does, the character its first shift level types
--       (lowercase), in the active layout, or when that isn't ASCII in the
--       first layout where it is, so shortcuts work in non-Latin layouts; nil
--       when neither exists
--     text: the UTF-8 text the press types after dead keys and compose, or
--       nil; with Ctrl held, the text the key types without it
--   { type = "ime", preedit, commit, delete }: an input method's update,
--     applied in this order: remove the current preedit; delete = { before,
--     after }: delete that many bytes before the selection's start and after
--     its end; insert commit (text) in place of the selection; show preedit =
--     { text, cursor_begin, cursor_end (byte offsets in text, nil: no caret),
--     segments ({ start, finish, style ("underline", "highlight": the part
--     being converted) }) }, or no preedit when it is absent
local connection = require("window.connection")
local cursor = require("window.cursor")
local cursor_theme = require("window.cursor_theme")
local descriptors = require("linux.descriptors")
local input_methods = require("input.input_method")
local keyboards = require("input.keyboard")
local layers = require("window.layer")
local libc = require("c.libc")
local memory = require("bind.memory")
local places = require("window.places")
local popups = require("window.popup")
local raster = require("draw.raster")
local selections = require("window.selections")
local sockets = require("linux.sockets")
local surfaces = require("window.surface")
local text_input = require("window.text_input")
local touches = require("window.touch")
local wire = require("window.wire")

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local bit = require("bit")
local u32, read_u32, read_i32, read_fixed = wire.u32, wire.read_u32, wire.read_i32, wire.read_fixed

--: extends(connection.Connection, cursor.Connection)
--: extends(connection.Connection, selections.Connection)
--: extends(connection.Connection, text_input.Connection)


--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: local Popup = popups.Popup
--: local Where = places.Where
--: local Connection = connection.Connection
--: local Surface = surfaces.Surface
--: Field = { text = String, cursor = Number, anchor = Number, rect = Rect, multiline = Optional(Boolean), purpose = Optional(String), popup = Optional(Popup) }
-- In logical pixels from the window's top-left; scale: device pixels in one.
--: LogicalField = { text = String, cursor = Number, anchor = Number, rect = input_methods.Rect, scale = Number, multiline = Optional(Boolean), purpose = Optional(String) }
--: extends(LogicalField, text_input.State)
--: extends(LogicalField, input_methods.Field)
--: local Update = input_methods.Update
--: local Offered = selections.Offered
--: local Given = selections.Given
--: local Callbacks = input_methods.Callbacks
--: local Keyboard = keyboards.Kb
--: local InputMethod = input_methods.IM

--: System = { socket = sockets.Socket, descriptors = descriptors.M, memory = memory.Memory, now_ms = Function({}, { Number }), log = Function({ String }, {}), read_keymap = Function({ String }, { Optional(Keyboard), Optional(String) }), cursor_image = Function({ String, Number }, { Optional(cursor_theme.Image) }), input_method = Function({ Callbacks }, { InputMethod }) }
--: Options = { title = String, app_id = String, shm_name = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number), touch = Optional(Boolean), bare = Optional(Boolean), floats = Optional(Boolean) }
-- What goes along with the pointer, in logical pixels.
--: Icon = { w = Number, h = Number, draw = Function({ raster.Surface }, {}) }
--: Dragged = { type = "drag", what = String, given = Given, x = Number, y = Number, popup = Optional(Popup) }

--: Resize = { type = "resize", w = Number, h = Number, popup = Optional(Popup) }
--: Scale = { type = "scale", scale = Number, popup = Optional(Popup) }
--: Frame = { type = "frame", popup = Optional(Popup) }
--: PopupDone = { type = "popup_done", popup = Popup }
--: Close = { type = "close" }
--: Decoration = { type = "decoration", csd = Boolean }
--: Focus = { type = "focus", focused = Boolean }
--: PointerMove = { type = "pointer_move", x = Number, y = Number, time = Optional(Number), popup = Optional(Popup) }
--: PointerLeave = { type = "pointer_leave", popup = Optional(Popup) }
--: PointerButton = { type = "pointer_button", button = Number, down = Boolean, x = Number, y = Number, time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, popup = Optional(Popup) }
--: Scroll = { type = "scroll", x = Number, y = Number, dx = Number, dy = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(String), stop_x = Optional(Boolean), stop_y = Optional(Boolean), time = Optional(Number), popup = Optional(Popup) }
--: Key = { type = "key", key = Optional(String), text = Optional(String), time = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, ["repeat"] = Optional(Boolean) }
--: Event = OneOf(Resize, Scale, Frame, Close, Decoration, Focus, PopupDone, Dragged, PointerMove, PointerLeave, PointerButton, Scroll, touches.Down, touches.Up, touches.Move, touches.Cancel, Key, text_input.Event)

-- What poll has to return and to run.
--: Queue = { events = List(Event), callbacks = List(Function({}, {})) }
--: Seat = { id = Number, version = Number, selections = selections.Selections, text_input = Optional(text_input.TextInput) }
-- A state of the keyboard, as wl_keyboard.modifiers gives it.
--: Modifiers = { depressed = Number, latched = Number, locked = Number, group = Number }
-- The key held: when it repeats next, in now_ms' time, and how much later it is
-- in the compositor's.
--: Held = { code = Number, at = Number, ahead = Number }
-- The size that the compositor asks for in the next configure.
--: Pending = { w = Number, h = Number, constrained = Boolean }
-- Scrolling since the last wl_pointer frame, in logical pixels.
--: Scrolling = { any = Boolean, x = Number, y = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(String), stop_x = Optional(Boolean), stop_y = Optional(Boolean), time = Optional(Number) }
--: Size = { w = Number, h = Number }
-- The surface that the window has now, for what was made with the first.
--: Here = { surface = Surface }
-- What the pointer is on; popup: nil for the window.
--: Target = { surface = Surface, popup = Optional(Popup) }

local M = {}
local Window = {}
Window.__index = Window

local BUTTONS = { [0x110] = 1, [0x112] = 2, [0x111] = 3 }
-- wl_pointer.axis_source
local SOURCES = { [0] = "wheel", "finger", "continuous", "wheel_tilt" }
-- xdg_toplevel.resize_edge
local EDGES = { n = 1, s = 2, w = 4, nw = 5, sw = 6, e = 8, ne = 9, se = 10 }

local function push(queue, event)
	--: is(queue, Queue)
	--: is(event, Event)
	queue.events[#queue.events + 1] = event
end

-- Runs fn at the end of the current or next poll.
local function run_later(queue, fn)
	--: is(queue, Queue)
	--: is(fn, Function({}, {}))
	queue.callbacks[#queue.callbacks + 1] = fn
end

local function no_scrolling()
	return { any = false, x = 0, y = 0, steps_x = nil, steps_y = nil, source = nil, stop_x = nil, stop_y = nil }
end
--: is_function(no_scrolling, {}, { Scrolling })

-- Makes the window's objects in conn. An object's request has to be sent
-- before the next object's id is taken, see Connection:new_id; so what
-- handles their events is set when all are there.
local function setup(conn, system, opts, where)
	--: is(conn, connection.Connection)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Where)
	local function required(interface)
		return conn:global(interface) or error("the Wayland compositor offers no " .. interface, 0)
	end
	local compositor, compositor_version = conn:bind(required("wl_compositor"), 6)
	local shm = conn:bind(required("wl_shm"), 1)
	-- Version 2 tells a tiled window so, 3 moves popups.
	local wm_base, wm_version = conn:bind(required("xdg_wm_base"), 3)

	local queue = { events = {}, callbacks = {} }
	--: is(queue, Queue)
	local function shared_memory(size) return system.descriptors.shared_memory(opts.shm_name, size) end
	local fractional, viewporter = conn:global("wp_fractional_scale_manager_v1"), conn:global("wp_viewporter")
	local scales, viewports = nil, nil
	if fractional and viewporter then
		scales, viewports = conn:bind(fractional, 1), (conn:bind(viewporter, 1))
	end
	local outputs = {}
	--: is(outputs, Map(Number, surfaces.Output))
	local shared = { conn = conn, compositor = compositor, compositor_version = compositor_version, shm = shm,
		fractional = scales, viewporter = viewports, outputs = outputs, memory = system.memory, shared_memory = shared_memory }
	--: is(shared, surfaces.Shared)
	local surface = surfaces(shared, opts.width, opts.height, 1, opts.bare or false)
	local above = popups(shared, { id = wm_base, version = wm_version }, surface, nil, function(what, popup)
		if what == "resize" then
			push(queue, { type = "resize", w = popup.w, h = popup.h, popup = popup })
		elseif what == "scale" then
			push(queue, { type = "scale", scale = popup.scale, popup = popup })
		elseif what == "popup_done" then
			push(queue, { type = "popup_done", popup = popup })
		else
			push(queue, { type = "frame", popup = popup })
		end
	end)
	local here = { surface = surface } --: is(here, Here)
	local pointer_image = cursor(conn, { compositor = compositor, compositor_version = compositor_version, shm = shm,
		image = system.cursor_image, memory = system.memory, shared_memory = shared_memory })
	local seat = nil
	--: is(seat, Optional(Seat))
	local seat_global = conn:global("wl_seat")
	if seat_global then
		local id, version = conn:bind(seat_global, 8) -- 8: axis_value120
		seat = { id = id, version = version,
			selections = selections.new(conn, id, system.descriptors, function(fn) run_later(queue, fn) end),
			text_input = text_input(conn, id, function(on)
				if on == here.surface.id then return 0, 0 end
				local popup = above:find(on)
				if popup then return popup:offset() end
				return nil, nil
			end, function(e) push(queue, e) end) }
		above.seat = id
	end

	local decorations, layer_shell = conn:global("zxdg_decoration_manager_v1"), conn:global(layers.INTERFACE)
	local decoration_manager = decorations and conn:bind(decorations, 1) or nil

	local self = setmetatable({ conn = conn, system = system, opts = opts, queue = queue, shared = shared, icon = nil, cursor = pointer_image,
		seat = seat, surface = surface, here = here, outputs = outputs, popups = above, wm_base = wm_base,
		-- What makes it a window or pinned: either xdg_surface and toplevel, or layer, or neither while it waits for a screen.
		where = where, title = opts.title, decoration_manager = decoration_manager, layer_shell = layer_shell, layer_manager = nil,
		xdg_surface = nil, toplevel = nil, decoration = nil, layer = nil, is_waiting = false,
		-- held_size: what it can't be smaller than once it is shown; nil: said already. window_size: how large it is as an ordinary one, while it is pinned.
		held_size = nil, window_size = nil,
		-- constrained: whether the compositor determines the size; pending:
		-- until a configure; opened: whether the first is done with.
		w = opts.width, h = opts.height, scale = 1, csd = true, configured = false, opened = false, constrained = false,
		pending = nil, dead = nil,
		-- Devices, made by the seat's. on: what the pointer is on; keyboard_on:
		-- the id of the surface that has the keyboard; field: that of the
		-- input method.
		wants_touch = opts.touch or false, touch = nil, fingers = nil, on = nil, keyboard_on = nil, field = nil,
		pointer = nil, pointer_x = 0, pointer_y = 0, scrolling = no_scrolling(), input_serial = 0, button_serial = nil, key_time = 0,
		keyboard = nil, kb = nil, mods = nil, focused = nil, held = nil, repeat_rate = 0, repeat_delay = 0, im = nil }, Window)

	conn:adopt(wm_base, function(opcode, m)
		--: is(m, String)
		if opcode == 0 then conn:send(wm_base, 3, m:sub(1, 4)) end -- ping -> pong
	end)
	if seat then
		local present = seat
		present.selections:hear(function(what, given, on, x, y)
			local under, popup = self:find(on)
			if under then push(queue, { type = "drag", what = what, given = given, x = x * under.scale, y = y * under.scale, popup = popup }) end
		end)
		conn:adopt(present.id, function(opcode, m)
			if opcode == 0 then self:seat_capabilities(present, read_u32(m, 0)) end
		end)
	end
	conn:each_global("wl_output", function(g) self:add_output(g) end, function(g) self:remove_output(g) end)
	-- What the screens are called.
	local screen = places.screen(where)
	if screen then conn:roundtrip() end
	self:hear_surface()
	self:take_place()
	while not self.configured and not self.is_waiting and not conn.dead do conn:dispatch(-1) end
	self.opened = true
	self.surface:resized()
	return self
end

local function problem_on(conn, where)
	--: is(conn, Connection)
	--: is(where, Where)
	local why = layers.problem(conn:global(layers.INTERFACE), where)
	if why or where.is == "ordinary" or not where.screen then return why end
	local output = conn:global("wl_output")
	if output and output.version < 4 then return "this desktop doesn't say what its screens are called" end
	return nil
end
--: is_function(problem_on, { Connection, Where }, { Optional(String) })

function M.problem_with(socket, close_fd, where)
	--: is(socket, sockets.Socket)
	--: is(close_fd, Function({ libc.Descriptor }, {}))
	--: is(where, Where)
	local conn = connection(socket, close_fd)
	local why = conn.dead or problem_on(conn, where)
	conn:close()
	return why
end
--: is_function(M.problem_with, { sockets.Socket, Function({ libc.Descriptor }, {}), Where }, { Optional(String) })

function M.open(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local there = where or places.ORDINARY --: is(there, Where)
	local conn = connection(system.socket, system.descriptors.close)
	if conn.dead then
		conn:close()
		return nil, conn.dead
	end
	local problem = problem_on(conn, there)
	if problem then
		conn:close()
		return nil, problem
	end
	local self, why = attempt(function() return setup(conn, system, opts, there) end)
	if self and not conn.dead then return self end
	conn:close()
	return nil, conn.dead or why
end

-- Where it is -------------------------------------------------------------------

function Window:hear_surface()
	local surface = self.surface
	surface:adopt(function(what)
		self.w, self.h, self.scale = surface.w, surface.h, surface.scale
		if what == "scale" then
			push(self.queue, { type = "scale", scale = surface.scale })
			self.cursor:set_scale(surface.scale)
		elseif what == "frame" then
			push(self.queue, { type = "frame" })
		elseif self.opened then
			push(self.queue, { type = "resize", w = surface.w, h = surface.h })
		end
	end)
end

function Window:decorated(csd)
	--: is(csd, Boolean)
	if csd == self.csd then return end
	self.csd = csd
	if self.opened then push(self.queue, { type = "decoration", csd = csd }) end
end

-- The compositor has said how large it is, which it does before anything can be shown.
function Window:shown_as(w, h)
	--: is(w, Optional(Number)); is(h, Optional(Number))
	local is_first = not self.configured
	self.configured = true
	if w and h then self.surface:resize(w, h) end
	if is_first and self.opened then self.surface:resized() end
end

function Window:be_ordinary()
	local conn, opts, surface = self.conn, self.opts, self.surface
	local xdg_surface = conn:new_id()
	conn:send(self.wm_base, 2, u32(xdg_surface) .. u32(surface.id)) -- get_xdg_surface
	local toplevel = conn:new_id()
	conn:send(xdg_surface, 1, u32(toplevel)) -- get_toplevel
	conn:send(toplevel, 2, wire.string(self.title)) -- set_title
	conn:send(toplevel, 3, wire.string(opts.app_id)) -- set_app_id
	if opts.floats then
		local size = u32(max(1, ceil(surface.logical_w))) .. u32(max(1, ceil(surface.logical_h)))
		conn:send(toplevel, 7, size) -- set_max_size
		conn:send(toplevel, 8, size) -- set_min_size
		self.held_size = { width = opts.min_width or 0, height = opts.min_height or 0 }
	elseif opts.min_width or opts.min_height then
		conn:send(toplevel, 8, u32(opts.min_width or 0) .. u32(opts.min_height or 0)) -- set_min_size
	end
	self.xdg_surface, self.toplevel = xdg_surface, toplevel
	conn:adopt(xdg_surface, function(opcode, m)
		if opcode == 0 then self:configure(m) end
	end)
	conn:adopt(toplevel, function(opcode, m) self:toplevel_event(opcode, m) end)
	self:decorated(true)
	local manager = self.decoration_manager
	if manager then
		local decoration = conn:new_id()
		conn:send(manager, 1, u32(decoration) .. u32(toplevel)) -- get_toplevel_decoration
		conn:send(decoration, 1, u32(opts.bare and 1 or 2)) -- set_mode client_side or server_side
		conn:adopt(decoration, function(opcode, m)
			if opcode == 0 then self:decorated(read_u32(m, 0) == 1) end
		end)
		self.decoration = decoration
	end
	self.popups:belong_to(surface, xdg_surface, nil)
	surface:commit()
end

-- Whether the screen that it's for is there, and which it is, nil if the compositor chooses.
function Window:screen_for(name)
	--: is(name, Optional(String))
	for id, output in pairs(self.outputs) do
		if not name then return true, nil elseif output.name == name then return true, id end
	end
	return false, nil
end
--: is_function(Window.screen_for, { Window, Optional(String) }, { Boolean, Optional(Number) })

function Window:be_pinned(where)
	--: is(where, places.Pinned)
	local conn, surface, global = self.conn, self.surface, self.layer_shell
	self:decorated(false)
	self.popups:belong_to(surface, nil, nil)
	local is_there, output = self:screen_for(where.screen)
	self.is_waiting = not is_there
	if not is_there or not global then return end
	local manager = self.layer_manager or (conn:bind(global, 4))
	self.layer_manager = manager
	local layer = layers.new({ conn = conn, manager = manager, version = min(global.version, 4), surface = surface.id, name = self.opts.app_id, output = output }, where,
		where.width or surface.logical_w, where.height or surface.logical_h, function(w, h)
			if w then self:shown_as(w, h) else self:lost_screen() end
		end)
	self.layer = layer
	self.popups:belong_to(surface, nil, layer)
	surface:commit()
end

function Window:take_place()
	local where = self.where
	if where.is == "ordinary" then self:be_ordinary() else self:be_pinned(where) end
end

-- A surface keeps the role that it has, so another one needs a new surface. Nothing comes for the old one any more.
function Window:leave_place(w, h)
	--: is(w, Number); is(h, Number)
	local conn, layer, old = self.conn, self.layer, self.surface
	self.popups:close(true)
	if self:pointed() then push(self.queue, { type = "pointer_leave" }) end
	self.on = nil
	if self.fingers then self.fingers:cancel() end
	self.keyboard_on = nil
	if self.focused then self:keyboard_focus(false) end
	if self.decoration then conn:destroy(self.decoration, 0) end
	if self.toplevel then conn:destroy(self.toplevel, 0) end
	if self.xdg_surface then conn:destroy(self.xdg_surface, 0) end
	if layer then layer:close() end
	old:close()
	self.decoration, self.toplevel, self.xdg_surface, self.layer, self.held_size, self.pending = nil, nil, nil, nil, nil, nil
	self.configured, self.constrained, self.is_waiting = false, false, false
	local surface = surfaces(self.shared, w, h, self.scale, self.opts.bare or false)
	self.surface, self.here.surface = surface, surface
	self:hear_surface()
	self.w, self.h = surface.w, surface.h
end

-- What is pinned was closed: with its screen, or because the person wants it gone. A compositor takes the screen away in the same go, so that is known once it has answered.
function Window:lost_screen()
	local was_on = self.surface.last_on
	self:leave_place(self.surface.logical_w, self.surface.logical_h)
	self.is_waiting = true
	self.conn:after_all(function()
		local is_there, has_any = false, false
		for _, output in pairs(self.outputs) do is_there, has_any = is_there or output == was_on, true end
		-- One that never came to a screen, though there are some, would only be closed again.
		if is_there or has_any and not was_on then push(self.queue, { type = "close" }) else self:look_for_screen() end
	end)
end

function Window:look_for_screen()
	if self.is_waiting then self:take_place() end
end

function Window:problem_with(where)
	--: is(where, Where)
	return problem_on(self.conn, where)
end
--: is_function(Window.problem_with, { Window, Where }, { Optional(String) })

function Window:put(where)
	--: is(where, Where)
	local why = self.conn.dead or problem_on(self.conn, where)
	if why then return false, why end
	local old, surface, layer = self.where, self.surface, self.layer
	if old.is == "ordinary" and where.is == "ordinary" then return true, nil end
	self.where = where
	local w, h, size = surface.logical_w, surface.logical_h, self.window_size
	if size then w, h = size.w, size.h end
	if where.is == "ordinary" then self.window_size = nil
	else
		self.window_size = { w = w, h = h }
		if layer and where.screen == places.screen(old) and layer:change(where, where.width or w, where.height or h) then
			surface:commit()
			return true, nil
		end
	end
	self:leave_place(w, h)
	self:take_place()
	return true, nil
end
--: is_function(Window.put, { Window, Where }, { Boolean, Optional(String) })

-- Size and scale --------------------------------------------------------------

function Window:toplevel_event(opcode, m)
	if opcode == 0 then
		-- States that bind the window to the configured size: maximized (1),
		-- fullscreen (2), tiled left, right, top, bottom (5-8).
		local constrained = false
		for k = 0, read_u32(m, 8) / 4 - 1 do
			local state = read_u32(m, 12 + 4 * k)
			if state == 1 or state == 2 or (state >= 5 and state <= 8) then constrained = true end
		end
		self.pending = { w = read_i32(m, 0), h = read_i32(m, 4), constrained = constrained }
	elseif opcode == 1 then
		push(self.queue, { type = "close" })
	end
end

function Window:configure(m)
	--: is(m, String)
	local xdg_surface = self.xdg_surface
	if xdg_surface then self.conn:send(xdg_surface, 4, m:sub(1, 4)) end -- ack_configure
	local p = self.pending
	self.pending = nil
	if p then self.constrained = p.constrained end
	if p and p.w > 0 and p.h > 0 then self:shown_as(p.w, p.h) else self:shown_as(nil, nil) end
end

function Window:add_output(global)
	--: is(global, wire.Global)
	local id, version = self.conn:bind(global, 4)
	local output = { global = global, id = id, version = version, scale = 1, name = nil }
	--: is(output, surfaces.Output)
	self.conn:adopt(id, function(opcode, m)
		if opcode == 3 then
			output.scale = read_i32(m, 0)
			self:update_scales()
		elseif opcode == 4 then output.name = (wire.read_string(m, 0))
		elseif opcode == 2 then self:look_for_screen() end
	end)
	self.outputs[id] = output
end

function Window:remove_output(global)
	for id, output in pairs(self.outputs) do
		if output.global == global then
			self.outputs[id], self.surface.entered[id] = nil, nil
			for _, popup in ipairs(self.popups.list) do popup.surface.entered[id] = nil end
			if output.version >= 3 then self.conn:destroy(id, 0) else self.conn:forget(id) end
			return self:update_scales()
		end
	end
end

function Window:update_scales()
	self.surface:update_scale()
	for _, popup in ipairs(self.popups.list) do popup.surface:update_scale() end
end

-- In xdg-shell the size a configure gives binds the window only while it
-- is maximized, fullscreen or tiled; otherwise the client picks its size
-- and commits a buffer of it.
function Window:resize(w, h)
	--: is(w, Number); is(h, Number)
	local where, layer = self.where, self.layer
	if where.is == "pinned" then
		-- It comes with a "resize", and it's how large it is as an ordinary window again, too.
		self.window_size = { w = w, h = h }
		if layer then
			layer:change(where, where.width or w, where.height or h)
			self.surface:commit()
		else self.surface:resize(where.width or w, where.height or h) end
		return false
	end
	if self.constrained then return false end
	self.surface:resize(w, h)
	return true
end

-- The surface of a wl_surface of ours, and its popup.
function Window:find(id)
	if id == self.surface.id then return self.surface, nil end
	local popup = self.popups:find(id)
	return popup and popup.surface, popup
end
--: is_function(Window.find, { Window, Number }, { Optional(Surface), Optional(Popup) })

function Window:open_popup(place) return self.popups:open(nil, place) end

local function grab(self, opcode, payload)
	--: is(self, Window)
	local seat, serial = self.seat, self.button_serial
	local toplevel = self.toplevel
	if seat and serial and toplevel then self.conn:send(toplevel, opcode, u32(seat.id) .. u32(serial) .. payload) end
end

function Window:set_title(title)
	--: is(title, String)
	self.title = title
	local toplevel = self.toplevel
	if toplevel then self.conn:send(toplevel, 2, wire.string(title)) end
end

function Window:begin_move() grab(self, 5, "") end

function Window:begin_resize(edge)
	grab(self, 6, u32(EDGES[edge] or error("a window has no edge " .. tostring(edge))))
end

-- Pointer ---------------------------------------------------------------------

function Window:modifiers()
	if self.kb then return self.kb:modifiers() end
	return false, false, false, false
end

-- Devices come and go; a wl_pointer, wl_keyboard or wl_touch is released when the
-- seat loses the capability and made anew when it regains it.
function Window:seat_capabilities(seat, caps)
	--: is(seat, Seat)
	local conn = self.conn
	local function release(device, opcode)
		if seat.version >= 3 then conn:destroy(device, opcode) else conn:forget(device) end
	end
	local has_pointer, has_keyboard = bit.band(caps, 1) ~= 0, bit.band(caps, 2) ~= 0
	local has_touch = bit.band(caps, 4) ~= 0 and self.wants_touch
	local pointer, keyboard = self.pointer, self.keyboard
	if has_pointer and not pointer then
		pointer = conn:new_id(function(opcode, m) self:pointer_event(seat, opcode, m) end)
		conn:send(seat.id, 0, u32(pointer)) -- get_pointer
		self.pointer = pointer
		self.cursor:set_pointer(pointer)
	elseif not has_pointer and pointer then
		self.cursor:set_pointer(nil)
		release(pointer, 1)
		self.pointer, self.on, self.scrolling = nil, nil, no_scrolling()
	end
	if has_keyboard and not keyboard then
		keyboard = conn:new_id(function(opcode, m, fd) self:keyboard_event(opcode, m, fd) end, { [0] = true })
		conn:send(seat.id, 1, u32(keyboard)) -- get_keyboard
		self.keyboard = keyboard
	elseif not has_keyboard and keyboard then
		release(keyboard, 0)
		self.keyboard, self.keyboard_on = nil, nil
		self:keyboard_focus(false)
	end
	local touch, fingers = self.touch, self.fingers
	if has_touch and not touch then
		local new = touches(function(id) return self:find(id) end, function() return self:modifiers() end,
			function(e) push(self.queue, e) end)
		touch = conn:new_id(function(opcode, m)
			if opcode == 0 then
				self.input_serial = read_u32(m, 0)
				self.button_serial, self.popups.serial = self.input_serial, self.input_serial
			elseif opcode == 1 then
				self.input_serial = read_u32(m, 0)
			end
			new:event(opcode, m)
		end)
		conn:send(seat.id, 2, u32(touch)) -- get_touch
		self.touch, self.fingers = touch, new
	elseif not has_touch and touch and fingers then
		release(touch, 0)
		self.touch, self.fingers = nil, nil
		fingers:cancel()
	end
end

-- What the pointer is on; nil if it's none, or a popup that is closed.
function Window:pointed()
	local on = self.on
	if on and on.popup and on.popup.closed then return nil end
	return on
end

-- Where the pointer is on what it is on, in its device pixels.
function Window:pointer_position(on)
	--: is(on, Target)
	return self.pointer_x * on.surface.scale, self.pointer_y * on.surface.scale
end

-- time: nil if the compositor gives none
function Window:pointer_moved(m, o, time)
	--: is(time, Optional(Number))
	self.pointer_x, self.pointer_y = read_fixed(m, o), read_fixed(m, o + 4)
	local on = self:pointed()
	if not on then return end
	local x, y = self:pointer_position(on)
	push(self.queue, { type = "pointer_move", x = x, y = y, time = time, popup = on.popup })
end

function Window:pointer_event(seat, opcode, m)
	--: is(seat, Seat)
	local scrolling = self.scrolling
	if opcode == 0 then -- enter
		local surface, popup = self:find(read_u32(m, 4))
		-- One that was just closed isn't found.
		self.on = nil
		if surface then
			local on = { surface = surface, popup = popup }
			--: is(on, Target)
			self.on = on
		end
		self.cursor:entered(read_u32(m, 0))
		self:pointer_moved(m, 8, nil)
	elseif opcode == 1 then
		local on = self:pointed()
		self.on = nil
		if on then push(self.queue, { type = "pointer_leave", popup = on.popup }) end
	elseif opcode == 2 then
		self:pointer_moved(m, 4, read_u32(m, 0))
	elseif opcode == 3 then
		local down = read_u32(m, 12) == 1
		self.input_serial = read_u32(m, 0)
		if down then self.button_serial, self.popups.serial = self.input_serial, self.input_serial end
		local button, on = BUTTONS[read_u32(m, 8)], self:pointed()
		if button and on then
			local x, y = self:pointer_position(on)
			local shift, ctrl, alt, super = self:modifiers()
			push(self.queue, { type = "pointer_button", button = button, down = down, x = x, y = y, time = read_u32(m, 4),
				shift = shift, ctrl = ctrl, alt = alt, super = super, popup = on.popup })
		end
	elseif opcode == 4 then -- axis
		scrolling.any, scrolling.time = true, read_u32(m, 0)
		if read_u32(m, 4) == 0 then
			scrolling.y = scrolling.y + read_fixed(m, 8)
		else
			scrolling.x = scrolling.x + read_fixed(m, 8)
		end
		-- Before version 5 there are no frames.
		if seat.version < 5 then self:scrolled() end
	elseif opcode == 5 then -- frame
		self:scrolled()
	elseif opcode == 6 then -- axis_source
		scrolling.source = SOURCES[read_u32(m, 0)]
	elseif opcode == 7 then -- axis_stop
		scrolling.any, scrolling.time = true, read_u32(m, 0)
		if read_u32(m, 4) == 0 then scrolling.stop_y = true else scrolling.stop_x = true end
	elseif opcode == 8 or opcode == 9 then -- axis_discrete (steps), axis_value120 (120ths of one)
		local steps = read_i32(m, 4) / (opcode == 9 and 120 or 1)
		scrolling.any = true
		if read_u32(m, 0) == 0 then
			scrolling.steps_y = (scrolling.steps_y or 0) + steps
		else
			scrolling.steps_x = (scrolling.steps_x or 0) + steps
		end
	end
end

-- Pushes the scrolling of one wl_pointer frame.
function Window:scrolled()
	local s = self.scrolling
	self.scrolling = no_scrolling()
	local on = self:pointed()
	if not s.any or not on then return end
	local x, y = self:pointer_position(on)
	local scale = on.surface.scale
	push(self.queue, { type = "scroll", x = x, y = y, dx = s.x * scale, dy = s.y * scale, popup = on.popup,
		steps_x = s.steps_x, steps_y = s.steps_y, source = s.source, stop_x = s.stop_x,
		stop_y = s.stop_y, time = s.time })
end

function Window:set_cursor(shape) self.cursor:set(shape) end

function Window:hide_cursor() self.cursor:hide() end

-- Keyboard ----------------------------------------------------------------------

local function set_modifiers(kb, mods)
	--: is(kb, Keyboard)
	--: is(mods, Modifiers)
	kb:set_state(mods.depressed, mods.latched, mods.locked, mods.group)
end

function Window:keyboard_event(opcode, m, fd)
	--: is(fd, Optional(libc.Descriptor))
	if opcode == 0 then -- keymap
		self.held = nil
		if not fd then return end
		local text = self.system.descriptors.take(fd, read_u32(m, 4))
		-- Format 0, no keymap: a keyboard that has none, or not yet.
		if read_u32(m, 0) ~= 1 then return end
		if not text then return self.system.log("cannot read the compositor's keymap: its file is too short") end
		local kb, err = self.system.read_keymap((text:gsub("%z+$", "")))
		if not kb then return self.system.log("cannot read the compositor's keymap: " .. tostring(err)) end
		self.kb = kb
		if self.mods then set_modifiers(kb, self.mods) end
	elseif opcode == 1 then -- enter
		self.input_serial, self.keyboard_on = read_u32(m, 0), read_u32(m, 4)
		self:keyboard_focus(true)
		self:tell_input_method()
	elseif opcode == 2 then -- leave
		-- It may only go from the window to a popup of it, or back: see settle.
		self.keyboard_on, self.held = nil, nil
	elseif opcode == 3 then
		self.input_serial = read_u32(m, 0)
		self.popups.serial = self.input_serial
		local time, code, pressed = read_u32(m, 4), read_u32(m, 8) + 8, read_u32(m, 12) == 1
		if pressed then
			self:route_key(code, time, true, false)
			if self.kb and self.kb:repeats(code) and self.repeat_rate > 0 then
				local now = self.system.now_ms()
				self.held = { code = code, at = now + self.repeat_delay, ahead = time - now }
			end
		else
			if self.held and self.held.code == code then self.held = nil end
			self:route_key(code, time, false, false)
		end
	elseif opcode == 4 then
		local mods = { depressed = read_u32(m, 4), latched = read_u32(m, 8), locked = read_u32(m, 12),
			group = read_u32(m, 16) }
		--: is(mods, Modifiers)
		self.mods = mods
		if self.kb then set_modifiers(self.kb, mods) end
	elseif opcode == 5 then -- repeat_info: keys per second, ms
		self.repeat_rate, self.repeat_delay = read_i32(m, 0), read_i32(m, 4)
		if self.repeat_rate <= 0 then self.held = nil end
	end
end

function Window:keyboard_focus(focused)
	self.held = nil
	if self.focused == focused then return end
	self.focused = focused
	if self.im then self.im:focus(focused) end
	push(self.queue, { type = "focus", focused = focused })
end

-- Reads all that has arrived, and says whether other connections were served
-- meanwhile. The keyboard is taken from one surface and given to the next in
-- one go, so whoever has it only then has it.
function Window:drain()
	local conn, served = self.conn, false
	while not conn.dead do
		local got, also = conn:dispatch(0)
		served = served or also
		if not got then break end
	end
	if self.focused and not self.keyboard_on then self:keyboard_focus(false) end
	return served
end

-- A key press or release, through the input method while there is one here.
-- The key is read with the modifiers held when it was pressed, even when
-- the input method answers after they changed.
function Window:route_key(code, time, pressed, is_repeat)
	local kb = self.kb
	self.key_time = time
	if not kb then return end
	local mods = self.mods
	local function deliver()
		if not pressed then return end
		local now = self.mods
		if mods ~= now and mods then set_modifiers(kb, mods) end
		local e = kb:press(code)
		if mods ~= now and now then set_modifiers(kb, now) end
		if e then self:push_key(e, time, is_repeat) end
	end
	local im = self.im
	if im then
		local key = { keysym = kb:keysym(code), keycode = code, state = kb:mods_mask(), release = not pressed,
			time = time, ["repeat"] = is_repeat }
		--: is(key, input_methods.Key)
		im:key(key, deliver)
	else
		deliver()
	end
end

function Window:push_key(e, time, is_repeat)
	--: is(e, keyboards.Event)
	push(self.queue, { type = "key", key = e.key, text = e.text, time = time, shift = e.shift, ctrl = e.ctrl, alt = e.alt,
		super = e.super, ["repeat"] = is_repeat or nil })
end

-- Repeats the held key for every interval that has passed, dropping those
-- the program was too late for.
function Window:run_repeat(now)
	local held = self.held
	while held and now >= held.at do
		local interval = 1000 / self.repeat_rate
		local time = floor(held.at + held.ahead) % 2 ^ 32
		held.at = max(held.at + interval, now - interval)
		self:route_key(held.code, time, true, true)
		held = self.held
	end
end

function Window:set_text_input(state)
	--: is(state, Optional(Field))
	local logical = nil
	--: is(logical, Optional(LogicalField))
	if state then
		local r, s, x, y = state.rect, self.scale, 0, 0
		if state.popup then
			s = state.popup.scale
			x, y = state.popup:offset()
		end
		logical = { text = state.text, cursor = state.cursor, anchor = state.anchor, multiline = state.multiline,
			purpose = state.purpose, scale = s, rect = { x = x + r.x / s, y = y + r.y / s, w = r.w / s, h = r.h / s } }
	end
	if self.seat and self.seat.text_input then return self.seat.text_input:set(logical) end
	self.field = logical
	local im = self.im
	if logical and not im then
		local callbacks = {
			on_ime = function(e)
				--: is(e, Update)
				push(self.queue, { type = "ime", preedit = e.preedit, commit = e.commit, delete = e.delete })
			end,
			on_forward = function(keysym, mods, release)
				local e = not release and self.kb and self.kb:keysym_event(keysym, mods)
				if e then self:push_key(e, self.key_time, false) end
			end,
		}
		--: is(callbacks, Callbacks)
		im = self.system.input_method(callbacks)
		self.im = im
		im:focus(self.focused or false)
	end
	self:tell_input_method()
end

-- An input method of its own takes places from the top-left of what has the
-- keyboard.
function Window:tell_input_method()
	local im, field = self.im, self.field
	if not im then return end
	local on = self.keyboard_on and self.popups:find(self.keyboard_on)
	if field and on then
		local x, y = on:offset()
		local r = field.rect
		local there = { text = field.text, cursor = field.cursor, anchor = field.anchor, multiline = field.multiline,
			purpose = field.purpose, scale = field.scale, rect = { x = r.x - x, y = r.y - y, w = r.w, h = r.h } }
		--: is(there, LogicalField)
		im:set_state(there)
	else
		im:set_state(field)
	end
end

function Window:set_clipboard(which, text)
	if self.seat then self.seat.selections:set(which, text, self.input_serial) end
end

function Window:get_clipboard(which, fn)
	--: is(fn, Function({ Optional(String) }, {}))
	if self.seat then
		self.seat.selections:get(which, fn)
	else
		run_later(self.queue, function() fn(nil) end)
	end
end

function Window:offer(which, offered)
	--: is(which, String)
	--: is(offered, Optional(Offered))
	if self.seat then self.seat.selections:offer(which, offered, self.input_serial) end
end

function Window:picture() return self.surface.pool.picture end

function Window:given(which)
	--: is(which, String)
	return self.seat and self.seat.selections:given(which) or nil
end
--: is_function(Window.given, { Window, String }, { Optional(Given) })

function Window:drag(offered, icon, popup)
	--: is(offered, Offered)
	--: is(icon, Optional(Icon))
	--: is(popup, Optional(Popup))
	local seat, serial = self.seat, self.button_serial
	if not seat or not serial then return false end
	local old = self.icon
	if old then old:close() end
	self.icon = nil
	local along = icon and surfaces(self.shared, icon.w, icon.h, self.scale, true) or nil
	if along then along:resized() end
	if not seat.selections:drag(offered, serial, popup and popup.surface.id or self.surface.id, along and along.id) then
		if along then along:close() end
		return false
	end
	self.icon = along
	local picture = along and along:buffer()
	if along and icon and picture then
		raster.clear(picture, 0, 0, picture.w, picture.h)
		icon.draw(picture)
		along:present({ { 0, 0, picture.w, picture.h } })
	end
	return true
end

-- Running -------------------------------------------------------------------------

function Window:ready() return self.configured and self.surface:ready() end

function Window:buffer()
	if not self.configured then return nil end
	return (self.surface:buffer())
end

function Window:present(rects)
	self.surface:present(rects)
	local held, toplevel = self.held_size, self.toplevel
	if not held or not toplevel then return end
	self.held_size = nil
	self.conn:send(toplevel, 7, u32(0) .. u32(0)) -- set_max_size
	self.conn:send(toplevel, 8, u32(held.width) .. u32(held.height)) -- set_min_size
	self.surface:commit()
end

-- When poll must stop waiting for the next key repeat or input method
-- timeout, or nil.
function Window:deadline()
	local at = self.held and self.held.at
	local im = self.im and self.im:deadline()
	return at and im and math.min(at, im) or at or im
end

function Window:run_timers()
	local now = self.system.now_ms()
	self:run_repeat(now)
	if self.im then self.im:tick(now) end
end

function Window:poll(timeout_ms)
	local conn, now_ms, queue = self.conn, self.system.now_ms, self.queue
	local stop = timeout_ms >= 0 and now_ms() + timeout_ms or nil
	self:run_timers()
	while #queue.events == 0 and #queue.callbacks == 0 and not conn.dead do
		local at = self:deadline()
		if stop and (not at or stop < at) then at = stop end
		local _, served = conn:dispatch(at and max(0, ceil(at - now_ms())) or -1)
		if self.focused and not self.keyboard_on then served = self:drain() or served end
		self:run_timers()
		if served or (stop and now_ms() >= stop) then break end
	end
	self:drain()
	if conn.dead then
		self.dead = conn.dead
		push(self.queue, { type = "close" })
	end
	local callbacks = queue.callbacks
	queue.callbacks = {}
	for _, fn in ipairs(callbacks) do fn() end
	local events = queue.events
	queue.events = {}
	return events
end

function Window:close()
	if self.im then self.im:close() end
	self.im = nil
	self.popups:close()
	if self.icon then self.icon:close() end
	self.surface.pool:close()
	self.conn:close()
end

return M
