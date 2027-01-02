-- The event loop of a program, implemented with linux.socket_event_loop and windows.event_loop.

-- schedule(handler, time): Calls the handler once when now_ms has reached the time, while the program waits. A handler has only one time: a
--   new one replaces it, and nil removes it.
-- wait(timeout_ms): Waits until something happens or the time is over (-1: no limit), and returns whether something happened. Raises an
--   error if called from a handler.
local WaitableEventLoop = {} --: is_interface(WaitableEventLoop)
function WaitableEventLoop.schedule(handler, time_ms)
	--: is(handler, Function({}, {})); is(time_ms, Optional(Number))
	--: returns()
end
function WaitableEventLoop.wait(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(Boolean)
end

return { WaitableEventLoop = WaitableEventLoop }
