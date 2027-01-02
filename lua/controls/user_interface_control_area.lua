-- Arranges the controls of the source that it was constructed with, for example in a row, in a menu or freely on a surface. It doesn't know which controls there are.
-- It leaves out IDs without a control, such as those of an action that an update removed.
-- An area decides what happens to controls that don't fit.
local elements = require("ui.elements")
local failures = require("failures")
local results = require("results")

local M = {}

local UserInterfaceControlArea = {} --: is_interface(UserInterfaceControlArea)
function UserInterfaceControlArea.create_control_area_element(available_area_width_px)
	--: is(available_area_width_px, Number)
	--: returns(elements.Element, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.UserInterfaceControlArea = UserInterfaceControlArea
M.user_interface_control_area_function_effects = {
	[UserInterfaceControlArea.create_control_area_element] = { changes_nothing_observable = true },
}
--: is(M.user_interface_control_area_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
