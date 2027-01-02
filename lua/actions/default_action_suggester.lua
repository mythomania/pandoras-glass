-- Suggests a fixed selection that comes with the app, so that there are suggestions before anything is known about the person. Those that haven't been used come first, so that
-- the selection goes on showing what is there to find.
local action_suggester = require("actions.action_suggester")

local M = {}

--: DefaultActionSuggesterDependencies = { default_suggested_action_ids = List(String), has_action_been_used = Function({ String }, { Boolean }), default_suggestion_reason = String }
--: is_data_type(DefaultActionSuggesterDependencies)

function M.create_default_action_suggester(dependencies)
	--: is(dependencies, DefaultActionSuggesterDependencies)
	--: returns(action_suggester.ActionSuggester)
	return { suggest_actions = function()
		local suggestions = {} --: is(suggestions, List(action_suggester.ActionSuggestion))
		for _, is_pass_for_used_actions in ipairs({ false, true }) do
			for _, action_id in ipairs(dependencies.default_suggested_action_ids) do
				if dependencies.has_action_been_used(action_id) == is_pass_for_used_actions then suggestions[#suggestions + 1] = { suggested_action_id = action_id, suggestion_reason = dependencies.default_suggestion_reason } end
			end
		end
		return suggestions, nil
	end }
end

return M
