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
local connections = require("wayland.connection")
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



--: local Popup = popups.Popup
--: local Where = places.WindowRole
--: local Connection = connections.Connection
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

--: System = { app_id = String, hyprland = Optional(hyprland.HyprlandClient), desktop_adapter = Optional(placing.DesktopAdapter), can_attach_popups = Function({}, { Boolean }), can_read_toplevel_tags = Optional(Function({}, { Boolean })), connection = Connection, descriptors = descriptors.M, memory = memory.Memory, now_ms = Function({}, { Number }), log = Function({ String }, {}), glyph_images = images.GlyphImages, card = Optional(cards.Card), read_keymap = Function({ String }, { Optional(Keyboard), Optional(String) }), cursor_image = Function({ String, Number }, { Optional(cursor_theme.CursorImage) }), input_method = Function({ Callbacks }, { InputMethod }) }
--: local Options = windows.WindowOptions
--: local Icon = windows.DragIcon
--: local Event = windows.WindowEvent

-- What the next poll has to return and to run.
--: EventQueue = { events = List(Event), callbacks = List(Function({}, {})) }
--: Seat = { id = Number, version = Number, selections = selections.Selections, text_input = Optional(text_input.TextInput) }
-- A state of the keyboard, as in wl_keyboard.modifiers.
--: ModifierState = { depressed = Number, latched = Number, locked = Number, group = Number }
-- The key being held: when it repeats next, in now_ms' time, and the offset
-- from that to the compositor's time.
--: HeldKey = { keycode = Number, next_repeat_at_ms = Number, compositor_time_offset_ms = Number }
-- For compositors that restore positions (xdg-session-management-v1, wayland-protocols 1.50). A session belongs to one connection, and each window has its own connection, so each window also has its own session.
-- of_window: its xdg_toplevel_session_v1.
--: ToplevelSession = { manager_id = Number, session_id = Optional(Number), toplevel_session_id = Optional(Number), desktop_session_id = Optional(String), is_restored = Boolean }
-- The size that the compositor requests in the next configure.
--: PendingConfigure = { width = Number, height = Number, is_size_determined_by_desktop = Boolean, is_maximized = Boolean }
-- Scrolling since the last wl_pointer frame, in logical pixels.
--: PendingScroll = { has_events = Boolean, delta_x = Number, delta_y = Number, steps_x = Optional(Number), steps_y = Optional(Number), source = Optional(windows.ScrollSource), stop_x = Optional(Boolean), stop_y = Optional(Boolean), time_ms = Optional(Number) }
--: LogicalSize = { width = Number, height = Number }
-- The window's current surface, for objects that were created with an earlier one.
--: CurrentSurface = { surface = Surface }
-- What the pointer is on; popup: nil for the window.
-- is_outside: the pointer has not been within the surface since it entered.
--: PointerTarget = { surface = Surface, popup = Optional(Popup), is_outside = Boolean }

-- The delay between events that can mean that the window was moved and requesting its position (ms), and the maximum time that tell_place() waits for the answer.
local POSITION_CHECK_DELAY_MS, POSITION_ANSWER_TIMEOUT_MS = 400, 250
-- The delay between such events and asking for the monitors around the window (ms): short, as what comes beside the window on hover waits
-- for the answer.
-- CARRIED_MS: the interval while the program itself moves the window.
-- LOST_MS: an answer that hasn't come after this time isn't waited for any longer.
local SURROUNDINGS_REQUEST_DELAY_MS, SURROUNDINGS_INTERVAL_WHILE_MOVED_MS, SURROUNDINGS_ANSWER_TIMEOUT_MS = 20, 120, 1000
-- Mutter ignores a move that began with a press on a popup, and nothing says so: the pointer's moves just keep coming, here for so long after the request.
local IGNORED_MOVE_DETECTION_MS = 300
-- How often the position of the pointer is checked while it's passed to a window behind this one (ms).
local PASS_THROUGH_CHECK_INTERVAL_MS = 32
-- The number of windows opened so far.
local count = 0

local M = {}
local Window = {}
Window.__index = Window

local BUTTON_NUMBERS = { [0x110] = 1, [0x112] = 2, [0x111] = 3, [0x113] = 4, [0x114] = 5, [0x116] = 4, [0x115] = 5 }
-- wl_pointer.axis_source
local SCROLL_SOURCES = { [0] = "wheel", "finger", "continuous", "wheel_tilt" } --: is(SCROLL_SOURCES, Map(Number, windows.ScrollSource))
-- xdg_toplevel.resize_edge
local RESIZE_EDGE_NUMBERS = { n = 1, s = 2, w = 4, nw = 5, sw = 6, e = 8, ne = 9, se = 10 }

local function nobody()
	--: returns()
end

local function push(queue, event)
	--: is(queue, EventQueue)
	--: is(event, Event)
	--: returns()
	queue.events[#queue.events + 1] = event
end

-- Runs fn at the end of the current or next poll.
local function run_later(queue, fn)
	--: is(queue, EventQueue)
	--: is(fn, Function({}, {}))
	--: returns()
	queue.callbacks[#queue.callbacks + 1] = fn
end

local function no_scrolling()
	--: returns(PendingScroll)
	return { has_events = false, delta_x = 0, delta_y = 0, steps_x = nil, steps_y = nil, source = nil, stop_x = nil, stop_y = nil }
end

-- Creates the window's objects in conn. The request that creates an object has to be sent
-- before the next id is created (see Connection:new_id), so their event handlers
-- are only set once all of them exist.
local function create_window(connection, system, options, window_role)
	--: is(connection, connections.Connection)
	--: is(system, System)
	--: is(options, Options)
	--: is(window_role, Where)
	--: returns(Window)
	local function required(interface)
		return connection:find_global(interface) or error("the Wayland compositor offers no " .. interface, 0)
	end
	local compositor, compositor_version = connection:bind(required("wl_compositor"), 6)
	local shm = connection:bind(required("wl_shm"), 1)
	-- Version 2 reports tiling, 3 can move popups, 4 reports the available space.
	local wm_base, wm_version = connection:bind(required("xdg_wm_base"), 4)

	local queue = { events = {}, callbacks = {} }
	--: is(queue, EventQueue)
	local function shared_memory(size) return system.descriptors.shared_memory(system.app_id, size) end
	local fractional, viewporter = connection:find_global("wp_fractional_scale_manager_v1"), connection:find_global("wp_viewporter")
	local scales, viewports = nil, nil
	if fractional and viewporter then
		scales, viewports = connection:bind(fractional, 1), (connection:bind(viewporter, 1))
	end
	local outputs = {}
	--: is(outputs, Map(Number, surfaces.Output))
	local shared = { connection = connection, compositor_id = compositor, compositor_version = compositor_version, shm_id = shm,
		fractional_scale_manager_id = scales, viewporter_id = viewports, outputs = outputs, memory = system.memory, create_shared_memory = shared_memory, glyph_images = system.glyph_images, card = system.card,
		dmabuf = system.card and dmabufs(connection, system.descriptors.read_and_close, system.descriptors.close) }
	--: is(shared, surfaces.SurfaceContext)
	local surface = surfaces(shared, options.width, options.height, 1, options.is_undecorated_and_transparent or false)
	local session = options.session
	local place = session and (session.saved_placement or session.initial_position and placed.placement_from_center_position(session.initial_position)) or nil
	surface.frame_renderer:enable_deferred_rendering()
	local above = popups(shared, { id = wm_base, version = wm_version }, surface, function(what, popup)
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
	local here = { surface = surface } --: is(here, CurrentSurface)
	local pointer_image = cursor(connection, { compositor_id = compositor, compositor_version = compositor_version, shm_id = shm,
		load_cursor_image = system.cursor_image, memory = system.memory, create_shared_memory = shared_memory })
	local seat = nil
	--: is(seat, Optional(Seat))
	local seat_global = connection:find_global("wl_seat")
	if seat_global then
		local id, version = connection:bind(seat_global, 8) -- 8: axis_value120
		seat = { id = id, version = version,
			selections = selections.create_selections(connection, id, system.descriptors, function(fn) run_later(queue, fn) end),
			text_input = text_input({ connection = connection, seat_id = id, get_surface_position = function(on)
				if on == here.surface.id then return 0, 0 end
				local popup = above:find_by_surface_id(on)
				if popup then return popup:get_logical_position() end
				return nil, nil
			end, emit = function(e) push(queue, e) end }) }
		above.seat_id = id
	end

	local decorations, layer_shell = connection:find_global("zxdg_decoration_manager_v1"), connection:find_global(layers.INTERFACE)
	local decoration_manager = decorations and connection:bind(decorations, 1) or nil

	local self = setmetatable({ connection = connection, system = system, opts = options, queue = queue, surface_context = shared, drag_icon_surface = nil, pointer_cursor = pointer_image,
		seat = seat, surface = surface, current_surface = here, outputs = outputs, popups = above, xdg_wm_base_id = wm_base,
		-- The role of the surface: xdg_surface and toplevel (and tagged if it's pinned that way), or layer. None while it waits for a screen.
		window_role = window_role, title = options.title, decoration_manager_id = decoration_manager, layer_shell_global = layer_shell, layer_shell_id = nil, tag_manager_id = nil,
		xdg_surface_id = nil, toplevel_id = nil, decoration_id = nil, layer = nil, is_pinned_by_tag = false, is_waiting_for_screen = false,
		-- extents: zxdg_output_manager_v1, which reports the logical size of screens. bounds: the maximum size of a window, if the compositor reports it.
		xdg_output_manager_id = nil, activation_manager_id = nil, max_logical_size = nil,
		-- free: its size when the compositor last let it choose, logical pixels.
		floating_size = { w = options.width, h = options.height }, toplevel_session = nil,
		-- held_size: the minimum size to set once it's shown; nil: already set. window_size: its size as an ordinary window, while it's pinned.
		initial_min_size = nil, size_before_pinning = nil,
		-- constrained: whether the compositor determines the size; pending:
		-- until a configure; opened: whether the first configure was processed.
		device_width = options.width, device_height = options.height, scale = 1, uses_client_side_decorations = true, is_configured = false, is_opened = false, is_size_determined_by_desktop = false, is_maximized = false, can_blur = false, background_blur = nil,
		-- own: Hyprland's functions for it. carrying: it's being moved with the pointer. pressed_beside: the button that is held was pressed on a popup.
		-- place: the last known position. place_at: when to check it again. to_place: it hasn't been moved to its saved position yet, so the current one is ignored.
		-- shaped_at: when to end a zoom if there are no further steps.
		shaped_at = nil,
		last_placement = place, next_position_check_at_ms = nil, is_restoring_position = false,
		-- around_at: when to ask for the monitors around it again. asked_around: the question that isn't answered yet, asked at
		-- asked_around_at. extent:
		-- the window geometry that was sent last, as "w h"; nil: none was, so the compositor takes all of its surfaces for it.
		next_surroundings_request_at_ms = nil, pending_surroundings_request = nil, surroundings_requested_at_ms = 0, sent_window_geometry = nil,
		-- shifting: the gaps for the next frame. committed: those of the last one. origin: those that pointer positions are relative to.
		tag = nil, next_pinned_gaps = nil, committed_pinned_gaps = nil, origin = nil,
		-- placer: reads and sets its position; mark: appended to its title until the placer has found it.
		window_positioner = nil, title_marker = nil,
		hyprland_window = nil, needs_client_side_resize_edges = false, pointer_follower = nil, move_requested_at_ms = nil, is_popup_pressed = false, 
		-- taking: the area that receives the pointer, nil: everywhere. through: the pointer is currently passed to the window behind; checked again at through_at. holds: the number of pressed buttons.
		input_region = nil, pointer_pass_through = nil, next_pass_through_check_at_ms = 0, pressed_button_count = 0, is_borderless = false, has_aspect_ratio_lock = false, has_presented_frame = false,
		pending_configure = nil, disconnect_reason = nil,
		-- The seat's devices. on: what the pointer is on; keyboard_on:
		-- the id of the surface that has the keyboard focus; field: the text field for the
		-- input method.
		should_report_touch_events = options.should_report_touch_events or false, touch_id = nil, touch_points = nil, pointer_target = nil, keyboard_surface_id = nil, focused_text_field = nil,
		pointer_id = nil, pointer_x = 0, pointer_y = 0, pending_scroll = no_scrolling(), input_serial = 0, button_serial = nil, last_key_time_ms = 0,
		keyboard_id = nil, keyboard_state = nil, modifier_state = nil, has_keyboard_focus = nil, held_key = nil, pressed_key_names = {}, repeat_rate_hz = 0, repeat_delay_ms = 0, input_method = nil }, Window)

	local subcompositor = connection:find_global("wl_subcompositor")
	if subcompositor then above.subcompositor_id = (connection:bind(subcompositor, 1)) end
	above.request_surroundings = function() self:request_popup_surroundings() end
	local sessions = options.session and connection:find_global("xdg_session_manager_v1")
	if sessions then
		local remembered = { manager_id = connection:bind(sessions, 1), session_id = nil, toplevel_session_id = nil, desktop_session_id = options.session and options.session.desktop_session_id, is_restored = false } --: is(remembered, ToplevelSession)
		self:set_session_state(remembered)
	end
	connection:set_event_handler(wm_base, function(opcode, m)
		--: is(m, String)
		if opcode == 0 then connection:send(wm_base, 3, m:sub(1, 4)) end -- ping -> pong
	end)
	if seat then
		local present = seat
		present.selections:set_drag_handler(function(what, given, on, x, y)
			local under, popup = self:find_surface(on)
			if under and not popup and what == "move" then self:pass_pointer_through(x, y) end
			if under then push(queue, { discriminator = "drag", drag_phase = what, data_offer = given, x = x * under.scale, y = y * under.scale, popup = popup }) end
		end, function()
			if not self.keyboard_surface_id then return nil end
			return self:get_pressed_modifiers()
		end)
		-- Hyprland 0.57.2 tells no "leave" when what is dragged goes where no surface is, and a drop there comes to the surface that it left last.
		if system.hyprland then present.selections:set_drop_target_check(function(on, told)
			local under, popup = self:find_surface(on)
			local own = self.hyprland_window
			if not under or not own then return told(true) end
			local left, top = 0, 0
			if popup then left, top = popup:get_logical_position() end
			own.read_pointer_position(function(x, y) told(not x or x >= left and y >= top and x < left + under.logical_width and y < top + under.logical_height) end)
		end) end
		connection:set_event_handler(present.id, function(opcode, m)
			if opcode == 0 then self:update_seat_devices(present, read_u32(m, 0)) end
		end)
	end
	self.background_blur = options.is_undecorated_and_transparent and blurs.create_background_blur({ connection = connection, compositor_id = compositor, on_support_changed = function(can)
		self.can_blur = can
		if self.is_opened then push(queue, { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }) end
	end }) or nil
	self.can_blur = self.background_blur ~= nil and self.background_blur.is_supported
	self.popups:set_window_blur(self.background_blur)
	local extents = connection:find_global("zxdg_output_manager_v1")
	self.xdg_output_manager_id = extents and connection:bind(extents, 2) or nil
	connection:watch_globals("wl_output", function(g) self:add_output(g) end, function(g) self:remove_output(g) end)
	-- The names and sizes of the screens.
	local size = options.compute_initial_size
	if places.find_screen_name(window_role) or size then connection:roundtrip() end
	if size then surface:resize(size(self:get_available_size())) end
	self.floating_size = { w = surface.logical_width, h = surface.logical_height }
	self:watch_surface()
	self:create_role_objects()
	while not self.is_configured and not self.is_waiting_for_screen and not connection.disconnect_reason do connection:dispatch_events(-1) end
	self.is_opened = true
	self.surface:update_device_size()
	return self
end

-- reads_tags(): whether the desktop pins windows by their tag; nil: it doesn't.
local function find_role_error_on(connection, can_read_toplevel_tags, window_role)
	--: is(connection, Connection)
	--: is(can_read_toplevel_tags, Optional(Function({}, { Boolean })))
	--: is(window_role, Where)
	--: returns(Optional(String))
	local layer_shell = connection:find_global(layers.INTERFACE)
	local why = nil --: is(why, Optional(String))
	if not layer_shell and connection:find_global(tagged.INTERFACE) then
		why = places.find_validation_error(window_role) or window_role.discriminator == "pinned" and not (can_read_toplevel_tags and can_read_toplevel_tags()) and "on GNOME, this needs the extension \"Pinning for Pandora's Glass\", which isn't running" or nil
	else why = layers.find_role_error(layer_shell, window_role) end
	if why or window_role.discriminator == "ordinary" or not window_role.screen then return why end
	local output = connection:find_global("wl_output")
	if output and output.version < 4 then return "this desktop doesn't name its screens" end
	return nil
end

function M.problem_with(socket, close_fd, reads_tags, where)
	--: is(socket, sockets.Socket)
	--: is(close_fd, Function({ libc.Descriptor }, {}))
	--: is(reads_tags, Function({}, { Boolean }))
	--: is(where, Where)
	--: returns(Optional(String))
	local connection = connections(socket, close_fd)
	connection:wait_until_ready()
	local why = connection.disconnect_reason or find_role_error_on(connection, reads_tags, where)
	connection:close()
	return why
end

function M.open(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local there = where or places.ORDINARY --: is(there, Where)
	local connection = system.connection
	connection:wait_until_ready()
	if connection.disconnect_reason then
		connection:close()
		return nil, connection.disconnect_reason
	end
	local problem = find_role_error_on(connection, system.can_read_toplevel_tags, there)
	if problem then
		connection:close()
		return nil, problem
	end
	local worked, self_or_why = pcall(function() return create_window(connection, system, opts, there) end)
	if worked and not connection.disconnect_reason then return self_or_why end
	connection:close()
	return nil, connection.disconnect_reason or not worked and self_or_why or nil
end

-- Position ----------------------------------------------------------------------

function Window:watch_surface()
	local surface = self.surface
	surface:set_event_handler(function(what)
		self.device_width, self.device_height, self.scale = surface.device_width, surface.device_height, surface.scale
		if what == "before_commit" then
			self:apply_pinned_gaps()
			if self.sent_window_geometry then self:send_window_geometry() end
		end
		if what == "scale" then
			push(self.queue, { discriminator = "scale", scale = surface.scale })
			self.pointer_cursor:set_scale(surface.scale)
		elseif what == "frame" then
			push(self.queue, { discriminator = "frame" })
		elseif what == "outputs_changed" then
			self:schedule_position_check()
		elseif what == "before_commit" then
			-- Already handled above.
		elseif what == "after_commit" then
			if not self.has_presented_frame and self:needs_popup_surroundings() then self.next_surroundings_request_at_ms = self.system.now_ms() end
			self.has_presented_frame = true
			local shown = ("%d %d"):format(surface.presented_logical_width or 0, surface.presented_logical_height or 0)
			self.popups:on_window_frame_presented(shown ~= self.shown_size)
			self.shown_size = shown
			self:update_pointer_origin()
			self:remove_floating_size_limits()
			self:restore_position()
		elseif self.is_opened then
			local is_ordinary = self.window_role.discriminator == "ordinary"
			if is_ordinary and not self.is_size_determined_by_desktop then self.floating_size = { w = surface.logical_width, h = surface.logical_height } end
			push(self.queue, { discriminator = "resize", device_width = surface.device_width, device_height = surface.device_height })
		end
	end)
end

function Window:set_client_side_decorations(csd)
	--: is(csd, Boolean)
	--: returns()
	if csd == self.uses_client_side_decorations then return end
	self.uses_client_side_decorations = csd
	if self.is_opened then push(self.queue, { discriminator = "decoration", uses_client_side_decorations = csd }) end
end

-- The compositor has sent its size, which is required before anything can be shown.
function Window:apply_configured_size(w, h)
	--: is(w, Optional(Number)); is(h, Optional(Number))
	--: returns()
	local is_first = not self.is_configured
	self.is_configured = true
	if w and h then self.surface:resize(w, h) end
	if is_first and self.is_opened then self.surface:update_device_size() end
end

function Window:set_session_state(remembered)
	--: is(remembered, ToplevelSession)
	--: returns()
	self.toplevel_session = remembered
end

-- Call it before the first commit of a window: the compositor restores its position, and remembers later ones.
function Window:join_session(toplevel)
	--: is(toplevel, Number)
	--: returns()
	local remembered, connection, session = self.toplevel_session, self.connection, self.opts.session
	--: is(remembered, Optional(ToplevelSession))
	if not remembered or not session then return end
	local id, name = connection:new_id(), remembered.desktop_session_id
	remembered.session_id, remembered.is_restored = id, false
	connection:send(remembered.manager_id, 1, u32(id) .. u32(name and 3 or 1) .. (name and wire.string(name) or u32(0))) -- get_session: session_restore or launch
	connection:set_event_handler(id, function(opcode, m)
		if opcode == 0 then -- created
			local new = wire.read_string(m, 0)
			remembered.desktop_session_id = new
			if new then session.on_session_id_received(new) end
		elseif opcode == 1 then remembered.is_restored = true
		elseif opcode == 2 then self:leave_session() end -- replaced
	end)
	local of_window = connection:new_id()
	connection:send(id, 3, u32(of_window) .. u32(toplevel) .. wire.string("window")) -- restore_toplevel
	connection:set_event_handler(of_window, function() end)
	remembered.toplevel_session_id = of_window
	connection:roundtrip()
end

-- The compositor keeps the saved position for the next run.
function Window:leave_session()
	local remembered = self.toplevel_session
	--: is(remembered, Optional(ToplevelSession))
	if not remembered then return end
	if remembered.toplevel_session_id then self.connection:destroy(remembered.toplevel_session_id, 0) end
	if remembered.session_id then self.connection:destroy(remembered.session_id, 0) end
	remembered.toplevel_session_id, remembered.session_id = nil, nil
end

function Window:discard_saved_position()
	local remembered = self.toplevel_session
	--: is(remembered, Optional(ToplevelSession))
	if not remembered then return end
	local id = remembered.session_id
	if not id then return end
	if remembered.toplevel_session_id then self.connection:destroy(remembered.toplevel_session_id, 0) end
	self.connection:destroy(id, 1) -- remove
	remembered.toplevel_session_id, remembered.session_id = nil, nil
end

-- For compositors that don't remember positions but can report them. None of them reports every move, so it's requested after events that a move causes: the pointer or the keyboard focus enters or leaves, or the size changes.
function Window:schedule_position_check()
	self.popups:schedule_repositioning()
	-- Also when it isn't across several monitors any more.
	if self:needs_popup_surroundings() or self.popups.surroundings then self.next_surroundings_request_at_ms = self.next_surroundings_request_at_ms or self.system.now_ms() + SURROUNDINGS_REQUEST_DELAY_MS end
	if self.window_positioner and self.opts.session and not self.toplevel_session and not self.is_restoring_position then self.next_position_check_at_ms = self.system.now_ms() + POSITION_CHECK_DELAY_MS end
end

-- Says that the window is its own surface only. Without that, a compositor takes the parts beside it (wayland.popup's set_surroundings) for
-- the window as well, and sway resizes a floating window to that.
function Window:send_window_geometry()
	local surface, xdg_surface = self.surface, self.xdg_surface_id
	local extent = ("%d %d"):format(surface.logical_width, surface.logical_height)
	if not xdg_surface or extent == self.sent_window_geometry then return end
	self.sent_window_geometry = extent
	self.connection:send(xdg_surface, 3, u32(0) .. u32(0) .. u32(surface.logical_width) .. u32(surface.logical_height)) -- set_window_geometry
end

-- Returns whether what is beside the window can be a part of it. Only for a window that draws its own frame: sway cuts the parts of a
-- window that it frames, and of a tiled one, off at the window's edge (1.12, view_center_and_clip_surface in sway/tree/view.c). Never on
-- Hyprland: it draws a floating window's popups with it (0.57.2, renderWorkspaceWindows), and gives the pointer outside of a window only to
-- its popups.
function Window:can_attach_popups()
	--: returns(Boolean)
	return self.system.can_attach_popups() and not self.hyprland_window and self.uses_client_side_decorations
end

-- Returns whether popups depend on which monitors the window lies on, and the desktop can tell.
function Window:needs_popup_surroundings()
	--: returns(Boolean)
	if not self.window_positioner or self.window_role.discriminator ~= "ordinary" then return false end
	-- Hyprland 0.57.2 places popups again neither when the window moves nor when its animation ends, and only reports the monitor that the
	-- window belongs to (CPopup::reposition, CWindow::updateSurfaceScaleTransformDetails).
	if self.hyprland_window or self:can_attach_popups() then return true end
	local count = 0
	for _ in pairs(self.surface.entered_output_ids) do count = count + 1 end
	return count > 1
end

-- Asks the desktop for the monitors that the window lies on, for its popups.
function Window:request_popup_surroundings()
	local own = self.window_positioner
	self.next_surroundings_request_at_ms = nil
	if not own or not self.has_presented_frame then return end
	if not self:needs_popup_surroundings() then return self.popups:set_surroundings(nil) end
	local now = self.system.now_ms()
	if self.pending_surroundings_request and now - self.surroundings_requested_at_ms < SURROUNDINGS_ANSWER_TIMEOUT_MS then
		self.next_surroundings_request_at_ms = self.surroundings_requested_at_ms + SURROUNDINGS_ANSWER_TIMEOUT_MS
		return
	end
	local question = {}
	self.pending_surroundings_request, self.surroundings_requested_at_ms = question, now
	own.read_covered_work_areas(function(work_areas)
		--: is(work_areas, Optional(List(lists.LogicalRect)))
		if question ~= self.pending_surroundings_request then return end
		self.pending_surroundings_request = nil
		if self.next_surroundings_request_at_ms then self.next_surroundings_request_at_ms = math.min(self.next_surroundings_request_at_ms, self.system.now_ms() + SURROUNDINGS_REQUEST_DELAY_MS) end
		if own ~= self.window_positioner then return end
		if not self.xdg_surface_id then return end
		local surroundings = nil --: is(surroundings, Optional(popups.PopupSurroundings))
		if work_areas and self:needs_popup_surroundings() then
			local areas = {} --: is(areas, List(lists.LogicalRect))
			for i, area in ipairs(work_areas) do areas[i] = { x = area.x, y = area.y, width = area.width, height = area.height } end
			surroundings = { work_areas = areas, is_attaching = self:can_attach_popups() }
			if surroundings.is_attaching then self:send_window_geometry() end
		end
		self.popups:set_surroundings(surroundings)
	end)
end

-- told(): the position is up to date now.
function Window:check_position(told)
	--: is(told, Function({}, {}))
	--: returns()
	local own, session = self.window_positioner, self.opts.session
	self.next_position_check_at_ms = nil
	if not own or not session or self.toplevel_session or self.is_restoring_position or not self.has_presented_frame then return told() end
	own.read_placement(function(now)
		-- Hyprland says "maximized" to every window, so only its answer has the size of a floating one.
		if now and now.is_floating then self.floating_size = { w = now.width, h = now.height } end
		if now and own == self.window_positioner and not self.is_restoring_position and not placed.is_same_placement(now, self.last_placement) then
			self.last_placement = now
			session.on_placement_changed(now)
			-- It may still be moving: KWin doesn't report the end of a move.
			self:schedule_position_check()
		end
		told()
	end)
end

function Window:report_placement_change()
	local is_known, stop = false, self.system.now_ms() + POSITION_ANSWER_TIMEOUT_MS
	self:check_position(function() is_known = true end)
	while not is_known and not self.connection.disconnect_reason do
		local left = stop - self.system.now_ms()
		if left <= 0 then break end
		self.connection:dispatch_events(ceil(left))
	end
end

-- Called after its first frame, which the compositor must have processed before it can find the window.
function Window:restore_position()
	local own, connection = self.window_positioner, self.connection
	if not own or not self.is_restoring_position then return end
	connection:roundtrip()
	own.apply_target_placement(function()
		self.is_restoring_position = false
		self:schedule_position_check()
	end, function(workspace)
		local session = self.opts.session
		if session then session.on_placement_restored(workspace) end
	end)
	-- Wait for it, otherwise the window would be visible elsewhere while the program opens its other windows.
	local stop = self.system.now_ms() + POSITION_ANSWER_TIMEOUT_MS
	while self.is_restoring_position and not connection.disconnect_reason do
		local left = stop - self.system.now_ms()
		if left <= 0 then break end
		connection:dispatch_events(ceil(left))
	end
end

function Window:switch_to_window()
	local own = self.window_positioner
	if own then own.switch_to_window() end
end

function Window:move_and_resize(within, cannot)
	--: is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
	local own = self.window_positioner
	if self.window_role.discriminator ~= "ordinary" or self.is_maximized then return cannot() end
	if own then
		self.shaped_at = self.system.now_ms() + POSITION_CHECK_DELAY_MS
		return own.move_and_resize(function(room)
			local box = within(room)
			if box then self.floating_size = { w = box.width, h = box.height } end
			-- The pointer stands still while the window's corner moves, and the compositor only says where it is in the window now once it moves or enters something: until then
			-- the next turn of the wheel, which zooms around the pointer, would count from where it was.
			local on = self:get_pointer_target()
			if box and on and not on.popup then self.pointer_x, self.pointer_y = self.pointer_x - box.x, self.pointer_y - box.y end
			return box
		end, cannot)
	end
	if self.is_size_determined_by_desktop then return cannot() end
	local surface = self.surface
	local w, h = self:get_available_size()
	local box = within({ x = 0, y = 0, width = w or surface.logical_width, height = h or surface.logical_height })
	if box then self:apply_configured_size(box.width, box.height) end
end

function Window:get_unconstrained_size()
	--: returns(Number, Number)
	return self.floating_size.w, self.floating_size.h
end

-- where: nil for an ordinary window
function Window:create_toplevel(where)
	--: is(where, Optional(places.PinnedWindow))
	--: returns()
	local connection, opts, surface = self.connection, self.opts, self.surface
	local xdg_surface = connection:new_id()
	connection:send(self.xdg_wm_base_id, 2, u32(xdg_surface) .. u32(surface.id)) -- get_xdg_surface
	local toplevel = connection:new_id()
	connection:send(xdg_surface, 1, u32(toplevel)) -- get_toplevel
	connection:send(toplevel, 2, wire.string(self.title)) -- set_title
	connection:send(toplevel, 3, wire.string(self.system.app_id)) -- set_app_id
	-- A tag to distinguish it from the program's other windows.
	local tags, desktop, other = connection:find_global("xdg_toplevel_tag_manager_v1"), self.system.hyprland, self.system.desktop_adapter
	if tags and not where then
		count = count + 1
		local tag = ("%s window %d"):format(self.system.app_id, count)
		local manager = connection:bind(tags, 1)
		connection:send(manager, 1, u32(toplevel) .. wire.string(tag)) -- set_toplevel_tag
		connection:destroy(manager, 0)
		self.tag = tag
		if desktop then
			local own, place = desktop.create_window_controller(tag), self.last_placement
			self.hyprland_window, self.window_positioner = own, own
			self.needs_client_side_resize_edges = true
			if place and not self.toplevel_session then
				self.is_restoring_position = true
				own.set_target_placement(placed.adapt_to_desktop(place, hyprland.DESKTOP_NAME))
			end
		end
	end
	if other and not (tags and desktop) and not where and (self.opts.session or self.system.can_attach_popups()) then
		local place, mark = self.last_placement, self.title_marker
		if not mark then
			count = count + 1
			mark = placing.create_title_marker(count)
		end
		self.title_marker = mark
		connection:send(toplevel, 2, wire.string(self.title .. mark)) -- set_title
		local placer = placing.create_window_positioner(other, mark, function()
			if not self.title_marker then return end
			self.title_marker = nil
			self:set_title(self.title)
		end)
		self.window_positioner = placer
		if place and not self.toplevel_session then
			self.is_restoring_position = true
			placer.set_target_placement(place)
		end
	end
	if not where then self:join_session(toplevel) end
	local remembered = self.toplevel_session
	if where then
		local global, manager = connection:find_global(tagged.INTERFACE), self.tag_manager_id
		if global and not manager then manager = (connection:bind(global, 1)) end
		self.tag_manager_id = manager
		self.is_pinned_by_tag = manager ~= nil
		self:send_pinned_tag(where, where.width or surface.logical_width, where.height or surface.logical_height)
	-- If the compositor restores the position, it also restores whether it floats.
	elseif opts.prefers_floating and not (remembered and remembered.is_restored) then
		local size = u32(max(1, ceil(surface.logical_width))) .. u32(max(1, ceil(surface.logical_height)))
		connection:send(toplevel, 7, size) -- set_max_size
		connection:send(toplevel, 8, size) -- set_min_size
		self.initial_min_size = { width = opts.min_width or 0, height = opts.min_height or 0 }
	elseif opts.min_width or opts.min_height then
		connection:send(toplevel, 8, u32(opts.min_width or 0) .. u32(opts.min_height or 0)) -- set_min_size
	end
	self.xdg_surface_id, self.toplevel_id = xdg_surface, toplevel
	connection:set_event_handler(xdg_surface, function(opcode, m)
		if opcode == 0 then self:handle_configure(m) end
	end)
	connection:set_event_handler(toplevel, function(opcode, m) self:handle_toplevel_event(opcode, m) end)
	self:set_client_side_decorations(where == nil)
	local manager = self.decoration_manager_id
	if manager and not where then
		local decoration = connection:new_id()
		connection:send(manager, 1, u32(decoration) .. u32(toplevel)) -- get_toplevel_decoration
		connection:send(decoration, 1, u32(opts.is_undecorated_and_transparent and 1 or 2)) -- set_mode client_side or server_side
		connection:set_event_handler(decoration, function(opcode, m)
			if opcode == 0 then self:set_client_side_decorations(read_u32(m, 0) == 1) end
		end)
		self.decoration_id = decoration
	end
	self.popups:set_parent_surface(surface, xdg_surface, nil)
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

function Window:send_pinned_tag(window_role, width, height)
	--: is(window_role, places.PinnedWindow); is(width, Number); is(height, Number)
	--: returns()
	local manager_id, toplevel_id = self.tag_manager_id, self.toplevel_id
	if self.is_pinned_by_tag and manager_id and toplevel_id then
		tagged.set_pinned_tag(self.connection, manager_id, toplevel_id, window_role, width, height)
	end
end

function Window:create_pinned_surface(where)
	--: is(where, places.PinnedWindow)
	--: returns()
	local connection, surface, global = self.connection, self.surface, self.layer_shell_global
	self.popups:set_parent_surface(surface, nil, nil)
	local is_there, output = self:screen_for(where.screen)
	self.is_waiting_for_screen = not is_there
	if not is_there then return self:set_client_side_decorations(false) end
	if not global then return self:create_toplevel(where) end
	self:set_client_side_decorations(false)
	local manager = self.layer_shell_id or (connection:bind(global, 4))
	self.layer_shell_id = manager
	local layer = layers.create_layer_surface({ connection = connection, layer_shell_id = manager, layer_shell_version = min(global.version, 4),
		surface_id = surface.id, namespace = self.system.app_id, output_id = output,
		on_configured = function(w, h) self:apply_configured_size(w, h) end, on_closed = function() self:on_layer_closed() end }, where,
		where.width or surface.logical_width, where.height or surface.logical_height)
	self.layer = layer
	self.popups:set_parent_surface(surface, nil, layer)
	surface:commit()
end

function Window:create_role_objects()
	local where = self.window_role
	if where.discriminator == "ordinary" then self:create_toplevel(nil) else self:create_pinned_surface(where) end
end

-- The role of a surface can't change, so a different one needs a new surface. There are no further events for the old one.
function Window:replace_surface(w, h)
	--: is(w, Number); is(h, Number)
	--: returns()
	self.popups:close_all(true)
	self.popups:set_surroundings(nil)
	self.sent_window_geometry = nil
	if self.background_blur then self.background_blur:release_surface() end
	if self:get_pointer_target() then push(self.queue, { discriminator = "pointer_leave" }) end
	self.pointer_target = nil
	if self.touch_points then self.touch_points:cancel() end
	self.keyboard_surface_id = nil
	if self.has_keyboard_focus then self:set_keyboard_focus(false) end
	self:leave_session()
	self:destroy_surface()
	self.is_configured, self.is_size_determined_by_desktop, self.is_maximized, self.is_waiting_for_screen = false, false, false, false
	if self.seat and self.seat.text_input then self.seat.text_input:handle_leave() end
	local surface = surfaces(self.surface_context, w, h, self.scale, self.opts.is_undecorated_and_transparent or false)
	surface.frame_renderer:enable_deferred_rendering()
	self.surface, self.current_surface.surface = surface, surface
	self:watch_surface()
	self.device_width, self.device_height = surface.device_width, surface.device_height
end

-- Destroys the surface and its role.
function Window:destroy_surface()
	local connection, layer, old = self.connection, self.layer, self.surface
	if self.decoration_id then connection:destroy(self.decoration_id, 0) end
	if self.toplevel_id then connection:destroy(self.toplevel_id, 0) end
	if self.xdg_surface_id then connection:destroy(self.xdg_surface_id, 0) end
	if layer then layer:close() end
	old:close()
	self.decoration_id, self.toplevel_id, self.xdg_surface_id, self.layer, self.is_pinned_by_tag, self.initial_min_size, self.pending_configure = nil, nil, nil, nil, false, nil, nil
end

-- The compositor closed a pinned surface, either because its screen was removed or because the user wants it closed. If the screen was removed, the compositor also reports that, so it's known after a round trip.
function Window:on_layer_closed()
	local was_on = self.surface.last_output
	self:replace_surface(self.surface.logical_width, self.surface.logical_height)
	self.is_waiting_for_screen = true
	self.connection:call_after_sync(function()
		local is_there, has_any = false, false
		for _, output in pairs(self.outputs) do is_there, has_any = is_there or output == was_on, true end
		-- If it was never shown although there are screens, the compositor would only close it again.
		if is_there or has_any and not was_on then push(self.queue, { discriminator = "close" }) else self:retry_waiting_for_screen() end
	end)
end

function Window:retry_waiting_for_screen()
	if self.is_waiting_for_screen then self:create_role_objects() end
end

function Window:find_role_error(where)
	--: is(where, Where)
	--: returns(Optional(String))
	return find_role_error_on(self.connection, self.system.can_read_toplevel_tags, where)
end

function Window:set_window_role(where)
	--: is(where, Where)
	--: returns(Boolean, Optional(String))
	local why = self.connection.disconnect_reason or self:find_role_error(where)
	if why then return false, why end
	local old, surface, layer, tag = self.window_role, self.surface, self.layer, self.is_pinned_by_tag
	if old.discriminator == "ordinary" and where.discriminator == "ordinary" then return true, nil end
	self.window_role = where
	local w, h, size = surface.logical_width, surface.logical_height, self.size_before_pinning
	if size then w, h = size.w, size.h end
	if where.discriminator == "ordinary" then self.size_before_pinning = nil
	else
		self.size_before_pinning = { w = w, h = h }
		local wide, high, is_same = where.width or w, where.height or h, where.screen == places.find_screen_name(old)
		if layer and is_same and layer:update(where, wide, high) then
			surface:commit()
			return true, nil
		elseif tag and is_same then
			self:send_pinned_tag(where, wide, high)
			return true, nil
		end
	end
	self:replace_surface(w, h)
	self:create_role_objects()
	return true, nil
end

function Window:set_pinned_gaps(left, top)
	--: is(left, Number); is(top, Number)
	--: returns()
	self.next_pinned_gaps = { left = left, top = top }
end

-- Called before the commit of a frame, so that the gaps change together with it.
function Window:apply_pinned_gaps()
	local to, where, layer, surface = self.next_pinned_gaps, self.window_role, self.layer, self.surface
	self.next_pinned_gaps = nil
	if not to or not layer or where.discriminator == "ordinary" then return end
	local old = where.gaps
	if old and old.left == to.left and old.top == to.top then return end
	local new = { discriminator = "pinned", level = where.level, edges = where.edges, gaps = { top = to.top, right = old and old.right or 0, bottom = old and old.bottom or 0, left = to.left }, width = where.width,
		height = where.height, reserved_space_mode = where.reserved_space_mode, screen = where.screen, keyboard_focus_mode = where.keyboard_focus_mode }
	--: is(new, places.PinnedWindow)
	layer:update(new, where.width or surface.logical_width, where.height or surface.logical_height)
	self.window_role = new
end

-- Until the compositor has processed that commit, its events are relative to the previous gaps.
function Window:update_pointer_origin()
	local where = self.window_role
	local gaps = where.discriminator == "pinned" and where.gaps or nil
	local known = self.committed_pinned_gaps
	if not gaps or known and known.left == gaps.left and known.top == gaps.top then return end
	local now = { left = gaps.left, top = gaps.top } --: is(now, windows.PinnedWindowOrigin)
	self.committed_pinned_gaps = now
	self.connection:call_after_sync(function() self.origin = now end)
end

function Window:list_visible_popups()
	--: returns(List(windows.VisiblePopup))
	local all = {} --: is(all, List(windows.VisiblePopup))
	for _, popup in ipairs(self.popups.open_popups) do
		local surface, around = popup.surface, popup.logical_margin
		local w, h, list = surface.presented_logical_width, surface.presented_logical_height, surface.last_display_list
		if w and h and list then
			local x, y = popup:get_logical_position()
			all[#all + 1] = { has_grab = popup.has_grab, display_list = list, x = x, y = y, box = { x = x + around.left, y = y + around.top, width = w - around.left - around.right, height = h - around.top - around.bottom } }
		end
	end
	return all
end

-- Size and scale --------------------------------------------------------------

function Window:handle_toplevel_event(opcode, m)
	if opcode == 0 then
		-- States in which the configured size is mandatory: maximized (1),
		-- fullscreen (2), tiled left, right, top, bottom (5-8).
		local constrained, maximized = false, false
		for k = 0, read_u32(m, 8) / 4 - 1 do
			local state = read_u32(m, 12 + 4 * k)
			-- Hyprland sets it for every window, so that they don't draw their own frames.
			maximized = maximized or state == 1 and not self.hyprland_window
			if state == 1 or state == 2 or (state >= 5 and state <= 8) then constrained = true end
		end
		self.pending_configure = { w = read_i32(m, 0), h = read_i32(m, 4), constrained = constrained, maximized = maximized }
	elseif opcode == 1 then
		push(self.queue, { discriminator = "close" })
	elseif opcode == 2 then -- configure_bounds
		local w, h = read_i32(m, 0), read_i32(m, 4)
		self.max_logical_size = w > 0 and h > 0 and { w = w, h = h } or nil
	end
end

function Window:handle_configure(m)
	--: is(m, String)
	--: returns()
	local xdg_surface = self.xdg_surface_id
	if xdg_surface then self.connection:send(xdg_surface, 4, m:sub(1, 4)) end -- ack_configure
	local p = self.pending_configure
	self.pending_configure = nil
	if p then
		if self.is_opened and p.constrained ~= self.is_size_determined_by_desktop then push(self.queue, { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }) end
		self.is_size_determined_by_desktop, self.is_maximized = p.constrained, p.maximized
	end
	local fit = self.opts.constrain_size
	if p and p.w > 0 and p.h > 0 then
		if fit and not p.constrained then self:apply_configured_size(fit(p.w, p.h)) else self:apply_configured_size(p.w, p.h) end
	else self:apply_configured_size(nil, nil) end
	self:schedule_position_check()
end

function Window:add_output(global)
	--: is(global, wire.Global)
	--: returns()
	local id, version = self.connection:bind(global, 4)
	local output = { global = global, id = id, version = version, scale = 1, name = nil, logical_size = nil }
	--: is(output, surfaces.Output)
	self.connection:set_event_handler(id, function(opcode, m)
		if opcode == 3 then
			output.scale = read_i32(m, 0)
			self:update_scales()
		elseif opcode == 4 then output.name = (wire.read_string(m, 0))
		elseif opcode == 2 then self:retry_waiting_for_screen() end
	end)
	self.outputs[id] = output
	local extents = self.xdg_output_manager_id
	if not extents then return end
	local own = self.connection:new_id()
	self.connection:send(extents, 1, u32(own) .. u32(id)) -- get_xdg_output
	self.connection:set_event_handler(own, function(opcode, m)
		if opcode == 1 then output.logical_size = { width = read_i32(m, 0), height = read_i32(m, 4) } end -- logical_size
	end)
end

-- The assumed usable part of a screen, if the compositor doesn't report the size without panels.
local MAX_SCREEN_FRACTION = 0.9

function Window:get_available_size()
	--: returns(Optional(Number), Optional(Number))
	local bounds = self.max_logical_size
	if bounds then return bounds.w, bounds.h end
	local on = self.surface.last_output
	local extent = on and on.logical_size
	-- It isn't on a screen yet, so use the smallest one.
	if not extent then for _, output in pairs(self.outputs) do
		local one = output.logical_size
		if one and (not extent or one.width * one.height < extent.width * extent.height) then extent = one end
	end end
	if not extent then return nil, nil end
	return floor(extent.width * MAX_SCREEN_FRACTION), floor(extent.height * MAX_SCREEN_FRACTION)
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
			self.outputs[id], self.surface.entered_output_ids[id] = nil, nil
			for _, popup in ipairs(self.popups.open_popups) do popup.surface.entered_output_ids[id] = nil end
			if output.version >= 3 then self.connection:destroy(id, 0) else self.connection:remove_event_handler(id) end
			-- With layer-shell, the compositor reports this itself.
			local screen = places.find_screen_name(self.window_role)
			if self.is_pinned_by_tag and screen and not self:screen_for(screen) then
				self:replace_surface(self.surface.logical_width, self.surface.logical_height)
				self.is_waiting_for_screen = true
			end
			return self:update_scales()
		end
	end
end

function Window:update_scales()
	self.surface:update_scale()
	for _, popup in ipairs(self.popups.open_popups) do popup.surface:update_scale() end
end

-- In xdg-shell, the size in a configure is only mandatory while the window
-- is maximized, fullscreen or tiled. Otherwise the client chooses its size
-- by committing a buffer.
function Window:resize(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Boolean)
	local where, layer, tag = self.window_role, self.layer, self.is_pinned_by_tag
	if where.discriminator == "pinned" then
		-- Sends a "resize". This is also its size when it becomes an ordinary window again.
		self.size_before_pinning = { w = w, h = h }
		if layer then
			layer:update(where, where.width or w, where.height or h)
			self.surface:commit()
		elseif tag then self:send_pinned_tag(where, where.width or w, where.height or h)
		else self.surface:resize(where.width or w, where.height or h) end
		return false
	end
	if self.is_opened and self.window_positioner then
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
function Window:find_surface(id)
	--: is(id, Number)
	--: returns(Optional(Surface), Optional(Popup))
	if id == self.surface.id then return self.surface, nil end
	local popup = self.popups:find_by_surface_id(id)
	return popup and popup.surface, popup
end

function Window:open_popup(place) return self.popups:open(nil, place) end

-- Whether the pointer or a finger is on it. If not, the last press was somewhere else, and its serial is outdated.
local function is_held(self)
	--: is(self, Window)
	--: returns(Boolean)
	local fingers = self.touch_points
	return self:get_pointer_target() ~= nil or fingers ~= nil and fingers:has_touching_finger()
end

local function grab(self, opcode, payload)
	--: is(self, Window)
	--: returns()
	local seat, serial = self.seat, is_held(self) and self.button_serial
	local toplevel = self.toplevel_id
	if seat and serial and toplevel then self.connection:send(toplevel, opcode, u32(seat.id) .. u32(serial) .. payload) end
end

function Window:set_title(title)
	--: is(title, String)
	--: returns()
	self.title = title
	local toplevel = self.toplevel_id
	if toplevel then self.connection:send(toplevel, 2, wire.string(title .. (self.title_marker or ""))) end
end

-- xdg_activation_v1. activator: nil until it's needed.
local function activator_of(self)
	--: is(self, Window)
	--: returns(Optional(Number))
	local known = self.activation_manager_id
	if known then return known end
	local global = self.connection:find_global("xdg_activation_v1")
	if global then self.activation_manager_id = self.connection:bind(global, 1) end
	return self.activation_manager_id
end

function Window:create_activation_token()
	--: returns(Optional(String))
	local activator, seat, connection = activator_of(self), self.seat, self.connection
	if not activator then return nil end
	local text = nil --: is(text, Optional(String))
	local token = connection:new_id(function(opcode, m)
		--: is(m, String)
		if opcode == 0 then text = wire.read_string(m, 0) end -- done
	end)
	connection:send(activator, 1, u32(token)) -- get_activation_token
	if seat then connection:send(token, 0, u32(self.input_serial) .. u32(seat.id)) end -- set_serial
	connection:send(token, 2, u32(self.surface.id)) -- set_surface
	connection:send(token, 3) -- commit
	connection:roundtrip()
	connection:destroy(token, 4)
	return text
end

function Window:request_activation(token)
	--: is(token, String)
	--: returns()
	local activator = activator_of(self)
	if activator then self.connection:send(activator, 2, wire.string(token) .. u32(self.surface.id)) end -- activate
end

function Window:set_background_blur(rounded_rects)
	--: is(rounded_rects, List(window_popups.RoundedRect))
	--: returns(Boolean)
	local blurred = self.background_blur
	return blurred ~= nil and blurred:set_blurred_areas(self.surface.id, rounded_rects, nil)
end

-- rects: nil: The whole window receives the pointer.
local function apply_input_region(self, rects)
	--: is(self, Window); is(rects, Optional(List(lists.LogicalRect)))
	--: returns()
	-- On Hyprland, an input region would keep the pointer from every window there (see let_through in wayland.hyprland_ipc).
	if self.hyprland_window then
		self.input_region = rects
		return
	end
	local connection, id = self.connection, self.surface.id
	local region = nil --: is(region, Optional(Number))
	if rects then
		local new = connection:new_id()
		connection:send(self.surface_context.compositor_id, 1, u32(new)) -- create_region
		for _, one in ipairs(rects) do connection:send(new, 1, u32(one.x) .. u32(one.y) .. u32(one.width) .. u32(one.height)) end -- add
		region = new
	end
	connection:send(id, 5, u32(region or 0)) -- set_input_region
	if region then connection:destroy(region, 0) end
	if self.has_presented_frame then self.surface:commit() end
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
	local taking, surface = self.input_region, self.surface
	if not taking or x < 0 or y < 0 or x >= surface.logical_width or y >= surface.logical_height then return true end
	for _, one in ipairs(taking) do if x >= one.x and x < one.x + one.width and y >= one.y and y < one.y + one.height then return true end end
	for _, popup in ipairs(self.popups.open_popups) do
		local left, top = popup:get_position()
		left, top = left / surface.scale, top / surface.scale
		if x >= left and x < left + popup.surface.logical_width and y >= top and y < top + popup.surface.logical_height then return true end
	end
	return false
end

function Window:pass_pointer_through(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local own = self.hyprland_window
	local now = self.system.now_ms()
	-- Don't retry immediately after a failed attempt.
	if not own or self.pointer_pass_through or now < self.next_pass_through_check_at_ms or is_had(self, x, y) then return end
	self.next_pass_through_check_at_ms = now + PASS_THROUGH_CHECK_INTERVAL_MS
	self.pointer_pass_through = own.pass_pointer_through(x, y, function(at_x, at_y) return is_had(self, at_x, at_y) end, function() self.pointer_pass_through = nil end)
end

function Window:begin_move()
	if not is_held(self) then return false end
	local own = self.hyprland_window
	if own and self.is_popup_pressed then
		self.pointer_follower = own.follow_pointer()
		return false
	end
	grab(self, 5, "")
	if not self.is_popup_pressed then return true end
	-- The popup has to stay until the answer: closing it would end the press, and with it what the compositor would move the window by.
	self.move_requested_at_ms = self.system.now_ms()
	return false
end

function Window:set_borderless(whether)
	--: is(whether, Boolean)
	--: returns()
	local own = self.hyprland_window
	-- Hyprland doesn't know the window before its first frame.
	if not own or self.is_borderless == whether or not self.has_presented_frame or not self.surface:can_draw_frame() then return end
	self.is_borderless = whether
	own.set_borderless(whether)
end

function Window:set_aspect_ratio_lock(whether)
	--: is(whether, Boolean)
	--: returns()
	local own = self.hyprland_window
	if not own or self.has_aspect_ratio_lock == whether or not self.has_presented_frame or not self.surface:can_draw_frame() then return end
	self.has_aspect_ratio_lock = whether
	own.set_aspect_ratio_lock(whether)
end

function Window:show_window_menu(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	grab(self, 4, u32(floor(x / self.scale)) .. u32(floor(y / self.scale))) -- show_window_menu
end

function Window:set_maximized(is_maximized)
	--: is(is_maximized, Boolean)
	--: returns()
	local toplevel = self.toplevel_id
	if toplevel then self.connection:send(toplevel, is_maximized and 9 or 10) end -- set_maximized or unset_maximized
end

function Window:toggle_maximized()
	--: returns()
	local own = self.window_positioner
	-- Hyprland says "maximized" to every window, but has no position for one that really is.
	if self.hyprland_window and own then return own.read_placement(function(now) self:set_maximized(now ~= nil) end) end
	self:set_maximized(not self.is_maximized)
end

function Window:begin_resize(edge, shape)
	--: is(edge, windows.ResizeEdge); is(shape, Optional(Number))
	--: returns()
	local own, opts = self.hyprland_window, self.opts
	local function begin() grab(self, 6, u32(RESIZE_EDGE_NUMBERS[edge] or error("a window has no edge " .. tostring(edge)))) end
	if not own or not shape or #edge ~= 1 or not self:get_pointer_target() then return begin() end
	local how = { aspect_ratio = shape, min_width = opts.min_width or 1, min_height = opts.min_height or 1 } --: is(how, hyprland.AspectRatioLimits)
	self.pointer_follower = own.resize_with_pointer(edge, how, function()
		self.pointer_follower = nil
		begin()
	end)
end

-- Pointer ---------------------------------------------------------------------

function Window:get_pressed_modifiers()
	--: returns(window_selections.PressedModifiers)
	if not self.keyboard_state then return { is_shift_pressed = false, is_ctrl_pressed = false, is_alt_pressed = false, is_super_pressed = false } end
	return self.keyboard_state:get_active_modifiers()
end

-- Devices can be added and removed. A wl_pointer, wl_keyboard or wl_touch is released when the
-- seat loses the capability, and created again when it regains it.
function Window:update_seat_devices(seat, caps)
	--: is(seat, Seat)
	--: returns()
	local connection = self.connection
	local function release(device, opcode)
		if seat.version >= 3 then connection:destroy(device, opcode) else connection:remove_event_handler(device) end
	end
	local has_pointer, has_keyboard = bit.band(caps, 1) ~= 0, bit.band(caps, 2) ~= 0
	local has_touch = bit.band(caps, 4) ~= 0 and self.should_report_touch_events
	local pointer, keyboard = self.pointer_id, self.keyboard_id
	if has_pointer and not pointer then
		pointer = connection:new_id(function(opcode, m) self:handle_pointer_event(seat, opcode, m) end)
		connection:send(seat.id, 0, u32(pointer)) -- get_pointer
		self.pointer_id = pointer
		self.pointer_cursor:set_pointer(pointer)
	elseif not has_pointer and pointer then
		self.pointer_cursor:set_pointer(nil)
		release(pointer, 1)
		self.pointer_id, self.pointer_target, self.pending_scroll = nil, nil, no_scrolling()
	end
	if has_keyboard and not keyboard then
		keyboard = connection:new_id(function(opcode, m, fd) self:handle_keyboard_event(opcode, m, fd) end, { [0] = true })
		connection:send(seat.id, 1, u32(keyboard)) -- get_keyboard
		self.keyboard_id = keyboard
	elseif not has_keyboard and keyboard then
		release(keyboard, 0)
		self.keyboard_id, self.keyboard_surface_id = nil, nil
		self:set_keyboard_focus(false)
	end
	local touch, fingers = self.touch_id, self.touch_points
	if has_touch and not touch then
		local new = touches({ find_surface = function(id) return self:find_surface(id) end,
			get_pressed_modifiers = function() return self:get_pressed_modifiers() end, emit = function(e) push(self.queue, e) end })
		touch = connection:new_id(function(opcode, m)
			if opcode == 0 then
				self.input_serial = read_u32(m, 0)
				self.button_serial, self.popups.input_serial = self.input_serial, self.input_serial
			elseif opcode == 1 then
				self.input_serial = read_u32(m, 0)
			end
			new:handle_touch_event(opcode, m)
		end)
		connection:send(seat.id, 2, u32(touch)) -- get_touch
		self.touch_id, self.touch_points = touch, new
	elseif not has_touch and touch and fingers then
		release(touch, 0)
		self.touch_id, self.touch_points = nil, nil
		fingers:cancel()
	end
end

-- What the pointer is on; nil if there is nothing, or if it's a popup that was closed.
function Window:get_pointer_target()
	local on = self.pointer_target
	if on and on.popup and on.popup.is_popup_closed then return nil end
	return on
end

-- The pointer's position on that surface, in its device pixels.
function Window:pointer_position(on)
	--: is(on, PointerTarget)
	--: returns(Number, Number)
	return self.pointer_x * on.surface.scale, self.pointer_y * on.surface.scale
end

-- time: nil if the compositor sends none
function Window:handle_pointer_motion(m, o, time)
	--: is(time, Optional(Number))
	--: returns()
	self.pointer_x, self.pointer_y = read_fixed(m, o), read_fixed(m, o + 4)
	local on, asked_at = self:get_pointer_target(), self.move_requested_at_ms
	if not on then return end
	local at_x, at_y, surface = self.pointer_x, self.pointer_y, on.surface
	if on.is_outside and (at_x < 0 or at_y < 0 or at_x >= surface.logical_width or at_y >= surface.logical_height) then return end
	on.is_outside = false
	if asked_at and time and self.system.now_ms() - asked_at >= IGNORED_MOVE_DETECTION_MS then
		self.move_requested_at_ms = nil
		push(self.queue, { discriminator = "window_move_response", is_moved_by_system = false, popup = nil })
	end
	local x, y = self:pointer_position(on)
	push(self.queue, { discriminator = "pointer_move", x = x, y = y, time_ms = time, popup = on.popup, origin = self.origin })
	if not on.popup and self.pressed_button_count == 0 then self:pass_pointer_through(self.pointer_x, self.pointer_y) end
	local carrying = self.pointer_follower
	if carrying then
		carrying.update()
		if self:needs_popup_surroundings() then self.next_surroundings_request_at_ms = self.next_surroundings_request_at_ms or self.system.now_ms() + SURROUNDINGS_INTERVAL_WHILE_MOVED_MS end
	end
end

function Window:handle_pointer_event(seat, opcode, m)
	--: is(seat, Seat)
	--: returns()
	local scrolling = self.pending_scroll
	-- A desktop that moves the window takes the pointer away.
	if self.move_requested_at_ms and (opcode == 0 or opcode == 1 or opcode == 3) then
		self.move_requested_at_ms = nil
		if opcode ~= 3 then push(self.queue, { discriminator = "window_move_response", is_moved_by_system = true, popup = nil }) end
	end
	if opcode == 0 then -- enter
		local surface, popup = self:find_surface(read_u32(m, 4))
		-- A surface that was just closed isn't found.
		self.pointer_target = nil
		if surface then
			-- Hyprland 0.57 lets the pointer enter each new window, wherever it is.
			local x, y = read_fixed(m, 8), read_fixed(m, 12)
			local on = { surface = surface, popup = popup, is_outside = x < 0 or y < 0 or x >= surface.logical_width or y >= surface.logical_height }
			--: is(on, PointerTarget)
			self.pointer_target = on
		end
		-- While a button is pressed, the pointer stays on the same surface, so none is pressed at an enter. This has to be reset because the release at the end of drag and drop isn't reported.
		self.pressed_button_count = 0
		self:schedule_position_check()
		self.pointer_cursor:on_pointer_entered(read_u32(m, 0))
		self:handle_pointer_motion(m, 8, nil)
	elseif opcode == 1 then
		local on = self:get_pointer_target()
		self.pointer_target = nil
		-- It may also be the window that has moved away.
		self.popups:schedule_repositioning()
		if on then push(self.queue, { discriminator = "pointer_leave", popup = on.popup }) end
	elseif opcode == 2 then
		self:handle_pointer_motion(m, 4, read_u32(m, 0))
	elseif opcode == 3 then
		local down = read_u32(m, 12) == 1
		self.input_serial = read_u32(m, 0)
		if down then self.button_serial, self.popups.input_serial, self.is_popup_pressed = self.input_serial, self.input_serial, self.pointer_target ~= nil and self.pointer_target.popup ~= nil end
		self.pressed_button_count = max(0, self.pressed_button_count + (down and 1 or -1))
		local carrying = self.pointer_follower
		if carrying and not down then
			self.pointer_follower = nil
			carrying.stop()
			self:schedule_position_check()
		end
		local button, on = BUTTON_NUMBERS[read_u32(m, 8)], self:get_pointer_target()
		if button and on then
			local x, y = self:pointer_position(on)
			local pressed = self:get_pressed_modifiers()
			push(self.queue, { discriminator = "pointer_button", button = button, is_pressed = down, x = x, y = y, time_ms = read_u32(m, 4),
				is_shift_pressed = pressed.is_shift_pressed, is_ctrl_pressed = pressed.is_ctrl_pressed, is_alt_pressed = pressed.is_alt_pressed, is_super_pressed = pressed.is_super_pressed, popup = on.popup })
		end
	elseif opcode == 4 then -- axis
		scrolling.has_events, scrolling.time_ms = true, read_u32(m, 0)
		if read_u32(m, 4) == 0 then
			scrolling.delta_y = scrolling.delta_y + read_fixed(m, 8)
		else
			scrolling.delta_x = scrolling.delta_x + read_fixed(m, 8)
		end
		-- Before version 5 there are no frames.
		if seat.version < 5 then self:push_scrolling() end
	elseif opcode == 5 then -- frame
		self:push_scrolling()
	elseif opcode == 6 then -- axis_source
		scrolling.source = SCROLL_SOURCES[read_u32(m, 0)]
	elseif opcode == 7 then -- axis_stop
		scrolling.has_events, scrolling.time_ms = true, read_u32(m, 0)
		if read_u32(m, 4) == 0 then scrolling.stop_y = true else scrolling.stop_x = true end
	elseif opcode == 8 or opcode == 9 then -- axis_discrete (steps), axis_value120 (120ths of one)
		local steps = read_i32(m, 4) / (opcode == 9 and 120 or 1)
		scrolling.has_events = true
		if read_u32(m, 0) == 0 then
			scrolling.steps_y = (scrolling.steps_y or 0) + steps
		else
			scrolling.steps_x = (scrolling.steps_x or 0) + steps
		end
	end
end

-- Pushes the scrolling of one wl_pointer frame.
function Window:push_scrolling()
	local s = self.pending_scroll
	self.pending_scroll = no_scrolling()
	local on = self:get_pointer_target()
	if not s.has_events or not on then return end
	local x, y = self:pointer_position(on)
	local scale = on.surface.scale
	push(self.queue, { discriminator = "scroll", x = x, y = y, delta_x = s.delta_x * scale, delta_y = s.delta_y * scale, popup = on.popup,
		steps_x = s.steps_x, steps_y = s.steps_y, source = s.source, has_ended_x = s.stop_x,
		has_ended_y = s.stop_y, time_ms = s.time_ms })
end

function Window:set_cursor_shape(shape)
	--: is(shape, windows.MouseCursorShape)
	--: returns()
	self.pointer_cursor:set_shape(shape)
end

function Window:hide_cursor() self.pointer_cursor:hide() end

-- Keyboard ----------------------------------------------------------------------

local function set_modifiers(kb, mods)
	--: is(kb, Keyboard)
	--: is(mods, ModifierState)
	--: returns()
	kb:set_modifiers_and_layout(mods.depressed, mods.latched, mods.locked, mods.group)
end

-- The keys that only change others, by keysym (left and right), as a "modifier_or_dead_key" event names them.
local MODIFIER_NAMES = { [0xffe1] = "shift", [0xffe2] = "shift", [0xffe3] = "ctrl", [0xffe4] = "ctrl", [0xffe9] = "alt", [0xffea] = "alt", [0xffeb] = "super", [0xffec] = "super" }
--: is(MODIFIER_NAMES, Map(Number, String))

function Window:handle_keyboard_event(opcode, m, fd)
	--: is(fd, Optional(libc.Descriptor))
	if opcode == 0 then -- keymap
		self.held_key = nil
		if not fd then return end
		local text = self.system.descriptors.read_and_close(fd, read_u32(m, 4))
		-- Format 0 means that there is no keymap, possibly only for now.
		if read_u32(m, 0) ~= 1 then return end
		if not text then return self.system.log("cannot read the compositor's keymap: its file is too short") end
		local kb, err = self.system.read_keymap((text:gsub("%z+$", "")))
		if not kb then return self.system.log("cannot read the compositor's keymap: " .. tostring(err)) end
		self.keyboard_state = kb
		if self.modifier_state then set_modifiers(kb, self.modifier_state) end
	elseif opcode == 1 then -- enter
		self.input_serial, self.keyboard_surface_id = read_u32(m, 0), read_u32(m, 4)
		self:set_keyboard_focus(true)
		self:update_input_method_state()
	elseif opcode == 2 then -- leave
		-- The focus may only move between the window and one of its popups: see settle.
		self.keyboard_surface_id, self.held_key = nil, nil
	elseif opcode == 3 then
		self.input_serial = read_u32(m, 0)
		self.popups.input_serial = self.input_serial
		local time, code, pressed = read_u32(m, 4), read_u32(m, 8) + 8, read_u32(m, 12) == 1
		if pressed then
			self:process_key(code, time, true, false)
			if self.keyboard_state and self.keyboard_state:can_key_repeat(code) and self.repeat_rate_hz > 0 then
				local now = self.system.now_ms()
				self.held_key = { code = code, at = now + self.repeat_delay_ms, ahead = time - now }
			end
		else
			if self.held_key and self.held_key.code == code then self.held_key = nil end
			self:process_key(code, time, false, false)
		end
	elseif opcode == 4 then
		local mods = { depressed = read_u32(m, 4), latched = read_u32(m, 8), locked = read_u32(m, 12),
			group = read_u32(m, 16) }
		--: is(mods, ModifierState)
		self.modifier_state = mods
		if self.keyboard_state then set_modifiers(self.keyboard_state, mods) end
		-- Compositors move windows by keys and drags that begin with one of these, and tell nobody.
		local pressed = self:get_pressed_modifiers()
		self.popups.may_be_moving = pressed.is_alt_pressed or pressed.is_super_pressed
		self.popups:schedule_repositioning()
		local seat = self.seat
		if seat then seat.selections:on_modifiers_changed() end
	elseif opcode == 5 then -- repeat_info: keys per second, ms
		self.repeat_rate_hz, self.repeat_delay_ms = read_i32(m, 0), read_i32(m, 4)
		if self.repeat_rate_hz <= 0 then self.held_key = nil end
	end
end

function Window:set_keyboard_focus(focused)
	self.held_key = nil
	if not focused then self.pressed_key_names = {} end
	if self.has_keyboard_focus == focused then return end
	self.has_keyboard_focus = focused
	if not focused then self.popups.may_be_moving = false end
	self:schedule_position_check()
	if self.input_method then self.input_method:set_window_focused(focused) end
	push(self.queue, { discriminator = "focus", is_window_focused = focused })
end

-- Processes everything that has arrived, and returns whether other connections were served
-- meanwhile. When the focus moves between surfaces, the leave and the enter arrive together,
-- so only the focus at the end counts.
function Window:process_pending_events()
	local connection, served = self.connection, false
	while not connection.disconnect_reason do
		local got, also = connection:dispatch_events(0)
		served = served or also
		if not got then break end
	end
	if self.has_keyboard_focus and not self.keyboard_surface_id then self:set_keyboard_focus(false) end
	return served
end

-- A key press or release, which goes through the input method if there is one.
-- The key is interpreted with the modifiers at the time of the press, even if
-- they have changed when the input method answers.
function Window:process_key(code, time, pressed, is_repeat)
	local kb = self.keyboard_state
	self.last_key_time_ms = time
	if not kb then return end
	local mods = self.modifier_state
	-- X11's numbers, which keymaps have, are 8 more than the kernel's.
	local kernel_number = code - 8
	local function deliver()
		if not pressed then
			local name = self.pressed_key_names[code]
			self.pressed_key_names[code] = nil
			if name then push(self.queue, { discriminator = "key_up", key_name = name, time_ms = time, kernel_number = kernel_number }) end
			return
		end
		local now = self.modifier_state
		if mods ~= now and mods then set_modifiers(kb, mods) end
		local e = kb:process_key_press(code)
		if mods ~= now and now then set_modifiers(kb, now) end
		if e then
			if not is_repeat then self.pressed_key_names[code] = e.key_name or "" end
			self:push_key_event(e, time, is_repeat, kernel_number)
		elseif not is_repeat then
			local name = MODIFIER_NAMES[kb:get_keysym(code)] or ""
			self.pressed_key_names[code] = name
			push(self.queue, { discriminator = "modifier_or_dead_key", key_name = name, time_ms = time, kernel_number = kernel_number })
		end
	end
	local im = self.input_method
	if im then
		local key = { keysym = kb:get_keysym(code), keycode = code, real_modifier_mask = kb:get_real_modifier_mask(), is_release = not pressed,
			time_ms = time, is_repeat = is_repeat }
		--: is(key, input_methods.InputMethodKeyEvent)
		im:process_key_event(key, deliver)
	else
		deliver()
	end
end

function Window:push_key_event(e, time, is_repeat, kernel_number)
	--: is(e, keyboards.InterpretedKeyPress); is(kernel_number, Optional(Number))
	--: returns()
	push(self.queue, { discriminator = "key", key_name = e.key_name, text = e.text, time_ms = time, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed,
		is_super_pressed = e.is_super_pressed, is_repeat = is_repeat or nil, kernel_number = kernel_number })
end

-- Repeats the held key for every interval that has passed, but skips repeats that
-- are long overdue.
function Window:repeat_held_key(now)
	local held = self.held_key
	while held and now >= held.at do
		local interval = 1000 / self.repeat_rate_hz
		local time = floor(held.at + held.ahead) % 2 ^ 32
		held.at = max(held.at + interval, now - interval)
		self:process_key(held.code, time, true, true)
		held = self.held_key
	end
end

function Window:set_focused_text_field(state)
	--: is(state, Optional(Field))
	--: returns()
	local logical = nil
	--: is(logical, Optional(LogicalField))
	if state then
		local r, s, x, y = state.caret_rect, self.scale, 0, 0
		local popup = state.popup and self.popups:find_open_popup(state.popup)
		if popup then
			s = popup.scale
			x, y = popup:get_logical_position()
		end
		logical = { text = state.text, cursor_byte = state.cursor_byte, anchor_byte = state.anchor_byte, multiline = state.multiline,
			purpose = state.purpose, scale = s, caret_rect = { x = x + r.x / s, y = y + r.y / s, width = r.width / s, height = r.height / s } }
	end
	if self.seat and self.seat.text_input then return self.seat.text_input:set_state(logical) end
	self.focused_text_field = logical
	local im = self.input_method
	if logical and not im then
		local callbacks = {
			on_update = function(e)
				--: is(e, Update)
				push(self.queue, { discriminator = "ime", preedit = e.preedit, committed_text = e.committed_text, surrounding_deletion = e.surrounding_deletion })
			end,
			on_key_forwarded = function(keysym, mods, release)
				local e = not release and self.keyboard_state and self.keyboard_state:interpret_keysym(keysym, mods)
				if e then self:push_key_event(e, self.last_key_time_ms, false, nil) end
			end,
		}
		--: is(callbacks, Callbacks)
		im = self.system.input_method(callbacks)
		self.input_method = im
		im:set_window_focused(self.has_keyboard_focus or false)
	end
	self:update_input_method_state()
end

-- Our own input method expects positions relative to the surface that has the
-- keyboard focus.
function Window:update_input_method_state()
	local im, field = self.input_method, self.focused_text_field
	if not im then return end
	local on = self.keyboard_surface_id and self.popups:find_by_surface_id(self.keyboard_surface_id)
	if field and on then
		local x, y = on:get_logical_position()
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
		self.seat.selections:read_text(which, fn)
	else
		run_later(self.queue, function() fn(nil) end)
	end
end

function Window:set_data_source(which, offered)
	--: is(which, window_selections.SelectionName)
	--: is(offered, Offered)
	--: returns()
	if self.seat then self.seat.selections:set_data_source(which, offered, self.input_serial) end
end

function Window:clear_selection(selection_name)
	--: is(selection_name, window_selections.SelectionName)
	--: returns()
	if self.seat then self.seat.selections:set_data_source(selection_name, nil, self.input_serial) end
end

function Window:get_data_offer(which)
	--: is(which, window_selections.SelectionName)
	--: returns(Optional(Given))
	return self.seat and self.seat.selections:get_data_offer(which) or nil
end

function Window:start_drag(offered, icon, popup)
	--: is(offered, Offered)
	--: is(icon, Optional(Icon))
	--: is(popup, Optional(window_popups.Popup))
	--: returns(Boolean)
	local seat, serial = self.seat, self.button_serial
	if not seat or not serial or not self:get_pointer_target() then return false end
	local on = popup and self.popups:find_open_popup(popup)
	local old = self.drag_icon_surface
	if old then old:close() end
	self.drag_icon_surface = nil
	local along = icon and surfaces(self.surface_context, icon.width, icon.height, self.scale, true) or nil
	if along then along:update_device_size() end
	local keys = self:get_pressed_modifiers()
	if not seat.selections:start_drag(offered, serial, on and on.surface.id or self.surface.id, along and along.id, keys) then
		if along then along:close() end
		return false
	end
	self.drag_icon_surface = along
	if along and icon then along:present_frame(icon.display_list, {}) end
	return true
end

-- Running -------------------------------------------------------------------------

function Window:can_draw_frame() return self.is_configured and self.surface:can_draw_frame() end

function Window:present_frame(list, changed)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: returns()
	if self.is_configured then self.surface:present_frame(list, changed) end
end

-- Called after the first frame: removes the size limits that made it float.
function Window:remove_floating_size_limits()
	local held, toplevel = self.initial_min_size, self.toplevel_id
	if not held or not toplevel then return end
	self.initial_min_size = nil
	self.connection:send(toplevel, 7, u32(0) .. u32(0)) -- set_max_size
	self.connection:send(toplevel, 8, u32(held.width) .. u32(held.height)) -- set_min_size
	self.surface:commit()
end

-- The time when poll must return for the next key repeat or input method
-- timeout, or nil.
function Window:get_next_poll_deadline_ms()
	local at = self.held_key and self.held_key.at
	local im = self.input_method and self.input_method:get_answer_deadline_ms()
	if self.pointer_pass_through then at = math.min(at or self.next_pass_through_check_at_ms, self.next_pass_through_check_at_ms) end
	local place_at = self.next_position_check_at_ms
	if place_at then at = math.min(at or place_at, place_at) end
	local around_at = self.next_surroundings_request_at_ms
	if around_at then at = math.min(at or around_at, around_at) end
	local shaped_at = self.shaped_at
	if shaped_at then at = math.min(at or shaped_at, shaped_at) end
	local popups_at = self.popups:get_next_run_at_ms()
	if popups_at then at = math.min(at or popups_at, popups_at) end
	return at and im and math.min(at, im) or at or im
end

function Window:run_timers()
	local now = self.system.now_ms()
	self.popups:run_timers(now)
	self:repeat_held_key(now)
	if self.input_method then self.input_method:expire_unanswered_keys(now) end
	local place_at = self.next_position_check_at_ms
	if place_at and now >= place_at then self:check_position(nobody) end
	local around_at = self.next_surroundings_request_at_ms
	if around_at and now >= around_at then self:request_popup_surroundings() end
	local shaped_at, own = self.shaped_at, self.window_positioner
	if shaped_at and now >= shaped_at then
		self.shaped_at = nil
		if own then own.end_resizing() end
		self:schedule_position_check()
	end
	local through = self.pointer_pass_through
	if through and now >= self.next_pass_through_check_at_ms then
		self.next_pass_through_check_at_ms = now + PASS_THROUGH_CHECK_INTERVAL_MS
		through.update()
	end
end

function Window:poll(timeout_ms)
	local connection, now_ms, queue = self.connection, self.system.now_ms, self.queue
	local stop = timeout_ms >= 0 and now_ms() + timeout_ms or nil
	self:run_timers()
	while #queue.events == 0 and #queue.callbacks == 0 and not connection.disconnect_reason do
		local at, more = self:get_next_poll_deadline_ms(), self.surface:has_deferred_work()
		if more then at = now_ms() end
		if stop and (not at or stop < at) then at = stop end
		local _, served = connection:dispatch_events(at and max(0, ceil(at - now_ms())) or -1)
		if self.has_keyboard_focus and not self.keyboard_surface_id then served = self:process_pending_events() or served end
		self:run_timers()
		if more and not served then self.surface:run_deferred_work(now_ms) end
		if served or (stop and now_ms() >= stop) then break end
	end
	self:process_pending_events()
	if connection.disconnect_reason then
		self.disconnect_reason = connection.disconnect_reason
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
function Window:close_after_disconnect()
	--: returns(List(Event))
	self.popups:close_all(true)
	if self:get_pointer_target() then push(self.queue, { discriminator = "pointer_leave" }) end
	self.pointer_target = nil
	if self.touch_points then self.touch_points:cancel() end
	self.keyboard_surface_id = nil
	if self.has_keyboard_focus then self:set_keyboard_focus(false) end
	local events = self.queue.events
	self.queue.events = {}
	self:close()
	return events
end

function Window:close()
	if self.input_method then self.input_method:close() end
	self.input_method = nil
	self.popups:close_all(false)
	if self.drag_icon_surface then self.drag_icon_surface:close() end
	local connection, seat = self.connection, self.seat
	local chosen = seat and seat.selections
	-- A selection belongs to a client, which here is the connection of this window, so that has to stay open.
	local stays = chosen and chosen:is_owner() and not connection.disconnect_reason
	if stays then
		if self.background_blur then self.background_blur:release_surface() end
		self:leave_session()
		self:destroy_surface()
	else self.surface.frame_renderer:close() end
	local dmabuf = self.surface.context.dmabuf
	if dmabuf then dmabuf:close() end
	if stays and chosen then
		connection.owns_clipboard = chosen:owns_clipboard()
		connection:keep_open_while(function()
			connection.owns_clipboard = chosen:owns_clipboard()
			return chosen:is_owner()
		end)
	else connection:close() end
end
--: extends(Window, windows.Window)

return M
