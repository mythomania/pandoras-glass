-- Implements actions.recently_used_actions in memory. Whoever constructs it saves the IDs.
local action_use_history_erasers = require("actions.action_use_history_eraser")
local condition_variables = require("condition_variable")
local recently_used_actions = require("actions.recently_used_actions")

local M = {}

-- saved_recently_used_action_ids: from before, the last used one first. save_recently_used_action_ids: gets all of them after each change.
--: InMemoryRecentlyUsedActionsDependencies = {
--:   saved_recently_used_action_ids = List(String), max_remembered_action_count = Number, save_recently_used_action_ids = Function({ List(String) }, {}),
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(InMemoryRecentlyUsedActionsDependencies)
--: extends(InMemoryRecentlyUsedActionsDependencies, condition_variables.ConditionVariableDependency)
--: extends(InMemoryRecentlyUsedActionsDependencies, recently_used_actions.SavedRecentlyUsedActions)

function M.create_in_memory_recently_used_actions(dependencies)
	--: is(dependencies, InMemoryRecentlyUsedActionsDependencies)
	--: returns(recently_used_actions.RecentlyUsedActionsReader, recently_used_actions.ActionUseRecorder, action_use_history_erasers.ActionUseHistoryEraser)
	local recent_action_ids, recent_actions_change = dependencies.saved_recently_used_action_ids, dependencies.create_condition_variable()
	local function get_state_id()
		--: returns(String)
		return table.concat(recent_action_ids, " ")
	end
	local recently_used_actions_reader = {
		read_recently_used_actions = function() return { recently_used_actions_state_id = get_state_id(), recently_used_action_ids = recent_action_ids }, nil end,
		await_recently_used_actions_change = function(known_state_id)
			while get_state_id() == known_state_id do recent_actions_change.wait_for_change() end
			return get_state_id(), nil
		end,
	} --: is(recently_used_actions_reader, recently_used_actions.RecentlyUsedActionsReader)
	local action_use_recorder = { record_action_use = function(used_action_id)
		if recent_action_ids[1] == used_action_id then return true, nil end
		-- A new list, as the one before has been handed out.
		local new_action_ids = { used_action_id } --: is(new_action_ids, List(String))
		for _, action_id in ipairs(recent_action_ids) do
			if action_id ~= used_action_id and #new_action_ids < dependencies.max_remembered_action_count then new_action_ids[#new_action_ids + 1] = action_id end
		end
		recent_action_ids = new_action_ids
		dependencies.save_recently_used_action_ids(new_action_ids)
		recent_actions_change.resume_waiting_tasks()
		return true, nil
	end } --: is(action_use_recorder, recently_used_actions.ActionUseRecorder)
	local action_use_history_eraser = { erase_action_use_history = function()
		recent_action_ids = {}
		dependencies.save_recently_used_action_ids(recent_action_ids)
		recent_actions_change.resume_waiting_tasks()
		return true, nil
	end } --: is(action_use_history_eraser, action_use_history_erasers.ActionUseHistoryEraser)
	return recently_used_actions_reader, action_use_recorder, action_use_history_eraser
end

return M
