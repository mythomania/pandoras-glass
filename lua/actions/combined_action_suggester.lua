-- Combines the suggestions of several suggesters. They take turns: each in order adds its best suggestion that isn't there yet, so that none of them can crowd out the others.
-- An action that several suggest has the reason of the first of them.
local action_suggester = require("actions.action_suggester")
local failures = require("failures")

local M = {}

-- is_action_suggestible(id): false for an action that mustn't be suggested, such as one that has a button already. It takes none of the places.
--: CombinedActionSuggesterDependencies = { action_suggesters = List(action_suggester.ActionSuggester), max_suggested_action_count = Number, is_action_suggestible = Function({ String }, { Boolean }) }
--: is_data_type(CombinedActionSuggesterDependencies)

function M.create_combined_action_suggester(dependencies)
	--: is(dependencies, CombinedActionSuggesterDependencies)
	--: returns(action_suggester.ActionSuggester)
	local function list_suggestible_suggestions(one_suggester)
		--: is(one_suggester, action_suggester.ActionSuggester)
		--: returns(List(action_suggester.ActionSuggestion), Nil)
		--: returns(Nil, failures.AccessRevoked)
		local suggestions, suggest_error = one_suggester.suggest_actions()
		if not suggestions then return nil, suggest_error end
		local suggestible_suggestions = {} --: is(suggestible_suggestions, List(action_suggester.ActionSuggestion))
		for _, suggestion in ipairs(suggestions) do
			if dependencies.is_action_suggestible(suggestion.suggested_action_id) then suggestible_suggestions[#suggestible_suggestions + 1] = suggestion end
		end
		return suggestible_suggestions, nil
	end
	local function suggest_combined_actions()
		--: returns(List(action_suggester.ActionSuggestion), Nil)
		--: returns(Nil, failures.AccessRevoked)
		local suggestions_by_suggester = {} --: is(suggestions_by_suggester, List(List(action_suggester.ActionSuggestion)))
		local suggestion_reason_by_action_id = {} --: is(suggestion_reason_by_action_id, Map(String, String))
		for i, one_suggester in ipairs(dependencies.action_suggesters) do
			local suggestible_suggestions, suggest_error = list_suggestible_suggestions(one_suggester)
			if not suggestible_suggestions then return nil, suggest_error end
			for _, suggestion in ipairs(suggestible_suggestions) do suggestion_reason_by_action_id[suggestion.suggested_action_id] = suggestion_reason_by_action_id[suggestion.suggested_action_id] or suggestion.suggestion_reason end
			suggestions_by_suggester[i] = suggestible_suggestions
		end
		local combined_suggestions, is_already_combined_by_action_id, next_suggestion_positions = {}, {}, {} --: is(combined_suggestions, List(action_suggester.ActionSuggestion)); is(is_already_combined_by_action_id, Map(String, Boolean)); is(next_suggestion_positions, List(Number))
		local has_added_in_this_round = true
		while has_added_in_this_round do
			has_added_in_this_round = false
			for i, suggestions in ipairs(suggestions_by_suggester) do
				local position = next_suggestion_positions[i] or 1
				local suggestion = suggestions[position]
				while suggestion and is_already_combined_by_action_id[suggestion.suggested_action_id] do
					position = position + 1
					suggestion = suggestions[position]
				end
				next_suggestion_positions[i] = position
				if suggestion and #combined_suggestions < dependencies.max_suggested_action_count then
					local action_id = suggestion.suggested_action_id
					combined_suggestions[#combined_suggestions + 1], is_already_combined_by_action_id[action_id], has_added_in_this_round = { suggested_action_id = action_id, suggestion_reason = suggestion_reason_by_action_id[action_id] or suggestion.suggestion_reason }, true, true
				end
			end
		end
		return combined_suggestions, nil
	end
	return { suggest_actions = suggest_combined_actions }
end

return M
