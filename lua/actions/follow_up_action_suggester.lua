-- Suggests what usually follows the action that was used last. Its recorder has to hear of each use, to know what that is and what follows what.
-- The action used last isn't saved: after a restart, nothing has just been used.
local action_suggester = require("actions.action_suggester")
local action_use_history_erasers = require("actions.action_use_history_eraser")
local contextual_action_use = require("actions.contextual_action_use")
local recently_used_actions = require("actions.recently_used_actions")

local M = {}

-- The contexts are the IDs of the actions that were followed.
--: FollowUpActionUseRecorderDependencies = { contextual_action_use_recorder = contextual_action_use.ContextualActionUseRecorder }
--: is_data_type(FollowUpActionUseRecorderDependencies)
--: extends(FollowUpActionUseRecorderDependencies, contextual_action_use.ContextualActionUseRecorderDependency)

-- Also returns read_previously_used_action_id(), and an eraser that forgets the action used last.
function M.create_follow_up_action_use_recorder(dependencies)
	--: is(dependencies, FollowUpActionUseRecorderDependencies)
	--: returns(recently_used_actions.ActionUseRecorder, Function({}, { Optional(String) }), action_use_history_erasers.ActionUseHistoryEraser)
	local previous_action_id = nil --: is(previous_action_id, Optional(String))
	local follow_up_action_use_recorder = { record_action_use = function(used_action_id)
		local followed_action_id = previous_action_id
		previous_action_id = used_action_id
		if not followed_action_id then return true, nil end
		return dependencies.contextual_action_use_recorder.record_action_use_in_context(followed_action_id, used_action_id)
	end } --: is(follow_up_action_use_recorder, recently_used_actions.ActionUseRecorder)
	local previous_action_eraser = { erase_action_use_history = function()
		previous_action_id = nil
		return true, nil
	end } --: is(previous_action_eraser, action_use_history_erasers.ActionUseHistoryEraser)
	return follow_up_action_use_recorder, function() return previous_action_id end, previous_action_eraser
end

-- describe_follow_up_suggestion_reason(previous_action_id): the reason for suggestions after that action.
--: FollowUpActionSuggesterDependencies = {
--:   contextual_action_use_reader = contextual_action_use.ContextualActionUseReader, read_previously_used_action_id = Function({}, { Optional(String) }), describe_follow_up_suggestion_reason = Function({ String }, { String }),
--: }
--: is_data_type(FollowUpActionSuggesterDependencies)
--: extends(FollowUpActionSuggesterDependencies, contextual_action_use.ContextualActionUseReaderDependency)

function M.create_follow_up_action_suggester(dependencies)
	--: is(dependencies, FollowUpActionSuggesterDependencies)
	--: returns(action_suggester.ActionSuggester)
	return { suggest_actions = function()
		local suggestions = {} --: is(suggestions, List(action_suggester.ActionSuggestion))
		local previous_action_id = dependencies.read_previously_used_action_id()
		if not previous_action_id then return suggestions, nil end
		local action_ids, read_error = dependencies.contextual_action_use_reader.list_frequent_action_ids_in_context(previous_action_id)
		if not action_ids then return nil, read_error end
		local suggestion_reason = dependencies.describe_follow_up_suggestion_reason(previous_action_id)
		for i, action_id in ipairs(action_ids) do suggestions[i] = { suggested_action_id = action_id, suggestion_reason = suggestion_reason } end
		return suggestions, nil
	end }
end

return M
