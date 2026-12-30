-- Keeps a session with a server or another program open, and reopens it when it closes.
--
-- The session is first opened when it's needed. After it closes, it's reopened automatically only while there are subscribers;
-- otherwise the next call of with() or follow() reopens it.
local services = require("net.service")

local M = {}

--: EventLoop = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }

-- Delay before the next attempt to open a session, after an attempt failed or a session closed by itself (ms).
-- FIRST_MS: The initial delay. It applies again once a session has been opened.
-- MOST_MS: The maximum. Each further failure in a row doubles the delay up to this.
local FIRST_MS, MOST_MS = 1000, 60000

-- create_reconnecting_session(tools, open): Returns an object with the functions with, follow, happened and close. Doesn't open a
-- session yet.
--
-- tools.schedule(callback, time_ms): Calls callback from the event loop at that time, which replaces an earlier time for the same
--   function. nil cancels the call.
-- open(on_opened, on_lost): Starts to open a session and returns a function that cancels the attempt. It must call on_opened once,
--   unless the attempt is canceled:
--   on_opened(session): The session can be used.
--   on_opened(nil, error_message, outcome): The attempt failed. outcome: Pass a CallOutcome (net.service) to prevent automatic
--     retries, for example if the password was refused; new calls of with() and follow() still cause another attempt. Otherwise nil.
--   on_lost(error_message): The open session has closed by itself. Call it at most once, and only after on_opened(session).
--
-- The returned functions:
-- with(use, fail): Calls use(session) once a session is open, and opens one if necessary. If that fails, calls
--   fail(error_message, again_ms, outcome). Neither is called before with() has returned.
--   During the delay after a failure, it calls fail without another attempt. again_ms: The time until another attempt is possible.
--   After close(), it always calls fail. Calls that are still waiting for a session when close() is called get neither callback.
-- follow(hear): Subscribes to events and returns a function that unsubscribes. Opens a session if none is open, after the delay if
--   there is one. Calls hear(event) with a ServiceEvent (net.service):
--   "there": A session was opened, or was already open when subscribing.
--   "away": An attempt failed or the session closed by itself. again_ms is nil if there is no automatic retry. close() doesn't
--     cause this event.
--   Also every event that is passed to happened().
-- happened(event): Notifies all subscribers of a ServiceEvent, such as one that the server sent.
-- close(close_session): Closes the session permanently: cancels a running attempt, or calls close_session(session) if one is open.
function M.create_reconnecting_session(tools, open)
	--: is(tools, EventLoop)
	local session, cancel, is_opening, is_closed = nil, nil, false, false
	--: is(cancel, Optional(Function({}, {})))
	local pause, next_try, last_why = FIRST_MS, 0, ""
	local last_outcome = nil
	--: is(last_outcome, Optional(services.CallOutcome))
	local waiting, hearers = {}, {}
	--: is(hearers, Set(Function({ services.ServiceEvent }, {})))

	local function tell(happening)
		--: is(happening, services.ServiceEvent)
		--: returns()
		local all = {}
		--: is(all, List(Function({ services.ServiceEvent }, {})))
		for hear in pairs(hearers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do if hearers[hear] then hear(happening) end end
	end
	local function begin() end

	local function away(why, outcome)
		--: is(why, String)
		--: is(outcome, Optional(services.CallOutcome))
		--: returns()
		last_outcome = outcome
		session, is_opening, cancel = nil, false, nil
		last_why, next_try = why, tools.now_ms() + pause
		local again_ms = pause
		pause = math.min(MOST_MS, pause * 2)
		local list = waiting
		waiting = {}
		for _, one in ipairs(list) do one.fail(why, again_ms, outcome) end
		if is_closed then return end
		if next(hearers) ~= nil and not outcome then tools.schedule(begin, next_try) end
		tell({ discriminator = "away", error_message = why, again_ms = not outcome and again_ms or nil })
	end

	function begin()
		tools.schedule(begin, nil)
		if session or is_opening or is_closed then return end
		is_opening = true
		cancel = open(function(made, why, outcome)
			if is_closed then return end
			if not made then return away(why or "it can't be opened", outcome) end
			session, is_opening, cancel = made, false, nil
			pause = FIRST_MS
			local list = waiting
			waiting = {}
			for _, one in ipairs(list) do one.use(made) end
			tell({ discriminator = "there" })
		end, function(why)
			--: is(why, String)
			if session or is_opening then away(why) end
		end)
	end

	return {
		with = function(use, fail)
			--: is(fail, Function({ String, Number, Optional(services.CallOutcome) }, {}))
			local own = session
			if own then return tools.schedule(function()
				-- The session may have closed since with() was called.
				if session == own then use(own) else fail(last_why, math.max(0, next_try - tools.now_ms()), last_outcome) end
			end, tools.now_ms()) end
			local left = next_try - tools.now_ms()
			if is_closed or left > 0 and not is_opening then
				return tools.schedule(function() fail(is_closed and "it's closed" or last_why, math.max(0, left), last_outcome) end, tools.now_ms())
			end
			waiting[#waiting + 1] = { use = use, fail = fail }
			tools.schedule(begin, tools.now_ms())
		end,
		follow = function(hear)
			--: is(hear, Function({ services.ServiceEvent }, {}))
			hearers[hear] = true
			if session then
				tools.schedule(function() if session and hearers[hear] then hear({ discriminator = "there" }) end end, tools.now_ms())
			else tools.schedule(begin, math.max(next_try, tools.now_ms())) end
			return function()
				hearers[hear] = nil
				if next(hearers) == nil and #waiting == 0 then tools.schedule(begin, nil) end
			end
		end,
		happened = tell,
		close = function(end_it)
			is_closed = true
			tools.schedule(begin, nil)
			if cancel then cancel() end
			local own = session
			session = nil
			if own then end_it(own) end
		end,
	}
end

return M
