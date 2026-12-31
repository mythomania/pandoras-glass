-- From lua/change_plans/change_plan.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local change_plan = require("change_plans.change_plan")
local results = require("results")
local call_observer = require("call_observer")

--: ChangePlan_apply_changes = { does = "change_plan.ChangePlan.apply_changes", on = change_plan.ChangePlan, result = Optional(results.Result(results.NoValue)) }
--: ChangePlan_discard = { does = "change_plan.ChangePlan.discard", on = change_plan.ChangePlan, result = Optional(results.Result(results.NoValue)) }
--: RestorableState_plan_restore = { does = "change_plan.RestorableState.plan_restore", on = change_plan.RestorableState, result = Optional(results.Result(change_plan.ChangePlan)) }
--: Call = OneOf(ChangePlan_apply_changes, ChangePlan_discard, RestorableState_plan_restore)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { ChangePlan = Optional(Function({ change_plan.ChangePlan }, {})), RestorableState = Optional(Function({ change_plan.RestorableState }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local ChangePlan_originals = weak_map() --: is(ChangePlan_originals, Map(change_plan.ChangePlan, change_plan.ChangePlan))
local RestorableState_originals = weak_map() --: is(RestorableState_originals, Map(change_plan.RestorableState, change_plan.RestorableState))

function kinds.ChangeAction(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangeAction, change_plan.ChangeAction))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangeAction(value)
	--: is(value, change_plan.ChangeAction)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PlannedChange(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.PlannedChange, change_plan.PlannedChange))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlannedChange(value)
	--: is(value, change_plan.PlannedChange)
	--: returns(String)
	return call_observer.format_record("PlannedChange", call_observer.format_field("discriminator", texts.ChangeAction(value.discriminator)) .. call_observer.format_field("label", call_observer.quote_text(value.label)) .. call_observer.format_field("previous_value", call_observer.create_optional_formatter(call_observer.quote_text)(value.previous_value)) .. call_observer.format_field("new_value", call_observer.create_optional_formatter(call_observer.quote_text)(value.new_value)) .. call_observer.format_field("requires_restart", call_observer.text_from_boolean(value.requires_restart)))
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

function kinds.ChangePlan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangePlan, change_plan.ChangePlan))
	local function unwrap(value)
		--: is(value, change_plan.ChangePlan)
		--: returns(change_plan.ChangePlan)
		return ChangePlan_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.ChangePlan)
		--: returns(change_plan.ChangePlan)
		local own_apply_changes = value.apply_changes
		local own_discard = value.discard
		local kept = {} --: is(kept, List(change_plan.ChangePlan))
		local function on() return kept[1] or value end
		local wrapped = {
			changes = value.changes,
			irreversible_losses = value.irreversible_losses,
			unknown_effects = value.unknown_effects,
			download_size_bytes = value.download_size_bytes,
			apply_changes = call_observer.wrap_async_function(own_apply_changes, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "change_plan.ChangePlan.apply_changes", on = on(), result = result } --: is(call, ChangePlan_apply_changes)
				return call
			end),
			discard = own_discard and call_observer.wrap_async_function(own_discard, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "change_plan.ChangePlan.discard", on = on(), result = result } --: is(call, ChangePlan_discard)
				return call
			end) or nil,
		} --: is(wrapped, change_plan.ChangePlan)
		kept[1] = wrapped
		ChangePlan_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ChangePlan(value)
	--: is(value, change_plan.ChangePlan)
	--: returns(String)
	return call_observer.format_record("ChangePlan", call_observer.format_field("changes", call_observer.create_list_formatter(texts.PlannedChange)(value.changes)) .. call_observer.format_field("irreversible_losses", call_observer.create_list_formatter(texts.IrreversibleLoss)(value.irreversible_losses)) .. call_observer.format_field("unknown_effects", call_observer.create_list_formatter(call_observer.quote_text)(value.unknown_effects)) .. call_observer.format_field("download_size_bytes", call_observer.create_optional_formatter(call_observer.text_from_number)(value.download_size_bytes)))
end
function walks.ChangePlan(value, visitor)
	--: is(value, change_plan.ChangePlan)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ChangePlan
	if take then take(value) end
end

function kinds.RestorableState(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.RestorableState, change_plan.RestorableState))
	local function unwrap(value)
		--: is(value, change_plan.RestorableState)
		--: returns(change_plan.RestorableState)
		return RestorableState_originals[value] or value
	end
	local function wrap(value)
		--: is(value, change_plan.RestorableState)
		--: returns(change_plan.RestorableState)
		local own_plan_restore = value.plan_restore
		local kept = {} --: is(kept, List(change_plan.RestorableState))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_restore = call_observer.wrap_async_function(own_plan_restore, kinds.ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "change_plan.RestorableState.plan_restore", on = on(), result = result } --: is(call, RestorableState_plan_restore)
				return call
			end),
		} --: is(wrapped, change_plan.RestorableState)
		kept[1] = wrapped
		RestorableState_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.RestorableState(value)
	--: is(value, change_plan.RestorableState)
	--: returns(String)
	return call_observer.format_record("RestorableState", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("made_at_unix_seconds", call_observer.create_optional_formatter(call_observer.text_from_number)(value.made_at_unix_seconds)) .. call_observer.format_field("is_current", call_observer.text_from_boolean(value.is_current)))
end
function walks.RestorableState(value, visitor)
	--: is(value, change_plan.RestorableState)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.RestorableState
	if take then take(value) end
end

function M.ChangePlan(value, watcher)
	--: is(value, change_plan.ChangePlan)
	--: is(watcher, Watcher)
	--: returns(change_plan.ChangePlan)
	return kinds.ChangePlan(watcher).wrap(value)
end

function M.RestorableState(value, watcher)
	--: is(value, change_plan.RestorableState)
	--: is(watcher, Watcher)
	--: returns(change_plan.RestorableState)
	return kinds.RestorableState(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "change_plan.ChangePlan.apply_changes" then
		walks.ChangePlan(call.on, visitor)
	elseif call.does == "change_plan.ChangePlan.discard" then
		walks.ChangePlan(call.on, visitor)
	else
		walks.RestorableState(call.on, visitor)
		call_observer.walk_result(walks.ChangePlan)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "change_plan.ChangePlan.apply_changes" then
		return texts.ChangePlan(call.on) .. ": apply_changes()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "change_plan.ChangePlan.discard" then
		return texts.ChangePlan(call.on) .. ": discard()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	else
		return texts.RestorableState(call.on) .. ": plan_restore()" .. call_observer.create_result_formatter(texts.ChangePlan)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
