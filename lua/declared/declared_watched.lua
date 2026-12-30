-- From lua/declared/declared.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local declared = require("declared.declared")
local results = require("results")
local watching = require("watching")
local plan = require("plans.plan")
local plan_watched = require("plans.plan_watched")

--: Declared_plan = { does = "declared.Declared.plan", on = declared.Declared, result = Optional(results.Result(plan.Plan)) }
--: Declared_list_earlier = { does = "declared.Declared.list_earlier", on = declared.Declared, result = Optional(results.Result(List(plan.Snapshot))) }
--: Call = OneOf(Declared_plan, Declared_list_earlier, plan_watched.Plan_carry_out, plan_watched.Plan_discard, plan_watched.Snapshot_plan_return)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Declared = Optional(Function({ declared.Declared }, {})), Plan = Optional(Function({ plan.Plan }, {})), Snapshot = Optional(Function({ plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Declared_originals = weak_map() --: is(Declared_originals, Map(declared.Declared, declared.Declared))

local function plan_watcher(watcher)
	--: is(watcher, Watcher)
	--: returns(plan_watched.Watcher)
	return { began = watcher.began }
end
local function plan_visitor(visitor)
	--: is(visitor, Visitor)
	--: returns(plan_watched.Visitor)
	return { Plan = visitor.Plan, Snapshot = visitor.Snapshot }
end
local function walk_plan_Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	--: returns()
	plan_watched.walks.Plan(value, plan_visitor(visitor))
end
local function kind_plan_Plan(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Plan, plan.Plan))
	return plan_watched.kinds.Plan(plan_watcher(watcher))
end
local function walk_plan_Snapshot(value, visitor)
	--: is(value, plan.Snapshot)
	--: is(visitor, Visitor)
	--: returns()
	plan_watched.walks.Snapshot(value, plan_visitor(visitor))
end
local function kind_plan_Snapshot(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(plan.Snapshot, plan.Snapshot))
	return plan_watched.kinds.Snapshot(plan_watcher(watcher))
end

function kinds.Declared(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(declared.Declared, declared.Declared))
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
			plan = watching.wrap_async_function(own_plan, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "declared.Declared.plan", on = on(), result = result } --: is(call, Declared_plan)
				return call
			end),
			list_earlier = own_list_earlier and watching.wrap_async_function(own_list_earlier, watching.list(kind_plan_Snapshot(watcher)), watcher.began, function(result)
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
	if call.does == "plan.Plan.carry_out" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Plan.discard" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Snapshot.plan_return" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "declared.Declared.plan" then
		walks.Declared(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	else
		walks.Declared(call.on, visitor)
		watching.walk_result(watching.walk_list(walk_plan_Snapshot))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "plan.Plan.carry_out" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Plan.discard" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Snapshot.plan_return" then
		return plan_watched.to_text(call)
	elseif call.does == "declared.Declared.plan" then
		return texts.Declared(call.on) .. ": plan()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	else
		return texts.Declared(call.on) .. ": list_earlier()" .. watching.result_text(watching.list_text(plan_watched.texts.Snapshot))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
