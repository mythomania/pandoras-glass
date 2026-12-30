-- Being asked to end by SIGTERM, SIGHUP or SIGINT, such as at logout.
--
--   ending.hold(is_held): while it's held, the request waits, and takes effect when it's released. Only for moments, such as until something is saved. Has no effect for signals that another thread takes
--   ending.spawn: c.posix_spawn, but what is started can always be asked to end. A plain posix_spawn passes on that it's held, for as long as the other program runs
local libc = require("c.libc")

--: Ending = { hold = Function({ Boolean }, {}), spawn = Function({ String, Optional(libc.posix_spawn_file_actions_t), Optional(libc.posix_spawnattr_t), List(String), List(String) }, { Optional(Number), Optional(Number) }) }

return function(c)
	--: is(c, libc.Library)
	local signals, before, pending = c.new.sigset_t(1), c.new.sigset_t(1), c.new.sigset_t(1)
	local all = { c.SIGTERM, c.SIGHUP, c.SIGINT }
	c.sigemptyset(signals)
	for _, one in ipairs(all) do c.sigaddset(signals, one) end
	local function hold(is_held)
		--: is(is_held, Boolean)
		--: returns()
		c.sigprocmask(is_held and c.SIG_BLOCK or c.SIG_UNBLOCK, signals, nil)
	end
	local function spawn(path, actions, attributes, arguments, environment)
		--: is(path, String); is(actions, Optional(libc.posix_spawn_file_actions_t)); is(attributes, Optional(libc.posix_spawnattr_t))
		--: is(arguments, List(String)); is(environment, List(String))
		c.sigpending(pending)
		-- Releasing would end this program here, before it has saved.
		for _, one in ipairs(all) do if c.sigismember(pending, one) == 1 then return nil, c.EAGAIN end end
		c.sigprocmask(c.SIG_UNBLOCK, signals, before)
		local id, why = c.posix_spawn(path, actions, attributes, arguments, environment)
		c.sigprocmask(c.SIG_SETMASK, before, nil)
		return id, why
	end
	local M = { hold = hold, spawn = spawn } --: is(M, Ending)
	return M
end
