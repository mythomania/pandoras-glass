-- Deletes what was recorded about the actions that a person has used.
local failures = require("failures")
local results = require("results")

local M = {}

local ActionUseHistoryEraser = {} --: is_interface(ActionUseHistoryEraser)
function ActionUseHistoryEraser.erase_action_use_history()
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.ActionUseHistoryEraser = ActionUseHistoryEraser
M.action_use_history_eraser_function_effects = { [ActionUseHistoryEraser.erase_action_use_history] = { is_safe_to_repeat = true } }
--: is(M.action_use_history_eraser_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
