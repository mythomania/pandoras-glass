-- What the library asks about this process and others.
--
--   process(ffi) -> {
--     now_ms(): a monotonic clock in milliseconds, which never goes back
--       and doesn't follow changes to the wall clock;
--     uid(): this process's user;
--     alive(pid): whether that process exists and is this user's to signal }
local libc = require("system.libc")

local CLOCK_MONOTONIC = 1

return function(ffi)
	local C = libc(ffi)
	local ts = ffi.new("struct sys_timespec")
	return {
		now_ms = function()
			C.clock_gettime(CLOCK_MONOTONIC, ts)
			return tonumber(ts.sec) * 1000 + tonumber(ts.nsec) / 1e6
		end,
		uid = function() return tonumber(C.getuid()) end,
		alive = function(pid) return C.kill(pid, 0) == 0 end,
	}
end
