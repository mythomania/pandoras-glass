-- Starts programs that keep running when this process ends, each in its own session, with an empty standard input and without a shell.
-- A program inherits the standard output and standard error, as from any launcher: the journal or nothing if a desktop started this
--   process, or else the terminal. They can't be redirected to a file, because c only opens files for reading for a new program (docs/c.md,
--   "Files that lead into memory").
local linux_files = require("linux.files")
local libc = require("c.libc")
local memories = require("bind.memory")
local results = require("results")

-- start_detached_process(path, arguments, environment, working_directory): Returns true, or nil and an error message. path: Absolute.
--   arguments: Without the program's name. environment: The program's complete environment, as "NAME=value".
-- This function can run any program as the user. linux.system passes it only to applications.on_linux, which only runs programs of the
-- desktop's application menu.
--: StartDetachedProcess = Function({ String, List(String), List(String), String }, { Optional(Boolean), Optional(String) })

-- How often exited programs are reaped, so that the system can forget them.
local EXIT_CHECK_INTERVAL_MS = 5000

local M = {}

function M.create_detached_process_starter(c, memory, event_loop)
	--: is(c, libc.Library); is(memory, memories.Memory); is(event_loop, results.EventLoop)
	--: returns(StartDetachedProcess)
	local files = linux_files(c, memory)
	local termination_signals = require("linux.termination_signals").create_termination_signals(c)
	local running_process_ids = {} --: is(running_process_ids, List(Number))
	local function reap_exited_processes()
		--: returns()
		for index = #running_process_ids, 1, -1 do if c.waitpid(running_process_ids[index] or 0, c.WNOHANG) ~= 0 then table.remove(running_process_ids, index) end end
		if #running_process_ids > 0 then event_loop.schedule(reap_exited_processes, event_loop.now_ms() + EXIT_CHECK_INTERVAL_MS) end
	end
	local function start(path, program_arguments, environment, directory)
		--: is(path, String); is(program_arguments, List(String)); is(environment, List(String)); is(directory, String)
		local open_descriptor_entries, error_message = files.list_directory("/proc/self/fd")
		if not open_descriptor_entries then return nil, error_message end
		local program_and_arguments = { path:match("[^/]*$") or path } --: is(program_and_arguments, List(String))
		for _, argument in ipairs(program_arguments) do program_and_arguments[#program_and_arguments + 1] = argument end
		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		local has_succeeded, errno = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_addopen(actions, 0, "/dev/null", c.O_RDONLY, 0) end
		for _, entry in ipairs(open_descriptor_entries) do
			local fd = tonumber(entry.name) or 0
			if has_succeeded and fd > 2 then has_succeeded, errno = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_addchdir_np(actions, directory) end
		local process_id = nil --: is(process_id, Optional(Number))
		if has_succeeded then process_id, errno = termination_signals.spawn_with_unblocked_signals(path, actions, attributes, program_and_arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		if not process_id then return nil, errno and c.strerror(errno) or "unknown error" end
		running_process_ids[#running_process_ids + 1] = process_id
		event_loop.schedule(reap_exited_processes, event_loop.now_ms() + EXIT_CHECK_INTERVAL_MS)
		return true, nil
	end
	--: is(start, StartDetachedProcess)
	return start
end

return M
