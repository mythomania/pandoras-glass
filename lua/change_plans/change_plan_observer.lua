-- From lua/change_plans/change_plan.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local change_plan = require("change_plans.change_plan")
local results = require("results")
local call_observer = require("call_observer")

--: Plan_carry_out = { does = "change_plan.Plan.carry_out", on = change_plan.Plan, result = Optional(results.Result(results.NoValue)) }
--: Plan_discard = { does = "change_plan.Plan.discard", on = change_plan.Plan, result = Optional(results.Result(results.NoValue)) }
--: Snapshot_plan_return = { does = "change_plan.Snapshot.plan_return", on = change_plan.Snapshot, result = Optional(results.Result(change_plan.Plan)) }
--: Call = OneOf(Plan_carry_out, Plan_discard, Snapshot_plan_return)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Plan = Optional(Function({ change_plan.Plan }, {})), Snapshot = Optional(Function({ change_plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Plan_originals = weak_map() --: is(Plan_originals, Map(change_plan.Plan, change_plan.Plan))
local Snapshot_originals = weak_map() --: is(Snapshot_originals, Map(change_plan.Snapshot, change_plan.Snapshot))

function kinds.ChangeKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangeKind, change_plan.ChangeKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangeKind(value)
	--: is(value, change_plan.ChangeKind)
	--: returns(String)
	return call_observer.quoted(value)
end

function kinds.Change(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.Change, change_plan.Change))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Change(value)
	--: is(value, change_plan.Change)
	--: returns(String)
	return call_observer.fields("Change", call_observer.field("discriminator", texts.ChangeKind(value.discriminator)) .. call_observer.field("label", call_observer.quoted(value.label)) .. call_observer.field("previous_value", call_observer.optional_text(call_observer.quoted)(value.previous_value)) .. call_observer.field("new_value", call_observer.optional_text(call_observer.quoted)(value.new_value)) .. call_observer.field("waits_for_restart", call_observer.boolean_text(value.waits_for_restart)))
end

function kinds.IrreversibleLoss(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.IrreversibleLoss, change_plan.IrreversibleLoss))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IrreversibleLoss(value)
	--: is(value, change_plan.IrreversibleLoss)
	--: returns(String)
	return call_observer.fields("IrreversibleLoss", call_observer.field("lost_item_description", call_observer.quoted(value.lost_item_description)) .. call_observer.field("reason", call_observer.quoted(value.reason)))
end

function kinds.Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.Plan, change_plan.Plan))
	local function unwrap(value)
		--: is(value, change_plan.Plan)
		--: returns(change_plan.Plan)
		return Plan_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.Plan)
		--: returns(change_plan.Plan)
		local own_carry_out = value.carry_out
		local own_discard = value.discard
		local kept = {} --: is(kept, List(change_plan.Plan))
		local function on() return kept[1] or value end
		local wrapped = {
			changes = value.changes,
			losses = value.losses,
			unknowns = value.unknowns,
			download_bytes = value.download_bytes,
			carry_out = call_observer.wrap_async_function(own_carry_out, call_observer.no_value, watcher.began, function(result)
				local call = { does = "change_plan.Plan.carry_out", on = on(), result = result } --: is(call, Plan_carry_out)
				return call
			end),
			discard = own_discard and call_observer.wrap_async_function(own_discard, call_observer.no_value, watcher.began, function(result)
				local call = { does = "change_plan.Plan.discard", on = on(), result = result } --: is(call, Plan_discard)
				return call
			end) or nil,
		} --: is(wrapped, change_plan.Plan)
		kept[1] = wrapped
		Plan_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Plan(value)
	--: is(value, change_plan.Plan)
	--: returns(String)
	return call_observer.fields("Plan", call_observer.field("changes", call_observer.list_text(texts.Change)(value.changes)) .. call_observer.field("losses", call_observer.list_text(texts.IrreversibleLoss)(value.losses)) .. call_observer.field("unknowns", call_observer.list_text(call_observer.quoted)(value.unknowns)) .. call_observer.field("download_bytes", call_observer.optional_text(call_observer.number_text)(value.download_bytes)))
end
function walks.Plan(value, visitor)
	--: is(value, change_plan.Plan)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Plan
	if take then take(value) end
end

function kinds.Snapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.Snapshot, change_plan.Snapshot))
	local function unwrap(value)
		--: is(value, change_plan.Snapshot)
		--: returns(change_plan.Snapshot)
		return Snapshot_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.Snapshot)
		--: returns(change_plan.Snapshot)
		local own_plan_return = value.plan_return
		local kept = {} --: is(kept, List(change_plan.Snapshot))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_return = call_observer.wrap_async_function(own_plan_return, kinds.Plan(watcher), watcher.began, function(result)
				local call = { does = "change_plan.Snapshot.plan_return", on = on(), result = result } --: is(call, Snapshot_plan_return)
				return call
			end),
		} --: is(wrapped, change_plan.Snapshot)
		kept[1] = wrapped
		Snapshot_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Snapshot(value)
	--: is(value, change_plan.Snapshot)
	--: returns(String)
	return call_observer.fields("Snapshot", call_observer.field("name", call_observer.quoted(value.name)) .. call_observer.field("made_at_unix_seconds", call_observer.optional_text(call_observer.number_text)(value.made_at_unix_seconds)) .. call_observer.field("is_current", call_observer.boolean_text(value.is_current)))
end
function walks.Snapshot(value, visitor)
	--: is(value, change_plan.Snapshot)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Snapshot
	if take then take(value) end
end

function M.Plan(value, watcher)
	--: is(value, change_plan.Plan)
	--: is(watcher, Watcher)
	--: returns(change_plan.Plan)
	return kinds.Plan(watcher).wrap(value)
end

function M.Snapshot(value, watcher)
	--: is(value, change_plan.Snapshot)
	--: is(watcher, Watcher)
	--: returns(change_plan.Snapshot)
	return kinds.Snapshot(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "change_plan.Plan.carry_out" then
		walks.Plan(call.on, visitor)
	elseif call.does == "change_plan.Plan.discard" then
		walks.Plan(call.on, visitor)
	else
		walks.Snapshot(call.on, visitor)
		call_observer.walk_result(walks.Plan)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "change_plan.Plan.carry_out" then
		return texts.Plan(call.on) .. ": carry_out()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	elseif call.does == "change_plan.Plan.discard" then
		return texts.Plan(call.on) .. ": discard()" .. call_observer.result_text(call_observer.nothing_text)(call.result)
	else
		return texts.Snapshot(call.on) .. ": plan_return()" .. call_observer.result_text(texts.Plan)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
