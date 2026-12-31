-- From lua/declarative_configuration/declared.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local declared = require("declarative_configuration.declared")
local results = require("results")
local call_observer = require("call_observer")
local change_plan = require("change_plans.change_plan")
local change_plan_observer = require("change_plans.change_plan_observer")

--: Declared_plan = { does = "declared.Declared.plan", on = declared.Declared, result = Optional(results.Result(change_plan.ChangePlan)) }
--: Declared_list_earlier = { does = "declared.Declared.list_earlier", on = declared.Declared, result = Optional(results.Result(List(change_plan.RestorableState))) }
--: Call = OneOf(Declared_plan, Declared_list_earlier, change_plan_observer.ChangePlan_apply_changes, change_plan_observer.ChangePlan_discard, change_plan_observer.RestorableState_plan_restore)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Declared = Optional(Function({ declared.Declared }, {})), ChangePlan = Optional(Function({ change_plan.ChangePlan }, {})), RestorableState = Optional(Function({ change_plan.RestorableState }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Declared_originals = weak_map() --: is(Declared_originals, Map(declared.Declared, declared.Declared))

local function change_plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(change_plan_observer.Watcher)
	return { began = watcher.began }
end
local function change_plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(change_plan_observer.Visitor)
	return { ChangePlan = visitor.ChangePlan, RestorableState = visitor.RestorableState }
end
local function walk_change_plan_ChangePlan(value, visitor)
	--: is(value, change_plan.ChangePlan)
	--: is(visitor, Visitor)
	--: returns()
	change_plan_observer.walks.ChangePlan(value, change_plan_visitor(visitor))
end
local function kind_change_plan_ChangePlan(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.ChangePlan, change_plan.ChangePlan))
	return change_plan_observer.kinds.ChangePlan(change_plan_watcher(watcher))
end
local function walk_change_plan_RestorableState(value, visitor)
	--: is(value, change_plan.RestorableState)
	--: is(visitor, Visitor)
	--: returns()
	change_plan_observer.walks.RestorableState(value, change_plan_visitor(visitor))
end
local function kind_change_plan_RestorableState(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(change_plan.RestorableState, change_plan.RestorableState))
	return change_plan_observer.kinds.RestorableState(change_plan_watcher(watcher))
end

function kinds.Declared(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(declared.Declared, declared.Declared))
	local function unwrap(value)
		--: is(value, declared.Declared)
		--: returns(declared.Declared)
		return Declared_originals[value] or value
	end
	local function wrap(value)
		--: is(value, declared.Declared)
		--: returns(declared.Declared)
		local own_plan = value.plan
		local own_list_earlier = value.list_earlier
		local kept = {} --: is(kept, List(declared.Declared))
		local function on() return kept[1] or value end
		local wrapped = {
			plan = call_observer.wrap_async_function(own_plan, kind_change_plan_ChangePlan(watcher), watcher.began, function(result)
				local call = { does = "declared.Declared.plan", on = on(), result = result } --: is(call, Declared_plan)
				return call
			end),
			list_earlier = own_list_earlier and call_observer.wrap_async_function(own_list_earlier, call_observer.create_list_wrapper(kind_change_plan_RestorableState(watcher)), watcher.began, function(result)
				local call = { does = "declared.Declared.list_earlier", on = on(), result = result } --: is(call, Declared_list_earlier)
				return call
			end) or nil,
		} --: is(wrapped, declared.Declared)
		kept[1] = wrapped
		Declared_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Declared(_)
	--: is(_, declared.Declared)
	--: returns(String)
	return "Declared"
end
function walks.Declared(value, visitor)
	--: is(value, declared.Declared)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Declared
	if take then take(value) end
end

function M.Declared(value, watcher)
	--: is(value, declared.Declared)
	--: is(watcher, Watcher)
	--: returns(declared.Declared)
	return kinds.Declared(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "change_plan.ChangePlan.apply_changes" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.ChangePlan.discard" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		change_plan_observer.visit(call, change_plan_visitor(visitor))
	elseif call.does == "declared.Declared.plan" then
		walks.Declared(call.on, visitor)
		call_observer.walk_result(walk_change_plan_ChangePlan)(call.result, visitor)
	else
		walks.Declared(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walk_change_plan_RestorableState))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "change_plan.ChangePlan.apply_changes" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.ChangePlan.discard" then
		return change_plan_observer.to_text(call)
	elseif call.does == "change_plan.RestorableState.plan_restore" then
		return change_plan_observer.to_text(call)
	elseif call.does == "declared.Declared.plan" then
		return texts.Declared(call.on) .. ": plan()" .. call_observer.create_result_formatter(change_plan_observer.texts.ChangePlan)(call.result)
	else
		return texts.Declared(call.on) .. ": list_earlier()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(change_plan_observer.texts.RestorableState))(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
