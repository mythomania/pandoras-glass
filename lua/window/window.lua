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
--     being converted) }) }, or no preedit when it is absent or false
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

local M = {}
local Window = {}
Window.__index = Window

local BUTTONS = { [0x110] = 1, [0x112] = 2, [0x111] = 3 }
-- wl_pointer.axis_source
local SOURCES = { [0] = "wheel", "finger", "continuous", "wheel_tilt" }
-- xdg_toplevel.resize_edge
local EDGES = { n = 1, s = 2, w = 4, nw = 5, sw = 6, e = 8, ne = 9, se = 10 }

function Window:push(e)
	self.events[#self.events + 1] = e
end

-- Runs fn at the end of the current or next poll.
function Window:later(fn)
	self.callbacks[#self.callbacks + 1] = fn
end

function M.open(system, opts)
	local conn = connection(system.socket, system.descriptors.close)
	local self = setmetatable({ conn = conn, system = system, events = {}, callbacks = {}, outputs = {}, entered = {},
		scale = 1, logical_w = opts.width, logical_h = opts.height, repeat_rate = 0, repeat_delay = 0, scroll = {},
		input_serial = 0, csd = true }, Window)
	local ok, err = pcall(self.setup, self, opts)
	if ok and not conn.dead then return self end
	err = conn.dead or err
	conn:close()
	return nil, tostring(err)
end

function Window:setup(opts)
	local conn, system = self.conn, self.system
	if conn.dead then return end
	local function required(interface)
		return conn:global(interface) or error("the Wayland compositor offers no " .. interface, 0)
	end
	self.compositor, self.compositor_version = conn:bind(required("wl_compositor"), 6)
	local shm = conn:bind(required("wl_shm"), 1)
	-- Version 2 tells a tiled window so.
	self.wm_base = conn:bind(required("xdg_wm_base"), 2, function(opcode, m)
		if opcode == 0 then conn:send(self.wm_base, 3, m:sub(1, 4)) end -- ping -> pong
	end)
	self.surface = conn:new_id(function(opcode, m) self:surface_event(opcode, m) end)
	conn:send(self.compositor, 0, u32(self.surface)) -- create_surface
	conn:each_global("wl_output", function(g) self:add_output(g) end, function(g) self:remove_output(g) end)
	self:setup_fractional_scale()

	local function shared_memory(size) return system.descriptors.shared_memory(opts.shm_name, size) end
	self.pool = buffers(conn, shm, shared_memory, system.copy, function()
		if self.starved then
			self.starved = false
			self:push({ type = "frame" })
		end
	end)
	self.cursor = cursor(conn, { compositor = self.compositor, compositor_version = self.compositor_version, shm = shm,
		image = system.cursor_image, shared_memory = shared_memory, copy = system.copy })
	local seat = conn:global("wl_seat")
	if seat then
		-- Version 8: axis_value120.
		self.seat, self.seat_version = conn:bind(seat, 8, function(opcode, m)
			if opcode == 0 then self:seat_capabilities(read_u32(m, 0)) end
		end)
		self.selections = selections(conn, self.seat, system.descriptors, function(fn) self:later(fn) end)
		self.text_input = text_input(conn, self.seat, self.surface, function(e) self:push(e) end)
	end

	self.xdg_surface = conn:new_id(function(opcode, m)
		if opcode == 0 then self:configure(m) end
	end)
	conn:send(self.wm_base, 2, u32(self.xdg_surface) .. u32(self.surface)) -- get_xdg_surface
	self.toplevel = conn:new_id(function(opcode, m) self:toplevel_event(opcode, m) end)
	conn:send(self.xdg_surface, 1, u32(self.toplevel)) -- get_toplevel
	conn:send(self.toplevel, 2, wire.string(opts.title)) -- set_title
	conn:send(self.toplevel, 3, wire.string(opts.app_id)) -- set_app_id
	if opts.min_width or opts.min_height then
		conn:send(self.toplevel, 8, u32(opts.min_width or 0) .. u32(opts.min_height or 0)) -- set_min_size
	end
	self:setup_decoration()
	conn:send(self.surface, 6) -- commit
	while not self.configured and not conn.dead do conn:dispatch(-1) end
	self:resized()
end

-- Size and scale --------------------------------------------------------------

function Window:setup_decoration()
	local conn = self.conn
	local global = conn:global("zxdg_decoration_manager_v1")
	if not global then return end
	local manager = conn:bind(global, 1)
	local decoration = conn:new_id(function(opcode, m)
		if opcode == 0 then
			local csd = read_u32(m, 0) == 1
			if csd ~= self.csd then
				self.csd = csd
				self:push({ type = "decoration", csd = csd })
			end
		end
	end)
	conn:send(manager, 1, u32(decoration) .. u32(self.toplevel)) -- get_toplevel_decoration
	conn:send(decoration, 1, u32(2)) -- set_mode server_side
end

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
		self:push({ type = "close" })
	end
end

function Window:configure(m)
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

-- With fractional-scale-v1 the compositor names the exact scale: the buffer
-- is the size that gives, and a viewport shows it at the logical size.
-- Without it a buffer's scale is an integer.
function Window:setup_fractional_scale()
	local conn = self.conn
	local fractional, viewporter = conn:global("wp_fractional_scale_manager_v1"), conn:global("wp_viewporter")
	if not (fractional and viewporter) then return end
	local manager, viewports = conn:bind(fractional, 1), (conn:bind(viewporter, 1))
	local scale = conn:new_id(function(opcode, m)
		if opcode == 0 then self:set_scale(read_u32(m, 0) / 120) end
	end)
	conn:send(manager, 1, u32(scale) .. u32(self.surface)) -- get_fractional_scale
	self.viewport = conn:new_id()
	conn:send(viewports, 1, u32(self.viewport) .. u32(self.surface)) -- get_viewport
end

function Window:add_output(global)
	local output = { global = global, scale = 1 }
	output.id, output.version = self.conn:bind(global, 3, function(opcode, m)
		if opcode == 3 then
			output.scale = read_i32(m, 0)
			self:update_scale()
		end
	end)
	self.outputs[output.id] = output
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
		for id in pairs(self.entered) do
			if self.outputs[id] then scale = max(scale, self.outputs[id].scale) end
		end
	end
	self:set_scale(scale)
end

function Window:set_scale(scale)
	if scale == self.scale or scale <= 0 then return end
	self.scale = scale
	self:push({ type = "scale", scale = scale })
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
	if self.configured then self:push({ type = "resize", w = self.w, h = self.h }) end
end

local function grab(self, opcode, payload)
	if self.seat and self.button_serial then
		self.conn:send(self.toplevel, opcode, u32(self.seat) .. u32(self.button_serial) .. payload)
	end
end

function Window:begin_move() grab(self, 5, "") end

function Window:begin_resize(edge) grab(self, 6, u32(EDGES[edge])) end

-- Pointer ---------------------------------------------------------------------

-- Devices come and go; a wl_pointer or wl_keyboard is released when the
-- seat loses the capability and made anew when it regains it.
function Window:seat_capabilities(caps)
	local conn = self.conn
	local function release(device, opcode)
		if self.seat_version >= 3 then conn:destroy(device, opcode) else conn:forget(device) end
	end
	local has_pointer, has_keyboard = caps % 2 == 1, floor(caps / 2) % 2 == 1
	if has_pointer and not self.pointer then
		self.pointer = conn:new_id(function(opcode, m) self:pointer_event(opcode, m) end)
		conn:send(self.seat, 0, u32(self.pointer)) -- get_pointer
		self.cursor:set_pointer(self.pointer)
	elseif not has_pointer and self.pointer then
		self.cursor:set_pointer(nil)
		release(self.pointer, 1)
		self.pointer, self.scroll = nil, {}
	end
	if has_keyboard and not self.keyboard then
		self.keyboard = conn:new_id(function(opcode, m, fd) self:keyboard_event(opcode, m, fd) end, { [0] = true })
		conn:send(self.seat, 1, u32(self.keyboard)) -- get_keyboard
	elseif not has_keyboard and self.keyboard then
		release(self.keyboard, 0)
		self.keyboard = nil
		self:keyboard_focus(false)
	end
end

-- Where the pointer is, in device pixels.
function Window:pointer_position()
	return (self.pointer_x or 0) * self.scale, (self.pointer_y or 0) * self.scale
end

function Window:pointer_moved(m, o)
	self.pointer_x, self.pointer_y = read_fixed(m, o), read_fixed(m, o + 4)
	local x, y = self:pointer_position()
	self:push({ type = "pointer_move", x = x, y = y })
end

function Window:pointer_event(opcode, m)
	local scroll = self.scroll
	if opcode == 0 then -- enter
		self.cursor:entered(read_u32(m, 0))
		self:pointer_moved(m, 8)
	elseif opcode == 1 then
		self:push({ type = "pointer_leave" })
	elseif opcode == 2 then
		self:pointer_moved(m, 4)
	elseif opcode == 3 then
		local down = read_u32(m, 12) == 1
		self.input_serial = read_u32(m, 0)
		if down then self.button_serial = self.input_serial end
		local button = BUTTONS[read_u32(m, 8)]
		if button then
			local e = { type = "pointer_button", button = button, down = down }
			e.x, e.y = self:pointer_position()
			if self.kb then e.shift, e.ctrl, e.alt, e.super = self.kb:modifiers() end
			self:push(e)
		end
	elseif opcode == 4 then -- axis
		local axis = read_u32(m, 4) == 0 and "y" or "x"
		scroll.any = true
		scroll[axis] = (scroll[axis] or 0) + read_fixed(m, 8)
		-- Before version 5 there are no frames.
		if self.seat_version < 5 then self:scrolled() end
	elseif opcode == 5 then -- frame
		self:scrolled()
	elseif opcode == 6 then -- axis_source
		scroll.source = SOURCES[read_u32(m, 0)]
	elseif opcode == 7 then -- axis_stop
		scroll.any = true
		scroll[read_u32(m, 4) == 0 and "stop_y" or "stop_x"] = true
	elseif opcode == 8 or opcode == 9 then -- axis_discrete (steps), axis_value120 (120ths of one)
		local steps = read_u32(m, 0) == 0 and "steps_y" or "steps_x"
		scroll.any = true
		scroll[steps] = (scroll[steps] or 0) + read_i32(m, 4) / (opcode == 9 and 120 or 1)
	end
end

-- Pushes the scrolling of one wl_pointer frame.
function Window:scrolled()
	local s = self.scroll
	self.scroll = {}
	if not s.any then return end
	local x, y = self:pointer_position()
	self:push({ type = "scroll", x = x, y = y, dx = (s.x or 0) * self.scale, dy = (s.y or 0) * self.scale,
		steps_x = s.steps_x, steps_y = s.steps_y, source = s.source, stop_x = s.stop_x,
		stop_y = s.stop_y })
end

function Window:set_cursor(shape) self.cursor:set(shape) end

function Window:hide_cursor() self.cursor:hide() end

-- Keyboard ----------------------------------------------------------------------

function Window:keyboard_event(opcode, m, fd)
	if opcode == 0 then -- keymap
		self:stop_repeat()
		if not fd then return end
		local text = self.system.descriptors.take_mapped(fd, read_u32(m, 4))
		-- Format 0, no keymap: a keyboard that has none, or not yet.
		if read_u32(m, 0) ~= 1 then return end
		local kb, err = nil, "it cannot be mapped"
		if text then kb, err = self.system.read_keymap((text:gsub("%z+$", ""))) end
		if kb then
			self.kb = kb
			if self.mods then kb:set_state(unpack(self.mods)) end
		else
			self.system.log("cannot read the compositor's keymap: " .. tostring(err))
		end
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
				self.repeating, self.repeat_time = code, time
				self.repeat_at = self.system.now_ms() + self.repeat_delay
			end
		else
			if self.repeating == code then self:stop_repeat() end
			self:route_key(code, time, false, false)
		end
	elseif opcode == 4 then
		self.mods = { read_u32(m, 4), read_u32(m, 8), read_u32(m, 12), read_u32(m, 16) }
		if self.kb then self.kb:set_state(unpack(self.mods)) end
	elseif opcode == 5 then -- repeat_info: keys per second, ms
		self.repeat_rate, self.repeat_delay = read_i32(m, 0), read_i32(m, 4)
		if self.repeat_rate <= 0 then self:stop_repeat() end
	end
end

function Window:keyboard_focus(focused)
	self:stop_repeat()
	if self.focused == focused then return end
	self.focused = focused
	if self.im then self.im:focus(focused) end
	self:push({ type = "focus", focused = focused })
end

function Window:stop_repeat()
	self.repeating, self.repeat_at = nil, nil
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
		if mods ~= now and mods then kb:set_state(unpack(mods)) end
		local e = kb:press(code)
		if mods ~= now and now then kb:set_state(unpack(now)) end
		if e then self:push_key(e, is_repeat) end
	end
	if self.im then
		self.im:key({ keysym = kb:keysym(code), keycode = code, state = kb:mods_mask(), release = not pressed,
			time = time, ["repeat"] = is_repeat }, deliver)
	else
		deliver()
	end
end

function Window:push_key(e, is_repeat)
	self:push({ type = "key", key = e.key, text = e.text, shift = e.shift, ctrl = e.ctrl, alt = e.alt, super = e.super,
		["repeat"] = is_repeat or nil })
end

-- Repeats the held key for every interval that has passed, dropping those
-- the program was too late for.
function Window:run_repeat(now)
	while self.repeat_at and now >= self.repeat_at do
		local interval = 1000 / self.repeat_rate
		self.repeat_time = self.repeat_time + interval
		self:route_key(self.repeating, floor(self.repeat_time), true, true)
		self.repeat_at = max(self.repeat_at + interval, now - interval)
	end
end

function Window:set_text_input(state)
	local logical
	if state then
		local r, s = state.rect, self.scale
		logical = { text = state.text, cursor = state.cursor, anchor = state.anchor, multiline = state.multiline,
			purpose = state.purpose, rect = { x = r.x / s, y = r.y / s, w = r.w / s, h = r.h / s, scale = s } }
	end
	if self.text_input then return self.text_input:set(logical) end
	if logical and not self.im then
		self.im = self.system.input_method({
			on_ime = function(e)
				e.type = "ime"
				self:push(e)
			end,
			on_forward = function(keysym, mods, release)
				local e = not release and self.kb and self.kb:keysym_event(keysym, mods)
				if e then self:push_key(e, false) end
			end,
		})
		self.im:focus(self.focused or false)
	end
	if self.im then self.im:set_state(logical) end
end

function Window:set_clipboard(which, text)
	if self.selections then self.selections:set(which, text, self.input_serial) end
end

function Window:get_clipboard(which, fn)
	if self.selections then
		self.selections:get(which, fn)
	else
		self:later(function() fn(nil) end)
	end
end

-- Frames ------------------------------------------------------------------------

function Window:ready()
	if self.frame_pending or self.conn.dead then return false end
	self.starved = not self.pool:available(self.w, self.h)
	return not self.starved
end

function Window:buffer()
	if not self:ready() then return nil end
	local b = self.pool:take(self.w, self.h)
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
	if self.viewport then
		if self.shown_w ~= back.logical_w or self.shown_h ~= back.logical_h then
			conn:send(self.viewport, 2, u32(back.logical_w) .. u32(back.logical_h)) -- set_destination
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
	local callback
	callback = conn:new_id(function()
		conn:forget(callback)
		self.frame_pending = false
		self:push({ type = "frame" })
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
	local at = self.repeat_at
	local im = self.im and self.im:deadline()
	return at and im and math.min(at, im) or at or im
end

function Window:run_timers()
	local now = self.system.now_ms()
	self:run_repeat(now)
	if self.im then self.im:tick(now) end
end

function Window:poll(timeout_ms)
	local conn, now_ms = self.conn, self.system.now_ms
	local stop = timeout_ms >= 0 and now_ms() + timeout_ms or nil
	self:run_timers()
	while #self.events == 0 and #self.callbacks == 0 and not conn.dead do
		local at = self:deadline()
		if stop and (not at or stop < at) then at = stop end
		local _, served = conn:dispatch(at and max(0, ceil(at - now_ms())) or -1)
		self:run_timers()
		if served or (stop and now_ms() >= stop) then break end
	end
	while not conn.dead and conn:dispatch(0) do end
	if conn.dead then
		self.dead = conn.dead
		self:push({ type = "close" })
	end
	local callbacks = self.callbacks
	self.callbacks = {}
	for _, fn in ipairs(callbacks) do fn() end
	local events = self.events
	self.events = {}
	return events
end

function Window:close()
	if self.im then self.im:close() end
	self.im = nil
	self.pool:close()
	self.conn:close()
end

return M
