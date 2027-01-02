-- Starts processes of this program's own LuaJIT, for work that this process can't do itself, and waits for their end.
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local termination_signals = require("linux.termination_signals")

--: LuajitProcessDependencies = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }) }
--: is_data_type(LuajitProcessDependencies)
-- start_luajit(program_arguments, stdin_descriptor, socket_descriptor, glibc_loader_path): Returns the process ID, or nil and an error
--   message. program_arguments: Of LuaJIT, beginning with the Lua file. stdin_descriptor: nil for /dev/null. socket_descriptor: Becomes
--   descriptor 3. The process inherits no others. glibc_loader_path: Starts the LuaJIT for glibc with this loader, which can load libraries
--   of the system. nil: starts ours.
-- wait_for_exit(process_id, kill_at_ms, on_exited): Calls on_exited(exit_description) when the process has ended. Kills it if it's still
--   running at this time of now_ms, or never if kill_at_ms is nil. Has to be called for each process, because the system can't forget it
--   otherwise. exit_description: "it ended with N", "signal N ended it" or "it ended" if unknown. model_3d.model_reader and
--   video.ffmpeg_libraries compare these texts.
--: LuajitProcesses = {
--:   start_luajit = Function({ List(String), Optional(libc.Descriptor), libc.Descriptor, Optional(String) }, { Optional(Number), Optional(String) }),
--:   wait_for_exit = Function({ Number, Optional(Number), Function({ String }, {}) }, {}),
--: }

local EXIT_CHECK_INTERVAL_MS = 10

local M = {}

function M.create_luajit_processes(dependencies)
	--: is(dependencies, LuajitProcessDependencies)
	--: returns(LuajitProcesses)
	local c = dependencies.c
	local files = linux_files(c, dependencies.memory)
	local signals = termination_signals.create_termination_signals(c)
	local bin_path = dependencies.root .. "/bin/"
	local musl_loader_path = bin_path .. "ld-musl-" .. dependencies.architecture .. ".so.1"
	local musl_luajit_path = bin_path .. (dependencies.architecture == "aarch64" and "luajit-aarch64-bin" or "luajit-bin")
	local glibc_luajit_path = bin_path .. (dependencies.architecture == "aarch64" and "luajit-gnu-aarch64-bin" or "luajit-gnu-bin")

	local function start_luajit(program_arguments, stdin_descriptor, socket_descriptor, glibc_loader_path)
		--: is(program_arguments, List(String))
		--: is(glibc_loader_path, Optional(String))
		--: is(stdin_descriptor, Optional(libc.Descriptor))
		--: is(socket_descriptor, libc.Descriptor)
		--: returns(Optional(Number), Optional(String))
		local loader_arguments = { "luajit", glibc_loader_path and glibc_luajit_path or musl_luajit_path }
		for _, argument in ipairs(program_arguments) do loader_arguments[#loader_arguments + 1] = argument end
		local open_descriptor_entries, error_message = files.list_directory("/proc/self/fd")
		if not open_descriptor_entries then return nil, error_message end
		local _, actions = c.posix_spawn_file_actions_init()
		-- Output of the process is discarded, because 1 and 2 are only opened for reading.
		local standard_paths = { [0] = "/dev/null", "/dev/null", "/dev/null" }
		local has_succeeded, errno = true, nil
		--: is(has_succeeded, Boolean); is(errno, Optional(Number))
		if stdin_descriptor then
			-- Comes first, because stdin_descriptor can be 3. Opening it again gives it a file position of its own, which FFmpeg changes.
			has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdin_descriptor, 0)
			standard_paths[0] = "/proc/self/fd/0"
		end
		for fd = 0, 2 do
			if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_addopen(actions, fd, standard_paths[fd] or "", c.O_RDONLY, 0) end
		end
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, socket_descriptor, 3) end
		-- Includes those without O_CLOEXEC, which this program inherited.
		for _, entry in ipairs(open_descriptor_entries) do
			local fd = tonumber(entry.name) or 0
			if has_succeeded and fd > 3 then has_succeeded, errno = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		local process_id
		if has_succeeded then process_id, errno = signals.spawn_with_unblocked_signals(glibc_loader_path or musl_loader_path, actions, nil, loader_arguments, {}) end
		c.posix_spawn_file_actions_destroy(actions)
		return process_id, not process_id and "cannot start a process: " .. (errno and c.strerror(errno) or "") or nil
	end

	local function wait_for_exit(process_id, kill_at_ms, on_exited)
		--: is(process_id, Number)
		--: is(kill_at_ms, Optional(Number))
		--: is(on_exited, Function({ String }, {}))
		--: returns()
		local function check_exit()
			local exited_process_id, wait_status = c.waitpid(process_id, c.WNOHANG)
			if exited_process_id == 0 then
				local current_ms = dependencies.now_ms()
				if kill_at_ms and current_ms >= kill_at_ms then
					kill_at_ms = nil
					c.kill(process_id, c.SIGKILL)
				end
				return dependencies.socket_event_loop.schedule(check_exit, current_ms + EXIT_CHECK_INTERVAL_MS)
			end
			-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
			local signal_number = (wait_status or 0) % 128
			on_exited(not exited_process_id and "it ended" or signal_number > 0 and "signal " .. signal_number .. " ended it"
				or "it ended with " .. math.floor((wait_status or 0) / 256) % 256)
		end
		check_exit()
	end

	return { start_luajit = start_luajit, wait_for_exit = wait_for_exit }
end

return M
