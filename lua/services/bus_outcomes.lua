-- What the answer of a program on a bus (dbus.calls) is for whoever uses an interface (results).
--
--   bus_outcomes.trouble(problem, is_change) -> a Trouble. is_change: whether the call changes something. One that only looks is never unclear
--   bus_outcomes.ask(steps, is_change, start, fail, next): start(done) begins a call and returns what stops it, as those of dbus.made do: next(answer), or fail(Trouble). A
--     call can't be taken back, so one that changes something and is stopped is unclear
--   bus_outcomes.tell(is_change, start, told) -> a Running: the same for a single call: tells its answer
--   bus_outcomes.tell_done(start, told) -> a Running: the same for one that changes something and has no answer that anybody needs
--   Every call has a time: options { within = bus_outcomes.WITHIN_MS }, as a program that hangs says nothing
local problems = require("dbus.problems")
local results = require("results")

local M = {}

-- Longer than programs take, and shorter than somebody waits. What needs longer, such as a mount that asks for a password, has its own.
M.WITHIN_MS = 30000


function M.trouble(problem, is_change)
	--: is(problem, Optional(problems.Problem))
	--: is(is_change, Boolean)
	if not problem then return results.failed("nothing came back") end
	local why = problem.text ~= "" and problem.text or problem.name or problem.kind
	if is_change and problem.is_done == "unknown" and problem.kind ~= "failed" then return { is = "unclear", why = why } end
	if problem.kind == "not_now" or problem.kind == "absent" or problem.kind == "late" or problem.kind == "gone" or problem.kind == "lost" then return { is = "not now", why = why, again_in_ms = nil } end
	return results.failed(why)
end
--: is_function(M.trouble, { Optional(problems.Problem), Boolean }, { results.Trouble })

function M.ask(steps, is_change, start, fail, next_)
	--: is(steps, results.Steps)
	--: is(is_change, Boolean)
	--: is(fail, Function({ results.Trouble }, {}))
	local is_over = false
	local stop = start(function(answer, problem)
		if is_over then return end
		is_over = true
		if answer == nil then return fail(M.trouble(problem, is_change)) end
		next_(answer)
	end)
	steps.now({ stop = function()
		if is_over then return end
		is_over = true
		stop()
		if is_change then fail({ is = "unclear", why = "it was stopped on the way" }) else fail({ is = "stopped" }) end
	end })
end
--: is_function(M.ask, { results.Steps, Boolean, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }), Function({ results.Trouble }, {}), Function({ T }, {}) }, {})

function M.tell(is_change, start, told)
	--: is(is_change, Boolean)
	--: is(told, results.Told(T))
	local steps = results.steps()
	M.ask(steps, is_change, start, told, function(answer) told(results.done(answer)) end)
	return steps.running
end
--: is_function(M.tell, { Boolean, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }), results.Told(T) }, { results.Running })

function M.tell_done(start, told)
	--: is(told, results.Told(results.Nothing))
	local steps = results.steps()
	M.ask(steps, true, start, told, function() told(results.nothing) end)
	return steps.running
end
--: is_function(M.tell_done, { Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }), results.Told(results.Nothing) }, { results.Running })

return M
