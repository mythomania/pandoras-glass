-- What the outcome of a call to a service (net.service) is for whoever uses an interface (results).
--
--   outcomes.trouble(outcome, is_change) -> a Trouble. is_change: whether the call changes something. One that only looks is never unclear
--   outcomes.expect(is_change, fail, next) -> what a function of lua/services takes as its done: next(answer), or fail(Trouble) if there is none
--   outcomes.no_answer(is_change) -> the Trouble if there was an answer, but not as the service describes its own
local results = require("results")
local services = require("net.service")

local M = {}

--: extends(services.Call, results.Operation)

function M.no_answer(is_change)
	--: is(is_change, Boolean)
	--: returns(results.ErrorResult)
	if is_change then return { discriminator = "unclear", error_message = "the answer can't be understood" } end
	return { discriminator = "failed", error_message = "the answer can't be understood" }
end

function M.error_result_from_outcome(outcome, is_change)
	--: is(outcome, services.CallOutcome)
	--: is(is_change, Boolean)
	--: returns(results.ErrorResult)
	if outcome.discriminator == "refused" then return { discriminator = "failed", error_message = outcome.error_message ~= "" and outcome.error_message or outcome.code } end
	if outcome.discriminator == "not now" then return { discriminator = "not now", error_message = outcome.error_message, retry_after_ms = outcome.after_ms } end
	if outcome.discriminator == "wrong" then return { discriminator = "failed", error_message = table.concat(outcome.problems, "; ") } end
	if outcome.discriminator == "stopped" then
		if is_change and outcome.was_sent then return { discriminator = "unclear", error_message = "it was stopped on the way" } end
		return { discriminator = "stopped" }
	end
	if outcome.discriminator == "unclear" then
		if is_change then return { discriminator = "unclear", error_message = outcome.error_message } end
		return { discriminator = "not now", error_message = outcome.error_message, retry_after_ms = nil }
	end
	if outcome.discriminator == "broken" then
		if is_change then return { discriminator = "unclear", error_message = outcome.error_message } end
		return { discriminator = "failed", error_message = outcome.error_message }
	end
	return M.no_answer(is_change)
end

function M.expect(is_change, fail, next_)
	--: is(is_change, Boolean)
	--: is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ T }, {}))
	--: returns(Function({ Optional(T), services.CallOutcome }, {}))
	return function(answer, outcome)
		if answer == nil then return fail(M.error_result_from_outcome(outcome, is_change)) end
		next_(answer)
	end
end

return M
