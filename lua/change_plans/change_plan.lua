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
--: ChangePlan = { changes = List(PlannedChange), irreversible_losses = List(IrreversibleLoss), unknown_effects = List(String), download_size_bytes = Optional(Number), apply_changes = results.Idempotent(results.Destructive(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))), discard = Optional(results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))) }
-- A previous state that can be restored, such as the set of all programs that a user had installed.
--: RestorableState = { name = String, made_at_unix_seconds = Optional(Number), is_current = Boolean, plan_restore = Function({ results.ResultCallback(ChangePlan) }, { results.Operation }) }

-- Returns whether there is nothing to do, as far as that is known.
function M.is_empty(plan)
	--: is(plan, ChangePlan)
	--: returns(Boolean)
	return #plan.changes == 0 and #plan.unknown_effects == 0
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

return M
