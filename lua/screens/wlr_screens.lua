-- Implements screens.screens for Wayland compositors with zwlr_output_manager_v1, such as Sway, Hyprland, river, niri and labwc.
--
-- zwlr_output_power_manager_v1 tells whether a screen is asleep, if the compositor has it. Only one program at a time can use it for a
-- screen, so subscribe_to_changes doesn't: it would keep every other program from turning screens off. Its screens have no is_asleep, and
-- neither have those of `list` that another program controls.
--
-- Each operation has its own connection. The serials of the arrangement are valid for all connections. The compositor tells that it can't
-- show an arrangement, but not why.
local net_streams = require("net.streams")
local output_transforms = require("screens.output_transforms")
local results = require("results")
local screens = require("screens.screens")
local wire_format = require("wayland.wire_format")

local M = {}

-- wlr-output-management-unstable-v1.xml
local OUTPUT_MANAGER, OUTPUT_MANAGER_VERSION = "zwlr_output_manager_v1", 4
-- wayland.xml. From version 4 on, an output has a name.
local OUTPUT, OUTPUT_VERSION, OUTPUT_NAME_EVENT = "wl_output", 4, 4
-- wlr-output-power-management-unstable-v1.xml
local POWER_MANAGER, GET_OUTPUT_POWER, SET_POWER_MODE = "zwlr_output_power_manager_v1", 0, 0
-- Object ids. The compositor wants new ones without gaps, so the first one after these is 4.
local DISPLAY_ID, REGISTRY_ID, GLOBALS_CALLBACK_ID = 1, 2, 3
-- Request opcodes of zwlr_output_manager_v1, zwlr_output_configuration_v1 and zwlr_output_configuration_head_v1.
local REQUESTS = {
	create_configuration = 0, enable_head = 0, disable_head = 1, apply = 2, test = 3,
	set_mode = 0, set_custom_mode = 1, set_position = 2, set_transform = 3, set_scale = 4,
}
-- Events of zwlr_output_configuration_v1.
local CONFIGURATION_EVENTS = { [0] = "succeeded", "failed", "cancelled" } --: is(CONFIGURATION_EVENTS, Map(Number, String))
local ANSWER_TIMEOUT_MS, RECONNECT_DELAY_MS = 10000, 2000
local UNKNOWN_MM = 0

--: OutputMode = { id = Number, width = Number, height = Number, refresh_rate_millihertz = Number }
-- current_mode_id: nil if no mode has been announced. transform: as in screens.output_transforms.
--: OutputHead = {
--:   id = Number, name = String, make = String, model = String, width_mm = Number, height_mm = Number, modes = List(OutputMode),
--:   is_output_enabled = Boolean, current_mode_id = Optional(Number), x = Number, y = Number, transform = Number, scale = Number,
--: }
-- global_name: the registry's number of the output. is_on: false while the screen is asleep, nil if unknown.
--: OutputPower = { id = Number, global_name = Number, output_name = String, is_on = Optional(Boolean) }
-- close: after it, no event handler is called.
-- create_protocol_object: returns the id of a new object. Its handler gets the opcode and the arguments of each event.
-- send_wayland_request: gets the object's id, the opcode and the encoded arguments.
--: ManagerConnection = {
--:   close = Function({}, {}), create_protocol_object = Function({ Function({ Number, String }, {}) }, { Number }),
--:   send_wayland_request = Function({ Number, Number, String }, {}), heads = List(OutputHead), output_powers = List(OutputPower),
--:   get_manager_id = Function({}, { Number }),
--: }
-- on_arrangement: gets the serial once everything is known, and again after each change.
-- on_ended: gets the error message, and whether the compositor refuses this or doesn't support it, so that trying again is useless.
--: OutputManagerListener = { on_arrangement = Function({ ManagerConnection, Number }, {}), on_ended = Function({ String, Boolean }, {}) }

local function open_connection(connector, uses_power_manager, connection_listener)
	--: is(connector, net_streams.Connector); is(uses_power_manager, Boolean); is(connection_listener, OutputManagerListener)
	--: returns(ManagerConnection)
	local received, link, is_closed, last_id = "", nil, false, GLOBALS_CALLBACK_ID --: is(link, Optional(net_streams.Link))
	local handlers = {} --: is(handlers, Map(Number, Function({ Number, String }, {})))
	local heads, output_powers = {}, {} --: is(heads, List(OutputHead)); is(output_powers, List(OutputPower))
	local manager_id, power_manager_id, serial = 0, 0, nil --: is(serial, Optional(Number))
	local cancel_opening = function() end --: is(cancel_opening, Function({}, {}))
	local function close()
		is_closed = true
		cancel_opening()
		local open_link = link
		if open_link then open_link:close() end
	end
	local function finish(error_message, is_refused)
		--: is(error_message, String); is(is_refused, Boolean)
		--: returns()
		if is_closed then return end
		close()
		connection_listener.on_ended(error_message, is_refused)
	end
	local function send_wayland_request(object_id, opcode, arguments)
		--: is(object_id, Number); is(opcode, Number); is(arguments, String)
		--: returns()
		local open_link = link
		if not open_link then return end
		open_link:send(wire_format.u32(object_id) .. wire_format.u32((8 + #arguments) * 65536 + opcode) .. arguments)
	end
	local function create_protocol_object(handler)
		--: is(handler, Function({ Number, String }, {}))
		--: returns(Number)
		last_id = last_id + 1
		handlers[last_id] = handler
		return last_id
	end
	local connection = {
		close = close, create_protocol_object = create_protocol_object, send_wayland_request = send_wayland_request, heads = heads, output_powers = output_powers,
		get_manager_id = function() return manager_id end,
	} --: is(connection, ManagerConnection)

	local function remove_head(id)
		--: is(id, Number)
		--: returns()
		handlers[id] = nil
		for index, head in ipairs(heads) do
			if head.id == id then
				table.remove(heads, index)
				return
			end
		end
	end
	local function add_mode(head, id)
		--: is(head, OutputHead); is(id, Number)
		--: returns()
		local mode = { id = id, width = 0, height = 0, refresh_rate_millihertz = 0 } --: is(mode, OutputMode)
		head.modes[#head.modes + 1] = mode
		handlers[id] = function(opcode, arguments)
			if opcode == 0 then mode.width, mode.height = wire_format.read_i32(arguments, 0), wire_format.read_i32(arguments, 4)
			elseif opcode == 1 then mode.refresh_rate_millihertz = wire_format.read_i32(arguments, 0)
			elseif opcode == 3 then
				handlers[id] = nil
				for index, other_mode in ipairs(head.modes) do
					if other_mode == mode then table.remove(head.modes, index) break end
				end
			end
		end
	end
	local function add_head(id)
		--: is(id, Number)
		--: returns()
		local head = {
			id = id, name = "", make = "", model = "", width_mm = UNKNOWN_MM, height_mm = UNKNOWN_MM, modes = {}, is_output_enabled = false,
			current_mode_id = nil, x = 0, y = 0, transform = 0, scale = 1,
		} --: is(head, OutputHead)
		heads[#heads + 1] = head
		handlers[id] = function(opcode, arguments)
			if opcode == 0 then head.name = wire_format.read_string(arguments, 0)
			elseif opcode == 2 then head.width_mm, head.height_mm = wire_format.read_i32(arguments, 0), wire_format.read_i32(arguments, 4)
			elseif opcode == 3 then add_mode(head, wire_format.read_u32(arguments, 0))
			elseif opcode == 4 then head.is_output_enabled = wire_format.read_i32(arguments, 0) ~= 0
			elseif opcode == 5 then head.current_mode_id = wire_format.read_u32(arguments, 0)
			elseif opcode == 6 then head.x, head.y = wire_format.read_i32(arguments, 0), wire_format.read_i32(arguments, 4)
			elseif opcode == 7 then head.transform = wire_format.read_i32(arguments, 0)
			elseif opcode == 8 then head.scale = wire_format.read_fixed(arguments, 0)
			elseif opcode == 9 then remove_head(id)
			elseif opcode == 10 then head.make = wire_format.read_string(arguments, 0)
			elseif opcode == 11 then head.model = wire_format.read_string(arguments, 0) end
		end
	end
	local function bind_global(global_name, interface, version, id)
		--: is(global_name, Number); is(interface, String); is(version, Number); is(id, Number)
		--: returns()
		local interface_and_version = wire_format.string(interface) .. wire_format.u32(version)
		send_wayland_request(REGISTRY_ID, 0, wire_format.u32(global_name) .. interface_and_version .. wire_format.u32(id))
	end
	local function handle_manager_event(opcode, arguments)
		--: is(opcode, Number); is(arguments, String)
		--: returns()
		if opcode == 0 then add_head(wire_format.read_u32(arguments, 0))
		elseif opcode == 1 then
			local new_serial = wire_format.read_u32(arguments, 0)
			serial = new_serial
			connection_listener.on_arrangement(connection, new_serial)
		elseif opcode == 2 then finish("the desktop doesn't tell any more", false) end
	end
	local function add_output_power(global_name)
		--: is(global_name, Number)
		--: returns()
		if power_manager_id == 0 then return end
		local output_power = { id = 0, global_name = global_name, output_name = "", is_on = nil } --: is(output_power, OutputPower)
		local output_id = create_protocol_object(function(opcode, arguments)
			if opcode == OUTPUT_NAME_EVENT then output_power.output_name = wire_format.read_string(arguments, 0) end
		end)
		bind_global(global_name, OUTPUT, OUTPUT_VERSION, output_id)
		output_power.id = create_protocol_object(function(opcode, arguments)
			if opcode == 0 then output_power.is_on = wire_format.read_u32(arguments, 0) ~= 0
			-- Another program controls it, or it's gone.
			elseif opcode == 1 then output_power.is_on = nil end
			local known_serial = serial
			if known_serial then connection_listener.on_arrangement(connection, known_serial) end
		end)
		send_wayland_request(power_manager_id, GET_OUTPUT_POWER, wire_format.u32(output_power.id) .. wire_format.u32(output_id))
		output_powers[#output_powers + 1] = output_power
	end

	handlers[DISPLAY_ID] = function(opcode, arguments)
		if opcode == 0 then finish((wire_format.read_string(arguments, 8)), true) end
	end
	-- The globals that the registry announces before GLOBALS_CALLBACK_ID is called.
	local has_all_globals, output_global_names, manager_version = false, {}, 0 --: is(output_global_names, List(Number))
	local manager_global_name, power_manager_global_name = nil, nil
	--: is(manager_global_name, Optional(Number)); is(power_manager_global_name, Optional(Number))
	handlers[REGISTRY_ID] = function(opcode, arguments)
		local global_name = wire_format.read_u32(arguments, 0)
		if opcode == 1 then
			for index, output_power in ipairs(output_powers) do
				if output_power.global_name == global_name then
					table.remove(output_powers, index)
					return
				end
			end
			return
		end
		local interface, version_offset = wire_format.read_string(arguments, 4)
		local version = wire_format.read_u32(arguments, version_offset)
		if interface == OUTPUT_MANAGER then manager_global_name, manager_version = global_name, math.min(OUTPUT_MANAGER_VERSION, version)
		elseif interface == POWER_MANAGER then power_manager_global_name = global_name
		elseif interface == OUTPUT and version >= OUTPUT_VERSION then
			if has_all_globals then add_output_power(global_name) else output_global_names[#output_global_names + 1] = global_name end
		end
	end

	local function handle_received(data)
		--: is(data, String)
		--: returns()
		received = received .. data
		while #received >= 8 and not is_closed do
			local object_id, size_and_opcode = wire_format.read_u32(received, 0), wire_format.read_u32(received, 4)
			local size = math.floor(size_and_opcode / 65536)
			if size < 8 then return finish("the desktop sends nonsense", true) end
			if #received < size then return end
			local arguments = received:sub(9, size)
			received = received:sub(size + 1)
			local handler = handlers[object_id]
			-- A handler raises an error if the arguments are too short.
			if handler and not pcall(function() handler(size_and_opcode % 65536, arguments) end) then
				return finish("the desktop sends nonsense", true)
			end
		end
	end
	cancel_opening = connector.open(function(stream, error_message)
		if not stream then return finish(error_message or "it can't be reached", false) end
		link = net_streams.create_link(stream, { on_data = handle_received, on_ended = function(reason)
			finish(reason == "closed" and "the desktop has ended" or reason, false)
		end, on_bytes_sent = nil })
		send_wayland_request(DISPLAY_ID, 1, wire_format.u32(REGISTRY_ID))
		handlers[GLOBALS_CALLBACK_ID] = function()
			handlers[GLOBALS_CALLBACK_ID] = nil
			local global_name = manager_global_name
			if not global_name then return finish("the desktop doesn't let programs arrange its screens", true) end
			has_all_globals = true
			-- The power manager is bound first, so that whether the screens are asleep is known once the arrangement is.
			local power_global_name = power_manager_global_name
			if power_global_name and uses_power_manager then
				power_manager_id = create_protocol_object(function() end)
				bind_global(power_global_name, POWER_MANAGER, 1, power_manager_id)
				for _, output_global_name in ipairs(output_global_names) do add_output_power(output_global_name) end
			end
			manager_id = create_protocol_object(handle_manager_event)
			bind_global(global_name, OUTPUT_MANAGER, manager_version, manager_id)
		end
		send_wayland_request(DISPLAY_ID, 0, wire_format.u32(GLOBALS_CALLBACK_ID))
	end)
	return connection
end

local function display_mode_from_output_mode(mode)
	--: is(mode, OutputMode)
	--: returns(screens.DisplayMode)
	return { width_pixels = mode.width, height_pixels = mode.height, refresh_rate_hertz = mode.refresh_rate_millihertz / 1000 }
end

local function format_model(head)
	--: is(head, OutputHead)
	--: returns(Optional(String))
	local make_and_model = (head.make .. " " .. head.model):gsub("^%s+", ""):gsub("%s+$", "")
	return make_and_model ~= "" and make_and_model or nil
end

-- connector: connects to the compositor's socket.
function M.create_screen_manager(event_loop, connector)
	--: is(event_loop, results.EventLoop); is(connector, net_streams.Connector)
	--: returns(screens.ScreenManager)
	-- The arrangement's serial as of which each screen was listed.
	local serials_by_screen = weak_map() --: is(serials_by_screen, Map(screens.Screen, Number))
	local function read_screens(connection, serial)
		--: is(connection, ManagerConnection); is(serial, Number)
		--: returns(List(screens.Screen))
		local listed_screens = {} --: is(listed_screens, List(screens.Screen))
		for _, head in ipairs(connection.heads) do
			local modes, configuration = {}, { discriminator = "off" }
			--: is(modes, List(screens.DisplayMode)); is(configuration, screens.ScreenConfiguration)
			for _, mode in ipairs(head.modes) do
				modes[#modes + 1] = display_mode_from_output_mode(mode)
				if head.is_output_enabled and mode.id == head.current_mode_id then
					local clockwise_rotation, is_mirrored = output_transforms.rotation_from_transform(head.transform)
					configuration = {
						discriminator = "on", mode = display_mode_from_output_mode(mode), x = head.x, y = head.y, scale = head.scale,
						clockwise_rotation = clockwise_rotation, is_mirrored = is_mirrored,
					}
				end
			end
			local is_asleep = nil --: is(is_asleep, Optional(Boolean))
			for _, output_power in ipairs(connection.output_powers) do
				if output_power.output_name == head.name and output_power.is_on ~= nil then is_asleep = head.is_output_enabled and not output_power.is_on end
			end
			local screen = {
				name = head.name, model = format_model(head), width_mm = head.width_mm > UNKNOWN_MM and head.width_mm or nil,
				height_mm = head.height_mm > UNKNOWN_MM and head.height_mm or nil, modes = modes, configuration = configuration, is_asleep = is_asleep,
			} --: is(screen, screens.Screen)
			serials_by_screen[screen] = serial
			listed_screens[#listed_screens + 1] = screen
		end
		return listed_screens
	end

	-- Opens a connection for one operation. on_arrangement(connection, serial, finish, mark_uncancelable) is called once everything is
	-- known and again after each change, until it calls finish. After mark_uncancelable, an interruption has the result "unclear", because
	-- the screens may have changed.
	local function run_on_connection(on_error, on_arrangement)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(on_arrangement, Function({ ManagerConnection, Number, Function({}, {}), Function({}, {}) }, {}))
		--: returns(results.Operation)
		local is_finished, is_uncancelable, connection = false, false, nil --: is(connection, Optional(ManagerConnection))
		local on_timeout = function() end
		local function finish()
			is_finished = true
			event_loop.schedule(on_timeout, nil)
			local open_connection_now = connection
			if open_connection_now then open_connection_now.close() end
		end
		local function interrupt(error_message)
			--: is(error_message, String)
			--: returns()
			if is_finished then return end
			finish()
			if is_uncancelable then return on_error({ discriminator = "unclear", error_message = error_message }) end
			on_error({ discriminator = "not now", error_message = error_message, retry_after_ms = nil })
		end
		on_timeout = function() interrupt("the desktop doesn't answer") end
		event_loop.schedule(on_timeout, event_loop.now_ms() + ANSWER_TIMEOUT_MS)
		connection = open_connection(connector, true, { on_arrangement = function(current_connection, serial)
			if is_finished then return end
			on_arrangement(current_connection, serial, finish, function() is_uncancelable = true end)
		end, on_ended = function(error_message, is_refused)
			if is_finished then return end
			if not is_refused then return interrupt(error_message) end
			finish()
			on_error(results.failed(error_message))
		end })
		return { cancel = function()
			if is_finished then return end
			finish()
			if is_uncancelable then return on_error({ discriminator = "unclear", error_message = "it was stopped on the way" }) end
			on_error({ discriminator = "stopped" })
		end }
	end

	local function send_configuration(placements, is_only_test, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(is_only_test, Boolean); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local is_sent = false
		return run_on_connection(callback, function(connection, serial, finish, mark_uncancelable)
			if is_sent then return end
			is_sent = true
			local placement_by_name = {} --: is(placement_by_name, Map(String, screens.ScreenPlacement))
			local function refuse(error_message)
				--: is(error_message, String)
				--: returns()
				finish()
				callback(results.failed(error_message))
			end
			for _, placement in ipairs(placements) do
				local screen_name, listed_serial = placement.screen.name, serials_by_screen[placement.screen]
				if not listed_serial then return refuse(screen_name .. " isn't a screen of this desktop") end
				if placement_by_name[screen_name] then return refuse(screen_name .. " is there twice") end
				if listed_serial ~= serial then
					finish()
					return callback({ discriminator = "not now", error_message = "the screens have changed since they were listed", retry_after_ms = nil })
				end
				placement_by_name[screen_name] = placement
			end
			local send_wayland_request = connection.send_wayland_request
			local configuration_id = connection.create_protocol_object(function(opcode)
				local event = CONFIGURATION_EVENTS[opcode]
				finish()
				if event == "succeeded" then return callback(results.success_without_value) end
				if event == "cancelled" then
					return callback({ discriminator = "not now", error_message = "the screens have changed meanwhile", retry_after_ms = nil })
				end
				callback(results.failed("the desktop can't show that"))
			end)
			send_wayland_request(connection.get_manager_id(), REQUESTS.create_configuration, wire_format.u32(configuration_id) .. wire_format.u32(serial))
			-- The protocol wants every head to be in it. An enabled head without further requests stays as it is.
			for _, head in ipairs(connection.heads) do
				local placement = placement_by_name[head.name]
				local new_configuration = placement and placement.configuration
				if new_configuration and new_configuration.discriminator == "off" or not new_configuration and not head.is_output_enabled then
					send_wayland_request(configuration_id, REQUESTS.disable_head, wire_format.u32(head.id))
				else
					local head_configuration_id = connection.create_protocol_object(function() end)
					send_wayland_request(configuration_id, REQUESTS.enable_head, wire_format.u32(head_configuration_id) .. wire_format.u32(head.id))
					if new_configuration and new_configuration.discriminator ~= "off" then
						local width, height = new_configuration.mode.width_pixels, new_configuration.mode.height_pixels
						local refresh_rate_millihertz = math.floor(new_configuration.mode.refresh_rate_hertz * 1000 + 0.5)
						local mode_id = nil --: is(mode_id, Optional(Number))
						for _, mode in ipairs(head.modes) do
							local has_same_size = mode.width == width and mode.height == height
							if has_same_size and mode.refresh_rate_millihertz == refresh_rate_millihertz then mode_id = mode.id end
						end
						if mode_id then send_wayland_request(head_configuration_id, REQUESTS.set_mode, wire_format.u32(mode_id))
						else
							local mode_arguments = wire_format.u32(width) .. wire_format.u32(height) .. wire_format.u32(refresh_rate_millihertz)
							send_wayland_request(head_configuration_id, REQUESTS.set_custom_mode, mode_arguments)
						end
						local position = wire_format.u32(new_configuration.x) .. wire_format.u32(new_configuration.y)
						local transform = output_transforms.transform_from_configuration(new_configuration)
						send_wayland_request(head_configuration_id, REQUESTS.set_position, position)
						send_wayland_request(head_configuration_id, REQUESTS.set_transform, wire_format.u32(transform))
						-- A fixed-point number with 8 bits after the point.
						send_wayland_request(head_configuration_id, REQUESTS.set_scale, wire_format.u32(math.floor(new_configuration.scale * 256 + 0.5)))
					end
				end
			end
			if not is_only_test then mark_uncancelable() end
			send_wayland_request(configuration_id, is_only_test and REQUESTS.test or REQUESTS.apply, "")
		end)
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(screens.Screen)))
		return run_on_connection(callback, function(connection, serial, finish)
			local listed_screens = read_screens(connection, serial)
			finish()
			callback(results.success(listed_screens))
		end)
	end, arrange = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(callback, results.ResultCallback(results.NoValue))
		return send_configuration(placements, false, callback)
	end, check_arrangement = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(callback, results.ResultCallback(results.NoValue))
		return send_configuration(placements, true, callback)
	end, set_asleep = function(is_asleep, callback)
		--: is(is_asleep, Boolean); is(callback, results.ResultCallback(results.NoValue))
		local is_sent = false
		return run_on_connection(callback, function(connection, _, finish, mark_uncancelable)
			local enabled_names = {} --: is(enabled_names, Set(String))
			for _, head in ipairs(connection.heads) do if head.is_output_enabled then enabled_names[head.name] = true end end
			local controllable_count, is_waiting = 0, false
			for _, output_power in ipairs(connection.output_powers) do
				if enabled_names[output_power.output_name] then
					controllable_count = controllable_count + 1
					if output_power.is_on == nil then
						finish()
						return callback(results.failed("another program decides whether " .. output_power.output_name .. " is asleep"))
					end
					if output_power.is_on == is_asleep then
						is_waiting = true
						if not is_sent then connection.send_wayland_request(output_power.id, SET_POWER_MODE, wire_format.u32(is_asleep and 0 or 1)) end
					end
				end
			end
			is_sent = true
			-- Whether the screens did it is known when this is called again.
			if is_waiting then return mark_uncancelable() end
			finish()
			if controllable_count == 0 then
				return callback(results.failed("the desktop doesn't let programs decide whether screens are asleep"))
			end
			callback(results.success_without_value)
		end)
	end, subscribe_to_changes = function(event_listener)
		--: is(event_listener, results.EventListener(List(screens.Screen)))
		local ordered_listener, is_canceled, connection = results.create_order_enforcing_listener(event_listener), false, nil
		--: is(connection, Optional(ManagerConnection))
		local connect = function() end
		connect = function()
			if is_canceled then return end
			local is_first = true
			connection = open_connection(connector, false, { on_arrangement = function(current_connection, serial)
				if is_first then ordered_listener.on_started({ can_have_missed_events = false }) end
				is_first = false
				ordered_listener.on_event(read_screens(current_connection, serial))
			end, on_ended = function(error_message)
				ordered_listener.on_interrupted(error_message)
				event_loop.schedule(connect, event_loop.now_ms() + RECONNECT_DELAY_MS)
			end })
		end
		event_loop.schedule(connect, event_loop.now_ms())
		return { cancel = function()
			is_canceled = true
			event_loop.schedule(connect, nil)
			local open_connection_now = connection
			if open_connection_now then open_connection_now.close() end
		end }
	end }
end

return M
