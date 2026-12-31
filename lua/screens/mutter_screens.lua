-- mutter_screens(tools, service) -> the screens.screens.Screens of GNOME, by its Mutter. service: "org.gnome.Mutter.DisplayConfig" on its bus
--
-- Mutter thinks of areas, each of which is shown by one screen or by several alike, and wants them to touch each other, to begin at 0, 0 and one of them to be the main one: that stays the
-- one it is or, if it's off then, becomes the first. What is arranged lasts until the desktop ends, as with other desktops: otherwise GNOME asks the person whether to keep it.
local bus_outcomes = require("services.bus_outcomes")
local made = require("dbus.made.org_gnome_Mutter_DisplayConfig")
local problems = require("dbus.call_errors")
local results = require("results")
local screens = require("screens.screens")
local services = require("dbus.service")
local turns = require("screens.output_transforms")
local values = require("dbus.variant_values")

local PATH = "/org/gnome/Mutter/DisplayConfig"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS, no_start = true }
--: is(OPTIONS, services.CallOptions)
-- ApplyMonitorsConfig's method.
local VERIFY, FOR_NOW = 0, 1
-- What a screen is told anew each time, and would otherwise lose.
local AWAKE, ASLEEP, INTERFACE = 0, 3, "org.gnome.Mutter.DisplayConfig"
local KEPT = { "color-mode", "rgb-range" }
-- Refreshes per second that differ by less are the same: they are fractions.
local SAME = 0.01

--: local State = made.GetCurrentStateAnswer
--: local Area = made.Struct_iidubaSssaDsvEE

local function plain(text)
	--: is(text, String)
	--: returns(Optional(String))
	return text ~= "" and text ~= "unknown" and text or nil
end

return function(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	--: returns(screens.ScreenManager)
	local object = service.object(PATH)
	-- As of which arrangement each was told.
	local marks = weak_map() --: is(marks, Map(screens.Screen, String))
	-- Mutter's own number changes with the screens that there are, but not with how they are arranged.
	local function mark_of(state)
		--: is(state, State)
		--: returns(String)
		local parts = { tostring(state.serial) }
		for _, area in ipairs(state.logical_monitors) do
			parts[#parts + 1] = ("%s %s %s %s"):format(area.item1, area.item2, area.item3, area.item4)
			for _, one in ipairs(area.item6) do parts[#parts + 1] = one.item1 end
		end
		for _, monitor in ipairs(state.monitors) do
			for _, mode in ipairs(monitor.item2) do
				local is_current = values.find_value(mode.item7, "is-current")
				if is_current and values.as_flag(is_current) then parts[#parts + 1] = mode.item1 end
			end
		end
		return table.concat(parts, "\n")
	end
	-- PowerSaveMode of org.gnome.Mutter.DisplayConfig.xml: 0 on, 1 standby, 2 suspend, 3 off, -1 where it can't be done. It holds for all screens.
	local function told_of(state, power)
		--: is(state, State)
		--: is(power, Optional(Number))
		--: returns(List(screens.Screen))
		local all = {} --: is(all, List(screens.Screen))
		local mark = mark_of(state)
		for _, monitor in ipairs(state.monitors) do
			local own, modes, current, shown = monitor.item1, {}, nil, nil
			--: is(modes, List(screens.DisplayMode))
			--: is(current, Optional(screens.DisplayMode))
			--: is(shown, Optional(screens.ScreenConfiguration))
			for _, one in ipairs(monitor.item2) do
				local mode = { width_pixels = one.item2, height_pixels = one.item3, refresh_rate_hertz = one.item4 } --: is(mode, screens.DisplayMode)
				modes[#modes + 1] = mode
				local is_current = values.find_value(one.item7, "is-current")
				if is_current and values.as_flag(is_current) then current = mode end
			end
			for _, area in ipairs(state.logical_monitors) do
				for _, one in ipairs(area.item6) do
					if one.item1 == own.item1 and current then
						local turned, is_mirrored = turns.rotation_from_transform(area.item4)
						shown = { mode = current, x = area.item1, y = area.item2, scale = area.item3, clockwise_rotation = turned, is_mirrored = is_mirrored }
					end
				end
			end
			local maker, model = plain(own.item2), plain(own.item3)
			local screen = { name = own.item1, model = maker and model and maker .. " " .. model or model or maker, width_mm = nil, height_mm = nil, modes = modes, configuration = shown, is_asleep = nil }
			--: is(screen, screens.Screen)
			if power and power >= 0 then screen.is_asleep = shown ~= nil and power > 0 end
			marks[screen] = mark
			all[#all + 1] = screen
		end
		return all
	end
	local function look(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ State }, {}))
		--: returns()
		bus_outcomes.ask(steps, false, function(done) return made.call.GetCurrentState(object, OPTIONS, done) end, fail, next_)
	end
	local function find_power(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Number }, {}))
		--: returns()
		bus_outcomes.ask(steps, false, function(done) return made.read.PowerSaveMode(object, OPTIONS, done) end, fail, next_)
	end
	local function look_at_all(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(screens.Screen) }, {}))
		--: returns()
		look(steps, fail, function(state) find_power(steps, fail, function(power) next_(told_of(state, power)) end) end)
	end

	local function configure(placements, method, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(method, Number)
		--: is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		look(steps, callback, function(state)
			local by_name = {} --: is(by_name, Map(String, screens.ScreenPlacement))
			for _, one in ipairs(placements) do
				local own = marks[one.screen]
				if not own then return callback(results.failed(one.screen.name .. " isn't a screen of this desktop")) end
				if by_name[one.screen.name] then return callback(results.failed(one.screen.name .. " is there twice")) end
				if own ~= mark_of(state) then return callback({ discriminator = "not now", error_message = "the screens have changed since they were listed", retry_after_ms = nil }) end
				by_name[one.screen.name] = one
			end
			local main = nil
			--: is(main, Optional(String))
			for _, area in ipairs(state.logical_monitors) do
				local first = area.item6[1]
				if area.item5 and first then main = first.item1 end
			end
			local areas, has_main = {}, false
			--: is(areas, List(Area))
			for i, now in ipairs(told_of(state, nil)) do
				local placement = by_name[now.name]
				local shown = now.configuration
				if placement then shown = placement.configuration end
				if shown then
					local mode_name, monitor, properties = nil, state.monitors[i], {}
					--: is(mode_name, Optional(String))
					--: is(properties, Map(String, values.Variant))
					if not monitor then return end
					for _, mode in ipairs(monitor.item2) do
						if mode.item2 == shown.mode.width_pixels and mode.item3 == shown.mode.height_pixels and math.abs(mode.item4 - shown.mode.refresh_rate_hertz) < SAME then mode_name = mode_name or mode.item1 end
					end
					if not mode_name then return callback(results.failed(now.name .. " can't show this size")) end
					for _, key in ipairs(KEPT) do properties[key] = monitor.item3[key] end
					local area
					--: is(area, Optional(Area))
					local number = turns.transform_from_configuration(shown)
					for _, one in ipairs(areas) do if one.item1 == shown.x and one.item2 == shown.y and one.item3 == shown.scale and one.item4 == number then area = one end end
					local is_new = not area
					if not area then
						area = { item1 = shown.x, item2 = shown.y, item3 = shown.scale, item4 = number, item5 = false, item6 = {} }
					end
					if now.name == main then area.item5, has_main = true, true end
					area.item6[#area.item6 + 1] = { item1 = now.name, item2 = mode_name, item3 = properties }
					if is_new then areas[#areas + 1] = area end
				end
			end
			local first = areas[1]
			if first and not has_main then first.item5 = true end
			bus_outcomes.ask(steps, method ~= VERIFY, function(done)
				return made.call.ApplyMonitorsConfig(object, state.serial, method, areas, {}, OPTIONS, done)
			end, callback, function() callback(results.success_without_value) end)
		end)
		return steps.operation
	end

	return { list = function(callback)
		--: is(callback, results.ResultCallback(List(screens.Screen)))
		local steps = results.create_operation_sequence()
		look_at_all(steps, callback, function(all) callback(results.success(all)) end)
		return steps.operation
	end, arrange = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(callback, results.ResultCallback(results.NoValue))
		return configure(placements, FOR_NOW, callback)
	end, check_arrangement = function(placements, callback)
		--: is(placements, List(screens.ScreenPlacement))
		--: is(callback, results.ResultCallback(results.NoValue))
		return configure(placements, VERIFY, callback)
	end, set_asleep = function(is_asleep, callback)
		--: is(is_asleep, Boolean)
		--: is(callback, results.ResultCallback(results.NoValue))
		local steps = results.create_operation_sequence()
		find_power(steps, callback, function(power)
			if power < 0 then return callback(results.failed("the desktop can't put these screens to sleep")) end
			if (power > 0) == is_asleep then return callback(results.success_without_value) end
			bus_outcomes.ask(steps, true, function(done) return made.write.PowerSaveMode(object, is_asleep and ASLEEP or AWAKE, OPTIONS, done) end, callback, function() callback(results.success_without_value) end)
		end)
		return steps.operation
	end, subscribe_to_changes = function(follower)
		--: is(follower, results.EventListener(List(screens.Screen)))
		local steady, steps = results.create_order_enforcing_listener(follower), nil
		--: is(steps, Optional(results.OperationSequence))
		local is_stopped, is_there = false, false
		-- Whatever is asked for later is newer, so what comes for an earlier one is left out.
		local asked = 0
		local function ask()
			if is_stopped or not is_there then return end
			asked = asked + 1
			local operation_sequence, mine = results.create_operation_sequence(), asked
			steps = operation_sequence
			look_at_all(operation_sequence, function(trouble)
				if mine ~= asked or is_stopped then return end
				steady.on_interrupted(trouble.discriminator == "stopped" and "stopped" or trouble.error_message)
			end, function(all)
				if mine ~= asked or is_stopped then return end
				steady.on_started({ can_have_missed_events = false })
				steady.on_event(all)
			end)
		end
		local stop_hearing = made.hear.MonitorsChanged(object, function(signal) if signal then ask() end end)
		local stop_hearing_of_power = object.subscribe_to_property_changes(INTERFACE, function(changed) if changed then ask() end end)
		local stop_looking = service.subscribe_to_availability(function(is, problem)
			is_there = is
			if is then return ask() end
			asked = asked + 1
			steady.on_interrupted(problem and problem.text or "the desktop has ended")
		end)
		return { cancel = function()
			is_stopped = true
			stop_hearing()
			stop_hearing_of_power()
			stop_looking()
			local operation_sequence = steps
			if operation_sequence then operation_sequence.operation.cancel() end
		end }
	end }
end
