-- Defers SIGTERM, SIGHUP and SIGINT, which ask this process to exit, for example at logout.
local libc = require("c.libc")

-- set_termination_deferred(is_deferred): While true, the signals wait and take effect at the next false. Use it for short operations such
--   as saving. Doesn't affect signals that another thread receives.
-- spawn_with_unblocked_signals: posix_spawn, but the new program always receives the signals. With posix_spawn alone, it would inherit that
--   they are deferred, for as long as it runs. Returns the process ID, or nil and errno.
--: TerminationSignals = { set_termination_deferred = Function({ Boolean }, {}), spawn_with_unblocked_signals = Function({ String, Optional(libc.posix_spawn_file_actions_t), Optional(libc.posix_spawnattr_t), List(String), List(String) }, { Optional(Number), Optional(Number) }) }

local M = {}

function M.create_termination_signals(c)
	--: is(c, libc.Library)
	--: returns(TerminationSignals)
	local signals, previous_mask, pending = c.new.sigset_t(1), c.new.sigset_t(1), c.new.sigset_t(1)
	local signal_numbers = { c.SIGTERM, c.SIGHUP, c.SIGINT }
	c.sigemptyset(signals)
	for _, signal_number in ipairs(signal_numbers) do c.sigaddset(signals, signal_number) end
	local function set_termination_deferred(is_deferred)
		--: is(is_deferred, Boolean)
		--: returns()
		c.sigprocmask(is_deferred and c.SIG_BLOCK or c.SIG_UNBLOCK, signals, nil)
	end
	local function spawn_with_unblocked_signals(path, actions, attributes, arguments, environment)
		--: is(path, String); is(actions, Optional(libc.posix_spawn_file_actions_t)); is(attributes, Optional(libc.posix_spawnattr_t))
		--: is(arguments, List(String)); is(environment, List(String))
		c.sigpending(pending)
		-- Unblocking a pending signal would end this process here, before it has saved.
		for _, signal_number in ipairs(signal_numbers) do if c.sigismember(pending, signal_number) == 1 then return nil, c.EAGAIN end end
		c.sigprocmask(c.SIG_UNBLOCK, signals, previous_mask)
		local process_id, errno = c.posix_spawn(path, actions, attributes, arguments, environment)
		c.sigprocmask(c.SIG_SETMASK, previous_mask, nil)
		return process_id, errno
	end
	local termination_signals = { set_termination_deferred = set_termination_deferred, spawn_with_unblocked_signals = spawn_with_unblocked_signals } --: is(termination_signals, TerminationSignals)
	return termination_signals
end

return M
