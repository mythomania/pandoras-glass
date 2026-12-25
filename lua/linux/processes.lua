-- What the library asks about this process and others.
--
--   processes(c) -> the functions below; c: the C library (c.libc)
local libc = require("c.libc")

return function(c)
	--: is(c, libc.Library)
	local M = {}
	local time = c.new.timespec(1)

	-- A monotonic clock in milliseconds, which never goes back and doesn't
	-- follow changes to the wall clock.
	function M.now_ms()
		c.clock_gettime(c.CLOCK_MONOTONIC, time)
		return time:get_tv_sec(0) * 1000 + time:get_tv_nsec(0) / 1e6
	end

	-- Seconds since 1970. This clock can be set back or forward at any time, so it only says when something was, never how long
	-- it took; that's now_ms.
	function M.unix_time()
		c.clock_gettime(c.CLOCK_REALTIME, time)
		return time:get_tv_sec(0)
	end

	-- This process's user.
	function M.uid() return c.getuid() end

	-- Whether that process exists and is this user's to signal.
	function M.alive(pid)
		return pid <= c.INT_MAX and (c.kill(pid, 0))
	end

	return M
end
