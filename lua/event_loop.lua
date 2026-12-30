-- How the parts of a program that nobody calls get their turn: linux.sockets and windows.waiting do it.
--
--   wake(f, time): f is called once when now_ms has reached time, while the program waits for something; nil: it isn't. A function has one time: a new one replaces it
--   wait(timeout_ms) -> whether something happened. Until then, or up to timeout_ms (-1: without an end), nothing runs. In something that is called while the program waits, it's an error
--: WaitableEventLoop = { schedule = Function({ Function({}, {}), Optional(Number) }, {}), wait = Function({ Number }, { Boolean }) }

return {}
