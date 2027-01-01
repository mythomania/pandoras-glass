-- Clocks, and questions about processes.
local libc = require("c.libc")

-- now_ms(): Returns the monotonic clock, which never goes back and ignores changes to the wall clock.
-- now_unix_seconds(): Returns the wall clock, which can be changed at any time. Use now_ms to measure durations.
-- get_user_id(): Returns the user that this process runs as.
-- is_process_alive(process_id): Returns whether the process exists and this user may send it signals.
--: ProcessFunctions = {
--:   now_ms = Function({}, { Number }),
--:   now_unix_seconds = Function({}, { Number }),
--:   get_user_id = Function({}, { Number }),
--:   is_process_alive = Function({ Number }, { Boolean }),
--: }

local M = {}

function M.create_process_functions(c)
	--: is(c, libc.Library)
	--: returns(ProcessFunctions)
	local time_spec = c.new.timespec(1)

	local function now_ms()
		--: returns(Number)
		c.clock_gettime(c.CLOCK_MONOTONIC, time_spec)
		return time_spec:get_tv_sec(0) * 1000 + time_spec:get_tv_nsec(0) / 1e6
	end

	local function now_unix_seconds()
		--: returns(Number)
		c.clock_gettime(c.CLOCK_REALTIME, time_spec)
		return time_spec:get_tv_sec(0)
	end

	local function get_user_id()
		--: returns(Number)
		return c.getuid()
	end

	local function is_process_alive(process_id)
		--: is(process_id, Number)
		--: returns(Boolean)
		return process_id <= c.INT_MAX and (c.kill(process_id, 0))
	end

	return {
		now_ms = now_ms,
		now_unix_seconds = now_unix_seconds,
		get_user_id = get_user_id,
		is_process_alive = is_process_alive,
	}
end

return M
