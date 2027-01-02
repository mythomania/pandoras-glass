-- Something that a person operates, such as a button or a slider. What it does is an action that it was constructed with, so a slider can replace a button for the same action.
local elements = require("ui.elements")
local failures = require("failures")
local results = require("results")

local M = {}

local UserInterfaceControl = {} --: is_interface(UserInterfaceControl)
-- Stays the same after restarts and updates, so that it can be stored.
UserInterfaceControl.user_interface_control_id = {} --: is_interface_field(UserInterfaceControl.user_interface_control_id, String)
UserInterfaceControl.user_interface_control_label = {} --: is_interface_field(UserInterfaceControl.user_interface_control_label, String)
-- A control that can't be used at the moment is grayed out, and keeps its place.
function UserInterfaceControl.create_user_interface_control_element()
	--: returns(elements.Element, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.UserInterfaceControl = UserInterfaceControl
M.user_interface_control_function_effects = {
	[UserInterfaceControl.create_user_interface_control_element] = { changes_nothing_observable = true },
}
--: is(M.user_interface_control_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
