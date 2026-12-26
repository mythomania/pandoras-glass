-- signals(c) -> signal(pid, which) -> whether it was sent, and why not. c: the C library (c.libc). For running.processes, which gets no more of C than this
local libc = require("c.libc")

return function(c)
	--: is(c, libc.Library)
	local numbers = { stop = c.SIGSTOP, continue = c.SIGCONT, terminate = c.SIGTERM, kill = c.SIGKILL }
	return function(pid, which)
		--: is(pid, Number)
		--: is(which, OneOf("stop", "continue", "terminate", "kill"))
		-- 0 and below are whole groups, and 1 is who looks after all others.
		if pid <= 1 then return false, "this isn't a single program" end
		local number = numbers[which]
		if not number then return false, "there is no such signal" end
		local was_sent, reason = c.kill(pid, number)
		if was_sent then return true, nil end
		return false, reason and c.strerror(reason) or "no reason given"
	end
end
