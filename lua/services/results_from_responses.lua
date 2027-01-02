-- Reports the outcomes of service calls (net.service) as results. A module that implements an interface of the app over a service uses it
-- for every call.
--
-- is_change: Whether the call changes something. If the outcome of such a call isn't known, the result is "unclear"; one that only reads
-- never is.
local results = require("results")
local services = require("net.service")

local M = {}

-- For a response that doesn't have the form that the service describes.
function M.error_result_for_invalid_response(is_change)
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
	if outcome.discriminator == "not now" then return { discriminator = "not now", error_message = outcome.error_message, retry_after_ms = outcome.retry_after_ms } end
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
	return M.error_result_for_invalid_response(is_change)
end

-- Returns the callback for a function of a generated service module. It calls on_success(value) or on_failure(error_result).
function M.create_response_callback(is_change, on_failure, on_success)
	--: is(is_change, Boolean)
	--: is(on_failure, Function({ results.ErrorResult }, {})); is(on_success, Function({ T }, {}))
	--: returns(Function({ Optional(T), services.CallOutcome }, {}))
	return function(value, outcome)
		if value == nil then return on_failure(M.error_result_from_outcome(outcome, is_change)) end
		on_success(value)
	end
end

return M
