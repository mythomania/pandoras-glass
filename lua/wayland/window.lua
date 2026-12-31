-- A window on a Wayland compositor (xdg-shell, or wlr-layer-shell if it's
-- pinned to the screen), using the wire protocol directly.
--
--   window.problem_with(socket, close_fd, where) -> why there can't be a window there, or nil;
--     socket: a new connection to the compositor, which this function closes
--   window.open(system, opts, where) -> window, or nil and why
--     where: window.window_role' Where; nil: an ordinary window
--     system:
--       socket: a connection to the compositor (linux.sockets)
--       descriptors: linux.descriptors
--       memory: bind.memory
--       now_ms()
--       log(message)
--       read_keymap(text) -> keyboard, or nil and why (input.keyboard)
--       cursor_image(shape, scale) -> image or nil (wayland.cursor_theme)
--       hyprland: wayland.hyprland_ipc, or nil on other compositors
--       desktop: for other desktops that provide window positions (wayland.window_positions); or nil
--       attaches() -> whether what is beside a window is to be a part of it where the desktop allows that, and no popup (wayland.popup's
--       set_surroundings)
--       input_method(callbacks) -> an input method (input.dbus_input_method)
--         for a compositor without text-input-v3
--       app_id: the program's id, which also names the shared memory in /proc/<pid>/fd
--     opts: window.window's Options. xdg-shell doesn't support "floats", but tiling
--       compositors float windows that can't be resized
-- The window and its events are described in window.window. Times are the compositor's. Moving popups requires version 3 of xdg_wm_base.
local blurs = require("wayland.background_blur")
local cards = require("linux.gpu_process")
local connection = require("wayland.connection")
local cursor = require("wayland.cursor")
local hyprland = require("wayland.hyprland_ipc")
local cursor_theme = require("wayland.cursor_theme")
local descriptors = require("linux.descriptors")
local input_methods = require("input.dbus_input_method")
local input_method_types = require("input.input_method")
local keyboards = require("input.keyboard")
local layers = require("wayland.layer")
local libc = require("c.libc")
local memory = require("bind.memory")
local placed = require("window.saved_position")
local placing = require("wayland.window_positions")
local places = require("window.window_role")
local tagged = require("wayland.toplevel_tag_pinning")
local popups = require("wayland.popup")
local dmabufs = require("wayland.dmabuf")
local images = require("text.glyphs")
local lists = require("draw.display_list")
local region = require("draw.region")
local selections = require("wayland.data_exchange")
local sockets = require("linux.sockets")
local surfaces = require("wayland.surface")
local text_input = require("wayland.text_input")
local touches = require("wayland.touch")
local windows = require("window.window")
local window_popups = require("window.popup")
local window_selections = require("window.data_exchange")
local wire = require("wayland.wire_format")

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local bit = require("bit")
local u32, read_u32, read_i32, read_fixed = wire.u32, wire.read_u32, wire.read_i32, wire.read_fixed

--: extends(connection.Connection, cursor.Connection)
--: extends(connection.Connection, selections.Connection)
--: extends(connection.Connection, text_input.Connection)


--: local Popup = popups.Popup
--: local Where = places.WindowRole
--: local Connection = connection.Connection
--: local Surface = surfaces.Surface
--: local Field = windows.FocusedTextField
-- In logical pixels from the window's top left corner; scale: device pixels per logical pixel.
--: local LogicalField = input_methods.ScaledTextInputState
--: local Update = input_method_types.InputMethodUpdate
--: local Offered = window_selections.DataSource
--: local Given = window_selections.DataOffer
--: local Callbacks = input_methods.InputMethodCallbacks
--: local Keyboard = keyboards.Keyboard
--: local InputMethod = input_methods.InputMethodClient

--: System = { app_id = String, hyprland = Optional(hyprland.Hyprland), desktop = Optional(placing.Desktop), attaches = Function({}, { Boolean }), reads_tags = Optional(Function({}, { Boolean })), conn = Connection, descriptors = descriptors.M, memory = memory.Memory, now_ms = Function({}, { Number }), log = Function({ String }, {}), glyphs = images.GlyphImages, card = Optional(cards.Card), read_keymap = Function({ String }, { Optional(Keyboard), Optional(String) }), cursor_image = Function({ String, Number }, { Optional(cursor_theme.Image) }), input_method = Function({ Callbacks }, { InputMethod }) }
--: local Options = windows.WindowOptions
--: local Icon = windows.DragIcon
--: local Event = windows.WindowEvent

-- What the next poll has to return and to run.
--: Queue = { events = List(Event), callbacks = List(Function({}, {})) }
--: Seat = { id = Number, version = Number, selections = selections.Selections, text_input = Optional(text_input.TextInput) }
-- A state of the keyboard, as in wl_keyboard.modifiers.
--: Modifiers = { depressed = Number, latched = Number, locked = Number, group = Number }
-- The key being held: when it repeats next, in now_ms' time, and the offset
-- from that to the compositor's time.
--: Held = { code = Number, at = Number, ahead = Number }
-- For compositors that restore positions (xdg-session-management-v1, wayland-protocols 1.50). A session belongs to one connection, and each window has its own connection, so each window also has its own session.
-- of_window: its xdg_toplevel_session_v1.
--: Remembered = { manager = Number, id = Optional(Number), of_window = Optional(Number), name = Optional(String), is_restored = Boolean }
-- The size that the compositor requests in the next configure.
--: Pending = { w = Number, h = Number, constrained = Boolean, maximized = Boolean }
-- Scrolling since the last wl_pointer frame, in logical pixels.
--: Scrolling = { any = Boolean, x = Number, y = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(windows.ScrollSource), stop_x = Optional(Boolean), stop_y = Optional(Boolean), time = Optional(Number) }
--: Size = { w = Number, h = Number }
-- The window's current surface, for objects that were created with an earlier one.
--: Here = { surface = Surface }
-- What the pointer is on; popup: nil for the window.
-- is_outside: the pointer has not been within the surface since it entered.
--: Target = { surface = Surface, popup = Optional(Popup), is_outside = Boolean }

-- The delay between events that can mean that the window was moved and requesting its position (ms), and the maximum time that tell_place() waits for the answer.
local PLACE_MS, TELL_MS = 400, 250
-- The delay between such events and asking for the monitors around the window (ms): short, as what comes beside the window on hover waits
-- for the answer.
-- CARRIED_MS: the interval while the program itself moves the window.
-- LOST_MS: an answer that hasn't come after this time isn't waited for any longer.
local AROUND_MS, CARRIED_MS, LOST_MS = 20, 120, 1000
-- Mutter ignores a move that began with a press on a popup, and nothing says so: the pointer's moves just keep coming, here for so long after the request.
local REFUSED_MS = 300
-- How often the position of the pointer is checked while it's passed to a window behind this one (ms).
local THROUGH_MS = 32
-- The number of windows opened so far.
local count = 0

local M = {}
local Window = {}
Window.__index = Window

local BUTTONS = { [0x110] = 1, [0x112] = 2, [0x111] = 3, [0x113] = 4, [0x114] = 5, [0x116] = 4, [0x115] = 5 }
-- wl_pointer.axis_source
local SOURCES = { [0] = "wheel", "finger", "continuous", "wheel_tilt" } --: is(SOURCES, Map(Number, windows.ScrollSource))
-- xdg_toplevel.resize_edge
local EDGES = { n = 1, s = 2, w = 4, nw = 5, sw = 6, e = 8, ne = 9, se = 10 }

local function nobody()
	--: returns()
end

local function push(queue, event)
	--: is(queue, Queue)
	--: is(event, Event)
	--: returns()
	queue.events[#queue.events + 1] = event
end

-- Runs fn at the end of the current or next poll.
local function run_later(queue, fn)
	--: is(queue, Queue)
	--: is(fn, Function({}, {}))
	--: returns()
	queue.callbacks[#queue.callbacks + 1] = fn
end

local function no_scrolling()
	--: returns(Scrolling)
	return { any = false, x = 0, y = 0, steps_x = nil, steps_y = nil, source = nil, stop_x = nil, stop_y = nil }
end

-- Creates the window's objects in conn. The request that creates an object has to be sent
-- before the next id is created (see Connection:new_id), so their event handlers
-- are only set once all of them exist.
local function setup(conn, system, opts, where)
	--: is(conn, connection.Connection)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Where)
	--: returns(Window)
	local function required(interface)
		return conn:global(interface) or error("the Wayland compositor offers no " .. interface, 0)
	end
	local compositor, compositor_version = conn:bind(required("wl_compositor"), 6)
	local shm = conn:bind(required("wl_shm"), 1)
	-- Version 2 reports tiling, 3 can move popups, 4 reports the available space.
	local wm_base, wm_version = conn:bind(required("xdg_wm_base"), 4)

	local queue = { events = {}, callbacks = {} }
	--: is(queue, Queue)
	local function shared_memory(size) return system.descriptors.shared_memory(system.app_id, size) end
	local fractional, viewporter = conn:global("wp_fractional_scale_manager_v1"), conn:global("wp_viewporter")
	local scales, viewports = nil, nil
	if fractional and viewporter then
		scales, viewports = conn:bind(fractional, 1), (conn:bind(viewporter, 1))
	end
	local outputs = {}
	--: is(outputs, Map(Number, surfaces.Output))
	local shared = { conn = conn, compositor = compositor, compositor_version = compositor_version, shm = shm,
		fractional = scales, viewporter = viewports, outputs = outputs, memory = system.memory, shared_memory = shared_memory, glyphs = system.glyphs, card = system.card,
		dmabuf = system.card and dmabufs(conn, system.descriptors.read_and_close, system.descriptors.close) }
	--: is(shared, surfaces.Shared)
	local surface = surfaces(shared, opts.width, opts.height, 1, opts.is_undecorated_and_transparent or false)
	local session = opts.session
	local place = session and (session.saved_placement or session.initial_position and placed.placement_from_center_position(session.initial_position)) or nil
	surface.pool:begin_later()
	local above = popups(shared, { id = wm_base, version = wm_version }, surface, nil, function(what, popup)
		if what == "resize" then
			push(queue, { discriminator = "resize", device_width = popup.device_width, device_height = popup.device_height, popup = popup })
		elseif what == "scale" then
			push(queue, { discriminator = "scale", scale = popup.scale, popup = popup })
		elseif what == "popup_closed" then
			push(queue, { discriminator = "popup_closed", popup = popup })
		else
			push(queue, { discriminator = "frame", popup = popup })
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
		-- The role of the surface: xdg_surface and toplevel (and tagged if it's pinned that way), or layer. None while it waits for a screen.
		window_role = where, title = opts.title, decoration_manager = decoration_manager, layer_shell = layer_shell, layer_manager = nil, tag_manager = nil,
		xdg_surface = nil, toplevel = nil, decoration = nil, layer = nil, tagged = nil, is_waiting_for_screen = false,
		-- extents: zxdg_output_manager_v1, which reports the logical size of screens. bounds: the maximum size of a window, if the compositor reports it.
		extents = nil, activator = nil, bounds = nil,
		-- free: its size when the compositor last let it choose, logical pixels.
		free = { w = opts.width, h = opts.height }, remembered = nil,
		-- held_size: the minimum size to set once it's shown; nil: already set. window_size: its size as an ordinary window, while it's pinned.
		held_size = nil, window_size = nil,
		-- constrained: whether the compositor determines the size; pending:
		-- until a configure; opened: whether the first configure was processed.
		device_width = opts.width, device_height = opts.height, scale = 1, uses_client_side_decorations = true, configured = false, opened = false, is_size_determined_by_desktop = false, is_maximized = false, can_blur = false, blurred = nil,
		-- own: Hyprland's functions for it. carrying: it's being moved with the pointer. pressed_beside: the button that is held was pressed on a popup.
		-- place: the last known position. place_at: when to check it again. to_place: it hasn't been moved to its saved position yet, so the current one is ignored.
		-- shaped_at: when to end a zoom if there are no further steps.
		shaped_at = nil,
		place = place, place_at = nil, to_place = false,
		-- around_at: when to ask for the monitors around it again. asked_around: the question that isn't answered yet, asked at
		-- asked_around_at. extent:
		-- the window geometry that was sent last, as "w h"; nil: none was, so the compositor takes all of its surfaces for it.
		around_at = nil, asked_around = nil, asked_around_at = 0, extent = nil,
		-- shifting: the gaps for the next frame. committed: those of the last one. origin: those that pointer positions are relative to.
		tag = nil, shifting = nil, committed = nil, origin = nil,
		-- placer: reads and sets its position; mark: appended to its title until the placer has found it.
		placer = nil, mark = nil,
		own = nil, needs_client_side_resize_edges = false, carrying = nil, move_asked_at = nil, pressed_beside = false, 
		-- taking: the area that receives the pointer, nil: everywhere. through: the pointer is currently passed to the window behind; checked again at through_at. holds: the number of pressed buttons.
		taking = nil, through = nil, through_at = 0, holds = 0, is_edgeless = false, keeps_shape = false, is_shown = false,
		pending = nil, disconnect_reason = nil,
		-- The seat's devices. on: what the pointer is on; keyboard_on:
		-- the id of the surface that has the keyboard focus; field: the text field for the
		-- input method.
		wants_touch = opts.should_report_touch_events or false, touch = nil, fingers = nil, on = nil, keyboard_on = nil, field = nil,
		pointer = nil, pointer_x = 0, pointer_y = 0, scrolling = no_scrolling(), input_serial = 0, button_serial = nil, key_time = 0,
		keyboard = nil, kb = nil, mods = nil, focused = nil, held = nil, down = {}, repeat_rate = 0, repeat_delay = 0, im = nil }, Window)

	local subcompositor = conn:global("wl_subcompositor")
	if subcompositor then above.subcompositor = (conn:bind(subcompositor, 1)) end
	above.look = function() self:look_around() end
	local sessions = opts.session and conn:global("xdg_session_manager_v1")
	if sessions then
		local remembered = { manager = conn:bind(sessions, 1), id = nil, of_window = nil, name = opts.session and opts.session.desktop_session_id, is_restored = false } --: is(remembered, Remembered)
		self:remembers(remembered)
	end
	conn:adopt(wm_base, function(opcode, m)
		--: is(m, String)
		if opcode == 0 then conn:send(wm_base, 3, m:sub(1, 4)) end -- ping -> pong
	end)
	if seat then
		local present = seat
		present.selections:hear(function(what, given, on, x, y)
			local under, popup = self:find(on)
			if under and not popup and what == "move" then self:look_through(x, y) end
			if under then push(queue, { discriminator = "drag", drag_phase = what, data_offer = given, x = x * under.scale, y = y * under.scale, popup = popup }) end
		end, function()
			if not self.keyboard_on then return nil end
			return self:get_pressed_modifiers()
		end)
		-- Hyprland 0.57.2 tells no "leave" when what is dragged goes where no surface is, and a drop there comes to the surface that it left last.
		if system.hyprland then present.selections:check_drops(function(on, told)
			local under, popup = self:find(on)
			local own = self.own
			if not under or not own then return told(true) end
			local left, top = 0, 0
			if popup then left, top = popup:offset() end
			own.find_pointer(function(x, y) told(not x or x >= left and y >= top and x < left + under.logical_w and y < top + under.logical_h) end)
		end) end
		conn:adopt(present.id, function(opcode, m)
			if opcode == 0 then self:seat_capabilities(present, read_u32(m, 0)) end
		end)
	end
	self.blurred = opts.is_undecorated_and_transparent and blurs.new({ conn = conn, compositor = compositor, told = function(can)
		self.can_blur = can
		if self.opened then push(queue, { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }) end
	end }) or nil
	self.can_blur = self.blurred ~= nil and self.blurred.can
	self.popups:blurs_by(self.blurred)
	local extents = conn:global("zxdg_output_manager_v1")
	self.extents = extents and conn:bind(extents, 2) or nil
	conn:each_global("wl_output", function(g) self:add_output(g) end, function(g) self:remove_output(g) end)
	-- The names and sizes of the screens.
	local size = opts.compute_initial_size
	if places.find_screen_name(where) or size then conn:roundtrip() end
	if size then surface:resize(size(self:get_available_size())) end
	self.free = { w = surface.logical_w, h = surface.logical_h }
	self:hear_surface()
	self:take_place()
	while not self.configured and not self.is_waiting_for_screen and not conn.dead do conn:dispatch(-1) end
	self.opened = true
	self.surface:resized()
	return self
end

-- reads_tags(): whether the desktop pins windows by their tag; nil: it doesn't.
local function problem_on(conn, reads_tags, where)
	--: is(conn, Connection)
	--: is(reads_tags, Optional(Function({}, { Boolean })))
	--: is(where, Where)
	--: returns(Optional(String))
	local layer_shell = conn:global(layers.INTERFACE)
	local why = nil --: is(why, Optional(String))
	if not layer_shell and conn:global(tagged.INTERFACE) then
		why = places.find_validation_error(where) or where.discriminator == "pinned" and not (reads_tags and reads_tags()) and "on GNOME, this needs the extension \"Pinning for Pandora's Glass\", which isn't running" or nil
	else why = layers.problem(layer_shell, where) end
	if why or where.discriminator == "ordinary" or not where.screen then return why end
	local output = conn:global("wl_output")
	if output and output.version < 4 then return "this desktop doesn't name its screens" end
	return nil
end

function M.problem_with(socket, close_fd, reads_tags, where)
	--: is(socket, sockets.Socket)
	--: is(close_fd, Function({ libc.Descriptor }, {}))
	--: is(reads_tags, Function({}, { Boolean }))
	--: is(where, Where)
	--: returns(Optional(String))
	local conn = connection(socket, close_fd)
	conn:await()
	local why = conn.dead or problem_on(conn, reads_tags, where)
	conn:close()
	return why
end

function M.open(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local there = where or places.ORDINARY --: is(there, Where)
	local conn = system.conn
	conn:await()
	if conn.dead then
		conn:close()
		return nil, conn.dead
	end
	local problem = problem_on(conn, system.reads_tags, there)
	if problem then
		conn:close()
		return nil, problem
	end
	local worked, self_or_why = pcall(function() return setup(conn, system, opts, there) end)
	if worked and not conn.dead then return self_or_why end
	conn:close()
	return nil, conn.dead or not worked and self_or_why or nil
end

-- Position ----------------------------------------------------------------------

function Window:hear_surface()
	local surface = self.surface
	surface:adopt(function(what)
		self.device_width, self.device_height, self.scale = surface.w, surface.h, surface.scale
		if what == "showing" then
			self:shift_now()
			if self.extent then self:tell_extent() end
		end
		if what == "scale" then
			push(self.queue, { discriminator = "scale", scale = surface.scale })
			self.cursor:set_scale(surface.scale)
		elseif what == "frame" then
			push(self.queue, { discriminator = "frame" })
		elseif what == "moved" then
			self:may_have_moved()
		elseif what == "showing" then
			-- Already handled above.
		elseif what == "shown" then
			if not self.is_shown and self:needs_surroundings() then self.around_at = self.system.now_ms() end
			self.is_shown = true
			local shown = ("%d %d"):format(surface.shown_w or 0, surface.shown_h or 0)
			self.popups:shown(shown ~= self.shown_size)
			self.shown_size = shown
			self:know_origin()
			self:let_grow()
			self:put_back()
		elseif self.opened then
			local is_ordinary = self.window_role.discriminator == "ordinary"
			if is_ordinary and not self.is_size_determined_by_desktop then self.free = { w = surface.logical_w, h = surface.logical_h } end
			push(self.queue, { discriminator = "resize", device_width = surface.w, device_height = surface.h })
		end
	end)
end

function Window:decorated(csd)
	--: is(csd, Boolean)
	--: returns()
	if csd == self.uses_client_side_decorations then return end
	self.uses_client_side_decorations = csd
	if self.opened then push(self.queue, { discriminator = "decoration", uses_client_side_decorations = csd }) end
end

-- The compositor has sent its size, which is required before anything can be shown.
function Window:shown_as(w, h)
	--: is(w, Optional(Number)); is(h, Optional(Number))
	--: returns()
	local is_first = not self.configured
	self.configured = true
	if w and h then self.surface:resize(w, h) end
	if is_first and self.opened then self.surface:resized() end
end

function Window:remembers(remembered)
	--: is(remembered, Remembered)
	--: returns()
	self.remembered = remembered
end

-- Call it before the first commit of a window: the compositor restores its position, and remembers later ones.
function Window:remember(toplevel)
	--: is(toplevel, Number)
	--: returns()
	local remembered, conn, session = self.remembered, self.conn, self.opts.session
	--: is(remembered, Optional(Remembered))
	if not remembered or not session then return end
	local id, name = conn:new_id(), remembered.name
	remembered.id, remembered.is_restored = id, false
	conn:send(remembered.manager, 1, u32(id) .. u32(name and 3 or 1) .. (name and wire.string(name) or u32(0))) -- get_session: session_restore or launch
	conn:adopt(id, function(opcode, m)
		if opcode == 0 then -- created
			local new = wire.read_string(m, 0)
			remembered.name = new
			if new then session.on_session_id_received(new) end
		elseif opcode == 1 then remembered.is_restored = true
		elseif opcode == 2 then self:leave_session() end -- replaced
	end)
	local of_window = conn:new_id()
	conn:send(id, 3, u32(of_window) .. u32(toplevel) .. wire.string("window")) -- restore_toplevel
	conn:adopt(of_window, function() end)
	remembered.of_window = of_window
	conn:roundtrip()
end

-- The compositor keeps the saved position for the next run.
function Window:leave_session()
	local remembered = self.remembered
	--: is(remembered, Optional(Remembered))
	if not remembered then return end
	if remembered.of_window then self.conn:destroy(remembered.of_window, 0) end
	if remembered.id then self.conn:destroy(remembered.id, 0) end
	remembered.of_window, remembered.id = nil, nil
end

function Window:discard_saved_position()
	local remembered = self.remembered
	--: is(remembered, Optional(Remembered))
	if not remembered then return end
	local id = remembered.id
	if not id then return end
	if remembered.of_window then self.conn:destroy(remembered.of_window, 0) end
	self.conn:destroy(id, 1) -- remove
	remembered.of_window, remembered.id = nil, nil
end

-- For compositors that don't remember positions but can report them. None of them reports every move, so it's requested after events that a move causes: the pointer or the keyboard focus enters or leaves, or the size changes.
function Window:may_have_moved()
	self.popups:may_be_misplaced()
	-- Also when it isn't across several monitors any more.
	if self:needs_surroundings() or self.popups.surroundings then self.around_at = self.around_at or self.system.now_ms() + AROUND_MS end
	if self.placer and self.opts.session and not self.remembered and not self.to_place then self.place_at = self.system.now_ms() + PLACE_MS end
end

-- Says that the window is its own surface only. Without that, a compositor takes the parts beside it (wayland.popup's set_surroundings) for
-- the window as well, and sway resizes a floating window to that.
function Window:tell_extent()
	local surface, xdg_surface = self.surface, self.xdg_surface
	local extent = ("%d %d"):format(surface.logical_w, surface.logical_h)
	if not xdg_surface or extent == self.extent then return end
	self.extent = extent
	self.conn:send(xdg_surface, 3, u32(0) .. u32(0) .. u32(surface.logical_w) .. u32(surface.logical_h)) -- set_window_geometry
end

-- Returns whether what is beside the window can be a part of it. Only for a window that draws its own frame: sway cuts the parts of a
-- window that it frames, and of a tiled one, off at the window's edge (1.12, view_center_and_clip_surface in sway/tree/view.c). Never on
-- Hyprland: it draws a floating window's popups with it (0.57.2, renderWorkspaceWindows), and gives the pointer outside of a window only to
-- its popups.
function Window:can_attach()
	--: returns(Boolean)
	return self.system.attaches() and not self.own and self.uses_client_side_decorations
end

-- Returns whether popups depend on which monitors the window lies on, and the desktop can tell.
function Window:needs_surroundings()
	--: returns(Boolean)
	if not self.placer or self.window_role.discriminator ~= "ordinary" then return false end
	-- Hyprland 0.57.2 places popups again neither when the window moves nor when its animation ends, and only reports the monitor that the
	-- window belongs to (CPopup::reposition, CWindow::updateSurfaceScaleTransformDetails).
	if self.own or self:can_attach() then return true end
	local count = 0
	for _ in pairs(self.surface.entered) do count = count + 1 end
	return count > 1
end

-- Asks the desktop for the monitors that the window lies on, for its popups.
function Window:look_around()
	local own = self.placer
	self.around_at = nil
	if not own or not self.is_shown then return end
	if not self:needs_surroundings() then return self.popups:set_surroundings(nil) end
	local now = self.system.now_ms()
	if self.asked_around and now - self.asked_around_at < LOST_MS then
		self.around_at = self.asked_around_at + LOST_MS
		return
	end
	local question = {}
	self.asked_around, self.asked_around_at = question, now
	own.around(function(work_areas)
		--: is(work_areas, Optional(List(lists.LogicalRect)))
		if question ~= self.asked_around then return end
		self.asked_around = nil
		if self.around_at then self.around_at = math.min(self.around_at, self.system.now_ms() + AROUND_MS) end
		if own ~= self.placer then return end
		if not self.xdg_surface then return end
		local surroundings = nil --: is(surroundings, Optional(popups.PopupSurroundings))
		if work_areas and self:needs_surroundings() then
			local areas = {} --: is(areas, List(lists.LogicalRect))
			for i, area in ipairs(work_areas) do areas[i] = { x = area.x, y = area.y, width = area.width, height = area.height } end
			surroundings = { work_areas = areas, is_attaching = self:can_attach() }
			if surroundings.is_attaching then self:tell_extent() end
		end
		self.popups:set_surroundings(surroundings)
	end)
end

-- told(): the position is up to date now.
function Window:look_at_place(told)
	--: is(told, Function({}, {}))
	--: returns()
	local own, session = self.placer, self.opts.session
	self.place_at = nil
	if not own or not session or self.remembered or self.to_place or not self.is_shown then return told() end
	own.place(function(now)
		-- Hyprland says "maximized" to every window, so only its answer has the size of a floating one.
		if now and now.is_floating then self.free = { w = now.width, h = now.height } end
		if now and own == self.placer and not self.to_place and not placed.is_same_placement(now, self.place) then
			self.place = now
			session.on_placement_changed(now)
			-- It may still be moving: KWin doesn't report the end of a move.
			self:may_have_moved()
		end
		told()
	end)
end

function Window:report_placement_change()
	local is_known, stop = false, self.system.now_ms() + TELL_MS
	self:look_at_place(function() is_known = true end)
	while not is_known and not self.conn.dead do
		local left = stop - self.system.now_ms()
		if left <= 0 then break end
		self.conn:dispatch(ceil(left))
	end
end

-- Called after its first frame, which the compositor must have processed before it can find the window.
function Window:put_back()
	local own, conn = self.placer, self.conn
	if not own or not self.to_place then return end
	conn:roundtrip()
	own.put(function()
		self.to_place = false
		self:may_have_moved()
	end, function(workspace)
		local session = self.opts.session
		if session then session.on_placement_restored(workspace) end
	end)
	-- Wait for it, otherwise the window would be visible elsewhere while the program opens its other windows.
	local stop = self.system.now_ms() + TELL_MS
	while self.to_place and not conn.dead do
		local left = stop - self.system.now_ms()
		if left <= 0 then break end
		conn:dispatch(ceil(left))
	end
end

function Window:switch_to_window()
	local own = self.placer
	if own then own.go_to() end
end

function Window:move_and_resize(within, cannot)
	--: is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
	local own = self.placer
	if self.window_role.discriminator ~= "ordinary" or self.is_maximized then return cannot() end
	if own then
		self.shaped_at = self.system.now_ms() + PLACE_MS
		return own.reshape(function(room)
			local box = within(room)
			if box then self.free = { w = box.width, h = box.height } end
			-- The pointer stands still while the window's corner moves, and the compositor only says where it is in the window now once it moves or enters something: until then
			-- the next turn of the wheel, which zooms around the pointer, would count from where it was.
			local on = self:pointed()
			if box and on and not on.popup then self.pointer_x, self.pointer_y = self.pointer_x - box.x, self.pointer_y - box.y end
			return box
		end, cannot)
	end
	if self.is_size_determined_by_desktop then return cannot() end
	local surface = self.surface
	local w, h = self:get_available_size()
	local box = within({ x = 0, y = 0, width = w or surface.logical_w, height = h or surface.logical_h })
	if box then self:shown_as(box.width, box.height) end
end

function Window:get_unconstrained_size()
	--: returns(Number, Number)
	return self.free.w, self.free.h
end

-- where: nil for an ordinary window
function Window:be_toplevel(where)
	--: is(where, Optional(places.PinnedWindow))
	--: returns()
	local conn, opts, surface = self.conn, self.opts, self.surface
	local xdg_surface = conn:new_id()
	conn:send(self.wm_base, 2, u32(xdg_surface) .. u32(surface.id)) -- get_xdg_surface
	local toplevel = conn:new_id()
	conn:send(xdg_surface, 1, u32(toplevel)) -- get_toplevel
	conn:send(toplevel, 2, wire.string(self.title)) -- set_title
	conn:send(toplevel, 3, wire.string(self.system.app_id)) -- set_app_id
	-- A tag to distinguish it from the program's other windows.
	local tags, desktop, other = conn:global("xdg_toplevel_tag_manager_v1"), self.system.hyprland, self.system.desktop
	if tags and not where then
		count = count + 1
		local tag = ("%s window %d"):format(self.system.app_id, count)
		local manager = conn:bind(tags, 1)
		conn:send(manager, 1, u32(toplevel) .. wire.string(tag)) -- set_toplevel_tag
		conn:destroy(manager, 0)
		self.tag = tag
		if desktop then
			local own, place = desktop.window(tag), self.place
			self.own, self.placer = own, own
			self.needs_client_side_resize_edges = true
			if place and not self.remembered then
				self.to_place = true
				own.prepare(placed.adapt_to_desktop(place, hyprland.NAME))
			end
		end
	end
	if other and not (tags and desktop) and not where and (self.opts.session or self.system.attaches()) then
		local place, mark = self.place, self.mark
		if not mark then
			count = count + 1
			mark = placing.create_title_marker(count)
		end
		self.mark = mark
		conn:send(toplevel, 2, wire.string(self.title .. mark)) -- set_title
		local placer = placing.window(other, mark, function()
			if not self.mark then return end
			self.mark = nil
			self:set_title(self.title)
		end)
		self.placer = placer
		if place and not self.remembered then
			self.to_place = true
			placer.prepare(place)
		end
	end
	if not where then self:remember(toplevel) end
	local remembered = self.remembered
	if where then
		local global, manager = conn:global(tagged.INTERFACE), self.tag_manager
		if global and not manager then manager = (conn:bind(global, 1)) end
		self.tag_manager = manager
		if manager then self.tagged = tagged.new({ conn = conn, manager = manager, toplevel = toplevel }, where, where.width or surface.logical_w, where.height or surface.logical_h) end
	-- If the compositor restores the position, it also restores whether it floats.
	elseif opts.prefers_floating and not (remembered and remembered.is_restored) then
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
	self:decorated(where == nil)
	local manager = self.decoration_manager
	if manager and not where then
		local decoration = conn:new_id()
		conn:send(manager, 1, u32(decoration) .. u32(toplevel)) -- get_toplevel_decoration
		conn:send(decoration, 1, u32(opts.is_undecorated_and_transparent and 1 or 2)) -- set_mode client_side or server_side
		conn:adopt(decoration, function(opcode, m)
			if opcode == 0 then self:decorated(read_u32(m, 0) == 1) end
		end)
		self.decoration = decoration
	end
	self.popups:belong_to(surface, xdg_surface, nil)
	surface:commit()
end

-- Whether its screen exists, and which it is, or nil if the compositor chooses.
function Window:screen_for(name)
	--: is(name, Optional(String))
	--: returns(Boolean, Optional(Number))
	for id, output in pairs(self.outputs) do
		if not name then return true, nil elseif output.name == name then return true, id end
	end
	return false, nil
end

function Window:be_pinned(where)
	--: is(where, places.PinnedWindow)
	--: returns()
	local conn, surface, global = self.conn, self.surface, self.layer_shell
	self.popups:belong_to(surface, nil, nil)
	local is_there, output = self:screen_for(where.screen)
	self.is_waiting_for_screen = not is_there
	if not is_there then return self:decorated(false) end
	if not global then return self:be_toplevel(where) end
	self:decorated(false)
	local manager = self.layer_manager or (conn:bind(global, 4))
	self.layer_manager = manager
	local layer = layers.new({ conn = conn, manager = manager, version = min(global.version, 4), surface = surface.id, name = self.system.app_id, output = output }, where,
		where.width or surface.logical_w, where.height or surface.logical_h, function(w, h)
			if w then self:shown_as(w, h) else self:lost_screen() end
		end)
	self.layer = layer
	self.popups:belong_to(surface, nil, layer)
	surface:commit()
end

function Window:take_place()
	local where = self.window_role
	if where.discriminator == "ordinary" then self:be_toplevel(nil) else self:be_pinned(where) end
end

-- The role of a surface can't change, so a different one needs a new surface. There are no further events for the old one.
function Window:leave_place(w, h)
	--: is(w, Number); is(h, Number)
	--: returns()
	self.popups:close(true)
	self.popups:set_surroundings(nil)
	self.extent = nil
	if self.blurred then self.blurred:leave() end
	if self:pointed() then push(self.queue, { discriminator = "pointer_leave" }) end
	self.on = nil
	if self.fingers then self.fingers:cancel() end
	self.keyboard_on = nil
	if self.focused then self:keyboard_focus(false) end
	self:leave_session()
	self:drop_surface()
	self.configured, self.is_size_determined_by_desktop, self.is_maximized, self.is_waiting_for_screen = false, false, false, false
	if self.seat and self.seat.text_input then self.seat.text_input:leave() end
	local surface = surfaces(self.shared, w, h, self.scale, self.opts.is_undecorated_and_transparent or false)
	surface.pool:begin_later()
	self.surface, self.here.surface = surface, surface
	self:hear_surface()
	self.device_width, self.device_height = surface.w, surface.h
end

-- Destroys the surface and its role.
function Window:drop_surface()
	local conn, layer, old = self.conn, self.layer, self.surface
	if self.decoration then conn:destroy(self.decoration, 0) end
	if self.toplevel then conn:destroy(self.toplevel, 0) end
	if self.xdg_surface then conn:destroy(self.xdg_surface, 0) end
	if layer then layer:close() end
	old:close()
	self.decoration, self.toplevel, self.xdg_surface, self.layer, self.tagged, self.held_size, self.pending = nil, nil, nil, nil, nil, nil, nil
end

-- The compositor closed a pinned surface, either because its screen was removed or because the user wants it closed. If the screen was removed, the compositor also reports that, so it's known after a round trip.
function Window:lost_screen()
	local was_on = self.surface.last_on
	self:leave_place(self.surface.logical_w, self.surface.logical_h)
	self.is_waiting_for_screen = true
	self.conn:after_all(function()
		local is_there, has_any = false, false
		for _, output in pairs(self.outputs) do is_there, has_any = is_there or output == was_on, true end
		-- If it was never shown although there are screens, the compositor would only close it again.
		if is_there or has_any and not was_on then push(self.queue, { discriminator = "close" }) else self:look_for_screen() end
	end)
end

function Window:look_for_screen()
	if self.is_waiting_for_screen then self:take_place() end
end

function Window:find_role_error(where)
	--: is(where, Where)
	--: returns(Optional(String))
	return problem_on(self.conn, self.system.reads_tags, where)
end

function Window:set_window_role(where)
	--: is(where, Where)
	--: returns(Boolean, Optional(String))
	local why = self.conn.dead or self:find_role_error(where)
	if why then return false, why end
	local old, surface, layer, tag = self.window_role, self.surface, self.layer, self.tagged
	if old.discriminator == "ordinary" and where.discriminator == "ordinary" then return true, nil end
	self.window_role = where
	local w, h, size = surface.logical_w, surface.logical_h, self.window_size
	if size then w, h = size.w, size.h end
	if where.discriminator == "ordinary" then self.window_size = nil
	else
		self.window_size = { w = w, h = h }
		local wide, high, is_same = where.width or w, where.height or h, where.screen == places.find_screen_name(old)
		if layer and is_same and layer:change(where, wide, high) then
			surface:commit()
			return true, nil
		elseif tag and is_same then
			tag:change(where, wide, high)
			return true, nil
		end
	end
	self:leave_place(w, h)
	self:take_place()
	return true, nil
end

function Window:set_pinned_gaps(left, top)
	--: is(left, Number); is(top, Number)
	--: returns()
	self.shifting = { left = left, top = top }
end

-- Called before the commit of a frame, so that the gaps change together with it.
function Window:shift_now()
	local to, where, layer, surface = self.shifting, self.window_role, self.layer, self.surface
	self.shifting = nil
	if not to or not layer or where.discriminator == "ordinary" then return end
	local old = where.gaps
	if old and old.left == to.left and old.top == to.top then return end
	local new = { discriminator = "pinned", level = where.level, edges = where.edges, gaps = { top = to.top, right = old and old.right or 0, bottom = old and old.bottom or 0, left = to.left }, width = where.width,
		height = where.height, reserved_space_mode = where.reserved_space_mode, screen = where.screen, keyboard_focus_mode = where.keyboard_focus_mode }
	--: is(new, places.PinnedWindow)
	layer:change(new, where.width or surface.logical_w, where.height or surface.logical_h)
	self.window_role = new
end

-- Until the compositor has processed that commit, its events are relative to the previous gaps.
function Window:know_origin()
	local where = self.window_role
	local gaps = where.discriminator == "pinned" and where.gaps or nil
	local known = self.committed
	if not gaps or known and known.left == gaps.left and known.top == gaps.top then return end
	local now = { left = gaps.left, top = gaps.top } --: is(now, windows.PinnedWindowOrigin)
	self.committed = now
	self.conn:after_all(function() self.origin = now end)
end

function Window:list_visible_popups()
	--: returns(List(windows.VisiblePopup))
	local all = {} --: is(all, List(windows.VisiblePopup))
	for _, popup in ipairs(self.popups.list) do
		local surface, around = popup.surface, popup.around
		local w, h, list = surface.shown_w, surface.shown_h, surface.last
		if w and h and list then
			local x, y = popup:offset()
			all[#all + 1] = { has_grab = popup.grab, display_list = list, x = x, y = y, box = { x = x + around.left, y = y + around.top, width = w - around.left - around.right, height = h - around.top - around.bottom } }
		end
	end
	return all
end

-- Size and scale --------------------------------------------------------------

function Window:toplevel_event(opcode, m)
	if opcode == 0 then
		-- States in which the configured size is mandatory: maximized (1),
		-- fullscreen (2), tiled left, right, top, bottom (5-8).
		local constrained, maximized = false, false
		for k = 0, read_u32(m, 8) / 4 - 1 do
			local state = read_u32(m, 12 + 4 * k)
			-- Hyprland sets it for every window, so that they don't draw their own frames.
			maximized = maximized or state == 1 and not self.own
			if state == 1 or state == 2 or (state >= 5 and state <= 8) then constrained = true end
		end
		self.pending = { w = read_i32(m, 0), h = read_i32(m, 4), constrained = constrained, maximized = maximized }
	elseif opcode == 1 then
		push(self.queue, { discriminator = "close" })
	elseif opcode == 2 then -- configure_bounds
		local w, h = read_i32(m, 0), read_i32(m, 4)
		self.bounds = w > 0 and h > 0 and { w = w, h = h } or nil
	end
end

function Window:configure(m)
	--: is(m, String)
	--: returns()
	local xdg_surface = self.xdg_surface
	if xdg_surface then self.conn:send(xdg_surface, 4, m:sub(1, 4)) end -- ack_configure
	local p = self.pending
	self.pending = nil
	if p then
		if self.opened and p.constrained ~= self.is_size_determined_by_desktop then push(self.queue, { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }) end
		self.is_size_determined_by_desktop, self.is_maximized = p.constrained, p.maximized
	end
	local fit = self.opts.constrain_size
	if p and p.w > 0 and p.h > 0 then
		if fit and not p.constrained then self:shown_as(fit(p.w, p.h)) else self:shown_as(p.w, p.h) end
	else self:shown_as(nil, nil) end
	self:may_have_moved()
end

function Window:add_output(global)
	--: is(global, wire.Global)
	--: returns()
	local id, version = self.conn:bind(global, 4)
	local output = { global = global, id = id, version = version, scale = 1, name = nil, extent = nil }
	--: is(output, surfaces.Output)
	self.conn:adopt(id, function(opcode, m)
		if opcode == 3 then
			output.scale = read_i32(m, 0)
			self:update_scales()
		elseif opcode == 4 then output.name = (wire.read_string(m, 0))
		elseif opcode == 2 then self:look_for_screen() end
	end)
	self.outputs[id] = output
	local extents = self.extents
	if not extents then return end
	local own = self.conn:new_id()
	self.conn:send(extents, 1, u32(own) .. u32(id)) -- get_xdg_output
	self.conn:adopt(own, function(opcode, m)
		if opcode == 1 then output.extent = { w = read_i32(m, 0), h = read_i32(m, 4) } end -- logical_size
	end)
end

-- The assumed usable part of a screen, if the compositor doesn't report the size without panels.
local MOST = 0.9

function Window:get_available_size()
	--: returns(Optional(Number), Optional(Number))
	local bounds = self.bounds
	if bounds then return bounds.w, bounds.h end
	local on = self.surface.last_on
	local extent = on and on.extent
	-- It isn't on a screen yet, so use the smallest one.
	if not extent then for _, output in pairs(self.outputs) do
		local one = output.extent
		if one and (not extent or one.w * one.h < extent.w * extent.h) then extent = one end
	end end
	if not extent then return nil, nil end
	return floor(extent.w * MOST), floor(extent.h * MOST)
end

function Window:get_available_popup_size(can_span_monitors)
	--: is(can_span_monitors, Boolean)
	--: returns(Optional(Number), Optional(Number))
	local w, h = self:get_available_size()
	return can_span_monitors and self.popups:get_spanned_width() or w, h
end

function Window:remove_output(global)
	for id, output in pairs(self.outputs) do
		if output.global == global then
			self.outputs[id], self.surface.entered[id] = nil, nil
			for _, popup in ipairs(self.popups.list) do popup.surface.entered[id] = nil end
			if output.version >= 3 then self.conn:destroy(id, 0) else self.conn:forget(id) end
			-- With layer-shell, the compositor reports this itself.
			local screen = places.find_screen_name(self.window_role)
			if self.tagged and screen and not self:screen_for(screen) then
				self:leave_place(self.surface.logical_w, self.surface.logical_h)
				self.is_waiting_for_screen = true
			end
			return self:update_scales()
		end
	end
end

function Window:update_scales()
	self.surface:update_scale()
	for _, popup in ipairs(self.popups.list) do popup.surface:update_scale() end
end

-- In xdg-shell, the size in a configure is only mandatory while the window
-- is maximized, fullscreen or tiled. Otherwise the client chooses its size
-- by committing a buffer.
function Window:resize(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Boolean)
	local where, layer, tag = self.window_role, self.layer, self.tagged
	if where.discriminator == "pinned" then
		-- Sends a "resize". This is also its size when it becomes an ordinary window again.
		self.window_size = { w = w, h = h }
		if layer then
			layer:change(where, where.width or w, where.height or h)
			self.surface:commit()
		elseif tag then tag:change(where, where.width or w, where.height or h)
		else self.surface:resize(where.width or w, where.height or h) end
		return false
	end
	if self.opened and self.placer then
		-- Hyprland keeps a window at its size, whatever size its surface takes, and calls floating ones tiled as well. A "resize" follows, unless it really is.
		self:move_and_resize(function(room)
			return { x = min(0, max(room.x, room.x + room.width - w)), y = min(0, max(room.y, room.y + room.height - h)), width = w, height = h }
		end, nobody)
		return false
	end
	if self.is_size_determined_by_desktop then return false end
	self.surface:resize(w, h)
	return true
end

-- Finds our surface with this wl_surface id, and its popup.
function Window:find(id)
	--: is(id, Number)
	--: returns(Optional(Surface), Optional(Popup))
	if id == self.surface.id then return self.surface, nil end
	local popup = self.popups:find(id)
	return popup and popup.surface, popup
end

function Window:open_popup(place) return self.popups:open(nil, place) end

-- Whether the pointer or a finger is on it. If not, the last press was somewhere else, and its serial is outdated.
local function is_held(self)
	--: is(self, Window)
	--: returns(Boolean)
	local fingers = self.fingers
	return self:pointed() ~= nil or fingers ~= nil and fingers:are_down()
end

local function grab(self, opcode, payload)
	--: is(self, Window)
	--: returns()
	local seat, serial = self.seat, is_held(self) and self.button_serial
	local toplevel = self.toplevel
	if seat and serial and toplevel then self.conn:send(toplevel, opcode, u32(seat.id) .. u32(serial) .. payload) end
end

function Window:set_title(title)
	--: is(title, String)
	--: returns()
	self.title = title
	local toplevel = self.toplevel
	if toplevel then self.conn:send(toplevel, 2, wire.string(title .. (self.mark or ""))) end
end

-- xdg_activation_v1. activator: nil until it's needed.
local function activator_of(self)
	--: is(self, Window)
	--: returns(Optional(Number))
	local known = self.activator
	if known then return known end
	local global = self.conn:global("xdg_activation_v1")
	if global then self.activator = self.conn:bind(global, 1) end
	return self.activator
end

function Window:create_activation_token()
	--: returns(Optional(String))
	local activator, seat, conn = activator_of(self), self.seat, self.conn
	if not activator then return nil end
	local text = nil --: is(text, Optional(String))
	local token = conn:new_id(function(opcode, m)
		--: is(m, String)
		if opcode == 0 then text = wire.read_string(m, 0) end -- done
	end)
	conn:send(activator, 1, u32(token)) -- get_activation_token
	if seat then conn:send(token, 0, u32(self.input_serial) .. u32(seat.id)) end -- set_serial
	conn:send(token, 2, u32(self.surface.id)) -- set_surface
	conn:send(token, 3) -- commit
	conn:roundtrip()
	conn:destroy(token, 4)
	return text
end

function Window:request_activation(token)
	--: is(token, String)
	--: returns()
	local activator = activator_of(self)
	if activator then self.conn:send(activator, 2, wire.string(token) .. u32(self.surface.id)) end -- activate
end

function Window:set_background_blur(rounded_rects)
	--: is(rounded_rects, List(window_popups.RoundedRect))
	--: returns(Boolean)
	local blurred = self.blurred
	return blurred ~= nil and blurred:set(self.surface.id, rounded_rects, nil)
end

-- rects: nil: The whole window receives the pointer.
local function apply_input_region(self, rects)
	--: is(self, Window); is(rects, Optional(List(lists.LogicalRect)))
	--: returns()
	-- On Hyprland, an input region would keep the pointer from every window there (see let_through in wayland.hyprland_ipc).
	if self.own then
		self.taking = rects
		return
	end
	local conn, id = self.conn, self.surface.id
	local region = nil --: is(region, Optional(Number))
	if rects then
		local new = conn:new_id()
		conn:send(self.shared.compositor, 1, u32(new)) -- create_region
		for _, one in ipairs(rects) do conn:send(new, 1, u32(one.x) .. u32(one.y) .. u32(one.width) .. u32(one.height)) end -- add
		region = new
	end
	conn:send(id, 5, u32(region or 0)) -- set_input_region
	if region then conn:destroy(region, 0) end
	if self.is_shown then self.surface:commit() end
end

function Window:set_input_region(rects)
	--: is(rects, List(lists.LogicalRect))
	--: returns()
	apply_input_region(self, rects)
end

function Window:reset_input_region()
	--: returns()
	apply_input_region(self, nil)
end

-- Whether the window receives the pointer at this point, in logical pixels.
local function is_had(self, x, y)
	--: is(self, Window); is(x, Number); is(y, Number)
	--: returns(Boolean)
	local taking, surface = self.taking, self.surface
	if not taking or x < 0 or y < 0 or x >= surface.logical_w or y >= surface.logical_h then return true end
	for _, one in ipairs(taking) do if x >= one.x and x < one.x + one.width and y >= one.y and y < one.y + one.height then return true end end
	for _, popup in ipairs(self.popups.list) do
		local left, top = popup:get_position()
		left, top = left / surface.scale, top / surface.scale
		if x >= left and x < left + popup.surface.logical_w and y >= top and y < top + popup.surface.logical_h then return true end
	end
	return false
end

function Window:look_through(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local own = self.own
	local now = self.system.now_ms()
	-- Don't retry immediately after a failed attempt.
	if not own or self.through or now < self.through_at or is_had(self, x, y) then return end
	self.through_at = now + THROUGH_MS
	self.through = own.let_through(x, y, function(at_x, at_y) return is_had(self, at_x, at_y) end, function() self.through = nil end)
end

function Window:begin_move()
	if not is_held(self) then return false end
	local own = self.own
	if own and self.pressed_beside then
		self.carrying = own.carry()
		return false
	end
	grab(self, 5, "")
	if not self.pressed_beside then return true end
	-- The popup has to stay until the answer: closing it would end the press, and with it what the compositor would move the window by.
	self.move_asked_at = self.system.now_ms()
	return false
end

function Window:set_borderless(whether)
	--: is(whether, Boolean)
	--: returns()
	local own = self.own
	-- Hyprland doesn't know the window before its first frame.
	if not own or self.is_edgeless == whether or not self.is_shown or not self.surface:ready() then return end
	self.is_edgeless = whether
	own.bare(whether)
end

function Window:set_aspect_ratio_lock(whether)
	--: is(whether, Boolean)
	--: returns()
	local own = self.own
	if not own or self.keeps_shape == whether or not self.is_shown or not self.surface:ready() then return end
	self.keeps_shape = whether
	own.keep_shape(whether)
end

function Window:show_window_menu(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	grab(self, 4, u32(floor(x / self.scale)) .. u32(floor(y / self.scale))) -- show_window_menu
end

function Window:set_maximized(is_maximized)
	--: is(is_maximized, Boolean)
	--: returns()
	local toplevel = self.toplevel
	if toplevel then self.conn:send(toplevel, is_maximized and 9 or 10) end -- set_maximized or unset_maximized
end

function Window:toggle_maximized()
	--: returns()
	local own = self.placer
	-- Hyprland says "maximized" to every window, but has no position for one that really is.
	if self.own and own then return own.place(function(now) self:set_maximized(now ~= nil) end) end
	self:set_maximized(not self.is_maximized)
end

function Window:begin_resize(edge, shape)
	--: is(edge, windows.ResizeEdge); is(shape, Optional(Number))
	--: returns()
	local own, opts = self.own, self.opts
	local function begin() grab(self, 6, u32(EDGES[edge] or error("a window has no edge " .. tostring(edge)))) end
	if not own or not shape or #edge ~= 1 or not self:pointed() then return begin() end
	local how = { shape = shape, least_w = opts.min_width or 1, least_h = opts.min_height or 1 } --: is(how, hyprland.Shape)
	self.carrying = own.pull(edge, how, function()
		self.carrying = nil
		begin()
	end)
end

-- Pointer ---------------------------------------------------------------------

function Window:get_pressed_modifiers()
	--: returns(window_selections.PressedModifiers)
	if not self.kb then return { is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false } end
	return self.kb:get_active_modifiers()
end

-- Devices can be added and removed. A wl_pointer, wl_keyboard or wl_touch is released when the
-- seat loses the capability, and created again when it regains it.
function Window:seat_capabilities(seat, caps)
	--: is(seat, Seat)
	--: returns()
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
		local new = touches(function(id) return self:find(id) end, function()
			local pressed = self:get_pressed_modifiers()
			return pressed.is_shift_pressed, pressed.is_ctrl_pressed, pressed.is_alt_pressed, pressed.is_super_pressed
		end,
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

-- What the pointer is on; nil if there is nothing, or if it's a popup that was closed.
function Window:pointed()
	local on = self.on
	if on and on.popup and on.popup.is_popup_closed then return nil end
	return on
end

-- The pointer's position on that surface, in its device pixels.
function Window:pointer_position(on)
	--: is(on, Target)
	--: returns(Number, Number)
	return self.pointer_x * on.surface.scale, self.pointer_y * on.surface.scale
end

-- time: nil if the compositor sends none
function Window:pointer_moved(m, o, time)
	--: is(time, Optional(Number))
	--: returns()
	self.pointer_x, self.pointer_y = read_fixed(m, o), read_fixed(m, o + 4)
	local on, asked_at = self:pointed(), self.move_asked_at
	if not on then return end
	local at_x, at_y, surface = self.pointer_x, self.pointer_y, on.surface
	if on.is_outside and (at_x < 0 or at_y < 0 or at_x >= surface.logical_w or at_y >= surface.logical_h) then return end
	on.is_outside = false
	if asked_at and time and self.system.now_ms() - asked_at >= REFUSED_MS then
		self.move_asked_at = nil
		push(self.queue, { discriminator = "window_move_response", is_moved_by_system = false, popup = nil })
	end
	local x, y = self:pointer_position(on)
	push(self.queue, { discriminator = "pointer_move", x = x, y = y, time_ms = time, popup = on.popup, origin = self.origin })
	if not on.popup and self.holds == 0 then self:look_through(self.pointer_x, self.pointer_y) end
	local carrying = self.carrying
	if carrying then
		carrying.step()
		if self:needs_surroundings() then self.around_at = self.around_at or self.system.now_ms() + CARRIED_MS end
	end
end

function Window:pointer_event(seat, opcode, m)
	--: is(seat, Seat)
	--: returns()
	local scrolling = self.scrolling
	-- A desktop that moves the window takes the pointer away.
	if self.move_asked_at and (opcode == 0 or opcode == 1 or opcode == 3) then
		self.move_asked_at = nil
		if opcode ~= 3 then push(self.queue, { discriminator = "window_move_response", is_moved_by_system = true, popup = nil }) end
	end
	if opcode == 0 then -- enter
		local surface, popup = self:find(read_u32(m, 4))
		-- A surface that was just closed isn't found.
		self.on = nil
		if surface then
			-- Hyprland 0.57 lets the pointer enter each new window, wherever it is.
			local x, y = read_fixed(m, 8), read_fixed(m, 12)
			local on = { surface = surface, popup = popup, is_outside = x < 0 or y < 0 or x >= surface.logical_w or y >= surface.logical_h }
			--: is(on, Target)
			self.on = on
		end
		-- While a button is pressed, the pointer stays on the same surface, so none is pressed at an enter. This has to be reset because the release at the end of drag and drop isn't reported.
		self.holds = 0
		self:may_have_moved()
		self.cursor:entered(read_u32(m, 0))
		self:pointer_moved(m, 8, nil)
	elseif opcode == 1 then
		local on = self:pointed()
		self.on = nil
		-- It may also be the window that has moved away.
		self.popups:may_be_misplaced()
		if on then push(self.queue, { discriminator = "pointer_leave", popup = on.popup }) end
	elseif opcode == 2 then
		self:pointer_moved(m, 4, read_u32(m, 0))
	elseif opcode == 3 then
		local down = read_u32(m, 12) == 1
		self.input_serial = read_u32(m, 0)
		if down then self.button_serial, self.popups.serial, self.pressed_beside = self.input_serial, self.input_serial, self.on ~= nil and self.on.popup ~= nil end
		self.holds = max(0, self.holds + (down and 1 or -1))
		local carrying = self.carrying
		if carrying and not down then
			self.carrying = nil
			carrying.stop()
			self:may_have_moved()
		end
		local button, on = BUTTONS[read_u32(m, 8)], self:pointed()
		if button and on then
			local x, y = self:pointer_position(on)
			local pressed = self:get_pressed_modifiers()
			push(self.queue, { discriminator = "pointer_button", button = button, is_pressed = down, x = x, y = y, time_ms = read_u32(m, 4),
				is_shift_pressed = pressed.is_shift_pressed, is_ctrl_pressed = pressed.is_ctrl_pressed, is_alt_pressed = pressed.is_alt_pressed, is_super_pressed = pressed.is_super_pressed, popup = on.popup })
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
	push(self.queue, { discriminator = "scroll", x = x, y = y, delta_x = s.x * scale, delta_y = s.y * scale, popup = on.popup,
		steps_x = s.steps_x, steps_y = s.steps_y, source = s.source, has_ended_x = s.stop_x,
		has_ended_y = s.stop_y, time_ms = s.time })
end

function Window:set_cursor_shape(shape)
	--: is(shape, windows.MouseCursorShape)
	--: returns()
	self.cursor:set(shape)
end

function Window:hide_cursor() self.cursor:hide() end

-- Keyboard ----------------------------------------------------------------------

local function set_modifiers(kb, mods)
	--: is(kb, Keyboard)
	--: is(mods, Modifiers)
	--: returns()
	kb:set_modifiers_and_layout(mods.depressed, mods.latched, mods.locked, mods.group)
end

-- The keys that only change others, by keysym (left and right), as a "modifier_or_dead_key" event names them.
local MODIFIERS = { [0xffe1] = "shift", [0xffe2] = "shift", [0xffe3] = "ctrl", [0xffe4] = "ctrl", [0xffe9] = "alt", [0xffea] = "alt", [0xffeb] = "super", [0xffec] = "super" }
--: is(MODIFIERS, Map(Number, String))

function Window:keyboard_event(opcode, m, fd)
	--: is(fd, Optional(libc.Descriptor))
	if opcode == 0 then -- keymap
		self.held = nil
		if not fd then return end
		local text = self.system.descriptors.read_and_close(fd, read_u32(m, 4))
		-- Format 0 means that there is no keymap, possibly only for now.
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
		-- The focus may only move between the window and one of its popups: see settle.
		self.keyboard_on, self.held = nil, nil
	elseif opcode == 3 then
		self.input_serial = read_u32(m, 0)
		self.popups.serial = self.input_serial
		local time, code, pressed = read_u32(m, 4), read_u32(m, 8) + 8, read_u32(m, 12) == 1
		if pressed then
			self:route_key(code, time, true, false)
			if self.kb and self.kb:can_key_repeat(code) and self.repeat_rate > 0 then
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
		-- Compositors move windows by keys and drags that begin with one of these, and tell nobody.
		local pressed = self:get_pressed_modifiers()
		self.popups.is_carried = pressed.is_alt_pressed or pressed.is_super_pressed
		self.popups:may_be_misplaced()
		local seat = self.seat
		if seat then seat.selections:keys_changed() end
	elseif opcode == 5 then -- repeat_info: keys per second, ms
		self.repeat_rate, self.repeat_delay = read_i32(m, 0), read_i32(m, 4)
		if self.repeat_rate <= 0 then self.held = nil end
	end
end

function Window:keyboard_focus(focused)
	self.held = nil
	if not focused then self.down = {} end
	if self.focused == focused then return end
	self.focused = focused
	if not focused then self.popups.is_carried = false end
	self:may_have_moved()
	if self.im then self.im:set_window_focused(focused) end
	push(self.queue, { discriminator = "focus", is_window_focused = focused })
end

-- Processes everything that has arrived, and returns whether other connections were served
-- meanwhile. When the focus moves between surfaces, the leave and the enter arrive together,
-- so only the focus at the end counts.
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

-- A key press or release, which goes through the input method if there is one.
-- The key is interpreted with the modifiers at the time of the press, even if
-- they have changed when the input method answers.
function Window:route_key(code, time, pressed, is_repeat)
	local kb = self.kb
	self.key_time = time
	if not kb then return end
	local mods = self.mods
	-- X11's numbers, which keymaps have, are 8 more than the kernel's.
	local kernel_number = code - 8
	local function deliver()
		if not pressed then
			local name = self.down[code]
			self.down[code] = nil
			if name then push(self.queue, { discriminator = "key_up", key_name = name, time_ms = time, kernel_number = kernel_number }) end
			return
		end
		local now = self.mods
		if mods ~= now and mods then set_modifiers(kb, mods) end
		local e = kb:process_key_press(code)
		if mods ~= now and now then set_modifiers(kb, now) end
		if e then
			if not is_repeat then self.down[code] = e.key_name or "" end
			self:push_key(e, time, is_repeat, kernel_number)
		elseif not is_repeat then
			local name = MODIFIERS[kb:get_keysym(code)] or ""
			self.down[code] = name
			push(self.queue, { discriminator = "modifier_or_dead_key", key_name = name, time_ms = time, kernel_number = kernel_number })
		end
	end
	local im = self.im
	if im then
		local key = { keysym = kb:get_keysym(code), keycode = code, real_modifier_mask = kb:get_real_modifier_mask(), is_release = not pressed,
			time_ms = time, is_repeat = is_repeat }
		--: is(key, input_methods.InputMethodKeyEvent)
		im:process_key_event(key, deliver)
	else
		deliver()
	end
end

function Window:push_key(e, time, is_repeat, kernel_number)
	--: is(e, keyboards.InterpretedKeyPress); is(kernel_number, Optional(Number))
	--: returns()
	push(self.queue, { discriminator = "key", key_name = e.key_name, text = e.text, time_ms = time, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed,
		is_super_pressed = e.is_super_pressed, is_repeat = is_repeat or nil, kernel_number = kernel_number })
end

-- Repeats the held key for every interval that has passed, but skips repeats that
-- are long overdue.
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

function Window:set_focused_text_field(state)
	--: is(state, Optional(Field))
	--: returns()
	local logical = nil
	--: is(logical, Optional(LogicalField))
	if state then
		local r, s, x, y = state.caret_rect, self.scale, 0, 0
		local popup = state.popup and self.popups:own(state.popup)
		if popup then
			s = popup.scale
			x, y = popup:offset()
		end
		logical = { text = state.text, cursor_byte = state.cursor_byte, anchor_byte = state.anchor_byte, multiline = state.multiline,
			purpose = state.purpose, scale = s, caret_rect = { x = x + r.x / s, y = y + r.y / s, width = r.width / s, height = r.height / s } }
	end
	if self.seat and self.seat.text_input then return self.seat.text_input:set(logical) end
	self.field = logical
	local im = self.im
	if logical and not im then
		local callbacks = {
			on_update = function(e)
				--: is(e, Update)
				push(self.queue, { discriminator = "ime", preedit = e.preedit, committed_text = e.committed_text, surrounding_deletion = e.surrounding_deletion })
			end,
			on_key_forwarded = function(keysym, mods, release)
				local e = not release and self.kb and self.kb:interpret_keysym(keysym, mods)
				if e then self:push_key(e, self.key_time, false, nil) end
			end,
		}
		--: is(callbacks, Callbacks)
		im = self.system.input_method(callbacks)
		self.im = im
		im:set_window_focused(self.focused or false)
	end
	self:tell_input_method()
end

-- Our own input method expects positions relative to the surface that has the
-- keyboard focus.
function Window:tell_input_method()
	local im, field = self.im, self.field
	if not im then return end
	local on = self.keyboard_on and self.popups:find(self.keyboard_on)
	if field and on then
		local x, y = on:offset()
		local r = field.caret_rect
		local there = { text = field.text, cursor_byte = field.cursor_byte, anchor_byte = field.anchor_byte, multiline = field.multiline,
			purpose = field.purpose, scale = field.scale, caret_rect = { x = r.x - x, y = r.y - y, width = r.width, height = r.height } }
		--: is(there, LogicalField)
		im:set_text_input_state(there)
	else
		im:set_text_input_state(field)
	end
end

function Window:read_clipboard_text(which, fn)
	--: is(fn, Function({ Optional(String) }, {}))
	--: returns()
	if self.seat then
		self.seat.selections:get(which, fn)
	else
		run_later(self.queue, function() fn(nil) end)
	end
end

function Window:set_data_source(which, offered)
	--: is(which, window_selections.SelectionName)
	--: is(offered, Offered)
	--: returns()
	if self.seat then self.seat.selections:offer(which, offered, self.input_serial) end
end

function Window:clear_selection(selection_name)
	--: is(selection_name, window_selections.SelectionName)
	--: returns()
	if self.seat then self.seat.selections:offer(selection_name, nil, self.input_serial) end
end

function Window:get_data_offer(which)
	--: is(which, window_selections.SelectionName)
	--: returns(Optional(Given))
	return self.seat and self.seat.selections:given(which) or nil
end

function Window:start_drag(offered, icon, popup)
	--: is(offered, Offered)
	--: is(icon, Optional(Icon))
	--: is(popup, Optional(window_popups.Popup))
	--: returns(Boolean)
	local seat, serial = self.seat, self.button_serial
	if not seat or not serial or not self:pointed() then return false end
	local on = popup and self.popups:own(popup)
	local old = self.icon
	if old then old:close() end
	self.icon = nil
	local along = icon and surfaces(self.shared, icon.width, icon.height, self.scale, true) or nil
	if along then along:resized() end
	local keys = self:get_pressed_modifiers()
	if not seat.selections:drag(offered, serial, on and on.surface.id or self.surface.id, along and along.id, keys) then
		if along then along:close() end
		return false
	end
	self.icon = along
	if along and icon then along:show(icon.display_list, {}) end
	return true
end

-- Running -------------------------------------------------------------------------

function Window:can_draw_frame() return self.configured and self.surface:ready() end

function Window:present_frame(list, changed)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: returns()
	if self.configured then self.surface:show(list, changed) end
end

-- Called after the first frame: removes the size limits that made it float.
function Window:let_grow()
	local held, toplevel = self.held_size, self.toplevel
	if not held or not toplevel then return end
	self.held_size = nil
	self.conn:send(toplevel, 7, u32(0) .. u32(0)) -- set_max_size
	self.conn:send(toplevel, 8, u32(held.width) .. u32(held.height)) -- set_min_size
	self.surface:commit()
end

-- The time when poll must return for the next key repeat or input method
-- timeout, or nil.
function Window:get_next_poll_deadline_ms()
	local at = self.held and self.held.at
	local im = self.im and self.im:get_answer_deadline_ms()
	if self.through then at = math.min(at or self.through_at, self.through_at) end
	local place_at = self.place_at
	if place_at then at = math.min(at or place_at, place_at) end
	local around_at = self.around_at
	if around_at then at = math.min(at or around_at, around_at) end
	local shaped_at = self.shaped_at
	if shaped_at then at = math.min(at or shaped_at, shaped_at) end
	local popups_at = self.popups:next_ms()
	if popups_at then at = math.min(at or popups_at, popups_at) end
	return at and im and math.min(at, im) or at or im
end

function Window:run_timers()
	local now = self.system.now_ms()
	self.popups:run(now)
	self:run_repeat(now)
	if self.im then self.im:expire_unanswered_keys(now) end
	local place_at = self.place_at
	if place_at and now >= place_at then self:look_at_place(nobody) end
	local around_at = self.around_at
	if around_at and now >= around_at then self:look_around() end
	local shaped_at, own = self.shaped_at, self.placer
	if shaped_at and now >= shaped_at then
		self.shaped_at = nil
		if own then own.rest() end
		self:may_have_moved()
	end
	local through = self.through
	if through and now >= self.through_at then
		self.through_at = now + THROUGH_MS
		through.step()
	end
end

function Window:poll(timeout_ms)
	local conn, now_ms, queue = self.conn, self.system.now_ms, self.queue
	local stop = timeout_ms >= 0 and now_ms() + timeout_ms or nil
	self:run_timers()
	while #queue.events == 0 and #queue.callbacks == 0 and not conn.dead do
		local at, more = self:get_next_poll_deadline_ms(), self.surface:has_more()
		if more then at = now_ms() end
		if stop and (not at or stop < at) then at = stop end
		local _, served = conn:dispatch(at and max(0, ceil(at - now_ms())) or -1)
		if self.focused and not self.keyboard_on then served = self:drain() or served end
		self:run_timers()
		if more and not served then self.surface:go_on(now_ms) end
		if served or (stop and now_ms() >= stop) then break end
	end
	self:drain()
	if conn.dead then
		self.disconnect_reason = conn.dead
		push(self.queue, { discriminator = "close" })
	end
	local callbacks = queue.callbacks
	queue.callbacks = {}
	for _, fn in ipairs(callbacks) do fn() end
	local events = queue.events
	queue.events = {}
	return events
end

-- Called after the connection has ended: closes the window and returns the final events, which report that the focus, the pointer and the popups are gone.
function Window:lose()
	--: returns(List(Event))
	self.popups:close(true)
	if self:pointed() then push(self.queue, { discriminator = "pointer_leave" }) end
	self.on = nil
	if self.fingers then self.fingers:cancel() end
	self.keyboard_on = nil
	if self.focused then self:keyboard_focus(false) end
	local events = self.queue.events
	self.queue.events = {}
	self:close()
	return events
end

function Window:close()
	if self.im then self.im:close() end
	self.im = nil
	self.popups:close()
	if self.icon then self.icon:close() end
	local conn, seat = self.conn, self.seat
	local chosen = seat and seat.selections
	-- A selection belongs to a client, which here is the connection of this window, so that has to stay open.
	local stays = chosen and chosen:is_owner() and not conn.dead
	if stays then
		if self.blurred then self.blurred:leave() end
		self:leave_session()
		self:drop_surface()
	else self.surface.pool:close() end
	local dmabuf = self.surface.shared.dmabuf
	if dmabuf then dmabuf:close() end
	if stays and chosen then
		conn.lends = chosen:lends()
		conn:stay(function()
			conn.lends = chosen:lends()
			return chosen:is_owner()
		end)
	else conn:close() end
end
--: extends(Window, windows.Window)

return M
