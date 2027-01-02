-- One ActionUseRecorder that passes each use on to several.
local failures = require("failures")
local recently_used_actions = require("actions.recently_used_actions")

local M = {}

-- report_action_use_recorded(): called after all of them have the use.
--: CombinedActionUseRecorderDependencies = { action_use_recorders = List(recently_used_actions.ActionUseRecorder), report_action_use_recorded = Function({}, {}) }
--: is_data_type(CombinedActionUseRecorderDependencies)

function M.create_combined_action_use_recorder(dependencies)
	--: is(dependencies, CombinedActionUseRecorderDependencies)
	--: returns(recently_used_actions.ActionUseRecorder)
	local function record_action_use(used_action_id)
		--: is(used_action_id, String)
		--: returns(True, Nil)
		--: returns(Nil, failures.AccessRevoked)
		for _, action_use_recorder in ipairs(dependencies.action_use_recorders) do action_use_recorder.record_action_use(used_action_id) end
		dependencies.report_action_use_recorded()
		return true, nil
	end
	return { record_action_use = record_action_use }
end

return M
