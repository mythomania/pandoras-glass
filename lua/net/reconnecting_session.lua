-- Keeps a session with a server or another program open, and reopens it when it closes.
--
-- The session is first opened when it's needed. After it closes, it's reopened automatically only while there are subscribers; otherwise
-- the next call of with_session() or subscribe_to_session() reopens it.
local results = require("results")
local services = require("net.service")

local M = {}

--: SessionFailureCallback = Function({ String, Number, Optional(services.CallOutcome) }, {})
--: function SessionOpenedCallback(T) return Function({ Optional(T), Optional(String), Optional(services.CallOutcome) }, {}) end
--: function SessionOpener(T)
--:     return Function({ SessionOpenedCallback(T), Function({ String }, {}) }, { Function({}, {}) })
--: end
--: function ReconnectingSession(T)
--:     return { with_session = Function({ Function({ T }, {}), SessionFailureCallback }, {}), subscribe_to_session = Function({ Function({ services.ServiceEvent }, {}) }, { Function({}, {}) }),
--:         notify_subscribers = Function({ services.ServiceEvent }, {}), close_session = Function({ Function({ T }, {}) }, {}) }
--: end


-- Delay before the next attempt to open a session, after an attempt failed or a session closed by itself. Each further failure in a row
-- doubles it. The minimum applies again once a session has been opened.
local MIN_RETRY_DELAY_MS, MAX_RETRY_DELAY_MS = 1000, 60000

-- Doesn't open a session yet.
--
-- event_loop.schedule(callback, time_ms): Calls callback from the event loop at that time, which replaces an earlier time for the same
-- function. nil cancels the call.
-- open_session(on_opened, on_lost): Starts to open a session and returns a function that cancels the attempt. It must call on_opened once,
-- unless the attempt is canceled:
--   on_opened(session): The session can be used.
--   on_opened(nil, error_message, outcome): The attempt failed. outcome: Pass a CallOutcome (net.service) to prevent automatic retries, for
--   example if the password was refused; new calls of with_session() and subscribe_to_session() still cause another attempt. Otherwise nil.
--   on_lost(error_message): The open session has closed by itself. Call it at most once, and only after on_opened(session).
--
-- The returned functions:
-- with_session(use_session, on_failure): Calls use_session(session) once a session is open, and opens one if necessary. If that fails,
-- calls on_failure(error_message, retry_after_ms, outcome). Neither is called before with_session() has returned.
--   During the delay after a failure, it calls on_failure without another attempt. retry_after_ms: The time until another attempt is
--   possible.
--   After close_session(), it always calls on_failure. Calls that are still waiting for a session when close_session() is called get
--   neither callback.
-- subscribe_to_session(callback): Subscribes to events and returns a function that unsubscribes. Opens a session if none is open, after the
-- delay if there is one. Calls callback(event) with a ServiceEvent (net.service):
--   "connected": A session was opened, or was already open when subscribing.
--   "disconnected": An attempt failed or the session closed by itself. reconnect_after_ms is nil if there is no automatic retry.
--   close_session() doesn't cause this event.
--   Also every event that is passed to notify_subscribers().
-- notify_subscribers(event): Notifies all subscribers of a ServiceEvent, such as one that the server sent.
-- close_session(close_opened_session): Closes the session permanently: cancels a running attempt, or calls close_opened_session(session) if
-- one is open.
function M.create_reconnecting_session(event_loop, open_session)
	--: is(event_loop, results.EventLoop); is(open_session, SessionOpener(T))
	--: returns(ReconnectingSession(T))
	local session, cancel_opening, is_opening, is_closed = nil, nil, false, false
	--: is(cancel_opening, Optional(Function({}, {})))
	local retry_delay_ms, next_attempt_ms, last_error_message = MIN_RETRY_DELAY_MS, 0, ""
	local last_failure = nil
	--: is(last_failure, Optional(services.CallOutcome))
	local pending_requests, subscribers = {}, {}
	--: is(subscribers, Set(Function({ services.ServiceEvent }, {})))

	local function notify_subscribers(event)
		--: is(event, services.ServiceEvent)
		--: returns()
		local callbacks = {}
		--: is(callbacks, List(Function({ services.ServiceEvent }, {})))
		for callback in pairs(subscribers) do callbacks[#callbacks + 1] = callback end
		for _, callback in ipairs(callbacks) do if subscribers[callback] then callback(event) end end
	end
	local function start_opening() end

	local function handle_disconnect(error_message, failure)
		--: is(error_message, String)
		--: is(failure, Optional(services.CallOutcome))
		--: returns()
		last_failure = failure
		session, is_opening, cancel_opening = nil, false, nil
		last_error_message, next_attempt_ms = error_message, event_loop.now_ms() + retry_delay_ms
		local retry_after_ms = retry_delay_ms
		retry_delay_ms = math.min(MAX_RETRY_DELAY_MS, retry_delay_ms * 2)
		local requests = pending_requests
		pending_requests = {}
		for _, request in ipairs(requests) do request.fail(error_message, retry_after_ms, failure) end
		if is_closed then return end
		if next(subscribers) ~= nil and not failure then event_loop.schedule(start_opening, next_attempt_ms) end
		notify_subscribers({ discriminator = "disconnected", error_message = error_message, reconnect_after_ms = not failure and retry_after_ms or nil })
	end

	function start_opening()
		event_loop.schedule(start_opening, nil)
		if session or is_opening or is_closed then return end
		is_opening = true
		cancel_opening = open_session(function(opened_session, error_message, failure)
			if is_closed then return end
			if not opened_session then return handle_disconnect(error_message or "it can't be opened", failure) end
			session, is_opening, cancel_opening = opened_session, false, nil
			retry_delay_ms = MIN_RETRY_DELAY_MS
			local requests = pending_requests
			pending_requests = {}
			for _, request in ipairs(requests) do request.use(opened_session) end
			notify_subscribers({ discriminator = "connected" })
		end, function(error_message)
			--: is(error_message, String)
			if session or is_opening then handle_disconnect(error_message) end
		end)
	end

	return {
		with_session = function(use_session, on_failure)
			--: is(on_failure, Function({ String, Number, Optional(services.CallOutcome) }, {}))
			local current_session = session
			if current_session then return event_loop.schedule(function()
				-- The session may have closed since with() was called.
				if session == current_session then use_session(current_session) else on_failure(last_error_message, math.max(0, next_attempt_ms - event_loop.now_ms()), last_failure) end
			end, event_loop.now_ms()) end
			local remaining_ms = next_attempt_ms - event_loop.now_ms()
			if is_closed or remaining_ms > 0 and not is_opening then
				return event_loop.schedule(function() on_failure(is_closed and "it's closed" or last_error_message, math.max(0, remaining_ms), last_failure) end, event_loop.now_ms())
			end
			pending_requests[#pending_requests + 1] = { use = use_session, fail = on_failure }
			event_loop.schedule(start_opening, event_loop.now_ms())
		end,
		subscribe_to_session = function(callback)
			--: is(callback, Function({ services.ServiceEvent }, {}))
			subscribers[callback] = true
			if session then
				event_loop.schedule(function() if session and subscribers[callback] then callback({ discriminator = "connected" }) end end, event_loop.now_ms())
			else event_loop.schedule(start_opening, math.max(next_attempt_ms, event_loop.now_ms())) end
			return function()
				subscribers[callback] = nil
				if next(subscribers) == nil and #pending_requests == 0 then event_loop.schedule(start_opening, nil) end
			end
		end,
		notify_subscribers = notify_subscribers,
		close_session = function(close_opened_session)
			is_closed = true
			event_loop.schedule(start_opening, nil)
			if cancel_opening then cancel_opening() end
			local open_session_now = session
			session = nil
			if open_session_now then close_opened_session(open_session_now) end
		end,
	}
end

return M
