-- kernel_supply.supply(tools, look, listen) -> the power.power_supply.PowerSupply that the kernel tells, in /sys/class/power_supply.
--
--   look(told): each supply that the kernel has: the name of its directory, and its files by their names: texts, and numbers in volts, watt hours and so on. listen(changed) ->
--     stop: changed() when the kernel says that something about one changed. They are read_power_supplies and subscribe_to_changes of linux.power_supplies
local state_subscriptions = require("services.state_subscriptions")
local results = require("results")
local supplies = require("power.power_supply")

--: KernelPowerSupply = { name = String, texts = Map(String, String), numbers = Map(String, Number) }

-- Documentation/ABI/testing/sysfs-class-power: "status"
local STATES = { Charging = "charging", Discharging = "discharging", Full = "full", ["Not charging"] = "neither" }
--: is(STATES, Map(String, supplies.Charging))
local HOUR = 3600

local function battery_of(supply)
	--: is(supply, KernelPowerSupply)
	--: returns(supplies.Battery)
	local numbers, texts = supply.numbers, supply.texts
	-- A battery is measured in energy or in charge, by what its chip knows; for shares and times it makes no difference.
	local now = numbers.energy_now or numbers.charge_now
	local full, designed = numbers.energy_full or numbers.charge_full, numbers.energy_full_design or numbers.charge_full_design
	local flow = numbers.energy_now and numbers.power_now or numbers.current_now
	local state, charge, left = STATES[texts.status or ""] or "unknown", numbers.capacity and numbers.capacity / 100 or now and full and full > 0 and now / full, nil
	if state == "discharging" then left = numbers.time_to_empty_now or now and flow and flow ~= 0 and now / math.abs(flow) * HOUR
	elseif state == "charging" then left = numbers.time_to_full_now or now and full and flow and flow ~= 0 and (full - now) / math.abs(flow) * HOUR end
	return { name = texts.model_name and texts.model_name ~= "" and texts.model_name or supply.name, charge = charge or 0, charging_state = state, health = full and designed and designed > 0 and full / designed or nil,
		seconds_left = left and left > 0 and left or nil }
end

local function tell(is_plugged_in, batteries, told)
	--: is(is_plugged_in, Optional(Boolean))
	--: is(batteries, List(supplies.Battery))
	--: is(told, results.ResultCallback(supplies.PowerState))
	--: returns()
	local state = { is_plugged_in = is_plugged_in, batteries = batteries } --: is(state, supplies.PowerState)
	return told(results.success(state))
end

local M = {}

function M.supply(tools, look, listen)
	--: is(tools, results.EventLoop)
	--: is(look, Function({ results.ResultCallback(List(KernelPowerSupply)) }, { results.Operation }))
	--: is(listen, Function({ Function({}, {}) }, { Function({}, {}) }))
	--: returns(supplies.PowerSupply)
	local function find_state(told)
		--: is(told, results.ResultCallback(supplies.PowerState))
		--: returns(results.Operation)
		return look(function(found)
			--: is(found, results.Result(List(KernelPowerSupply)))
			if found.discriminator ~= "done" then return told(found) end
			local batteries, is_plugged_in = {}, nil
			--: is(batteries, List(supplies.Battery)); is(is_plugged_in, Optional(Boolean))
			for _, supply in ipairs(found.value) do
				local type_ = supply.texts.type
				-- "Device": of a mouse or the like.
				if supply.texts.scope ~= "Device" then
					if type_ == "Battery" then
						if supply.numbers.present ~= 0 then batteries[#batteries + 1] = battery_of(supply) end
					elseif supply.numbers.online then is_plugged_in = is_plugged_in or supply.numbers.online ~= 0 end
				end
			end
			tell(is_plugged_in, batteries, told)
		end)
	end
	local own = { find_state = find_state, follow = function(follower) return state_subscriptions.subscribe_to_state(tools, find_state, listen, supplies.comparison_key_from_state, follower) end } --: is(own, supplies.PowerSupply)
	return own
end

return M
