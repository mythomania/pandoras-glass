-- From lua/declared/declared.lua. Made by tools/watched/write.lua: don't change it here.
local declared = require("declared.declared")
local plans = require("plans.plan")
local plans_watched = require("plans.plan_watched")
local results = require("results")
local watching = require("watching")

--: Declared_plan = { does = "declared.Declared.plan", on = declared.Declared, result = Optional(results.Result(plans.Plan)) }
--: Declared_list_earlier = { does = "declared.Declared.list_earlier", on = declared.Declared, result = Optional(results.Result(List(plans.Earlier))) }
--: Call = OneOf(Declared_plan, Declared_list_earlier, plans_watched.Call)
--: Watcher = { began = Function({ Call }, { Function({ Call }, {}) }) }
--: Visitor = { Declared = Optional(Function({ declared.Declared }, {})), plans = Optional(plans_watched.Visitor) }

local kinds, texts, walks, M = {}, {}, {}, {}
function walks.plans_Earlier(value, visitor)
	--: is(value, plans.Earlier)
	--: is(visitor, Visitor)
	local its = visitor.plans
	if its then plans_watched.walks.Earlier(value, its) end
end
function walks.plans_Plan(value, visitor)
	--: is(value, plans.Plan)
	--: is(visitor, Visitor)
	local its = visitor.plans
	if its then plans_watched.walks.Plan(value, its) end
end
-- What each wrapped one was, for when it's given back.
local Declared_originals = weak_map() --: is(Declared_originals, Map(declared.Declared, declared.Declared))

local function watcher_of_plans(watcher)
	--: is(watcher, Watcher)
	return { began = function(call)
		local went_on = watcher.began(call)
		return function(now) went_on(now) end
	end }
end
--: is_function(watcher_of_plans, { Watcher }, { plans_watched.Watcher })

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
			plan = watching.called(own_plan, plans_watched.kinds.Plan(watcher_of_plans(watcher)), watcher.began, function(result)
				local call = { does = "declared.Declared.plan", on = on(), result = result } --: is(call, Declared_plan)
				return call
			end),
			list_earlier = own_list_earlier and watching.called(own_list_earlier, watching.list(plans_watched.kinds.Earlier(watcher_of_plans(watcher))), watcher.began, function(result)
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
	if call.does == "declared.Declared.plan" then
		walks.Declared(call.on, visitor)
		watching.walk_result(walks.plans_Plan)(call.result, visitor)
	elseif call.does == "declared.Declared.list_earlier" then
		walks.Declared(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.plans_Earlier))(call.result, visitor)
	else
		local its = visitor.plans
		if its then plans_watched.visit(call, its) end
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "declared.Declared.plan" then
		return texts.Declared(call.on) .. ": plan()" .. watching.result_text(plans_watched.texts.Plan)(call.result)
	elseif call.does == "declared.Declared.list_earlier" then
		return texts.Declared(call.on) .. ": list_earlier()" .. watching.result_text(watching.list_text(plans_watched.texts.Earlier))(call.result)
	else
		return plans_watched.to_text(call)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
