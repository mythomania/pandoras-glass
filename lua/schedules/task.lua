-- What runs at certain times and then ends, such as a backup each night.
--
--   Tasks: list(told)
--   Task:
--     name, about. times: when it runs, as it's written where it comes from, for people
--     list_due(span, told): when it is to run in that time, the earliest first, also in the past, and whether or not it did. At most MOST_DUE
--     list_runs(told): those that are still known, the newest first. nil where nobody keeps that: then nobody can say whether it ran
--     makes_up_for_missed: whether what was due while the computer was off or asleep is run once it's on again: once, however often it was due
--     run_now(told): done once it has begun. What became of it is in list_runs
--     holding: nil where that can't be. hold(told): a run that is under way ends as always, and no other begins, also after the computer was off. let_go(told): what was due
--       in between is not made up for, unless makes_up_for_missed. is_held is as it was when the Task was told
--   Run: ended_at_unix_seconds: nil while it runs, or if nobody knows. became: "cut short": it was ended from outside, such as when the computer went off. "ended": nobody knows how
--     why: for people, nil if there is nothing to say or nobody knows
--
--   tasks.find_missed(task, span, slack_seconds, told) -> a Running: the times when it was due and no run began until slack_seconds later, nor before the next one was due.
--     It fails for a task without list_runs. Runs of which nobody knows any more look like missed ones: span shouldn't begin before the oldest run that is known
--   tasks.find_failures(tools, task, told) -> a Running: the runs since the last one that went well that didn't, the newest first. Those of which nobody knows are left out
local results = require("results")

local M = {}

M.MOST_DUE = 1000

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Outcome = OneOf("running", "went well", "failed", "cut short", "ended")
--: Run = { began_at_unix_seconds = Number, ended_at_unix_seconds = Optional(Number), became = Outcome, why = Optional(String) }
--: Span = { from_unix_seconds = Number, to_unix_seconds = Number }
--: Holding = { is_held = Boolean, hold = Function({ results.Told(Nothing) }, { Running }), let_go = Function({ results.Told(Nothing) }, { Running }) }
--: Task = { name = String, about = Optional(String), times = String, makes_up_for_missed = Boolean, list_due = Function({ Span, results.Told(List(Number)) }, { Running }), list_runs = Optional(Function({ results.Told(List(Run)) }, { Running })), run_now = Function({ results.Told(Nothing) }, { Running }), holding = Optional(Holding) }
--: Tasks = { list = Function({ results.Told(List(Task)) }, { Running }) }

function M.find_missed(task, span, slack_seconds, told)
	--: is(task, Task)
	--: is(span, Span)
	--: is(slack_seconds, Number)
	--: is(told, results.Told(List(Number)))
	local steps, list_runs = results.steps(), task.list_runs
	steps.now(task.list_due(span, function(due)
		--: is(due, results.Result(List(Number)))
		if due.is ~= "done" then return told(due) end
		if not list_runs then return told(results.failed("nobody keeps when this ran")) end
		steps.now(list_runs(function(runs)
			--: is(runs, results.Result(List(Run)))
			if runs.is ~= "done" then return told(runs) end
			local missed = {} --: is(missed, List(Number))
			for i, at in ipairs(due.value) do
				local last, is_met = at + slack_seconds, false
				local following = due.value[i + 1]
				if following and following < last then last = following end
				-- What is due at the very end can still come.
				if last > span.to_unix_seconds then break end
				for _, run in ipairs(runs.value) do is_met = is_met or run.began_at_unix_seconds >= at and run.began_at_unix_seconds <= last end
				if not is_met then missed[#missed + 1] = at end
			end
			told(results.done(missed))
		end))
	end))
	return steps.running
end
--: is_function(M.find_missed, { Task, Span, Number, results.Told(List(Number)) }, { Running })

function M.find_failures(tools, task, told)
	--: is(tools, results.Tools)
	--: is(task, Task)
	--: is(told, results.Told(List(Run)))
	local list_runs = task.list_runs
	if not list_runs then return results.later(tools, told, results.failed("nobody keeps when this ran")) end
	return list_runs(function(runs)
		--: is(runs, results.Result(List(Run)))
		if runs.is ~= "done" then return told(runs) end
		local bad = {} --: is(bad, List(Run))
		for _, run in ipairs(runs.value) do
			if run.became == "went well" then break end
			if run.became ~= "running" and run.became ~= "ended" then bad[#bad + 1] = run end
		end
		told(results.done(bad))
	end)
end
--: is_function(M.find_failures, { results.Tools, Task, results.Told(List(Run)) }, { Running })

return M
