-- Where the power comes from, and how much is left.
--
--   PowerSupply:
--     find_state(told). follow(follower): each new state. nil if it can only be looked at again
--   PowerState: is_plugged_in: nil if nobody knows. batteries: of the computer itself; none in one without
--   Battery: charge: from 0 to 1. health: how much it holds of what it held when it was new, nil if nobody knows. seconds_left: until it's empty or, while it's charging, full, if it
--     goes on like now; nil if nobody knows
--
--   power_supply.written(state) -> a text that is the same if nothing changed that a person could see. For impls
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Charging = OneOf("charging", "discharging", "full", "neither", "unknown")
--: Battery = { name = String, charge = Number, charging_state = Charging, health = Optional(Number), seconds_left = Optional(Number) }
--: PowerState = { is_plugged_in = Optional(Boolean), batteries = List(Battery) }
local PowerSupply = {} --: is_interface(PowerSupply)
function PowerSupply.find_state(on_power_supply_find_state_result)
	--: is(on_power_supply_find_state_result, results.ResultCallback(PowerState))
	--: returns(Running)
end
PowerSupply.follow = {} --: is_interface_field(PowerSupply.follow, Optional(Function({ results.EventListener(PowerState) }, { Running })))

function M.comparison_key_from_state(state)
	--: is(state, PowerState)
	--: returns(String)
	local all = { tostring(state.is_plugged_in) } --: is(all, List(String))
	for _, one in ipairs(state.batteries) do all[#all + 1] = ("%s %.3f %s %d"):format(one.name, one.charge, one.charging_state, math.floor((one.seconds_left or 0) / 60)) end
	return table.concat(all, "; ")
end

M.PowerSupply = PowerSupply
M.power_supply_interface_function_effects = {
	[PowerSupply.find_state] = { changes_nothing_observable = true },
	[PowerSupply.follow] = { changes_nothing_observable = true },
}
--: is(M.power_supply_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
