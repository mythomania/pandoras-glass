-- Reports the outcome of D-Bus calls (dbus.calls) as results. A module that implements an interface of the app over D-Bus uses it for every
-- call.
--
-- A call that was sent can't be taken back. If a call with is_change is canceled or its outcome is unknown, the result is "unclear"; one
-- that only reads never is.
local problems = require("dbus.call_errors")
local results = require("results")

local M = {}

-- For the timeout_ms of every call, because a program that hangs doesn't respond. Calls that wait for the user, such as mounting with a
-- password, need a longer one.
M.CALL_TIMEOUT_MS = 30000


function M.error_result_from_problem(problem, is_change)
	--: is(problem, Optional(problems.Problem))
	--: is(is_change, Boolean)
	--: returns(results.ErrorResult)
	if not problem then return results.failed("nothing came back") end
	local error_message = problem.text ~= "" and problem.text or problem.name or problem.discriminator
	if is_change and problem.execution_status == "unknown" and problem.discriminator ~= "failed" then return { discriminator = "unclear", error_message = error_message } end
	if problem.discriminator == "not_now" or problem.discriminator == "absent" or problem.discriminator == "late" or problem.discriminator == "gone" or problem.discriminator == "lost" then return { discriminator = "not now", error_message = error_message, retry_after_ms = nil } end
	return results.failed(error_message)
end

-- Runs a call as the current operation of the sequence, then calls on_success(value) or on_failure(error_result).
-- start_call(callback): Starts the call and returns a function that cancels it, as the proxies of dbus.service do.
function M.run_call(operation_sequence, is_change, start_call, on_failure, on_success)
	--: is(operation_sequence, results.OperationSequence)
	--: is(is_change, Boolean)
	--: is(on_failure, Function({ results.ErrorResult }, {}))
	--: is(start_call, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: is(on_success, Function({ T }, {}))
	--: returns()
	local is_over = false
	local cancel_call = start_call(function(value, problem)
		if is_over then return end
		is_over = true
		if value == nil then return on_failure(M.error_result_from_problem(problem, is_change)) end
		on_success(value)
	end)
	operation_sequence.set_current_operation({ cancel = function()
		if is_over then return end
		is_over = true
		cancel_call()
		if is_change then on_failure({ discriminator = "unclear", error_message = "it was stopped on the way" }) else on_failure({ discriminator = "stopped" }) end
	end })
end

-- Runs a single call and reports its value.
function M.start_operation(is_change, start_call, callback)
	--: is(is_change, Boolean)
	--: is(callback, results.ResultCallback(T))
	--: is(start_call, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	M.run_call(operation_sequence, is_change, start_call, callback, function(value) callback(results.success(value)) end)
	return operation_sequence.operation
end

-- Runs a single call that changes something, and ignores its value.
function M.start_operation_without_value(start_call, callback)
	--: is(callback, results.ResultCallback(results.NoValue))
	--: is(start_call, Function({ Function({ Optional(T), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	M.run_call(operation_sequence, true, start_call, callback, function() callback(results.success_without_value) end)
	return operation_sequence.operation
end

return M
