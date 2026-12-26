-- upower(tools, service) -> the power.power_supply.PowerSupply that UPower tells. service: "org.freedesktop.UPower" on the system bus
--
-- UPower also tells the batteries of other devices, such as a mouse; those aren't the computer's.
local bus_outcomes = require("services.bus_outcomes")
local device_made = require("dbus.made.org_freedesktop_UPower_Device")
local looked_again = require("services.looked_again")
local results = require("results")
local services = require("dbus.service")
local supplies = require("power.power_supply")
local upower_made = require("dbus.made.org_freedesktop_UPower")

local PATH = "/org/freedesktop/UPower"
local OPTIONS = { within = bus_outcomes.WITHIN_MS }
--: is(OPTIONS, services.Options)
-- UpDeviceKind and UpDeviceState, libupower-glib/up-types.h
local LINE, BATTERY = 1, 2
local STATES = { "charging", "discharging", "discharging", "full", "neither", "neither" }
--: is(STATES, List(supplies.Charging))
local function seconds(whole)
	--: is(whole, Optional(OneOf(Number, String)))
	local number = whole and tonumber(whole) or 0
	return number > 0 and number or nil
end

local function tell(is_plugged_in, batteries, told)
	--: is(is_plugged_in, Optional(Boolean))
	--: is(batteries, List(supplies.Battery))
	--: is(told, results.Told(supplies.PowerState))
	local state = { is_plugged_in = is_plugged_in, batteries = batteries } --: is(state, supplies.PowerState)
	return told(results.done(state))
end

return function(tools, service)
	--: is(tools, results.Tools)
	--: is(service, services.Service)
	local object = service.object(PATH)

	local function find_state(told)
		--: is(told, results.Told(supplies.PowerState))
		local steps = results.steps()
		bus_outcomes.ask(steps, false, function(done) return upower_made.call.EnumerateDevices(object, OPTIONS, done) end, told, function(answer)
			local left, batteries, is_plugged_in = answer.devices, {}, nil
			--: is(batteries, List(supplies.Battery)); is(is_plugged_in, Optional(Boolean))
			local function next_one()
				local path = table.remove(left, 1)
				if not path then return tell(is_plugged_in, batteries, told) end
				local device = service.object(path)
				local stopping = { stop = function() end }
				bus_outcomes.ask(steps, false, function(done)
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
						batteries[#batteries + 1] = { name = all.Model and all.Model ~= "" and all.Model or all.NativePath or path, charge = (all.Percentage or 0) / 100, now = now,
							health = health and health > 0 and health / 100 or nil, seconds_left = seconds(now == "charging" and all.TimeToFull or now == "discharging" and all.TimeToEmpty or nil) }
					end
					next_one()
				end)
			end
			--: is_function(next_one, {}, {})
			next_one()
		end)
		return steps.running
	end
	--: is_function(find_state, { results.Told(supplies.PowerState) }, { results.Running })

	return { find_state = find_state, follow = function(follower)
		return looked_again.follow(tools, find_state, function(changed)
			local stops = { upower_made.hear.DeviceAdded(object, function() changed() end), upower_made.hear.DeviceRemoved(object, function() changed() end),
				(object.hear_below("org.freedesktop.DBus.Properties", "PropertiesChanged", function() changed() end)), (object.there(function() changed() end)) }
			return function() for _, stop in ipairs(stops) do stop() end end
		end, supplies.written, follower)
	end }
end
