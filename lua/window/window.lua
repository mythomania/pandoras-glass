-- A window on a Wayland compositor (xdg-shell), spoken to over the wire
-- protocol directly.
--
--   window.open(system, opts) -> window, or nil and why
--     system, what the window uses of the system:
--       socket: a connection to the compositor (system.sockets)
--       descriptors: system.descriptors' shared_memory, take_mapped, close,
--         pipe, read_all and write_all
--       copy(dst, src, bytes)
--       now_ms()
--       log(message)
--       read_keymap(text) -> keyboard, or nil and why (input.keyboard)
--       cursor_image(shape, scale) -> image or nil (window.cursor_theme)
--       input_method(callbacks) -> an input method (input.input_method)
--         for a compositor without text-input-v3
--     opts: { title, app_id, shm_name (names the shared memory in
--       /proc/<pid>/fd), width, height, min_width, min_height (logical
--       pixels; the least size may be left out) }
--
-- Fields:
--   w, h: the size in device pixels; scale: device pixels per logical pixel
--     (a multiple of 1/120)
--   csd: true when the compositor draws no title bar and borders, so the
--     program must draw its own and offer moving, resizing and closing
--
-- Methods:
--   poll(timeout_ms) -> events: what happened, waiting up to timeout_ms (-1:
--     without limit) for something to. It may return none early, when other
--     connections of the program were served meanwhile, as what they
--     brought may need showing.
--   ready() -> whether a frame can be drawn now. The compositor paces
--     frames; a "frame" event follows once it may have become true again.
--   buffer() -> the next frame, a draw.raster surface of w x h pixels
--     holding the last one presented (nothing in particular after a
--     resize), or nil when ready() is false.
--   present(rects): shows the surface buffer() gave, of which rects
--     ({ x0, y0, x1, y1 }, device pixels) were drawn.
--   resize(w, h) -> whether it did: false while the window is maximized,
--     fullscreen or tiled. Logical pixels.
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
--     purpose ("normal", the default, or "password") }.
--   set_clipboard(which, text): offers text as "clipboard" or "primary" (the
--     selection that middle click pastes) until another program takes it;
--     nil gives it up.
--   get_clipboard(which, fn): fn(text or nil) from within a poll.
--   close()
--
-- Events (positions in device pixels from the window's top-left):
--   { type = "resize", w, h }: everything needs drawing
--   { type = "scale", scale }: a resize follows
--   { type = "frame" }: ready() may have become true
--   { type = "close" }: the person asked to close the window, or the
--     connection ended, for the reason in the window's `dead`
--   { type = "decoration", csd }
--   { type = "focus", focused }: the window gained or lost the keyboard
--   { type = "pointer_move", x, y }, { type = "pointer_leave" }
--   { type = "pointer_button", button (1 left, 2 middle, 3 right), down, x, y,
--     shift, ctrl, alt, super (modifiers held) }
--   { type = "scroll", x, y (the pointer), dx, dy (how far, right and down
--     positive), steps_x, steps_y (wheel steps, fractions for
--     high-resolution wheels; nil when the device has none), source
--     ("wheel", "finger", "continuous", "wheel_tilt" or nil), stop_x, stop_y
--     (true when fingers on a touchpad ended scrolling that way) }
--   { type = "key", key, text, shift, ctrl, alt, super, repeat }: a key press,
--     or a repeat of one (repeat true)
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
local buffers = require("window.buffers")
local connection = require("window.connection")
local cursor = require("window.cursor")
local raster = require("draw.raster")
local region = require("draw.region")
local selections = require("window.selections")
local text_input = require("window.text_input")
local wire = require("window.wire")

local floor, ceil, max = math.floor, math.ceil, math.max
local u32, read_u32, read_i32, read_fixed = wire.u32, wire.read_u32, wire.read_i32, wire.read_fixed

--: Memory = { fd = Number, px = buffers.Pixels, size = Number, free = Function({}, {}) }
--: extends(Memory, buffers.Memory)
--: extends(Memory, cursor.Memory)
--: Descriptors = { shared_memory = Function({ String, Number }, { Optional(Memory), Optional(String) }), take_mapped = Function({ Number, Number }, { Optional(String) }), close = Function({ Number }, {}), pipe = Function({}, { Optional(selections.Pipe), Optional(String) }), read_all = Function({ Number, Function({ Optional(String) }, {}) }, {}), write_all = Function({ Number, String }, {}) }
--: extends(Descriptors, selections.Pipes)
--: extends(connection.Connection, buffers.Connection)
--: extends(connection.Connection, cursor.Connection)
--: extends(connection.Connection, selections.Connection)
--: extends(connection.Connection, text_input.Connection)

--: KeyEvent = { key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean }
--: Keyboard = { set_state = Method({ Number, Number, Number, Number }, {}), press = Method({ Number }, { Optional(KeyEvent) }), keysym_event = Method({ Number, Number }, { Optional(KeyEvent) }), repeats = Method({ Number }, { Boolean }), keysym = Method({ Number }, { Number }), mods_mask = Method({}, { Number }), modifiers = Method({}, { Boolean, Boolean, Boolean, Boolean }) }

--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Field = { text = String, cursor = Number, anchor = Number, rect = Rect, multiline = Optional(Boolean), purpose = Optional(String) }
-- In logical pixels; scale: device pixels in one.
--: LogicalField = { text = String, cursor = Number, anchor = Number, rect = text_input.Box, scale = Number, multiline = Optional(Boolean), purpose = Optional(String) }
--: extends(LogicalField, text_input.State)
--: Update = { preedit = Optional(text_input.Preedit), commit = Optional(String), delete = Optional(text_input.Deletion) }
--: Callbacks = { on_ime = Function({ Update }, {}), on_forward = Function({ Number, Number, Boolean }, {}) }
--: ForwardedKey = { keysym = Number, keycode = Number, state = Number, release = Boolean, time = Number, ["repeat"] = Boolean }
--: InputMethod = { focus = Method({ Boolean }, {}), key = Method({ ForwardedKey, Function({}, {}) }, {}), set_state = Method({ Optional(LogicalField) }, {}), deadline = Method({}, { Optional(Number) }), tick = Method({ Number }, {}), close = Method({}, {}) }

--: System = { socket = connection.Socket, descriptors = Descriptors, copy = Function({ buffers.Pixels, OneOf(String, buffers.Pixels), Number }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}), read_keymap = Function({ String }, { Optional(Keyboard), Optional(String) }), cursor_image = Function({ String, Number }, { Optional(cursor.Image) }), input_method = Function({ Callbacks }, { InputMethod }) }
--: Options = { title = String, app_id = String, shm_name = String, width = Number, height = Number, min_width = Optional(Number), min_height = Optional(Number) }

--: Resize = { type = "resize", w = Number, h = Number }
--: Scale = { type = "scale", scale = Number }
--: Frame = { type = "frame" }
--: Close = { type = "close" }
--: Decoration = { type = "decoration", csd = Boolean }
--: Focus = { type = "focus", focused = Boolean }
--: PointerMove = { type = "pointer_move", x = Number, y = Number }
--: PointerLeave = { type = "pointer_leave" }
--: PointerButton = { type = "pointer_button", button = Number, down = Boolean, x = Number, y = Number, shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean }
--: Scroll = { type = "scroll", x = Number, y = Number, dx = Number, dy = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(String), stop_x = Optional(Boolean), stop_y = Optional(Boolean) }
--: Key = { type = "key", key = Optional(String), text = Optional(String), shift = Boolean, ctrl = Boolean, alt = Boolean, super = Boolean, ["repeat"] = Optional(Boolean) }
--: Event = OneOf(Resize, Scale, Frame, Close, Decoration, Focus, PointerMove, PointerLeave, PointerButton, Scroll, Key, text_input.Event)

-- What poll has to return and to run. starved: whether ready() was false for
-- want of a buffer.
--: Queue = { events = List(Event), callbacks = List(Function({}, {})), starved = Boolean }
--: Output = { global = wire.Global, id = Number, version = Number, scale = Number }
--: Seat = { id = Number, version = Number, selections = selections.Selections, text_input = Optional(text_input.TextInput) }
-- A state of the keyboard, as wl_keyboard.modifiers gives it.
--: Modifiers = { depressed = Number, latched = Number, locked = Number, group = Number }
-- The key held: when it was last taken to be pressed, in the compositor's
-- time, and when it repeats next, in now_ms'.
--: Held = { code = Number, time = Number, at = Number }
-- The size that the compositor asks for in the next configure.
--: Pending = { w = Number, h = Number, constrained = Boolean }
-- Scrolling since the last wl_pointer frame, in logical pixels.
--: Scrolling = { any = Boolean, x = Number, y = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(String), stop_x = Optional(Boolean), stop_y = Optional(Boolean) }
-- The frame being drawn, and the size of the window it is for.
--: Back = { buffer = buffers.Buffer, logical_w = Number, logical_h = Number, scale = Number }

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
local function setup(conn, system, opts)
	--: is(conn, connection.Connection)
	--: is(system, System)
	--: is(opts, Options)
	local function required(interface)
		return conn:global(interface) or error("the Wayland compositor offers no " .. interface, 0)
	end
	local compositor, compositor_version = conn:bind(required("wl_compositor"), 6)
	local shm = conn:bind(required("wl_shm"), 1)
	-- Version 2 tells a tiled window so.
	local wm_base = conn:bind(required("xdg_wm_base"), 2)
	local surface = conn:new_id()
	conn:send(compositor, 0, u32(surface)) -- create_surface

	local queue = { events = {}, callbacks = {}, starved = false }
	--: is(queue, Queue)
	local function shared_memory(size) return system.descriptors.shared_memory(opts.shm_name, size) end
	local pool = buffers(conn, shm, shared_memory, system.copy, function()
		if queue.starved then
			queue.starved = false
			push(queue, { type = "frame" })
		end
	end)
	local pointer_image = cursor(conn, { compositor = compositor, compositor_version = compositor_version, shm = shm,
		image = system.cursor_image, shared_memory = shared_memory, copy = system.copy })
	local seat = nil
	--: is(seat, Optional(Seat))
	local seat_global = conn:global("wl_seat")
	if seat_global then
		local id, version = conn:bind(seat_global, 8) -- 8: axis_value120
		seat = { id = id, version = version,
			selections = selections(conn, id, system.descriptors, function(fn) run_later(queue, fn) end),
			text_input = text_input(conn, id, surface, function(e) push(queue, e) end) }
	end

	-- With fractional-scale-v1 the compositor names the exact scale: the buffer
	-- is the size that gives, and a viewport shows it at the logical size.
	-- Without it a buffer's scale is an integer.
	local fractional, viewporter = conn:global("wp_fractional_scale_manager_v1"), conn:global("wp_viewporter")
	local fractional_scale, viewport = nil, nil
	if fractional and viewporter then
		local manager, viewports = conn:bind(fractional, 1), (conn:bind(viewporter, 1))
		fractional_scale = conn:new_id()
		conn:send(manager, 1, u32(fractional_scale) .. u32(surface)) -- get_fractional_scale
		viewport = conn:new_id()
		conn:send(viewports, 1, u32(viewport) .. u32(surface)) -- get_viewport
	end

	local xdg_surface = conn:new_id()
	conn:send(wm_base, 2, u32(xdg_surface) .. u32(surface)) -- get_xdg_surface
	local toplevel = conn:new_id()
	conn:send(xdg_surface, 1, u32(toplevel)) -- get_toplevel
	conn:send(toplevel, 2, wire.string(opts.title)) -- set_title
	conn:send(toplevel, 3, wire.string(opts.app_id)) -- set_app_id
	if opts.min_width or opts.min_height then
		conn:send(toplevel, 8, u32(opts.min_width or 0) .. u32(opts.min_height or 0)) -- set_min_size
	end
	local decorations = conn:global("zxdg_decoration_manager_v1")
	local decoration = nil
	if decorations then
		local manager = conn:bind(decorations, 1)
		decoration = conn:new_id()
		conn:send(manager, 1, u32(decoration) .. u32(toplevel)) -- get_toplevel_decoration
		conn:send(decoration, 1, u32(2)) -- set_mode server_side
	end

	local self = setmetatable({ conn = conn, system = system, queue = queue, pool = pool, cursor = pointer_image,
		seat = seat, surface = surface, compositor_version = compositor_version, xdg_surface = xdg_surface,
		toplevel = toplevel, viewport = viewport,
		-- Size and scale. preferred_scale: the compositor's; outputs: by id;
		-- entered: the ids of those that the window is on; constrained: whether
		-- the compositor determines the size; pending: until a configure.
		w = opts.width, h = opts.height, logical_w = opts.width, logical_h = opts.height, scale = 1,
		preferred_scale = nil, outputs = {}, entered = {}, csd = true, configured = false, constrained = false,
		pending = nil, dead = nil,
		-- Devices, made by the seat's.
		pointer = nil, pointer_x = 0, pointer_y = 0, scrolling = no_scrolling(), input_serial = 0, button_serial = nil,
		keyboard = nil, kb = nil, mods = nil, focused = nil, held = nil, repeat_rate = 0, repeat_delay = 0, im = nil,
		-- Frames. shown_w, shown_h, buffer_scale: what the compositor was told
		-- last.
		back = nil, frame_pending = false, shown_w = nil, shown_h = nil, buffer_scale = nil }, Window)

	conn:adopt(wm_base, function(opcode, m)
		--: is(m, String)
		if opcode == 0 then conn:send(wm_base, 3, m:sub(1, 4)) end -- ping -> pong
	end)
	conn:adopt(surface, function(opcode, m) self:surface_event(opcode, m) end)
	if seat then
		local present = seat
		conn:adopt(present.id, function(opcode, m)
			if opcode == 0 then self:seat_capabilities(present, read_u32(m, 0)) end
		end)
	end
	if fractional_scale then
		conn:adopt(fractional_scale, function(opcode, m)
			if opcode == 0 then self:set_scale(read_u32(m, 0) / 120) end
		end)
	end
	conn:adopt(xdg_surface, function(opcode, m)
		if opcode == 0 then self:configure(m) end
	end)
	conn:adopt(toplevel, function(opcode, m) self:toplevel_event(opcode, m) end)
	if decoration then
		conn:adopt(decoration, function(opcode, m)
			local csd = read_u32(m, 0) == 1
			if opcode == 0 and csd ~= self.csd then
				self.csd = csd
				push(queue, { type = "decoration", csd = csd })
			end
		end)
	end
	conn:each_global("wl_output", function(g) self:add_output(g) end, function(g) self:remove_output(g) end)
	conn:send(surface, 6) -- commit
	while not self.configured and not conn.dead do conn:dispatch(-1) end
	self:resized()
	return self
end

function M.open(system, opts)
	--: is(system, System)
	local conn = connection(system.socket, system.descriptors.close)
	if conn.dead then
		conn:close()
		return nil, conn.dead
	end
	local self, why = attempt(function() return setup(conn, system, opts) end)
	if self and not conn.dead then return self end
	conn:close()
	return nil, conn.dead or why
end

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
	self.conn:send(self.xdg_surface, 4, m:sub(1, 4)) -- ack_configure
	local first = not self.configured
	self.configured = true
	local p = self.pending
	self.pending = nil
	if not p then return end
	self.constrained = p.constrained
	if p.w > 0 and p.h > 0 and (p.w ~= self.logical_w or p.h ~= self.logical_h) then
		self.logical_w, self.logical_h = p.w, p.h
		if not first then self:resized() end
	end
end

function Window:add_output(global)
	--: is(global, wire.Global)
	local id, version = self.conn:bind(global, 3)
	local output = { global = global, id = id, version = version, scale = 1 }
	--: is(output, Output)
	self.conn:adopt(id, function(opcode, m)
		if opcode == 3 then
			output.scale = read_i32(m, 0)
			self:update_scale()
		end
	end)
	self.outputs[id] = output
end

function Window:remove_output(global)
	for id, output in pairs(self.outputs) do
		if output.global == global then
			self.outputs[id], self.entered[id] = nil, nil
			if output.version >= 3 then self.conn:destroy(id, 0) else self.conn:forget(id) end
			return self:update_scale()
		end
	end
end

function Window:surface_event(opcode, m)
	if opcode == 0 then
		self.entered[read_u32(m, 0)] = true
	elseif opcode == 1 then
		self.entered[read_u32(m, 0)] = nil
	elseif opcode == 2 then
		self.preferred_scale = read_i32(m, 0)
	end
	self:update_scale()
end

-- The integer scale: the compositor's preference, or before wl_surface
-- version 6 the highest of the outputs the window is on.
function Window:update_scale()
	if self.viewport then return end
	local scale = self.preferred_scale
	if not scale then
		scale = 1
		for id, output in pairs(self.outputs) do
			if self.entered[id] then scale = max(scale, output.scale) end
		end
	end
	self:set_scale(scale)
end

function Window:set_scale(scale)
	if scale == self.scale or scale <= 0 then return end
	self.scale = scale
	push(self.queue, { type = "scale", scale = scale })
	self:resized()
	self.cursor:set_scale(scale)
end

-- In xdg-shell the size a configure gives binds the window only while it
-- is maximized, fullscreen or tiled; otherwise the client picks its size
-- and commits a buffer of it.
function Window:resize(w, h)
	if self.constrained then return false end
	if w ~= self.logical_w or h ~= self.logical_h then
		self.logical_w, self.logical_h = w, h
		self:resized()
	end
	return true
end

function Window:resized()
	-- fractional-scale-v1 rounds halves up.
	self.w, self.h = max(1, floor(self.logical_w * self.scale + 0.5)), max(1, floor(self.logical_h * self.scale + 0.5))
	if self.configured then push(self.queue, { type = "resize", w = self.w, h = self.h }) end
end

local function grab(self, opcode, payload)
	--: is(self, Window)
	local seat, serial = self.seat, self.button_serial
	if seat and serial then self.conn:send(self.toplevel, opcode, u32(seat.id) .. u32(serial) .. payload) end
end

function Window:begin_move() grab(self, 5, "") end

function Window:begin_resize(edge)
	grab(self, 6, u32(EDGES[edge] or error("a window has no edge " .. tostring(edge))))
end

-- Pointer ---------------------------------------------------------------------

-- Devices come and go; a wl_pointer or wl_keyboard is released when the
-- seat loses the capability and made anew when it regains it.
function Window:seat_capabilities(seat, caps)
	--: is(seat, Seat)
	local conn = self.conn
	local function release(device, opcode)
		if seat.version >= 3 then conn:destroy(device, opcode) else conn:forget(device) end
	end
	local has_pointer, has_keyboard = caps % 2 == 1, floor(caps / 2) % 2 == 1
	local pointer, keyboard = self.pointer, self.keyboard
	if has_pointer and not pointer then
		pointer = conn:new_id(function(opcode, m) self:pointer_event(seat, opcode, m) end)
		conn:send(seat.id, 0, u32(pointer)) -- get_pointer
		self.pointer = pointer
		self.cursor:set_pointer(pointer)
	elseif not has_pointer and pointer then
		self.cursor:set_pointer(nil)
		release(pointer, 1)
		self.pointer, self.scrolling = nil, no_scrolling()
	end
	if has_keyboard and not keyboard then
		keyboard = conn:new_id(function(opcode, m, fd) self:keyboard_event(opcode, m, fd) end, { [0] = true })
		conn:send(seat.id, 1, u32(keyboard)) -- get_keyboard
		self.keyboard = keyboard
	elseif not has_keyboard and keyboard then
		release(keyboard, 0)
		self.keyboard = nil
		self:keyboard_focus(false)
	end
end

-- Where the pointer is, in device pixels.
function Window:pointer_position()
	return self.pointer_x * self.scale, self.pointer_y * self.scale
end

function Window:pointer_moved(m, o)
	self.pointer_x, self.pointer_y = read_fixed(m, o), read_fixed(m, o + 4)
	local x, y = self:pointer_position()
	push(self.queue, { type = "pointer_move", x = x, y = y })
end

function Window:pointer_event(seat, opcode, m)
	--: is(seat, Seat)
	local scrolling = self.scrolling
	if opcode == 0 then -- enter
		self.cursor:entered(read_u32(m, 0))
		self:pointer_moved(m, 8)
	elseif opcode == 1 then
		push(self.queue, { type = "pointer_leave" })
	elseif opcode == 2 then
		self:pointer_moved(m, 4)
	elseif opcode == 3 then
		local down = read_u32(m, 12) == 1
		self.input_serial = read_u32(m, 0)
		if down then self.button_serial = self.input_serial end
		local button = BUTTONS[read_u32(m, 8)]
		if button then
			local x, y = self:pointer_position()
			local shift, ctrl, alt, super = false, false, false, false
			if self.kb then shift, ctrl, alt, super = self.kb:modifiers() end
			push(self.queue, { type = "pointer_button", button = button, down = down, x = x, y = y, shift = shift,
				ctrl = ctrl, alt = alt, super = super })
		end
	elseif opcode == 4 then -- axis
		scrolling.any = true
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
		scrolling.any = true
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
	if not s.any then return end
	local x, y = self:pointer_position()
	push(self.queue, { type = "scroll", x = x, y = y, dx = s.x * self.scale, dy = s.y * self.scale,
		steps_x = s.steps_x, steps_y = s.steps_y, source = s.source, stop_x = s.stop_x,
		stop_y = s.stop_y })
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
	--: is(fd, Optional(Number))
	if opcode == 0 then -- keymap
		self.held = nil
		if not fd then return end
		local text = self.system.descriptors.take_mapped(fd, read_u32(m, 4))
		-- Format 0, no keymap: a keyboard that has none, or not yet.
		if read_u32(m, 0) ~= 1 then return end
		if not text then return self.system.log("cannot read the compositor's keymap: it cannot be mapped") end
		local kb, err = self.system.read_keymap((text:gsub("%z+$", "")))
		if not kb then return self.system.log("cannot read the compositor's keymap: " .. tostring(err)) end
		self.kb = kb
		if self.mods then set_modifiers(kb, self.mods) end
	elseif opcode == 1 then -- enter
		self.input_serial = read_u32(m, 0)
		self:keyboard_focus(true)
	elseif opcode == 2 then -- leave
		self:keyboard_focus(false)
	elseif opcode == 3 then
		self.input_serial = read_u32(m, 0)
		local time, code, pressed = read_u32(m, 4), read_u32(m, 8) + 8, read_u32(m, 12) == 1
		if pressed then
			self:route_key(code, time, true, false)
			if self.kb and self.kb:repeats(code) and self.repeat_rate > 0 then
				self.held = { code = code, time = time, at = self.system.now_ms() + self.repeat_delay }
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

-- A key press or release, through the input method while there is one here.
-- The key is read with the modifiers held when it was pressed, even when
-- the input method answers after they changed.
function Window:route_key(code, time, pressed, is_repeat)
	local kb = self.kb
	if not kb then return end
	local mods = self.mods
	local function deliver()
		if not pressed then return end
		local now = self.mods
		if mods ~= now and mods then set_modifiers(kb, mods) end
		local e = kb:press(code)
		if mods ~= now and now then set_modifiers(kb, now) end
		if e then self:push_key(e, is_repeat) end
	end
	local im = self.im
	if im then
		local key = { keysym = kb:keysym(code), keycode = code, state = kb:mods_mask(), release = not pressed,
			time = time, ["repeat"] = is_repeat }
		--: is(key, ForwardedKey)
		im:key(key, deliver)
	else
		deliver()
	end
end

function Window:push_key(e, is_repeat)
	--: is(e, KeyEvent)
	push(self.queue, { type = "key", key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super,
		["repeat"] = is_repeat or nil })
end

-- Repeats the held key for every interval that has passed, dropping those
-- the program was too late for.
function Window:run_repeat(now)
	local held = self.held
	while held and now >= held.at do
		local interval = 1000 / self.repeat_rate
		held.time = held.time + interval
		held.at = max(held.at + interval, now - interval)
		self:route_key(held.code, floor(held.time), true, true)
		held = self.held
	end
end

function Window:set_text_input(state)
	--: is(state, Optional(Field))
	local logical = nil
	--: is(logical, Optional(LogicalField))
	if state then
		local r, s = state.rect, self.scale
		logical = { text = state.text, cursor = state.cursor, anchor = state.anchor, multiline = state.multiline,
			purpose = state.purpose, scale = s, rect = { x = r.x / s, y = r.y / s, w = r.w / s, h = r.h / s } }
	end
	if self.seat and self.seat.text_input then return self.seat.text_input:set(logical) end
	local im = self.im
	if logical and not im then
		local callbacks = {
			on_ime = function(e)
				--: is(e, Update)
				push(self.queue, { type = "ime", preedit = e.preedit, commit = e.commit, delete = e.delete })
			end,
			on_forward = function(keysym, mods, release)
				local e = not release and self.kb and self.kb:keysym_event(keysym, mods)
				if e then self:push_key(e, false) end
			end,
		}
		--: is(callbacks, Callbacks)
		im = self.system.input_method(callbacks)
		self.im = im
		im:focus(self.focused or false)
	end
	if im then im:set_state(logical) end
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

-- Frames ------------------------------------------------------------------------

function Window:ready()
	if self.frame_pending or self.conn.dead then return false end
	local available = self.pool:available(self.w, self.h)
	self.queue.starved = not available
	return available
end

function Window:buffer()
	if self.frame_pending or self.conn.dead then return nil end
	local b = self.pool:take(self.w, self.h)
	self.queue.starved = not b
	if not b then return nil end
	self.back = { buffer = b, logical_w = self.logical_w, logical_h = self.logical_h, scale = self.scale }
	return raster.surface(b.px, b.w, b.h)
end

function Window:present(damage)
	local back = self.back
	if not back then return end
	self.back = nil
	local conn, surface, version = self.conn, self.surface, self.compositor_version
	local rects = {}
	region.add_all(rects, damage)
	local viewport = self.viewport
	if viewport then
		if self.shown_w ~= back.logical_w or self.shown_h ~= back.logical_h then
			conn:send(viewport, 2, u32(back.logical_w) .. u32(back.logical_h)) -- set_destination
			self.shown_w, self.shown_h = back.logical_w, back.logical_h
		end
	elseif version >= 3 and self.buffer_scale ~= back.scale then
		conn:send(surface, 8, u32(back.scale)) -- set_buffer_scale
		self.buffer_scale = back.scale
	end
	conn:send(surface, 1, u32(back.buffer.id) .. u32(0) .. u32(0)) -- attach
	for _, r in ipairs(rects) do
		if version >= 4 then
			conn:send(surface, 9, u32(r[1]) .. u32(r[2]) .. u32(r[3] - r[1]) .. u32(r[4] - r[2])) -- damage_buffer
		else
			local s = back.scale
			local x0, y0 = floor(r[1] / s), floor(r[2] / s)
			conn:send(surface, 2, u32(x0) .. u32(y0) .. u32(ceil(r[3] / s) - x0) .. u32(ceil(r[4] / s) - y0)) -- damage
		end
	end
	local callback = conn:new_id()
	conn:adopt(callback, function()
		conn:forget(callback)
		self.frame_pending = false
		push(self.queue, { type = "frame" })
	end)
	conn:send(surface, 3, u32(callback)) -- frame
	self.frame_pending = true
	conn:send(surface, 6) -- commit
	self.pool:presented(back.buffer, rects)
end

-- Running -------------------------------------------------------------------------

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
		self:run_timers()
		if served or (stop and now_ms() >= stop) then break end
	end
	while not conn.dead and conn:dispatch(0) do end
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
	self.pool:close()
	self.conn:close()
end

return M
