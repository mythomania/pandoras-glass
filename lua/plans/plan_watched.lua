-- From lua/plans/plan.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local plan = require("plans.plan")
local results = require("results")
local watching = require("watching")

--: Plan_carry_out = { does = "plan.Plan.carry_out", on = plan.Plan, result = Optional(results.Result(results.NoValue)) }
--: Plan_discard = { does = "plan.Plan.discard", on = plan.Plan, result = Optional(results.Result(results.NoValue)) }
--: Snapshot_plan_return = { does = "plan.Snapshot.plan_return", on = plan.Snapshot, result = Optional(results.Result(plan.Plan)) }
--: Call = OneOf(Plan_carry_out, Plan_discard, Snapshot_plan_return)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Plan = Optional(Function({ plan.Plan }, {})), Snapshot = Optional(Function({ plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Plan_originals = weak_map() --: is(Plan_originals, Map(plan.Plan, plan.Plan))
local Snapshot_originals = weak_map() --: is(Snapshot_originals, Map(plan.Snapshot, plan.Snapshot))

function kinds.ChangeKind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(plan.ChangeKind, plan.ChangeKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangeKind(value)
	--: is(value, plan.ChangeKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Change(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(plan.Change, plan.Change))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Change(value)
	--: is(value, plan.Change)
	--: returns(String)
	return watching.fields("Change", watching.field("discriminator", texts.ChangeKind(value.discriminator)) .. watching.field("label", watching.quoted(value.label)) .. watching.field("previous_value", watching.optional_text(watching.quoted)(value.previous_value)) .. watching.field("new_value", watching.optional_text(watching.quoted)(value.new_value)) .. watching.field("waits_for_restart", watching.boolean_text(value.waits_for_restart)))
end

function kinds.IrreversibleLoss(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(plan.IrreversibleLoss, plan.IrreversibleLoss))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IrreversibleLoss(value)
	--: is(value, plan.IrreversibleLoss)
	--: returns(String)
	return watching.fields("IrreversibleLoss", watching.field("lost_item_description", watching.quoted(value.lost_item_description)) .. watching.field("reason", watching.quoted(value.reason)))
end

function kinds.Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Plan, plan.Plan))
	local function unwrap(value)
		--: is(value, plan.Plan)
		--: returns(plan.Plan)
		return Plan_originals[value] or value
	end
	local function wrap(value)
		--: is(value, plan.Plan)
		--: returns(plan.Plan)
		local own_carry_out = value.carry_out
		local own_discard = value.discard
		local kept = {} --: is(kept, List(plan.Plan))
		local function on() return kept[1] or value end
		local wrapped = {
			changes = value.changes,
			losses = value.losses,
			unknowns = value.unknowns,
			download_bytes = value.download_bytes,
			carry_out = watching.wrap_async_function(own_carry_out, watching.no_value, watcher.began, function(result)
				local call = { does = "plan.Plan.carry_out", on = on(), result = result } --: is(call, Plan_carry_out)
				return call
			end),
			discard = own_discard and watching.wrap_async_function(own_discard, watching.no_value, watcher.began, function(result)
				local call = { does = "plan.Plan.discard", on = on(), result = result } --: is(call, Plan_discard)
				return call
			end) or nil,
		} --: is(wrapped, plan.Plan)
		kept[1] = wrapped
		Plan_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Plan(value)
	--: is(value, plan.Plan)
	--: returns(String)
	return watching.fields("Plan", watching.field("changes", watching.list_text(texts.Change)(value.changes)) .. watching.field("losses", watching.list_text(texts.IrreversibleLoss)(value.losses)) .. watching.field("unknowns", watching.list_text(watching.quoted)(value.unknowns)) .. watching.field("download_bytes", watching.optional_text(watching.number_text)(value.download_bytes)))
end
function walks.Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Plan
	if take then take(value) end
end

function kinds.Snapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Snapshot, plan.Snapshot))
	local function unwrap(value)
		--: is(value, plan.Snapshot)
		--: returns(plan.Snapshot)
		return Snapshot_originals[value] or value
	end
	local function wrap(value)
		--: is(value, plan.Snapshot)
		--: returns(plan.Snapshot)
		local own_plan_return = value.plan_return
		local kept = {} --: is(kept, List(plan.Snapshot))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_return = watching.wrap_async_function(own_plan_return, kinds.Plan(watcher), watcher.began, function(result)
				local call = { does = "plan.Snapshot.plan_return", on = on(), result = result } --: is(call, Snapshot_plan_return)
				return call
			end),
		} --: is(wrapped, plan.Snapshot)
		kept[1] = wrapped
		Snapshot_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Snapshot(value)
	--: is(value, plan.Snapshot)
	--: returns(String)
	return watching.fields("Snapshot", watching.field("name", watching.quoted(value.name)) .. watching.field("made_at_unix_seconds", watching.optional_text(watching.number_text)(value.made_at_unix_seconds)) .. watching.field("is_current", watching.boolean_text(value.is_current)))
end
function walks.Snapshot(value, visitor)
	--: is(value, plan.Snapshot)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Snapshot
	if take then take(value) end
end

function M.Plan(value, watcher)
	--: is(value, plan.Plan)
	--: is(watcher, Watcher)
	--: returns(plan.Plan)
	return kinds.Plan(watcher).wrap(value)
end

function M.Snapshot(value, watcher)
	--: is(value, plan.Snapshot)
	--: is(watcher, Watcher)
	--: returns(plan.Snapshot)
	return kinds.Snapshot(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "plan.Plan.carry_out" then
		walks.Plan(call.on, visitor)
	elseif call.does == "plan.Plan.discard" then
		walks.Plan(call.on, visitor)
	else
		walks.Snapshot(call.on, visitor)
		watching.walk_result(walks.Plan)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "plan.Plan.carry_out" then
		return texts.Plan(call.on) .. ": carry_out()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "plan.Plan.discard" then
		return texts.Plan(call.on) .. ": discard()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Snapshot(call.on) .. ": plan_return()" .. watching.result_text(texts.Plan)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
