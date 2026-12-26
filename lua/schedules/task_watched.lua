-- From lua/schedules/task.lua. Made by tools/watched/write.lua: don't change it here.
local task = require("schedules.task")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Holding_originals = weak_map() --: is(Holding_originals, Map(task.Holding, task.Holding))
local Task_originals = weak_map() --: is(Task_originals, Map(task.Task, task.Task))
local Tasks_originals = weak_map() --: is(Tasks_originals, Map(task.Tasks, task.Tasks))

function kinds.Outcome(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, task.Outcome)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, task.Outcome)
		return value
	end, unwrap = function(value)
		--: is(value, task.Outcome)
		return value
	end }
end
--: is_function(kinds.Outcome, { Watcher }, { watching.Kind(task.Outcome) })

function kinds.Run(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, task.Run)
		return "Run { began_at_unix_seconds = " .. watching.number.describe(value.began_at_unix_seconds) .. ", ended_at_unix_seconds = " .. watching.optional(watching.number).describe(value.ended_at_unix_seconds) .. ", became = " .. kinds.Outcome(watcher).describe(value.became) .. ", why = " .. watching.optional(watching.text(watcher, "Run.why")).describe(value.why) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Run, { Watcher }, { watching.Kind(task.Run) })

function kinds.Span(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, task.Span)
		return "Span { from_unix_seconds = " .. watching.number.describe(value.from_unix_seconds) .. ", to_unix_seconds = " .. watching.number.describe(value.to_unix_seconds) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Span, { Watcher }, { watching.Kind(task.Span) })

function kinds.Holding(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, task.Holding)
		return "Holding { is_held = " .. watching.boolean.describe(value.is_held) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, task.Holding)
		return Holding_originals[value] or value
	end, wrap = function(value)
		--: is(value, task.Holding)
		local function on() return describe(value) end
		local wrapped = {
			is_held = value.is_held,
			hold = watching.called(watcher, on, "hold", value.hold, watching.nothing),
			let_go = watching.called(watcher, on, "let_go", value.let_go, watching.nothing),
		} --: is(wrapped, task.Holding)
		Holding_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Holding, { Watcher }, { watching.Kind(task.Holding) })

function kinds.Task(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, task.Task)
		return "Task { name = " .. watching.text(watcher, "Task.name").describe(value.name) .. ", about = " .. watching.optional(watching.text(watcher, "Task.about")).describe(value.about) .. ", times = " .. watching.text(watcher, "Task.times").describe(value.times) .. ", makes_up_for_missed = " .. watching.boolean.describe(value.makes_up_for_missed) .. ", holding = " .. watching.optional(kinds.Holding(watcher)).describe(value.holding) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, task.Task)
		return Task_originals[value] or value
	end, wrap = function(value)
		--: is(value, task.Task)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			about = value.about,
			times = value.times,
			makes_up_for_missed = value.makes_up_for_missed,
			list_due = watching.called_with(watcher, on, "list_due", value.list_due, kinds.Span(watcher), watching.list(watching.number)),
			list_runs = value.list_runs and watching.called(watcher, on, "list_runs", value.list_runs, watching.list(kinds.Run(watcher))) or nil,
			run_now = watching.called(watcher, on, "run_now", value.run_now, watching.nothing),
			holding = watching.optional(kinds.Holding(watcher)).wrap(value.holding),
		} --: is(wrapped, task.Task)
		Task_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Task, { Watcher }, { watching.Kind(task.Task) })

function kinds.Tasks(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Tasks"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, task.Tasks)
		return Tasks_originals[value] or value
	end, wrap = function(value)
		--: is(value, task.Tasks)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Task(watcher))),
		} --: is(wrapped, task.Tasks)
		Tasks_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Tasks, { Watcher }, { watching.Kind(task.Tasks) })

function M.Tasks(value, watcher)
	--: is(value, task.Tasks)
	--: is(watcher, Watcher)
	return kinds.Tasks(watcher).wrap(value)
end
--: is_function(M.Tasks, { task.Tasks, Watcher }, { task.Tasks })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
