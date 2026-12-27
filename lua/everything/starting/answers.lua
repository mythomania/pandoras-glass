-- What a start with `do` waits for (docs/asking.md): the result of its action, by the ticket that it handed over with the action. The connection is only for
-- waiting, so each side learns when the other is gone; what is asked for travels as a file, as paths to open do (everything.asked).
--
--   answers({ serve, path, wake, now_ms, log }) -> Answers. serve: linux.answering's; path: of the socket file
--   expect(ticket) -> Expected: an action was asked for with this ticket. finish(status, text): its result, once; status: asked.EXIT, text: what the caller prints
--     gone(heard): heard() once nobody waits for it any more: the caller ended, or never came
--   stop(): the program is over
local asked = require("everything.asked")

-- Somebody who hands over an action connects right afterwards. So long a result is kept for a caller that hasn't come yet, and so long an action counts as
-- waited for before anybody has (ms).
local KEPT_MS = 30000

local answering = require("linux.answering")

--: Options = { serve = Function({ String, Function({ String, answering.Waiter }, {}) }, { Optional(Function({}, {})), Optional(String) }), path = String, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: Expected = { finish = Function({ Number, String }, {}), gone = Function({ Function({}, {}) }, {}) }
--: Answers = { expect = Function({ String }, { Expected }), stop = Function({}, {}) }
--: One = { result = Optional(String), waiter = Optional(answering.Waiter), heard = Optional(Function({}, {})), is_gone = Boolean }

return function(o)
	--: is(o, Options)
	local pending = {} --: is(pending, Map(String, One))
	local function of(ticket)
		--: is(ticket, String)
		local known = pending[ticket]
		if known then return known end
		local one = { result = nil, waiter = nil, heard = nil, is_gone = false } --: is(one, One)
		pending[ticket] = one
		o.wake(function()
			if one.waiter or pending[ticket] ~= one then return end
			pending[ticket], one.is_gone = nil, true
			local heard = one.heard
			if heard and not one.result then heard() end
		end, o.now_ms() + KEPT_MS)
		return one
	end
	--: is_function(of, { String }, { One })
	local stop, why = o.serve(o.path, function(ticket, waiter)
		--: is(ticket, String); is(waiter, answering.Waiter)
		local one = of(ticket)
		local result = one.result
		if result then
			pending[ticket] = nil
			return waiter.answer(result)
		end
		one.waiter = waiter
		waiter.gone(function()
			pending[ticket], one.is_gone = nil, true
			local heard = one.heard
			if heard then heard() end
		end)
	end)
	if not stop then o.log("Nobody can wait for an answer: " .. tostring(why)) end
	local out = { expect = function(ticket)
		--: is(ticket, String)
		local one = of(ticket)
		local expected = { finish = function(status, text)
			--: is(status, Number); is(text, String)
			if one.result or one.is_gone then return end
			local result = ("%d\n"):format(status) .. text
			one.result = result
			local waiter = one.waiter
			if waiter then
				pending[ticket] = nil
				waiter.answer(result)
			end
		end, gone = function(heard)
			--: is(heard, Function({}, {}))
			one.heard = heard
			if one.is_gone then heard() end
		end } --: is(expected, Expected)
		return expected
	end, stop = function()
		-- Whoever still waits learns that the program is gone.
		for _, one in pairs(pending) do
			local waiter = one.waiter
			if waiter and not one.result then waiter.answer(("%d\n"):format(asked.EXIT.unreachable)) end
		end
		if stop then stop() end
	end } --: is(out, Answers)
	return out
end
