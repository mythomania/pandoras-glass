-- From lua/change_plans/change_plan.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local change_plan = require("change_plans.change_plan")
local results = require("results")
local call_observer = require("call_observer")

--: Plan_carry_out = { does = "change_plan.Plan.carry_out", on = change_plan.ChangePlan, result = Optional(results.Result(results.NoValue)) }
--: Plan_discard = { does = "change_plan.Plan.discard", on = change_plan.ChangePlan, result = Optional(results.Result(results.NoValue)) }
--: Snapshot_plan_return = { does = "change_plan.Snapshot.plan_return", on = change_plan.RestorableState, result = Optional(results.Result(change_plan.ChangePlan)) }
--: Call = OneOf(Plan_carry_out, Plan_discard, Snapshot_plan_return)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Plan = Optional(Function({ change_plan.ChangePlan }, {})), Snapshot = Optional(Function({ change_plan.RestorableState }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Plan_originals = weak_map() --: is(Plan_originals, Map(change_plan.ChangePlan, change_plan.ChangePlan))
local Snapshot_originals = weak_map() --: is(Snapshot_originals, Map(change_plan.RestorableState, change_plan.RestorableState))

function kinds.ChangeKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangeAction, change_plan.ChangeAction))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangeKind(value)
	--: is(value, change_plan.ChangeAction)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Change(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.PlannedChange, change_plan.PlannedChange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Change(value)
	--: is(value, change_plan.PlannedChange)
	--: returns(String)
	return call_observer.format_record("Change", call_observer.format_field("discriminator", texts.ChangeKind(value.discriminator)) .. call_observer.format_field("label", call_observer.quote_text(value.label)) .. call_observer.format_field("previous_value", call_observer.create_optional_formatter(call_observer.quote_text)(value.previous_value)) .. call_observer.format_field("new_value", call_observer.create_optional_formatter(call_observer.quote_text)(value.new_value)) .. call_observer.format_field("waits_for_restart", call_observer.text_from_boolean(value.requires_restart)))
end

function kinds.IrreversibleLoss(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.IrreversibleLoss, change_plan.IrreversibleLoss))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.IrreversibleLoss(value)
	--: is(value, change_plan.IrreversibleLoss)
	--: returns(String)
	return call_observer.format_record("IrreversibleLoss", call_observer.format_field("lost_item_description", call_observer.quote_text(value.lost_item_description)) .. call_observer.format_field("reason", call_observer.quote_text(value.reason)))
end

function kinds.Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangePlan, change_plan.ChangePlan))
	local function unwrap(value)
		--: is(value, change_plan.ChangePlan)
		--: returns(change_plan.ChangePlan)
		return Plan_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.ChangePlan)
		--: returns(change_plan.ChangePlan)
		local own_carry_out = value.apply_changes
		local own_discard = value.discard
		local kept = {} --: is(kept, List(change_plan.ChangePlan))
		local function on() return kept[1] or value end
		local wrapped = {
			changes = value.changes,
			irreversible_losses = value.irreversible_losses,
			unknown_effects = value.unknown_effects,
			download_size_bytes = value.download_size_bytes,
			apply_changes = call_observer.wrap_async_function(own_carry_out, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "change_plan.Plan.carry_out", on = on(), result = result } --: is(call, Plan_carry_out)
				return call
			end),
			discard = own_discard and call_observer.wrap_async_function(own_discard, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "change_plan.Plan.discard", on = on(), result = result } --: is(call, Plan_discard)
				return call
			end) or nil,
		} --: is(wrapped, change_plan.ChangePlan)
		kept[1] = wrapped
		Plan_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Plan(value)
	--: is(value, change_plan.ChangePlan)
	--: returns(String)
	return call_observer.format_record("Plan", call_observer.format_field("changes", call_observer.create_list_formatter(texts.Change)(value.changes)) .. call_observer.format_field("losses", call_observer.create_list_formatter(texts.IrreversibleLoss)(value.irreversible_losses)) .. call_observer.format_field("unknowns", call_observer.create_list_formatter(call_observer.quote_text)(value.unknown_effects)) .. call_observer.format_field("download_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.download_size_bytes)))
end
function walks.Plan(value, visitor)
	--: is(value, change_plan.ChangePlan)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Plan
	if take then take(value) end
end

function kinds.Snapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.RestorableState, change_plan.RestorableState))
	local function unwrap(value)
		--: is(value, change_plan.RestorableState)
		--: returns(change_plan.RestorableState)
		return Snapshot_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.RestorableState)
		--: returns(change_plan.RestorableState)
		local own_plan_return = value.plan_restore
		local kept = {} --: is(kept, List(change_plan.RestorableState))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_restore = call_observer.wrap_async_function(own_plan_return, kinds.Plan(watcher), watcher.began, function(result)
				local call = { does = "change_plan.Snapshot.plan_return", on = on(), result = result } --: is(call, Snapshot_plan_return)
				return call
			end),
		} --: is(wrapped, change_plan.RestorableState)
		kept[1] = wrapped
		Snapshot_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Snapshot(value)
	--: is(value, change_plan.RestorableState)
	--: returns(String)
	return call_observer.format_record("Snapshot", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("made_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.made_at_unix_seconds)) .. call_observer.format_field("is_current", call_observer.text_from_boolean(value.is_current)))
end
function walks.Snapshot(value, visitor)
	--: is(value, change_plan.RestorableState)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Snapshot
	if take then take(value) end
end

function M.Plan(value, watcher)
	--: is(value, change_plan.ChangePlan)
	--: is(watcher, Watcher)
	--: returns(change_plan.ChangePlan)
	return kinds.Plan(watcher).wrap(value)
end

function M.Snapshot(value, watcher)
	--: is(value, change_plan.RestorableState)
	--: is(watcher, Watcher)
	--: returns(change_plan.RestorableState)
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
		return texts.Plan(call.on) .. ": carry_out()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "change_plan.Plan.discard" then
		return texts.Plan(call.on) .. ": discard()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.Snapshot(call.on) .. ": plan_return()" .. call_observer.create_result_formatter(texts.Plan)(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
