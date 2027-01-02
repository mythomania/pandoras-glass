-- Supplies controls in order, such as those that a person has arranged or those used recently. A source can be constructed with others, for example to filter or join them.
local failures = require("failures")
local results = require("results")
local user_interface_controls = require("controls.user_interface_control")

local M = {}

-- control_source_state_id: differs from that of another snapshot if other controls are supplied, or in another order.
--: ControlSourceSnapshot = { control_source_state_id = String, supplied_user_interface_controls = List(user_interface_controls.UserInterfaceControl) }

local UserInterfaceControlSource = {} --: is_interface(UserInterfaceControlSource)
function UserInterfaceControlSource.read_control_source_snapshot()
	--: returns(ControlSourceSnapshot, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- Returns the new state's ID as soon as it differs from known_control_source_state_id, which can be at once.
function UserInterfaceControlSource.await_control_source_change(known_control_source_state_id)
	--: is(known_control_source_state_id, String)
	--: returns(String, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.UserInterfaceControlSource = UserInterfaceControlSource
M.user_interface_control_source_function_effects = {
	[UserInterfaceControlSource.read_control_source_snapshot] = { changes_nothing_observable = true },
	[UserInterfaceControlSource.await_control_source_change] = { changes_nothing_observable = true },
}
--: is(M.user_interface_control_source_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
