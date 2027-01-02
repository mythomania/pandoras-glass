-- What a start with `do` waits for (docs/asking.md): the result of its action, by the ticket that it handed over with the action. The connection is only for
-- waiting, so each side learns when the other is gone; what is asked for travels as a file, as paths to open do (pdog.open_requests).
--
-- A caller connects only after it has handed its action over, so the action can be done, and the program over, before that. Then its result is left as a file, which the caller finds: once the file with
-- its action is gone, it was taken, and whoever took it either listens still or has left the result before it stopped listening. Without either, it was killed.
--
--   answers({ serve, path, wake, now_ms, log, read_input, who_of, leave_result, is_untaken }) -> Answers. serve: linux.request_socket's ServeRequests; path: of the socket file
--     read_input(ticket): what the start with this ticket had on its standard input and handed over, or nil. who_of(process): which program a process is (Who), or nil if nobody knows
--     leave_result(ticket, result): for a caller that isn't connected. is_untaken(ticket): whether the action with this ticket hasn't been taken yet
--   expect(ticket) -> Expected: an action was taken that has this ticket; to be called before anything else happens. finish(status, text): its result, once; status: asked.EXIT, text: what the caller prints
--     gone(heard): heard() once nobody waits for it any more: the caller ended, or never came
--     input(): what read_input gave. who(): which program waits, known once it has connected; known(heard): heard() then
--   Who: name: of the program. directory: where it works, or nil
--   stop(): the program is over. Each action that was taken gets its result, which is asked.EXIT.unreachable if it had none until now
local asked = require("pdog.open_requests")

-- Somebody who hands over an action connects right afterwards. So long a result is kept here for a caller that hasn't come yet before it's left as a file, and so long an action counts as
-- waited for before anybody has (ms).
local KEPT_MS = 30000

local answering = require("linux.request_socket")
local asking = require("pdog.external_questions")

--: Options = {
--:   serve = Function({ String, Function({ String, answering.RequestConnection }, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:   path = String,
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--:   log = Function({ String }, {}),
--:   read_input = Function({ String }, { Optional(String) }),
--:   who_of = Function({ Number }, { Optional(asking.Who) }),
--:   leave_result = Function({ String, String }, {}),
--:   is_untaken = Function({ String }, { Boolean }),
--: }
--: is_data_type(Options)
--: Answers = { expect = Function({ String }, { asking.Asker }), stop = Function({}, {}) }
--: One = {
--:   result = Optional(String),
--:   waiter = Optional(answering.RequestConnection),
--:   heard = Optional(Function({}, {})),
--:   is_gone = Boolean,
--:   is_action_taken = Boolean,
--:   who = Optional(asking.Who),
--:   known = Optional(Function({}, {})),
--: }

return function(o)
	--: is(o, Options)
	local pending = {} --: is(pending, Map(String, One))
	local function of(ticket)
		--: is(ticket, String)
		--: returns(One)
		local known = pending[ticket]
		if known then return known end
		local one = { result = nil, waiter = nil, heard = nil, is_gone = false, is_action_taken = false, who = nil, known = nil } --: is(one, One)
		pending[ticket] = one
		o.wake(function()
			if one.waiter or pending[ticket] ~= one then return end
			pending[ticket], one.is_gone = nil, true
			local heard, result = one.heard, one.result
			if result then o.leave_result(ticket, result) elseif heard then heard() end
		end, o.now_ms() + KEPT_MS)
		return one
	end
	local stop, why = o.serve(o.path, function(ticket, waiter)
		--: is(ticket, String); is(waiter, answering.RequestConnection)
		local one = of(ticket)
		local result, process, known = one.result, waiter.client_process_id, one.known
		-- Now, while it waits: later the number can be another process's.
		if process then one.who = o.who_of(process) end
		if one.who and known then known() end
		if result then
			pending[ticket] = nil
			return waiter.send_response(result)
		end
		one.waiter = waiter
		waiter.set_disconnect_callback(function()
			pending[ticket], one.is_gone = nil, true
			local heard = one.heard
			if heard then heard() end
		end)
		-- Another instance took it, and was killed.
		if not one.is_action_taken and not o.is_untaken(ticket) then
			pending[ticket] = nil
			waiter.end_unanswered()
		end
	end)
	if not stop then o.log("Nobody can wait for an answer: " .. tostring(why)) end
	local out = { expect = function(ticket)
		--: is(ticket, String)
		local one, input = of(ticket), o.read_input(ticket)
		one.is_action_taken = true
		local expected = { input = function() return input end, who = function() return one.who end, known = function(heard)
			--: is(heard, Function({}, {}))
			one.known = heard
			if one.who then heard() end
		end, finish = function(status, text)
			--: is(status, Number); is(text, String)
			-- One that was there and has gone doesn't come back.
			if one.result or one.is_gone and one.waiter then return end
			local result = ("%d\n"):format(status) .. text
			one.result = result
			local waiter = one.waiter
			if waiter then
				pending[ticket] = nil
				waiter.send_response(result)
			elseif one.is_gone then
				o.leave_result(ticket, result)
			end
		end, gone = function(heard)
			--: is(heard, Function({}, {}))
			one.heard = heard
			if one.is_gone then heard() end
		end } --: is(expected, asking.Asker)
		return expected
	end, stop = function()
		-- Before nobody listens any more.
		for ticket, one in pairs(pending) do
			local waiter, result = one.waiter, one.result or ("%d\n"):format(asked.EXIT.unreachable)
			-- What wasn't taken is for the next instance.
			if not one.is_action_taken then if waiter then waiter.end_unanswered() end
			elseif waiter then waiter.send_response(result)
			else o.leave_result(ticket, result) end
		end
		pending = {}
		if stop then stop() end
	end } --: is(out, Answers)
	return out
end
