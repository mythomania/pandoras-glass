-- What runs at certain times and then ends, such as a backup each night.
--
--   Tasks: list(told)
--   Task:
--     name, about. times: when it runs, as it's written where it comes from, for people
--     list_due(span, told): when it is to run in that time, the earliest first, also in the past, and whether or not it did. At most MOST_DUE
--     list_runs(told): the History that is still known. nil where nobody keeps that: then nobody can say whether it ran
--     makes_up_for_missed: whether what was due while the computer was off or asleep is run once it's on again: once, however often it was due
--     run_now(told): done once it has begun. What became of it is in list_runs
--     holding: nil where that can't be. hold(told): a run that is under way ends as always, and no other begins, also after the computer was off. let_go(told): what was due
--       in between is not made up for, unless makes_up_for_missed. is_held is as it was when the Task was told
--     noting_ends: nil where how a run ends is noted anyway, or can't be. is_noted: whether it is for the runs from now on. plan_change(whether, told): a Plan that shows what is written for it
--       before it is. Only for a person who has chosen it, as it changes what was written by somebody
--   History: runs: the newest first. known_since_unix_seconds: each run that began after that is in it; nil if nobody can say since when. No runs and no known_since: nobody knows anything
--   Run: ended_at_unix_seconds: nil while it runs, or if nobody knows. became: "cut short": it was ended from outside, such as when the computer went off. "unknown": nobody knows what became of it, or even
--       whether it has ended. An impl never says "went well" or "running" of what it only supposes
--     why: for people, nil if there is nothing to say
--
-- What nobody can tell is told as that, and never as if all were well: whoever asks has to handle each `discriminator`.
--   tasks.find_failures(tools, task, told) -> a Running: tells a Verdict on the runs since the last one that went well:
--     "went well": that was the last one, but for one that is under way
--     "failed": failures: those that failed or were cut short, the newest first. unknown: those in between of which nobody knows, or that still go on although another has begun
--     "unknown": nobody knows of a failure, nor that all is well. runs: those that it's about; none: nobody knows that it ever ran
--   tasks.find_missed(task, span, slack_seconds, told) -> a Running: tells a Missed on the times when it was due and no run began until slack_seconds later, nor before the next one was due:
--     "none missed": count_due: how often it was due. 0 is no proof of anything
--     "missed": due: those times. unknown: those before anybody kept the runs, of which nobody can say it
--     "unknown": none that is known to be missed, but nobody can say it of due
--     What is due less than slack_seconds before the end of span can still come, and isn't told. That a task is newer than span nobody knows: it looks missed then
--   Both fail for a task without list_runs
local plans = require("change_plans.change_plan")
local results = require("results")

local M = {}

M.MOST_DUE = 1000

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Outcome = OneOf("running", "went well", "failed", "cut short", "unknown")
--: Run = { began_at_unix_seconds = Number, ended_at_unix_seconds = Optional(Number), became = Outcome, why = Optional(String) }
--: History = { runs = List(Run), known_since_unix_seconds = Optional(Number) }
--: Span = { from_unix_seconds = Number, to_unix_seconds = Number }
local Holding = {} --: is_interface(Holding)
Holding.is_held = {} --: is_interface_field(Holding.is_held, Boolean)
function Holding.hold(on_holding_hold_result)
	--: is(on_holding_hold_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Holding.let_go(on_holding_let_go_result)
	--: is(on_holding_let_go_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local NotingEnds = {} --: is_interface(NotingEnds)
NotingEnds.is_noted = {} --: is_interface_field(NotingEnds.is_noted, Boolean)
function NotingEnds.plan_change(should_note_run_ends, on_noting_ends_plan_change_result)
	--: is(should_note_run_ends, Boolean)
	--: is(on_noting_ends_plan_change_result, results.ResultCallback(plans.ChangePlan))
	--: returns(Running)
end
local Task = {} --: is_interface(Task)
Task.name = {} --: is_interface_field(Task.name, String)
Task.about = {} --: is_interface_field(Task.about, Optional(String))
Task.times = {} --: is_interface_field(Task.times, String)
Task.makes_up_for_missed = {} --: is_interface_field(Task.makes_up_for_missed, Boolean)
function Task.list_due(due_time_span, on_task_list_due_result)
	--: is(due_time_span, Span)
	--: is(on_task_list_due_result, results.ResultCallback(List(Number)))
	--: returns(Running)
end
Task.list_runs = {} --: is_interface_field(Task.list_runs, Optional(Function({ results.ResultCallback(History) }, { Running })))
function Task.run_now(on_task_run_now_result)
	--: is(on_task_run_now_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
Task.holding = {} --: is_interface_field(Task.holding, Optional(Holding))
Task.noting_ends = {} --: is_interface_field(Task.noting_ends, Optional(NotingEnds))
local Tasks = {} --: is_interface(Tasks)
function Tasks.list(on_tasks_list_result)
	--: is(on_tasks_list_result, results.ResultCallback(List(Task)))
	--: returns(Running)
end
--: WentWell = { discriminator = "went well", last = Run }
--: Failed = { discriminator = "failed", failures = List(Run), unknown = List(Run) }
--: Unknown = { discriminator = "unknown", runs = List(Run) }
--: Verdict = OneOf(WentWell, Failed, Unknown)
--: NoneMissed = { discriminator = "none missed", count_due = Number }
--: SomeMissed = { discriminator = "missed", due = List(Number), unknown = List(Number) }
--: MissedUnknown = { discriminator = "unknown", due = List(Number) }
--: Missed = OneOf(NoneMissed, SomeMissed, MissedUnknown)

-- All of a span, however often it's due.
local function list_all_due(steps, task, span, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(task, Task)
	--: is(span, Span)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ List(Number) }, {}))
	--: returns()
	local all = {} --: is(all, List(Number))
	local function part(from)
		--: is(from, Number)
		--: returns()
		steps.set_current_operation(task.list_due({ from_unix_seconds = from, to_unix_seconds = span.to_unix_seconds }, function(due)
			--: is(due, results.Result(List(Number)))
			if due.discriminator ~= "done" then return fail(due) end
			for _, at in ipairs(due.value) do all[#all + 1] = at end
			local last = due.value[M.MOST_DUE]
			if last and last < span.to_unix_seconds then part(last + 1) else next_(all) end
		end))
	end
	part(span.from_unix_seconds)
end

function M.find_missed(task, span, slack_seconds, told)
	--: is(task, Task)
	--: is(span, Span)
	--: is(slack_seconds, Number)
	--: is(told, results.ResultCallback(Missed))
	--: returns(Running)
	local steps, list_runs = results.create_operation_sequence(), task.list_runs
	list_all_due(steps, task, span, told, function(due)
		if not list_runs then return told(results.failed("nobody keeps when this ran")) end
		steps.set_current_operation(list_runs(function(history)
			--: is(history, results.Result(History))
			if history.discriminator ~= "done" then return told(history) end
			local missed, unknown, begins, count, next_run = {}, {}, {}, 0, 1
			--: is(missed, List(Number)); is(unknown, List(Number)); is(begins, List(Number))
			for _, run in ipairs(history.value.runs) do begins[#begins + 1] = run.began_at_unix_seconds end
			table.sort(begins)
			local since = history.value.known_since_unix_seconds
			for i, at in ipairs(due) do
				local last = at + slack_seconds
				local following = due[i + 1]
				if following and following < last then last = following end
				if last > span.to_unix_seconds then break end
				count = count + 1
				local begin = begins[next_run]
				while begin and begin < at do
					next_run = next_run + 1
					begin = begins[next_run]
				end
				if not begin or begin > last then
					if since and at >= since then missed[#missed + 1] = at else unknown[#unknown + 1] = at end
				end
			end
			local verdict = { discriminator = "none missed", count_due = count } --: is(verdict, Missed)
			if #missed > 0 then verdict = { discriminator = "missed", due = missed, unknown = unknown }
			elseif #unknown > 0 then verdict = { discriminator = "unknown", due = unknown } end
			told(results.success(verdict))
		end))
	end)
	return steps.operation
end

function M.find_failures(tools, task, told)
	--: is(tools, results.EventLoop)
	--: is(task, Task)
	--: is(told, results.ResultCallback(Verdict))
	--: returns(Running)
	local list_runs = task.list_runs
	if not list_runs then return results.deliver_later(tools, told, results.failed("nobody keeps when this ran")) end
	return list_runs(function(history)
		--: is(history, results.Result(History))
		if history.discriminator ~= "done" then return told(history) end
		local failures, unknown, under_way, last = {}, {}, nil, nil
		--: is(failures, List(Run)); is(unknown, List(Run)); is(under_way, Optional(Run)); is(last, Optional(Run))
		for i, run in ipairs(history.value.runs) do
			if run.became == "went well" then
				last = run
				break
			end
			if run.became == "failed" or run.became == "cut short" then failures[#failures + 1] = run
			elseif run.became == "running" and i == 1 then under_way = run
			else unknown[#unknown + 1] = run end
		end
		local verdict = { discriminator = "unknown", runs = unknown } --: is(verdict, Verdict)
		if #failures > 0 then verdict = { discriminator = "failed", failures = failures, unknown = unknown }
		elseif #unknown == 0 and last then verdict = { discriminator = "went well", last = last }
		elseif #unknown == 0 and under_way then verdict = { discriminator = "unknown", runs = { under_way } } end
		told(results.success(verdict))
	end)
end

M.Holding, M.NotingEnds, M.Task, M.Tasks = Holding, NotingEnds, Task, Tasks
M.task_interface_function_effects = {
	[Holding.hold] = { is_safe_to_repeat = true },
	[Holding.let_go] = { is_safe_to_repeat = true },
	[Task.list_due] = { changes_nothing_observable = true },
	[Task.list_runs] = { changes_nothing_observable = true },
	[Tasks.list] = { changes_nothing_observable = true },
}
--: is(M.task_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
