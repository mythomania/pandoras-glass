-- upower(tools, service) -> the power.power_supply.PowerSupply that UPower tells. service: "org.freedesktop.UPower" on the system bus
--
-- UPower also tells the batteries of other devices, such as a mouse; those aren't the computer's.
local results_from_bus_calls = require("services.results_from_bus_calls")
local device_made = require("dbus.made.org_freedesktop_UPower_Device")
local state_subscriptions = require("services.state_subscriptions")
local results = require("results")
local services = require("dbus.service")
local supplies = require("power.power_supply")
local upower_made = require("dbus.made.org_freedesktop_UPower")

local PATH = "/org/freedesktop/UPower"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS }
--: is(OPTIONS, services.CallOptions)
-- UpDeviceKind and UpDeviceState, libupower-glib/up-types.h
local LINE, BATTERY = 1, 2
local STATES = { "charging", "discharging", "discharging", "full", "neither", "neither" }
--: is(STATES, List(supplies.Charging))
local function seconds(whole)
	--: is(whole, Optional(OneOf(Number, String)))
	--: returns(Optional(Number))
	local number = whole and tonumber(whole) or 0
	return number > 0 and number or nil
end

local function tell(is_plugged_in, batteries, told)
	--: is(is_plugged_in, Optional(Boolean))
	--: is(batteries, List(supplies.Battery))
	--: is(told, results.ResultCallback(supplies.PowerState))
	--: returns()
	local state = { is_plugged_in = is_plugged_in, batteries = batteries } --: is(state, supplies.PowerState)
	return told(results.success(state))
end

return function(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local object = service.object(PATH)

	local function find_state(told)
		--: is(told, results.ResultCallback(supplies.PowerState))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		results_from_bus_calls.run_call(steps, false, function(done) return upower_made.call.EnumerateDevices(object, OPTIONS, done) end, told, function(answer)
			local left, batteries, is_plugged_in = answer.devices, {}, nil
			--: is(batteries, List(supplies.Battery)); is(is_plugged_in, Optional(Boolean))
			local function next_one()
				--: returns()
				local path = table.remove(left, 1)
				if not path then return tell(is_plugged_in, batteries, told) end
				local device = service.object(path)
				local stopping = { stop = function() end }
				results_from_bus_calls.run_call(steps, false, function(done)
					local own = device_made.follow(device, OPTIONS, function(all, problem)
						stopping.stop()
						done(all, problem)
					end)
					stopping.stop = own.stop
					return own.stop
				end, told, function(all)
					if all.PowerSupply and all.Type == LINE then is_plugged_in = is_plugged_in or all.Online == true
					elseif all.PowerSupply and all.Type == BATTERY and all.IsPresent ~= false then
						local now, health = STATES[all.State or 0] or "unknown", all.Capacity
						batteries[#batteries + 1] = { name = all.Model and all.Model ~= "" and all.Model or all.NativePath or path, charge = (all.Percentage or 0) / 100, charging_state = now,
							health = health and health > 0 and health / 100 or nil, seconds_left = seconds(now == "charging" and all.TimeToFull or now == "discharging" and all.TimeToEmpty or nil) }
					end
					next_one()
				end)
			end
			next_one()
		end)
		return steps.operation
	end

	return { find_state = find_state, follow = function(follower)
		return state_subscriptions.subscribe_to_state(tools, find_state, function(changed)
			local stops = { upower_made.hear.DeviceAdded(object, function() changed() end), upower_made.hear.DeviceRemoved(object, function() changed() end),
				(object.subscribe_to_subtree_signals("org.freedesktop.DBus.Properties", "PropertiesChanged", function() changed() end)), (object.subscribe_to_availability(function() changed() end)) }
			return function() for _, stop in ipairs(stops) do stop() end end
		end, supplies.comparison_key_from_state, follower)
	end }
end
