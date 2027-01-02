-- Supplies the controls of the actions that an action suggester suggests, in its order. The ID of such a control is that of its action.
local action_suggester = require("actions.action_suggester")
local condition_variables = require("condition_variable")
local failures = require("failures")
local user_interface_control_sources = require("controls.user_interface_control_source")

local M = {}

-- record_action_suggestion_read(): called for each read, so that whoever shows the controls can learn of changes.
-- action_use_history_change: resumed when the suggestions may have changed.
--: SuggestedActionControlSourceDependencies = { action_suggester = action_suggester.ActionSuggester, record_action_suggestion_read = Function({}, {}), action_use_history_change = condition_variables.ConditionVariable }
--: is_data_type(SuggestedActionControlSourceDependencies)

function M.create_suggested_action_control_source(dependencies)
	--: is(dependencies, SuggestedActionControlSourceDependencies)
	--: returns(user_interface_control_sources.UserInterfaceControlSource)
	local function read_snapshot()
		--: returns(user_interface_control_sources.ControlSourceSnapshot, Nil)
		--: returns(Nil, failures.AccessRevoked)
		dependencies.record_action_suggestion_read()
		local suggestions, suggest_error = dependencies.action_suggester.suggest_actions()
		if not suggestions then return nil, suggest_error end
		local action_ids = {} --: is(action_ids, List(String))
		for i, suggestion in ipairs(suggestions) do action_ids[i] = suggestion.suggested_action_id end
		return { control_source_state_id = table.concat(action_ids, " "), supplied_control_ids = action_ids }, nil
	end
	return {
		read_control_source_snapshot = read_snapshot,
		await_control_source_change = function(known_control_source_state_id)
			while true do
				local snapshot, read_error = read_snapshot()
				if not snapshot then return nil, read_error end
				if snapshot.control_source_state_id ~= known_control_source_state_id then return snapshot.control_source_state_id, nil end
				dependencies.action_use_history_change.wait_for_change()
			end
		end,
	}
end

return M
