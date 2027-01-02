-- Changes which controls are in one area, and their order. Whoever only shows the area doesn't get this.
local control_arrangement_stores = require("controls.control_arrangement_store")
local results = require("results")

local M = {}

local ControlArrangementEditor = {} --: is_interface(ControlArrangementEditor)
-- Puts the control directly before another one, or at the end if that is nil or isn't there. Adds the control if it isn't there yet.
function ControlArrangementEditor.place_user_interface_control(placed_control_id, following_control_id)
	--: is(placed_control_id, String); is(following_control_id, Optional(String))
	--: returns(True, Nil)
	--: returns(Nil, control_arrangement_stores.ControlArrangementWriteError)
end
function ControlArrangementEditor.remove_user_interface_control(removed_control_id)
	--: is(removed_control_id, String)
	--: returns(True, Nil)
	--: returns(Nil, control_arrangement_stores.ControlArrangementWriteError)
end
function ControlArrangementEditor.restore_default_user_interface_controls()
	--: returns(True, Nil)
	--: returns(Nil, control_arrangement_stores.ControlArrangementWriteError)
end

M.ControlArrangementEditor = ControlArrangementEditor
M.control_arrangement_editor_function_effects = {
	[ControlArrangementEditor.place_user_interface_control] = { is_safe_to_repeat = true },
	[ControlArrangementEditor.remove_user_interface_control] = { is_safe_to_repeat = true },
	[ControlArrangementEditor.restore_default_user_interface_controls] = { is_safe_to_repeat = true },
}
--: is(M.control_arrangement_editor_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
