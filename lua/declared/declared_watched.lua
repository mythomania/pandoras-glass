-- From lua/declared/declared.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local declared = require("declared.declared")
local results = require("results")
local watching = require("watching")
local plan = require("plans.plan")
local plan_watched = require("plans.plan_watched")

--: Declared_plan = { does = "declared.Declared.plan", on = declared.Declared, result = Optional(results.Result(plan.Plan)) }
--: Declared_list_earlier = { does = "declared.Declared.list_earlier", on = declared.Declared, result = Optional(results.Result(List(plan.Earlier))) }
--: Call = OneOf(Declared_plan, Declared_list_earlier, plan_watched.Plan_carry_out, plan_watched.Plan_give_up, plan_watched.Earlier_plan_return)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Declared = Optional(Function({ declared.Declared }, {})), Plan = Optional(Function({ plan.Plan }, {})), Earlier = Optional(Function({ plan.Earlier }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Declared_originals = weak_map() --: is(Declared_originals, Map(declared.Declared, declared.Declared))

local function plan_watcher(watcher)
	--: is(watcher, Watcher)
	return { began = watcher.began }
end
--: is_function(plan_watcher, { Watcher }, { plan_watched.Watcher })
local function plan_visitor(visitor)
	--: is(visitor, Visitor)
	return { Plan = visitor.Plan, Earlier = visitor.Earlier }
end
--: is_function(plan_visitor, { Visitor }, { plan_watched.Visitor })
local function walk_plan_Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	plan_watched.walks.Plan(value, plan_visitor(visitor))
end
local function kind_plan_Plan(watcher)
	--: is(watcher, Watcher)
	return plan_watched.kinds.Plan(plan_watcher(watcher))
end
local function walk_plan_Earlier(value, visitor)
	--: is(value, plan.Earlier)
	--: is(visitor, Visitor)
	plan_watched.walks.Earlier(value, plan_visitor(visitor))
end
local function kind_plan_Earlier(watcher)
	--: is(watcher, Watcher)
	return plan_watched.kinds.Earlier(plan_watcher(watcher))
end

function kinds.Declared(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, declared.Declared)
		return Declared_originals[value] or value
	end
	--: is_function(unwrap, { declared.Declared }, { declared.Declared })
	local function wrap(value)
		--: is(value, declared.Declared)
		local own_plan = value.plan
		local own_list_earlier = value.list_earlier
		local kept = {} --: is(kept, List(declared.Declared))
		local function on() return kept[1] or value end
		local wrapped = {
			plan = watching.called(own_plan, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "declared.Declared.plan", on = on(), result = result } --: is(call, Declared_plan)
				return call
			end),
			list_earlier = own_list_earlier and watching.called(own_list_earlier, watching.list(kind_plan_Earlier(watcher)), watcher.began, function(result)
				local call = { does = "declared.Declared.list_earlier", on = on(), result = result } --: is(call, Declared_list_earlier)
				return call
			end) or nil,
		} --: is(wrapped, declared.Declared)
		kept[1] = wrapped
		Declared_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { declared.Declared }, { declared.Declared })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Declared, { Watcher }, { watching.Kind(declared.Declared, declared.Declared) })
function texts.Declared(_)
	--: is(_, declared.Declared)
	return "Declared"
end
function walks.Declared(value, visitor)
	--: is(value, declared.Declared)
	--: is(visitor, Visitor)
	local take = visitor.Declared
	if take then take(value) end
end

function M.Declared(value, watcher)
	--: is(value, declared.Declared)
	--: is(watcher, Watcher)
	return kinds.Declared(watcher).wrap(value)
end
--: is_function(M.Declared, { declared.Declared, Watcher }, { declared.Declared })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "plan.Plan.carry_out" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Plan.give_up" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "plan.Earlier.plan_return" then
		plan_watched.visit(call, plan_visitor(visitor))
	elseif call.does == "declared.Declared.plan" then
		walks.Declared(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	else
		walks.Declared(call.on, visitor)
		watching.walk_result(watching.walk_list(walk_plan_Earlier))(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "plan.Plan.carry_out" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Plan.give_up" then
		return plan_watched.to_text(call)
	elseif call.does == "plan.Earlier.plan_return" then
		return plan_watched.to_text(call)
	elseif call.does == "declared.Declared.plan" then
		return texts.Declared(call.on) .. ": plan()" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	else
		return texts.Declared(call.on) .. ": list_earlier()" .. watching.result_text(watching.list_text(plan_watched.texts.Earlier))(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
