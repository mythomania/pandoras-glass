-- The actions that a person has used recently, for one kind of thing. Unlike in actions.usage_tracker, only what they have really used is here.
local failures = require("failures")
local results = require("results")

local M = {}

-- recently_used_action_ids: the last used one first, each once.
--: RecentlyUsedActionsSnapshot = { recently_used_actions_state_id = String, recently_used_action_ids = List(String) }

-- For constructors that are given the reader, and for those that are given the saved IDs, the last used one first, with a function that saves them.
--: RecentlyUsedActionsReaderDependency = { recently_used_actions_reader = RecentlyUsedActionsReader }
--: SavedRecentlyUsedActions = { saved_recently_used_action_ids = List(String), save_recently_used_action_ids = Function({ List(String) }, {}) }
--: is_data_type(RecentlyUsedActionsReaderDependency); is_data_type(SavedRecentlyUsedActions)

local RecentlyUsedActionsReader = {} --: is_interface(RecentlyUsedActionsReader)
function RecentlyUsedActionsReader.read_recently_used_actions()
	--: returns(RecentlyUsedActionsSnapshot, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- Returns the new state's ID as soon as it differs from known_recently_used_actions_state_id, which can be at once.
function RecentlyUsedActionsReader.await_recently_used_actions_change(known_recently_used_actions_state_id)
	--: is(known_recently_used_actions_state_id, String)
	--: returns(String, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

local ActionUseRecorder = {} --: is_interface(ActionUseRecorder)
function ActionUseRecorder.record_action_use(used_action_id)
	--: is(used_action_id, String)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.RecentlyUsedActionsReader = RecentlyUsedActionsReader
M.ActionUseRecorder = ActionUseRecorder
M.recently_used_actions_function_effects = {
	[RecentlyUsedActionsReader.read_recently_used_actions] = { changes_nothing_observable = true },
	[RecentlyUsedActionsReader.await_recently_used_actions_change] = { changes_nothing_observable = true },
	[ActionUseRecorder.record_action_use] = { is_safe_to_repeat = true },
}
--: is(M.recently_used_actions_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
