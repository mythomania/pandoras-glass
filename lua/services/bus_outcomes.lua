-- What the answer of a program on a bus (dbus.calls) is for whoever uses an interface (results).
--
--   bus_outcomes.trouble(problem, is_change) -> a Trouble. is_change: whether the call changes something. One that only looks is never unclear
--   bus_outcomes.ask(steps, is_change, start, fail, next): start(done) begins a call and returns what stops it, as those of dbus.made do: next(answer), or fail(Trouble). A
--     call can't be taken back, so one that changes something and is stopped is unclear
--   bus_outcomes.tell(is_change, start, told) -> a Running: the same for a single call: tells its answer
--   bus_outcomes.tell_done(start, told) -> a Running: the same for one that changes something and has no answer that anybody needs
--   Every call has a time: options { within = bus_outcomes.WITHIN_MS }, as a program that hangs says nothing
local problems = require("dbus.call_errors")
local results = require("results")

local M = {}

-- Longer than programs take, and shorter than somebody waits. What needs longer, such as a mount that asks for a password, has its own.
M.WITHIN_MS = 30000


function M.error_result_from_problem(problem, is_change)
	--: is(problem, Optional(problems.Problem))
	--: is(is_change, Boolean)
	--: returns(results.ErrorResult)
	if not problem then return results.failed("nothing came back") end
	local why = problem.text ~= "" and problem.text or problem.name or problem.discriminator
	if is_change and problem.execution_status == "unknown" and problem.discriminator ~= "failed" then return { discriminator = "unclear", error_message = why } end
	if problem.discriminator == "not_now" or problem.discriminator == "absent" or problem.discriminator == "late" or problem.discriminator == "gone" or problem.discriminator == "lost" then return { discriminator = "not now", error_message = why, retry_after_ms = nil } end
	return results.failed(why)
end

function M.ask(steps, is_change, start, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(is_change, Boolean)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(start, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: is(next_, Function({ T }, {}))
	--: returns()
	local is_over = false
	local stop = start(function(answer, problem)
		if is_over then return end
		is_over = true
		if answer == nil then return fail(M.error_result_from_problem(problem, is_change)) end
		next_(answer)
	end)
	steps.set_current_operation({ cancel = function()
		if is_over then return end
		is_over = true
		stop()
		if is_change then fail({ discriminator = "unclear", error_message = "it was stopped on the way" }) else fail({ discriminator = "stopped" }) end
	end })
end

function M.start_call(is_change, start, told)
	--: is(is_change, Boolean)
	--: is(told, results.ResultCallback(T))
	--: is(start, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: returns(results.Operation)
	local steps = results.create_operation_sequence()
	M.ask(steps, is_change, start, told, function(answer) told(results.success(answer)) end)
	return steps.operation
end

function M.tell_done(start, told)
	--: is(told, results.ResultCallback(results.NoValue))
	--: is(start, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: returns(results.Operation)
	local steps = results.create_operation_sequence()
	M.ask(steps, true, start, told, function() told(results.success_without_value) end)
	return steps.operation
end

return M
