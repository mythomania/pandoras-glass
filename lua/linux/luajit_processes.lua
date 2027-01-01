-- Starts LuaJIT anew, for work that this process can't do itself, and looks after its end.
--
--   programs(opts) -> { start, reap }; opts: { c, memory, architecture, root, socket, now_ms }, as linux.system has them
--   start(arguments, input, theirs, loader) -> its process id, or nil and why. arguments: what LuaJIT gets, the first one the file it runs;
--     input: its descriptor 0, or nil for /dev/null. theirs: is its 3; nothing else that's open here is open there. loader: that of a glibc, for
--     the LuaJIT that can load this system's own libraries; nil for ours
--   reap(pid, kill_at, told): asks for its end until it's there, while a recv waits. kill_at: when it's told to, or nil if it has
--     been. told(how) gets how it ended, for people
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")

-- Until a process that was told to end is gone, it's asked about this often (ms).
local REAP_MS = 10

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }) }

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local files = require("linux.files")(c, opts.memory)
	local ending = require("linux.termination_signals").create_termination_signals(c)
	local bin = opts.root .. "/bin/"
	local loader = bin .. "ld-musl-" .. opts.architecture .. ".so.1"
	local luajit = bin .. (opts.architecture == "aarch64" and "luajit-aarch64-bin" or "luajit-bin")
	local luajit_gnu = bin .. (opts.architecture == "aarch64" and "luajit-gnu-aarch64-bin" or "luajit-gnu-bin")
	local M = {}

	function M.start(given, input, theirs, glibc)
		--: is(given, List(String))
		--: is(glibc, Optional(String))
		--: is(input, Optional(libc.Descriptor))
		--: is(theirs, libc.Descriptor)
		local arguments = { "luajit", glibc and luajit_gnu or luajit }
		for _, argument in ipairs(given) do arguments[#arguments + 1] = argument end
		local open, trouble = files.list_directory("/proc/self/fd")
		if not open then return nil, trouble end
		local _, actions = c.posix_spawn_file_actions_init()
		-- What is written to 1 and 2 goes nowhere, as they are opened for reading only.
		local paths = { [0] = "/dev/null", "/dev/null", "/dev/null" }
		local ok, reason = true, nil
		--: is(ok, Boolean); is(reason, Optional(Number))
		if input then
			-- First, as 3 can be the input. Opened anew, it has a position of its own, which FFmpeg moves.
			ok, reason = c.posix_spawn_file_actions_adddup2(actions, input, 0)
			paths[0] = "/proc/self/fd/0"
		end
		for fd = 0, 2 do
			if ok then ok, reason = c.posix_spawn_file_actions_addopen(actions, fd, paths[fd] or "", c.O_RDONLY, 0) end
		end
		if ok then ok, reason = c.posix_spawn_file_actions_adddup2(actions, theirs, 3) end
		-- Those without O_CLOEXEC too, such as what this program was started with.
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 3 then ok, reason = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		local pid
		if ok then pid, reason = ending.spawn_with_unblocked_signals(glibc or loader, actions, nil, arguments, {}) end
		c.posix_spawn_file_actions_destroy(actions)
		return pid, not pid and "cannot start a process: " .. (reason and c.strerror(reason) or "") or nil
	end

	function M.reap(id, kill_at, told)
		--: is(id, Number)
		--: is(kill_at, Optional(Number))
		--: is(told, Function({ String }, {}))
		--: returns()
		local function step()
			local pid, status = c.waitpid(id, c.WNOHANG)
			if pid == 0 then
				local now = opts.now_ms()
				if kill_at and now >= kill_at then
					kill_at = nil
					c.kill(id, c.SIGKILL)
				end
				return opts.socket.schedule(step, now + REAP_MS)
			end
			-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
			local signal = (status or 0) % 128
			told(not pid and "it ended" or signal > 0 and "signal " .. signal .. " ended it"
				or "it ended with " .. math.floor((status or 0) / 256) % 256)
		end
		step()
	end

	return M
end
