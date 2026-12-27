-- What a start with `do` waits for (docs/asking.md): the result of its action, by the ticket that it handed over with the action. The connection is only for
-- waiting, so each side learns when the other is gone; what is asked for travels as a file, as paths to open do (everything.asked).
--
--   answers({ serve, path, wake, now_ms, log, read_input, who_of }) -> Answers. serve: linux.answering's; path: of the socket file
--     read_input(ticket): what the start with this ticket had on its standard input and handed over, or nil. who_of(process): which program a process is (Who), or nil if nobody knows
--   expect(ticket) -> Expected: an action was asked for with this ticket. finish(status, text): its result, once; status: asked.EXIT, text: what the caller prints
--     gone(heard): heard() once nobody waits for it any more: the caller ended, or never came
--     input(): what read_input gave. who(): which program waits, known once it has connected; known(heard): heard() then
--   Who: name: of the program. directory: where it works, or nil
--   stop(): the program is over
local asked = require("everything.asked")

-- Somebody who hands over an action connects right afterwards. So long a result is kept for a caller that hasn't come yet, and so long an action counts as
-- waited for before anybody has (ms).
local KEPT_MS = 30000

local answering = require("linux.answering")

--: Who = { name = String, directory = Optional(String) }
--: Options = {
--:   serve = Function({ String, Function({ String, answering.Waiter }, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:   path = String,
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--:   log = Function({ String }, {}),
--:   read_input = Function({ String }, { Optional(String) }),
--:   who_of = Function({ Number }, { Optional(Who) }),
--: }
--: Expected = {
--:   finish = Function({ Number, String }, {}),
--:   gone = Function({ Function({}, {}) }, {}),
--:   input = Function({}, { Optional(String) }),
--:   who = Function({}, { Optional(Who) }),
--:   known = Function({ Function({}, {}) }, {}),
--: }
--: Answers = { expect = Function({ String }, { Expected }), stop = Function({}, {}) }
--: One = {
--:   result = Optional(String),
--:   waiter = Optional(answering.Waiter),
--:   heard = Optional(Function({}, {})),
--:   is_gone = Boolean,
--:   who = Optional(Who),
--:   known = Optional(Function({}, {})),
--: }

return function(o)
	--: is(o, Options)
	local pending = {} --: is(pending, Map(String, One))
	local function of(ticket)
		--: is(ticket, String)
		local known = pending[ticket]
		if known then return known end
		local one = { result = nil, waiter = nil, heard = nil, is_gone = false, who = nil, known = nil } --: is(one, One)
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
		local result, process, known = one.result, waiter.process, one.known
		-- Now, while it waits: later the number can be another process's.
		if process then one.who = o.who_of(process) end
		if one.who and known then known() end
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
		local one, input = of(ticket), o.read_input(ticket)
		local expected = { input = function() return input end, who = function() return one.who end, known = function(heard)
			--: is(heard, Function({}, {}))
			one.known = heard
			if one.who then heard() end
		end, finish = function(status, text)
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
