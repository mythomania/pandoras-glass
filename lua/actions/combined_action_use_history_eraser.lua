-- One ActionUseHistoryEraser that has several erase theirs.
local action_use_history_erasers = require("actions.action_use_history_eraser")
local failures = require("failures")

local M = {}

-- report_action_use_history_erased(): called after all of them have erased.
--: CombinedActionUseHistoryEraserDependencies = { action_use_history_erasers = List(action_use_history_erasers.ActionUseHistoryEraser), report_action_use_history_erased = Function({}, {}) }
--: is_data_type(CombinedActionUseHistoryEraserDependencies)

function M.create_combined_action_use_history_eraser(dependencies)
	--: is(dependencies, CombinedActionUseHistoryEraserDependencies)
	--: returns(action_use_history_erasers.ActionUseHistoryEraser)
	local function erase_action_use_history()
		--: returns(True, Nil)
		--: returns(Nil, failures.AccessRevoked)
		for _, action_use_history_eraser in ipairs(dependencies.action_use_history_erasers) do action_use_history_eraser.erase_action_use_history() end
		dependencies.report_action_use_history_erased()
		return true, nil
	end
	return { erase_action_use_history = erase_action_use_history }
end

return M
