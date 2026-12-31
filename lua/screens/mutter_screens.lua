-- Implements screens.screens for GNOME with the D-Bus interface org.gnome.Mutter.DisplayConfig.
--
-- Mutter arranges logical monitors, each of which is shown by one or more screens. They have to touch each other and start at 0, 0, and one
-- of them has to be the primary one: the current one stays it, or the first one becomes it if the current one is turned off.
local results_from_bus_calls = require("services.results_from_bus_calls")
local call_errors = require("dbus.call_errors")
local dbus_service = require("dbus.service")
local display_config = require("dbus.made.org_gnome_Mutter_DisplayConfig")
local output_transforms = require("screens.output_transforms")
local results = require("results")
local screens = require("screens.screens")
local variant_values = require("dbus.variant_values")

local M = {}

local INTERFACE, OBJECT_PATH = "org.gnome.Mutter.DisplayConfig", "/org/gnome/Mutter/DisplayConfig"
local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS, no_start = true } --: is(CALL_OPTIONS, dbus_service.CallOptions)
-- Methods of ApplyMonitorsConfig. With the persistent one, GNOME would ask the user whether to keep the arrangement.
local VERIFY, TEMPORARY = 0, 1
-- Values of PowerSaveMode, which holds for all screens. Below 0: not supported.
local POWER_ON, POWER_OFF = 0, 3
-- Properties of a monitor that ApplyMonitorsConfig resets if they aren't passed.
local KEPT_PROPERTIES = { "color-mode", "rgb-range" }
-- Refresh rates are fractions, so they are the same if they differ by less than this.
local REFRESH_RATE_TOLERANCE_HERTZ = 0.01

--: local DisplayState = display_config.GetCurrentStateAnswer
--: local LogicalMonitor = display_config.Struct_iidubaSssaDsvEE

local function known_text(text)
	--: is(text, String)
	--: returns(Optional(String))
	return text ~= "" and text ~= "unknown" and text or nil
end

-- Returns a text that changes whenever the screens or their arrangement change. Mutter's serial changes only with the screens.
local function get_arrangement_version(state)
	--: is(state, DisplayState)
	--: returns(String)
	local parts = { tostring(state.serial) }
	for _, logical_monitor in ipairs(state.logical_monitors) do
		parts[#parts + 1] = ("%s %s %s %s"):format(logical_monitor.item1, logical_monitor.item2, logical_monitor.item3, logical_monitor.item4)
		for _, monitor_names in ipairs(logical_monitor.item6) do parts[#parts + 1] = monitor_names.item1 end
	end
	for _, monitor in ipairs(state.monitors) do
		for _, mode in ipairs(monitor.item2) do
			local is_current = variant_values.find_value(mode.item7, "is-current")
			if is_current and variant_values.as_flag(is_current) then parts[#parts + 1] = mode.item1 end
		end
	end
	return table.concat(parts, "\n")
end

-- service: org.gnome.Mutter.DisplayConfig on the session bus.
function M.create_screen_manager(service)
	--: is(service, dbus_service.Service)
	--: returns(screens.ScreenManager)
	local object = service.object(OBJECT_PATH)
	-- The arrangement version as of which each screen was listed.
	local versions_by_screen = weak_map() --: is(versions_by_screen, Map(screens.Screen, String))

	-- power_mode: nil if it isn't known.
	local function read_screens(state, power_mode)
		--: is(state, DisplayState); is(power_mode, Optional(Number))
		--: returns(List(screens.Screen))
		local listed_screens = {} --: is(listed_screens, List(screens.Screen))
		local version = get_arrangement_version(state)
		for _, monitor in ipairs(state.monitors) do
			local monitor_names = monitor.item1
			local modes, current_mode = {}, nil --: is(modes, List(screens.DisplayMode)); is(current_mode, Optional(screens.DisplayMode))
			for _, monitor_mode in ipairs(monitor.item2) do
				local mode = { width_pixels = monitor_mode.item2, height_pixels = monitor_mode.item3, refresh_rate_hertz = monitor_mode.item4 }
				--: is(mode, screens.DisplayMode)
				modes[#modes + 1] = mode
				local is_current = variant_values.find_value(monitor_mode.item7, "is-current")
				if is_current and variant_values.as_flag(is_current) then current_mode = mode end
			end
			local configuration = { discriminator = "off" } --: is(configuration, screens.ScreenConfiguration)
			for _, logical_monitor in ipairs(state.logical_monitors) do
				for _, shown_monitor_names in ipairs(logical_monitor.item6) do
					if shown_monitor_names.item1 == monitor_names.item1 and current_mode then
						local clockwise_rotation, is_mirrored = output_transforms.rotation_from_transform(logical_monitor.item4)
						configuration = {
							discriminator = "on", mode = current_mode, x = logical_monitor.item1, y = logical_monitor.item2, scale = logical_monitor.item3,
							clockwise_rotation = clockwise_rotation, is_mirrored = is_mirrored,
						}
					end
				end
			end
			local manufacturer, product = known_text(monitor_names.item2), known_text(monitor_names.item3)
			local is_asleep = nil --: is(is_asleep, Optional(Boolean))
			if power_mode and power_mode >= 0 then is_asleep = configuration.discriminator ~= "off" and power_mode > POWER_ON end
			local screen = {
				name = monitor_names.item1, model = manufacturer and product and manufacturer .. " " .. product or product or manufacturer,
				width_mm = nil, height_mm = nil, modes = modes, configuration = configuration, is_asleep = is_asleep,
			} --: is(screen, screens.Screen)
			versions_by_screen[screen] = version
			listed_screens[#listed_screens + 1] = screen
		end
		return listed_screens
	end

	local function read_state(steps, on_error, on_state)
		--: is(steps, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {}))
		--: is(on_state, Function({ DisplayState }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done)
			return display_config.call.GetCurrentState(object, CALL_OPTIONS, done)
		end, on_error, on_state)
	end
	local function read_power_mode(steps, on_error, on_power_mode)
		--: is(steps, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {}))
		--: is(on_power_mode, Function({ Number }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done)
			return display_config.read.PowerSaveMode(object, CALL_OPTIONS, done)
		end, on_error, on_power_mode)
	end
	local function list_screens(steps, on_error, on_screens)
		--: is(steps, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {}))
		--: is(on_screens, Function({ List(screens.Screen) }, {}))
		--: returns()
		read_state(steps, on_error, function(state)
			read_power_mode(steps, on_error, function(power_mode) on_screens(read_screens(state, power_mode)) end)
		end)
	end

	local function apply_placements(placements, method, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(method, Number); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		read_state(steps, callback, function(state)
			local placement_by_name = {} --: is(placement_by_name, Map(String, screens.ScreenPlacement))
			for _, placement in ipairs(placements) do
				local screen_name, version = placement.screen.name, versions_by_screen[placement.screen]
				if not version then return callback(results.failed(screen_name .. " isn't a screen of this desktop")) end
				if placement_by_name[screen_name] then return callback(results.failed(screen_name .. " is there twice")) end
				if version ~= get_arrangement_version(state) then
					return callback({ discriminator = "not now", error_message = "the screens have changed since they were listed", retry_after_ms = nil })
				end
				placement_by_name[screen_name] = placement
			end
			local primary_name = nil --: is(primary_name, Optional(String))
			for _, logical_monitor in ipairs(state.logical_monitors) do
				local first_monitor_names = logical_monitor.item6[1]
				if logical_monitor.item5 and first_monitor_names then primary_name = first_monitor_names.item1 end
			end
			local new_logical_monitors, has_primary = {}, false --: is(new_logical_monitors, List(LogicalMonitor))
			for index, screen in ipairs(read_screens(state, nil)) do
				local placement, monitor = placement_by_name[screen.name], state.monitors[index]
				local configuration = screen.configuration
				if placement then configuration = placement.configuration end
				-- Mutter turns off a monitor that no logical monitor has.
				local shown_configuration = configuration.discriminator ~= "off" and configuration or nil
				if monitor and shown_configuration then
					local mode_name, properties = nil, {} --: is(mode_name, Optional(String)); is(properties, Map(String, variant_values.Variant))
					local mode = shown_configuration.mode
					for _, monitor_mode in ipairs(monitor.item2) do
						local has_same_size = monitor_mode.item2 == mode.width_pixels and monitor_mode.item3 == mode.height_pixels
						if has_same_size and math.abs(monitor_mode.item4 - mode.refresh_rate_hertz) < REFRESH_RATE_TOLERANCE_HERTZ then
							mode_name = mode_name or monitor_mode.item1
						end
					end
					if not mode_name then return callback(results.failed(screen.name .. " can't show this size")) end
					for _, key in ipairs(KEPT_PROPERTIES) do properties[key] = monitor.item3[key] end
					local transform = output_transforms.transform_from_configuration(shown_configuration)
					local logical_monitor = nil --: is(logical_monitor, Optional(LogicalMonitor))
					for _, other in ipairs(new_logical_monitors) do
						local is_same_place = other.item1 == shown_configuration.x and other.item2 == shown_configuration.y
						if is_same_place and other.item3 == shown_configuration.scale and other.item4 == transform then logical_monitor = other end
					end
					local shown_monitor = { item1 = screen.name, item2 = mode_name, item3 = properties }
					--: is(shown_monitor, display_config.Struct_ssaDsvE)
					local is_primary = screen.name == primary_name
					has_primary = has_primary or is_primary
					if logical_monitor then
						logical_monitor.item5 = logical_monitor.item5 or is_primary
						logical_monitor.item6[#logical_monitor.item6 + 1] = shown_monitor
					else
						new_logical_monitors[#new_logical_monitors + 1] = {
							item1 = shown_configuration.x, item2 = shown_configuration.y, item3 = shown_configuration.scale, item4 = transform, item5 = is_primary,
							item6 = { shown_monitor },
						}
					end
				end
			end
			local first_logical_monitor = new_logical_monitors[1]
			if first_logical_monitor and not has_primary then first_logical_monitor.item5 = true end
			results_from_bus_calls.run_call(steps, method ~= VERIFY, function(done)
				return display_config.call.ApplyMonitorsConfig(object, state.serial, method, new_logical_monitors, {}, CALL_OPTIONS, done)
			end, callback, function() callback(results.success_without_value) end)
		end)
		return steps.operation
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(screens.Screen)))
		local steps = results.create_operation_sequence()
		list_screens(steps, callback, function(listed_screens) callback(results.success(listed_screens)) end)
		return steps.operation
	end, arrange = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(callback, results.ResultCallback(results.NoValue))
		return apply_placements(placements, TEMPORARY, callback)
	end, check_arrangement = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement)); is(callback, results.ResultCallback(results.NoValue))
		return apply_placements(placements, VERIFY, callback)
	end, set_asleep = function(is_asleep, callback)
		--: is(is_asleep, Boolean); is(callback, results.ResultCallback(results.NoValue))
		local steps = results.create_operation_sequence()
		read_power_mode(steps, callback, function(power_mode)
			if power_mode < 0 then return callback(results.failed("the desktop can't put these screens to sleep")) end
			if (power_mode > POWER_ON) == is_asleep then return callback(results.success_without_value) end
			results_from_bus_calls.run_call(steps, true, function(done)
				return display_config.write.PowerSaveMode(object, is_asleep and POWER_OFF or POWER_ON, CALL_OPTIONS, done)
			end, callback, function() callback(results.success_without_value) end)
		end)
		return steps.operation
	end, subscribe_to_changes = function(event_listener)
		--: is(event_listener, results.EventListener(List(screens.Screen)))
		local ordered_listener, current_steps = results.create_order_enforcing_listener(event_listener), nil
		--: is(current_steps, Optional(results.OperationSequence))
		local is_canceled, is_available = false, false
		-- The result of an earlier request is ignored, because a later one gives newer data.
		local last_request_number = 0
		local function request_screens()
			if is_canceled or not is_available then return end
			last_request_number = last_request_number + 1
			local steps, request_number = results.create_operation_sequence(), last_request_number
			current_steps = steps
			list_screens(steps, function(error_result)
				if request_number ~= last_request_number or is_canceled then return end
				ordered_listener.on_interrupted(error_result.discriminator == "stopped" and "stopped" or error_result.error_message)
			end, function(listed_screens)
				if request_number ~= last_request_number or is_canceled then return end
				ordered_listener.on_started({ can_have_missed_events = false })
				ordered_listener.on_event(listed_screens)
			end)
		end
		local unsubscribe_from_monitors = display_config.hear.MonitorsChanged(object, function(signal) if signal then request_screens() end end)
		local unsubscribe_from_properties = object.subscribe_to_property_changes(INTERFACE, function(changes)
			if changes then request_screens() end
		end)
		local unsubscribe_from_availability = service.subscribe_to_availability(function(is_available_now, problem)
			is_available = is_available_now
			if is_available_now then return request_screens() end
			last_request_number = last_request_number + 1
			ordered_listener.on_interrupted(problem and problem.text or "the desktop has ended")
		end)
		return { cancel = function()
			is_canceled = true
			unsubscribe_from_monitors()
			unsubscribe_from_properties()
			unsubscribe_from_availability()
			local steps = current_steps
			if steps then steps.operation.cancel() end
		end }
	end }
end

return M
