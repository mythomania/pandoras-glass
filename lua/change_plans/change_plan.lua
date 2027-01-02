-- Describes changes before they are made. Operations that are hard to undo return a plan first, which the caller can inspect or show to the
-- user, and then apply: installing a program, restoring a system state, partitioning a disk.
local results = require("results")

local M = {}

--: ChangeAction = OneOf("adds", "changes", "replaces", "removes", "runs")
-- "runs": Something that is executed and leaves nothing to compare.
-- previous_value, new_value: For the user; nil if there is none, or if it's unknown.
-- requires_restart: The change takes effect after the computer has restarted.
--: PlannedChange = { discriminator = ChangeAction, label = String, previous_value = Optional(String), new_value = Optional(String), requires_restart = Boolean }
-- Something that can't be restored after the plan was applied, such as the files on a partition.
--: IrreversibleLoss = { lost_item_description = String, reason = String }
-- changes: All known changes, in the order in which they are made. Empty if everything already is as requested.
-- unknown_effects: Descriptions for the user of what can't be known in advance, such as what a script does. If empty, `changes` is
--   complete.
-- download_size_bytes: nil if unknown.
-- apply_changes(callback): Makes exactly these changes. Works only once. Fails without changing anything if the state has changed since the
--   plan was made. If it fails later, some changes may have been made; the error says which, if that is known.
-- discard(callback): Deletes what is stored for the plan. Does nothing after apply_changes or a previous discard. nil if nothing is stored.
--   Without a call, it's deleted when the program ends at the latest.
local ChangePlan = {} --: is_interface(ChangePlan)
ChangePlan.changes = {} --: is_interface_field(ChangePlan.changes, List(PlannedChange))
ChangePlan.irreversible_losses = {} --: is_interface_field(ChangePlan.irreversible_losses, List(IrreversibleLoss))
ChangePlan.unknown_effects = {} --: is_interface_field(ChangePlan.unknown_effects, List(String))
ChangePlan.download_size_bytes = {} --: is_interface_field(ChangePlan.download_size_bytes, Optional(Number))
function ChangePlan.apply_changes(on_change_plan_apply_changes_result)
	--: is(on_change_plan_apply_changes_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
ChangePlan.discard = {} --: is_interface_field(ChangePlan.discard, Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })))
-- A previous state that can be restored, such as the set of all programs that a user had installed.
local RestorableState = {} --: is_interface(RestorableState)
RestorableState.name = {} --: is_interface_field(RestorableState.name, String)
RestorableState.made_at_unix_seconds = {} --: is_interface_field(RestorableState.made_at_unix_seconds, Optional(Number))
RestorableState.is_current = {} --: is_interface_field(RestorableState.is_current, Boolean)
function RestorableState.plan_restore(on_restorable_state_plan_restore_result)
	--: is(on_restorable_state_plan_restore_result, results.ResultCallback(ChangePlan))
	--: returns(results.Operation)
end

-- Returns an apply_changes function that fails when it's called again. For implementations of ChangePlan.
function M.create_single_use_apply(event_loop, apply_changes)
	--: is(event_loop, results.EventLoop)
	--: is(apply_changes, Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
	--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
	local is_applied = false
	return function(callback)
		if is_applied then return results.deliver_later(event_loop, callback, results.failed("this plan was carried out already")) end
		is_applied = true
		return apply_changes(callback)
	end
end

M.ChangePlan, M.RestorableState = ChangePlan, RestorableState
M.change_plan_interface_function_effects = {
	[ChangePlan.apply_changes] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[ChangePlan.discard] = { is_safe_to_repeat = true },
}
--: is(M.change_plan_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
