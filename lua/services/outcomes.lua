-- What the outcome of a call to a service (net.service) is for whoever uses an interface (results).
--
--   outcomes.trouble(outcome, is_change) -> a Trouble. is_change: whether the call changes something. One that only looks is never unclear
--   outcomes.expect(is_change, fail, next) -> what a function of lua/services takes as its done: next(answer), or fail(Trouble) if there is none
--   outcomes.no_answer(is_change) -> the Trouble if there was an answer, but not as the service describes its own
local results = require("results")
local services = require("net.service")

local M = {}

--: extends(services.Call, results.Running)

function M.no_answer(is_change)
	--: is(is_change, Boolean)
	if is_change then return { is = "unclear", why = "the answer can't be understood" } end
	return { is = "failed", why = "the answer can't be understood" }
end
--: is_function(M.no_answer, { Boolean }, { results.Trouble })

function M.trouble(outcome, is_change)
	--: is(outcome, services.Outcome)
	--: is(is_change, Boolean)
	if outcome.is == "refused" then return { is = "failed", why = outcome.why ~= "" and outcome.why or outcome.code } end
	if outcome.is == "not now" then return { is = "not now", why = outcome.why, again_in_ms = outcome.after_ms } end
	if outcome.is == "wrong" then return { is = "failed", why = table.concat(outcome.problems, "; ") } end
	if outcome.is == "stopped" then
		if is_change and outcome.was_sent then return { is = "unclear", why = "it was stopped on the way" } end
		return { is = "stopped" }
	end
	if outcome.is == "unclear" then
		if is_change then return { is = "unclear", why = outcome.why } end
		return { is = "not now", why = outcome.why, again_in_ms = nil }
	end
	if outcome.is == "broken" then
		if is_change then return { is = "unclear", why = outcome.why } end
		return { is = "failed", why = outcome.why }
	end
	return M.no_answer(is_change)
end
--: is_function(M.trouble, { services.Outcome, Boolean }, { results.Trouble })

function M.expect(is_change, fail, next_)
	--: is(is_change, Boolean)
	return function(answer, outcome)
		if answer == nil then return fail(M.trouble(outcome, is_change)) end
		next_(answer)
	end
end
--: is_function(M.expect, { Boolean, Function({ results.Trouble }, {}), Function({ T }, {}) }, { Function({ Optional(T), services.Outcome }, {}) })

return M
