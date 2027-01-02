-- How often actions were used in each context, such as in a folder or after another action. A context is a name that the caller chooses.
local failures = require("failures")
local results = require("results")

local M = {}

-- For constructors that are given one of the two.
--: ContextualActionUseReaderDependency = { contextual_action_use_reader = ContextualActionUseReader }
--: ContextualActionUseRecorderDependency = { contextual_action_use_recorder = ContextualActionUseRecorder }
--: is_data_type(ContextualActionUseReaderDependency); is_data_type(ContextualActionUseRecorderDependency)

local ContextualActionUseReader = {} --: is_interface(ContextualActionUseReader)
-- The actions that were used more than once in the context, the most used first. Recent uses count more.
function ContextualActionUseReader.list_frequent_action_ids_in_context(context_name)
	--: is(context_name, String)
	--: returns(List(String), Nil)
	--: returns(Nil, failures.AccessRevoked)
end

local ContextualActionUseRecorder = {} --: is_interface(ContextualActionUseRecorder)
function ContextualActionUseRecorder.record_action_use_in_context(context_name, used_action_id)
	--: is(context_name, String); is(used_action_id, String)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

M.ContextualActionUseReader = ContextualActionUseReader
M.ContextualActionUseRecorder = ContextualActionUseRecorder
M.contextual_action_use_function_effects = { [ContextualActionUseReader.list_frequent_action_ids_in_context] = { changes_nothing_observable = true } }
--: is(M.contextual_action_use_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
