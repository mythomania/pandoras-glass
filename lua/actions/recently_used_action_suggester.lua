-- Suggests the actions that were used recently, the last used one first.
local action_suggester = require("actions.action_suggester")
local recently_used_actions = require("actions.recently_used_actions")

local M = {}

--: RecentlyUsedActionSuggesterDependencies = { recently_used_actions_reader = recently_used_actions.RecentlyUsedActionsReader, recently_used_suggestion_reason = String }
--: is_data_type(RecentlyUsedActionSuggesterDependencies)
--: extends(RecentlyUsedActionSuggesterDependencies, recently_used_actions.RecentlyUsedActionsReaderDependency)

function M.create_recently_used_action_suggester(dependencies)
	--: is(dependencies, RecentlyUsedActionSuggesterDependencies)
	--: returns(action_suggester.ActionSuggester)
	return { suggest_actions = function()
		local recent_actions, read_error = dependencies.recently_used_actions_reader.read_recently_used_actions()
		if not recent_actions then return nil, read_error end
		local suggestions = {} --: is(suggestions, List(action_suggester.ActionSuggestion))
		for i, action_id in ipairs(recent_actions.recently_used_action_ids) do suggestions[i] = { suggested_action_id = action_id, suggestion_reason = dependencies.recently_used_suggestion_reason } end
		return suggestions, nil
	end }
end

return M
