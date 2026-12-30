-- What would change, before it does. Whoever asks for something that is hard to take back gets a Plan first, looks at it or shows it to somebody, and then
-- carries it out: a new program, another state of the whole computer, other partitions.
--
--   Plan:
--     changes: all that is known, in the order in which it's done. Nothing in it: everything is as it should be already
--     losses: what can't be had back once it's carried out, such as the files on a partition
--     unknowns: what nobody can say before, in words for people, such as what a script does. Nothing in it: the changes are all
--     download_bytes: nil if nobody knows
--     carry_out(told): does just that. If something is no longer as it was when the plan was made, it fails and nothing is done. If it fails later, some of the
--       changes can have been made; why says how far it got if that is known. It can be carried out once
--     give_up(told): it won't be carried out, and what was kept for it goes. It does nothing once carry_out was called, or a second time. nil where nothing is kept. What nobody gives up is
--       gone at the latest when this program ends
--   Change: is: "runs" for what is done and leaves nothing behind that could be compared. from, to: what it is before and after, for people, nil where there is
--     nothing or where nobody knows. waits_for_restart: whether it's only in effect once the computer has started again
--   Earlier: how something was at a time, such as all programs of a person. plan_return: to make it like that again
--
--   plans.is_empty(plan) -> whether there is nothing to do, as far as anybody knows
--   plans.once(tools, carry_out) -> a carry_out that fails the second time. For impls
local results = require("results")

local M = {}

--: ChangeKind = OneOf("adds", "changes", "replaces", "removes", "runs")
--: Change = { discriminator = ChangeKind, label = String, previous_value = Optional(String), new_value = Optional(String), waits_for_restart = Boolean }
--: IrreversibleLoss = { lost_item_description = String, reason = String }
--: Plan = { changes = List(Change), losses = List(IrreversibleLoss), unknowns = List(String), download_bytes = Optional(Number), carry_out = results.Idempotent(results.Destructive(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))), discard = Optional(results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))) }
--: Snapshot = { name = String, made_at_unix_seconds = Optional(Number), is_current = Boolean, plan_return = Function({ results.ResultCallback(Plan) }, { results.Operation }) }

function M.is_empty(plan)
	--: is(plan, Plan)
	--: returns(Boolean)
	return #plan.changes == 0 and #plan.unknowns == 0
end

function M.once(tools, carry_out)
	--: is(tools, results.EventLoop)
	--: is(carry_out, Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
	--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
	local is_used = false
	return function(told)
		if is_used then return results.deliver_later(tools, told, results.failed("this plan was carried out already")) end
		is_used = true
		return carry_out(told)
	end
end

return M
