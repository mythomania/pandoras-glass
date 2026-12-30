-- From lua/schedules/task.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local task = require("schedules.task")
local results = require("results")
local watching = require("watching")
local plan = require("plans.plan")
local plan_watched = require("plans.plan_watched")

--: Holding_hold = { does = "task.Holding.hold", on = task.Holding, result = Optional(results.Result(results.NoValue)) }
--: Holding_let_go = { does = "task.Holding.let_go", on = task.Holding, result = Optional(results.Result(results.NoValue)) }
--: NotingEnds_plan_change = { does = "task.NotingEnds.plan_change", on = task.NotingEnds, given = Boolean, result = Optional(results.Result(plan.Plan)) }
--: Task_list_due = { does = "task.Task.list_due", on = task.Task, given = task.Span, result = Optional(results.Result(List(Number))) }
--: Task_list_runs = { does = "task.Task.list_runs", on = task.Task, result = Optional(results.Result(task.History)) }
--: Task_run_now = { does = "task.Task.run_now", on = task.Task, result = Optional(results.Result(results.NoValue)) }
--: Tasks_list = { does = "task.Tasks.list", on = task.Tasks, result = Optional(results.Result(List(task.Task))) }
--: Call = OneOf(Holding_hold, Holding_let_go, NotingEnds_plan_change, Task_list_due, Task_list_runs, Task_run_now, Tasks_list, plan_watched.Plan_carry_out, plan_watched.Plan_discard, plan_watched.Snapshot_plan_return)
--: Watcher = { began = watching.CallStartedCallback(Call) }
--: Visitor = { Holding = Optional(Function({ task.Holding }, {})), NotingEnds = Optional(Function({ task.NotingEnds }, {})), Task = Optional(Function({ task.Task }, {})), Tasks = Optional(Function({ task.Tasks }, {})), Plan = Optional(Function({ plan.Plan }, {})), Snapshot = Optional(Function({ plan.Snapshot }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Holding_originals = weak_map() --: is(Holding_originals, Map(task.Holding, task.Holding))
local NotingEnds_originals = weak_map() --: is(NotingEnds_originals, Map(task.NotingEnds, task.NotingEnds))
local Task_originals = weak_map() --: is(Task_originals, Map(task.Task, task.Task))
local Tasks_originals = weak_map() --: is(Tasks_originals, Map(task.Tasks, task.Tasks))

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

function kinds.Outcome(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Outcome, task.Outcome))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Outcome(value)
	--: is(value, task.Outcome)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Run(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Run, task.Run))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Run(value)
	--: is(value, task.Run)
	--: returns(String)
	return watching.fields("Run", watching.field("began_at_unix_seconds", watching.number_text(value.began_at_unix_seconds)) .. watching.field("ended_at_unix_seconds", watching.optional_text(watching.number_text)(value.ended_at_unix_seconds)) .. watching.field("became", texts.Outcome(value.became)) .. watching.field("why", watching.optional_text(watching.quoted)(value.why)))
end

function kinds.History(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.History, task.History))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.History(value)
	--: is(value, task.History)
	--: returns(String)
	return watching.fields("History", watching.field("runs", watching.list_text(texts.Run)(value.runs)) .. watching.field("known_since_unix_seconds", watching.optional_text(watching.number_text)(value.known_since_unix_seconds)))
end

function kinds.Span(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Span, task.Span))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Span(value)
	--: is(value, task.Span)
	--: returns(String)
	return watching.fields("Span", watching.field("from_unix_seconds", watching.number_text(value.from_unix_seconds)) .. watching.field("to_unix_seconds", watching.number_text(value.to_unix_seconds)))
end

function kinds.Holding(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(task.Holding, task.Holding))
	local function unwrap(value)
		--: is(value, task.Holding)
		--: returns(task.Holding)
		return Holding_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.Holding)
		--: returns(task.Holding)
		local own_hold = value.hold
		local own_let_go = value.let_go
		local kept = {} --: is(kept, List(task.Holding))
		local function on() return kept[1] or value end
		local wrapped = {
			is_held = value.is_held,
			hold = watching.wrap_async_function(own_hold, watching.no_value, watcher.began, function(result)
				local call = { does = "task.Holding.hold", on = on(), result = result } --: is(call, Holding_hold)
				return call
			end),
			let_go = watching.wrap_async_function(own_let_go, watching.no_value, watcher.began, function(result)
				local call = { does = "task.Holding.let_go", on = on(), result = result } --: is(call, Holding_let_go)
				return call
			end),
		} --: is(wrapped, task.Holding)
		kept[1] = wrapped
		Holding_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Holding(value)
	--: is(value, task.Holding)
	--: returns(String)
	return watching.fields("Holding", watching.field("is_held", watching.boolean_text(value.is_held)))
end
function walks.Holding(value, visitor)
	--: is(value, task.Holding)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Holding
	if take then take(value) end
end

function kinds.NotingEnds(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(task.NotingEnds, task.NotingEnds))
	local function unwrap(value)
		--: is(value, task.NotingEnds)
		--: returns(task.NotingEnds)
		return NotingEnds_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.NotingEnds)
		--: returns(task.NotingEnds)
		local own_plan_change = value.plan_change
		local kept = {} --: is(kept, List(task.NotingEnds))
		local function on() return kept[1] or value end
		local wrapped = {
			is_noted = value.is_noted,
			plan_change = function(given, told)
			local given_noted = watching.boolean.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_plan_change(watching.boolean.unwrap(given), own_told) end, kind_plan_Plan(watcher), watcher.began, function(result)
				local call = { does = "task.NotingEnds.plan_change", on = on(), given = given_noted, result = result } --: is(call, NotingEnds_plan_change)
				return call
			end)(told)
		end,
		} --: is(wrapped, task.NotingEnds)
		kept[1] = wrapped
		NotingEnds_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.NotingEnds(value)
	--: is(value, task.NotingEnds)
	--: returns(String)
	return watching.fields("NotingEnds", watching.field("is_noted", watching.boolean_text(value.is_noted)))
end
function walks.NotingEnds(value, visitor)
	--: is(value, task.NotingEnds)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.NotingEnds
	if take then take(value) end
end

function kinds.Task(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(task.Task, task.Task))
	local function unwrap(value)
		--: is(value, task.Task)
		--: returns(task.Task)
		return Task_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.Task)
		--: returns(task.Task)
		local own_list_due = value.list_due
		local own_list_runs = value.list_runs
		local own_run_now = value.run_now
		local kept = {} --: is(kept, List(task.Task))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			about = value.about,
			times = value.times,
			makes_up_for_missed = value.makes_up_for_missed,
			list_due = function(given, told)
			local given_noted = kinds.Span(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_list_due(kinds.Span(watcher).unwrap(given), own_told) end, watching.list(watching.number), watcher.began, function(result)
				local call = { does = "task.Task.list_due", on = on(), given = given_noted, result = result } --: is(call, Task_list_due)
				return call
			end)(told)
		end,
			list_runs = own_list_runs and watching.wrap_async_function(own_list_runs, kinds.History(watcher), watcher.began, function(result)
				local call = { does = "task.Task.list_runs", on = on(), result = result } --: is(call, Task_list_runs)
				return call
			end) or nil,
			run_now = watching.wrap_async_function(own_run_now, watching.no_value, watcher.began, function(result)
				local call = { does = "task.Task.run_now", on = on(), result = result } --: is(call, Task_run_now)
				return call
			end),
			holding = watching.optional(kinds.Holding(watcher)).wrap(value.holding),
			noting_ends = watching.optional(kinds.NotingEnds(watcher)).wrap(value.noting_ends),
		} --: is(wrapped, task.Task)
		kept[1] = wrapped
		Task_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Task(value)
	--: is(value, task.Task)
	--: returns(String)
	return watching.fields("Task", watching.field("name", watching.quoted(value.name)) .. watching.field("about", watching.optional_text(watching.quoted)(value.about)) .. watching.field("times", watching.quoted(value.times)) .. watching.field("makes_up_for_missed", watching.boolean_text(value.makes_up_for_missed)) .. watching.field("holding", watching.optional_text(texts.Holding)(value.holding)) .. watching.field("noting_ends", watching.optional_text(texts.NotingEnds)(value.noting_ends)))
end
function walks.Task(value, visitor)
	--: is(value, task.Task)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Task
	if take then take(value) end
	watching.walk_optional(walks.Holding)(value.holding, visitor)
	watching.walk_optional(walks.NotingEnds)(value.noting_ends, visitor)
end

function kinds.Tasks(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(task.Tasks, task.Tasks))
	local function unwrap(value)
		--: is(value, task.Tasks)
		--: returns(task.Tasks)
		return Tasks_originals[value] or value
	end
	local function wrap(value)
		--: is(value, task.Tasks)
		--: returns(task.Tasks)
		local own_list = value.list
		local kept = {} --: is(kept, List(task.Tasks))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.wrap_async_function(own_list, watching.list(kinds.Task(watcher)), watcher.began, function(result)
				local call = { does = "task.Tasks.list", on = on(), result = result } --: is(call, Tasks_list)
				return call
			end),
		} --: is(wrapped, task.Tasks)
		kept[1] = wrapped
		Tasks_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Tasks(_)
	--: is(_, task.Tasks)
	--: returns(String)
	return "Tasks"
end
function walks.Tasks(value, visitor)
	--: is(value, task.Tasks)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Tasks
	if take then take(value) end
end

function kinds.WentWell(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.WentWell, task.WentWell))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.WentWell(value)
	--: is(value, task.WentWell)
	--: returns(String)
	return watching.fields("WentWell", watching.field("last", texts.Run(value.last)))
end

function kinds.Failed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Failed, task.Failed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Failed(value)
	--: is(value, task.Failed)
	--: returns(String)
	return watching.fields("Failed", watching.field("failures", watching.list_text(texts.Run)(value.failures)) .. watching.field("unknown", watching.list_text(texts.Run)(value.unknown)))
end

function kinds.Unknown(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Unknown, task.Unknown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Unknown(value)
	--: is(value, task.Unknown)
	--: returns(String)
	return watching.fields("Unknown", watching.field("runs", watching.list_text(texts.Run)(value.runs)))
end

function kinds.Verdict(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Verdict, task.Verdict))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Verdict(value)
	--: is(value, task.Verdict)
	--: returns(String)
		if value.discriminator == "went well" then return texts.WentWell(value)
		elseif value.discriminator == "failed" then return texts.Failed(value)
		else return texts.Unknown(value) end
end

function kinds.NoneMissed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.NoneMissed, task.NoneMissed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.NoneMissed(value)
	--: is(value, task.NoneMissed)
	--: returns(String)
	return watching.fields("NoneMissed", watching.field("count_due", watching.number_text(value.count_due)))
end

function kinds.SomeMissed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.SomeMissed, task.SomeMissed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SomeMissed(value)
	--: is(value, task.SomeMissed)
	--: returns(String)
	return watching.fields("SomeMissed", watching.field("due", watching.list_text(watching.number_text)(value.due)) .. watching.field("unknown", watching.list_text(watching.number_text)(value.unknown)))
end

function kinds.MissedUnknown(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.MissedUnknown, task.MissedUnknown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MissedUnknown(value)
	--: is(value, task.MissedUnknown)
	--: returns(String)
	return watching.fields("MissedUnknown", watching.field("due", watching.list_text(watching.number_text)(value.due)))
end

function kinds.Missed(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(task.Missed, task.Missed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Missed(value)
	--: is(value, task.Missed)
	--: returns(String)
		if value.discriminator == "none missed" then return texts.NoneMissed(value)
		elseif value.discriminator == "missed" then return texts.SomeMissed(value)
		else return texts.MissedUnknown(value) end
end

function M.Holding(value, watcher)
	--: is(value, task.Holding)
	--: is(watcher, Watcher)
	--: returns(task.Holding)
	return kinds.Holding(watcher).wrap(value)
end

function M.NotingEnds(value, watcher)
	--: is(value, task.NotingEnds)
	--: is(watcher, Watcher)
	--: returns(task.NotingEnds)
	return kinds.NotingEnds(watcher).wrap(value)
end

function M.Task(value, watcher)
	--: is(value, task.Task)
	--: is(watcher, Watcher)
	--: returns(task.Task)
	return kinds.Task(watcher).wrap(value)
end

function M.Tasks(value, watcher)
	--: is(value, task.Tasks)
	--: is(watcher, Watcher)
	--: returns(task.Tasks)
	return kinds.Tasks(watcher).wrap(value)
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
	elseif call.does == "task.Holding.hold" then
		walks.Holding(call.on, visitor)
	elseif call.does == "task.Holding.let_go" then
		walks.Holding(call.on, visitor)
	elseif call.does == "task.NotingEnds.plan_change" then
		walks.NotingEnds(call.on, visitor)
		watching.walk_result(walk_plan_Plan)(call.result, visitor)
	elseif call.does == "task.Task.list_due" then
		walks.Task(call.on, visitor)
	elseif call.does == "task.Task.list_runs" then
		walks.Task(call.on, visitor)
	elseif call.does == "task.Task.run_now" then
		walks.Task(call.on, visitor)
	else
		walks.Tasks(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Task))(call.result, visitor)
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
	elseif call.does == "task.Holding.hold" then
		return texts.Holding(call.on) .. ": hold()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "task.Holding.let_go" then
		return texts.Holding(call.on) .. ": let_go()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "task.NotingEnds.plan_change" then
		return texts.NotingEnds(call.on) .. ": plan_change(" .. watching.boolean_text(call.given) .. ")" .. watching.result_text(plan_watched.texts.Plan)(call.result)
	elseif call.does == "task.Task.list_due" then
		return texts.Task(call.on) .. ": list_due(" .. texts.Span(call.given) .. ")" .. watching.result_text(watching.list_text(watching.number_text))(call.result)
	elseif call.does == "task.Task.list_runs" then
		return texts.Task(call.on) .. ": list_runs()" .. watching.result_text(texts.History)(call.result)
	elseif call.does == "task.Task.run_now" then
		return texts.Task(call.on) .. ": run_now()" .. watching.result_text(watching.nothing_text)(call.result)
	else
		return texts.Tasks(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Task))(call.result)
	end
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
