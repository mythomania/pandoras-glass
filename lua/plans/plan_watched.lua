-- From lua/plans/plan.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local plan = require("plans.plan")
local results = require("results")
local watching = require("watching")

--: Plan_carry_out = { does = "plan.Plan.carry_out", on = plan.Plan, result = Optional(results.Result(results.Nothing)) }
--: Plan_give_up = { does = "plan.Plan.give_up", on = plan.Plan, result = Optional(results.Result(results.Nothing)) }
--: Earlier_plan_return = { does = "plan.Earlier.plan_return", on = plan.Earlier, result = Optional(results.Result(plan.Plan)) }
--: Call = OneOf(Plan_carry_out, Plan_give_up, Earlier_plan_return)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Plan = Optional(Function({ plan.Plan }, {})), Earlier = Optional(Function({ plan.Earlier }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Plan_originals = weak_map() --: is(Plan_originals, Map(plan.Plan, plan.Plan))
local Earlier_originals = weak_map() --: is(Earlier_originals, Map(plan.Earlier, plan.Earlier))

function kinds.ChangeKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ChangeKind, { Watcher }, { watching.Kind(plan.ChangeKind, plan.ChangeKind) })
function texts.ChangeKind(value)
	--: is(value, plan.ChangeKind)
	return watching.quoted(value)
end

function kinds.Change(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Change, { Watcher }, { watching.Kind(plan.Change, plan.Change) })
function texts.Change(value)
	--: is(value, plan.Change)
	return watching.fields("Change", watching.field("is", texts.ChangeKind(value.is)) .. watching.field("what", watching.quoted(value.what)) .. watching.field("from", watching.optional_text(watching.quoted)(value.from)) .. watching.field("to", watching.optional_text(watching.quoted)(value.to)) .. watching.field("waits_for_restart", watching.boolean_text(value.waits_for_restart)))
end

function kinds.Lost(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Lost, { Watcher }, { watching.Kind(plan.Lost, plan.Lost) })
function texts.Lost(value)
	--: is(value, plan.Lost)
	return watching.fields("Lost", watching.field("what", watching.quoted(value.what)) .. watching.field("why", watching.quoted(value.why)))
end

function kinds.Plan(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, plan.Plan)
		return Plan_originals[value] or value
	end
	--: is_function(unwrap, { plan.Plan }, { plan.Plan })
	local function wrap(value)
		--: is(value, plan.Plan)
		local own_carry_out = value.carry_out
		local own_give_up = value.give_up
		local kept = {} --: is(kept, List(plan.Plan))
		local function on() return kept[1] or value end
		local wrapped = {
			changes = value.changes,
			losses = value.losses,
			unknowns = value.unknowns,
			download_bytes = value.download_bytes,
			carry_out = watching.called(own_carry_out, watching.nothing, watcher.began, function(result)
				local call = { does = "plan.Plan.carry_out", on = on(), result = result } --: is(call, Plan_carry_out)
				return call
			end),
			give_up = own_give_up and watching.called(own_give_up, watching.nothing, watcher.began, function(result)
				local call = { does = "plan.Plan.give_up", on = on(), result = result } --: is(call, Plan_give_up)
				return call
			end) or nil,
		} --: is(wrapped, plan.Plan)
		kept[1] = wrapped
		Plan_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { plan.Plan }, { plan.Plan })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Plan, { Watcher }, { watching.Kind(plan.Plan, plan.Plan) })
function texts.Plan(value)
	--: is(value, plan.Plan)
	return watching.fields("Plan", watching.field("changes", watching.list_text(texts.Change)(value.changes)) .. watching.field("losses", watching.list_text(texts.Lost)(value.losses)) .. watching.field("unknowns", watching.list_text(watching.quoted)(value.unknowns)) .. watching.field("download_bytes", watching.optional_text(watching.number_text)(value.download_bytes)))
end
function walks.Plan(value, visitor)
	--: is(value, plan.Plan)
	--: is(visitor, Visitor)
	local take = visitor.Plan
	if take then take(value) end
end

function kinds.Earlier(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, plan.Earlier)
		return Earlier_originals[value] or value
	end
	--: is_function(unwrap, { plan.Earlier }, { plan.Earlier })
	local function wrap(value)
		--: is(value, plan.Earlier)
		local own_plan_return = value.plan_return
		local kept = {} --: is(kept, List(plan.Earlier))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			made_at_unix_seconds = value.made_at_unix_seconds,
			is_current = value.is_current,
			plan_return = watching.called(own_plan_return, kinds.Plan(watcher), watcher.began, function(result)
				local call = { does = "plan.Earlier.plan_return", on = on(), result = result } --: is(call, Earlier_plan_return)
				return call
			end),
		} --: is(wrapped, plan.Earlier)
		kept[1] = wrapped
		Earlier_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { plan.Earlier }, { plan.Earlier })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Earlier, { Watcher }, { watching.Kind(plan.Earlier, plan.Earlier) })
function texts.Earlier(value)
	--: is(value, plan.Earlier)
	return watching.fields("Earlier", watching.field("name", watching.quoted(value.name)) .. watching.field("made_at_unix_seconds", watching.optional_text(watching.number_text)(value.made_at_unix_seconds)) .. watching.field("is_current", watching.boolean_text(value.is_current)))
end
function walks.Earlier(value, visitor)
	--: is(value, plan.Earlier)
	--: is(visitor, Visitor)
	local take = visitor.Earlier
	if take then take(value) end
end

function M.Plan(value, watcher)
	--: is(value, plan.Plan)
	--: is(watcher, Watcher)
	return kinds.Plan(watcher).wrap(value)
end
--: is_function(M.Plan, { plan.Plan, Watcher }, { plan.Plan })

function M.Earlier(value, watcher)
	--: is(value, plan.Earlier)
	--: is(watcher, Watcher)
	return kinds.Earlier(watcher).wrap(value)
end
--: is_function(M.Earlier, { plan.Earlier, Watcher }, { plan.Earlier })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "plan.Plan.carry_out" then
		walks.Plan(call.on, visitor)
	elseif call.does == "plan.Plan.give_up" then
		walks.Plan(call.on, visitor)
	else
		walks.Earlier(call.on, visitor)
		watching.walk_result(walks.Plan)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "plan.Plan.carry_out" then
		return texts.Plan(call.on) .. ": carry_out()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "plan.Plan.give_up" then
		return texts.Plan(call.on) .. ": give_up()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Earlier(call.on) .. ": plan_return()" .. watching.result_text(texts.Plan)(call.result)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
