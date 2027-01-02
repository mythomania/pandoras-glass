-- Implements commands.process_runner on Linux. A program can be sandboxed with bubblewrap.
local argument_list = require("commands.argument_list")
local libc = require("c.libc")
local linux_descriptors = require("linux.descriptors")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local path = require("path")
local path_capabilities = require("commands.path_capabilities")
local process_runner = require("commands.process_runner")
local socket_event_loops = require("linux.socket_event_loop")
local termination_signals = require("linux.termination_signals")

--: local PathCapability = path_capabilities.PathCapability
--: local StartErrorCode = process_runner.StartErrorCode
--: local RunOptions = process_runner.RunOptions
--: local ResourceLimits = process_runner.ResourceLimits
--: local ProcessResult = process_runner.ProcessResult
-- bubblewrap_path: The executable bwrap. always_readable_paths: Files and folders that every program can read, such as those with
--   libraries. Missing ones are ignored.
--: BubblewrapSandbox = { bubblewrap_path = String, always_readable_paths = List(String) }
-- environment: The variables that every program gets, each as "NAME=value". sandbox: nil: programs can do everything that the user can.
-- watch_process: That of linux.watcher. nil: running programs are polled.
--: CommandRunnerDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), environment = List(String), sandbox = Optional(BubblewrapSandbox), watch_process = Optional(Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) })) }
--: is_data_type(CommandRunnerDependencies)
--: FileVersion = { size = Number, mtime = Number, mtime_nsec = Number }
--: FileSnapshot = { file_versions = Map(String, FileVersion), is_complete = Boolean }

local READ_BUFFER_BYTES = 65536
-- Other handlers get their turn after this much output.
local MAX_BYTES_READ_IN_A_ROW = 1048576
-- The time between two checks for the end of a program doubles from the first to the second, because most programs are short.
local MIN_EXIT_CHECK_INTERVAL_MS, MAX_EXIT_CHECK_INTERVAL_MS = 2, 50
-- How long a program may take to exit after SIGTERM, before it's killed.
local TERMINATION_TIMEOUT_MS = 3000
-- How long output is still read after the program has ended, if processes that it started keep its pipes open.
local OUTPUT_TIMEOUT_AFTER_EXIT_MS, OUTPUT_CHECK_INTERVAL_MS = 500, 10
-- The most files that are compared before and after a run.
local MAX_SNAPSHOT_FILES = 5000
local SHELL_PATH = "/bin/sh"

-- posix_spawn can't set limits, but every shell can. Limits the data segment (in KiB), which on Linux includes all private writable memory
-- (getrlimit(2), RLIMIT_DATA). The program and its arguments follow these arguments.
local function create_limiting_shell_arguments(limits)
	--: is(limits, ResourceLimits)
	--: returns(List(String))
	return { SHELL_PATH, "-c", ('ulimit -d %d && exec "$0" "$@"'):format(math.max(1, math.floor(limits.max_memory_bytes / 1024))) }
end

local M = {}

function M.create_command_runner(dependencies)
	--: is(dependencies, CommandRunnerDependencies)
	--: returns(process_runner.ProgramOpener)
	local c, socket_event_loop = dependencies.c, dependencies.socket_event_loop
	local signals = termination_signals.create_termination_signals(c)
	local descriptor_functions = linux_descriptors.create_descriptor_functions(c, dependencies.memory, socket_event_loop.watch_descriptor)
	local files = linux_files(c, dependencies.memory)
	local capability_issuer = path_capabilities()

	local function start_error_code_from_errno(errno)
		--: is(errno, Optional(Number))
		--: returns(StartErrorCode)
		if errno == c.ENOENT or errno == c.ENOTDIR then return "missing" end
		if errno == c.EACCES or errno == c.EPERM then return "not_allowed" end
		if errno == c.EAGAIN or errno == c.ENOMEM or errno == c.EMFILE or errno == c.ENFILE or errno == c.ETXTBSY then return "not_now" end
		return "wrong"
	end

	local function create_file_snapshot(path_capabilities_to_scan)
		--: is(path_capabilities_to_scan, List(PathCapability))
		--: returns(FileSnapshot)
		local file_versions = {} --: is(file_versions, Map(String, FileVersion))
		local file_count, is_complete = 0, true
		local function add_path(file_path)
			--: is(file_path, String)
			--: returns()
			local file_type = files.find_file_type(file_path)
			if not file_type then return end
			file_count = file_count + 1
			if file_count > MAX_SNAPSHOT_FILES then
				is_complete = false
				return
			end
			if file_type == "dir" and not files.is_link(file_path) then
				for _, entry in ipairs(files.list_directory(file_path) or {}) do
					if file_count <= MAX_SNAPSHOT_FILES then add_path(path.join(file_path, entry.name)) end
				end
			else
				local stat = files.stat(file_path)
				if stat then file_versions[file_path] = { size = stat.size, mtime = stat.mtime, mtime_nsec = stat.mtime_nsec } end
			end
		end
		for _, path_capability in ipairs(path_capabilities_to_scan) do add_path(path_capability.path) end
		return { file_versions = file_versions, is_complete = is_complete }
	end

	local function compare_snapshots(before, after)
		--: is(before, FileSnapshot)
		--: is(after, FileSnapshot)
		--: returns(process_runner.FileChanges)
		local changed_files = {} --: is(changed_files, List(process_runner.ProcessFileChange))
		for file_path, new_version in pairs(after.file_versions) do
			local old_version = before.file_versions[file_path]
			if not old_version then changed_files[#changed_files + 1] = { path = file_path, change_type = "new" }
			elseif old_version.size ~= new_version.size or old_version.mtime ~= new_version.mtime or old_version.mtime_nsec ~= new_version.mtime_nsec then changed_files[#changed_files + 1] = { path = file_path, change_type = "changed" } end
		end
		for file_path in pairs(before.file_versions) do
			if not after.file_versions[file_path] then changed_files[#changed_files + 1] = { path = file_path, change_type = "gone" } end
		end
		table.sort(changed_files, function(a, b) return a.path < b.path end)
		return { changed_files = changed_files, is_complete = before.is_complete and after.is_complete }
	end

	-- Returns the read end and the write end, or nil, nil and an errno. Only our end is non-blocking: the write end for input, the read end
	-- for output. Programs expect blocking descriptors.
	local function create_pipe(pipe_usage)
		--: is(pipe_usage, OneOf("input", "output"))
		--: returns(Optional(libc.Descriptor), Optional(libc.Descriptor), Optional(Number))
		local read_end, write_end, errno = c.pipe2(c.O_CLOEXEC)
		if not read_end or not write_end then return nil, nil, errno end
		c.fcntl_F_SETFL(pipe_usage == "input" and write_end or read_end, c.O_NONBLOCK)
		return read_end, write_end, nil
	end

	-- Returns the arguments of bubblewrap, including its name and the program. The arguments of the program follow. The program can only
	-- access what sandbox and valid_capabilities contain.
	local function create_bubblewrap_arguments(sandbox, program_path, options, valid_capabilities)
		--: is(sandbox, BubblewrapSandbox)
		--: is(program_path, String)
		--: is(options, RunOptions)
		--: is(valid_capabilities, List(PathCapability))
		--: returns(List(String))
		local arguments = { "bwrap", "--unshare-all", "--die-with-parent", "--proc", "/proc", "--dev", "/dev" }
		local function add_arguments(...)
			for _, argument in ipairs({ ... }) do arguments[#arguments + 1] = argument end
		end
		local limits = options.resource_limits
		if limits then add_arguments("--size", ("%d"):format(limits.max_memory_bytes)) end
		add_arguments("--tmpfs", "/tmp")
		if options.allows_network then add_arguments("--share-net") end
		for _, readable_path in ipairs(sandbox.always_readable_paths) do add_arguments("--ro-bind-try", readable_path, readable_path) end
		local access_by_bound_path = {} --: is(access_by_bound_path, Map(String, String))
		-- Writable paths come last, because a later bind mount covers earlier ones.
		for _, access in ipairs({ "read", "write" }) do
			for _, path_capability in ipairs(valid_capabilities) do
				if path_capability.access == access and access_by_bound_path[path_capability.root_path] ~= access then
					add_arguments(access == "read" and "--ro-bind" or "--bind", path_capability.root_path, path_capability.root_path)
					access_by_bound_path[path_capability.root_path] = access
				end
			end
		end
		add_arguments("--chdir", options.process_working_directory.path, "--")
		if limits then for _, argument in ipairs(create_limiting_shell_arguments(limits)) do add_arguments(argument) end end
		add_arguments(program_path)
		return arguments
	end

	local RunningProcess = {}
	RunningProcess.__index = RunningProcess

	local function send_queued_input(running_process)
		--: is(running_process, RunningProcess)
		--: returns()
		local fd = running_process.input_descriptor
		if not fd then return end
		while true do
			local bytes = running_process.queued_input[1]
			if not bytes then break end
			local written_bytes, errno = descriptor_functions.write(fd, dependencies.memory.view(bytes))
			if written_bytes then
				running_process.queued_byte_count = running_process.queued_byte_count - written_bytes
				if written_bytes == #bytes then table.remove(running_process.queued_input, 1) else running_process.queued_input[1] = bytes:sub(written_bytes + 1) end
			elseif errno == c.EAGAIN then
				return socket_event_loop.watch_descriptor(fd, function() send_queued_input(running_process) end, "write")
			elseif errno ~= c.EINTR then
				-- The program has closed its input, which isn't an error: `head` does it.
				running_process.queued_input, running_process.queued_byte_count, running_process.is_input_finished = {}, 0, true
			end
		end
		socket_event_loop.watch_descriptor(fd, nil, nil)
		if running_process.is_input_finished then
			c.close(fd)
			running_process.input_descriptor = nil
		end
	end

	function RunningProcess:write(bytes)
		--: is(bytes, String)
		--: returns()
		if self.is_input_finished or bytes == "" then return end
		self.queued_input[#self.queued_input + 1] = bytes
		self.queued_byte_count = self.queued_byte_count + #bytes
		send_queued_input(self)
	end
	function RunningProcess:finish_input()
		self.is_input_finished = true
		send_queued_input(self)
	end
	function RunningProcess:get_buffered_byte_count() return self.queued_byte_count end

	-- Also reads output that has no listener, because the program would block otherwise. output_index: 1: standard output. 2: standard
	-- error.
	local function read_output(running_process, output_index)
		--: is(running_process, RunningProcess)
		--: is(output_index, Number)
		local fd = running_process.output_descriptors[output_index]
		if not fd then return end
		local output_listener = running_process.output_listeners[output_index]
		local read_buffer, read_total = running_process.read_buffer, 0
		while read_total < MAX_BYTES_READ_IN_A_ROW and not running_process.is_reading_paused do
			local read_bytes, errno = c.read(fd, read_buffer)
			if read_bytes and read_bytes > 0 then
				read_total = read_total + read_bytes
				if output_listener then output_listener(read_buffer:text(0, read_bytes)) end
			elseif read_bytes == 0 or errno ~= c.EAGAIN and errno ~= c.EINTR then
				socket_event_loop.watch_descriptor(fd, nil, nil)
				c.close(fd)
				running_process.output_descriptors[output_index] = nil
				running_process.exit_check_interval_ms = MIN_EXIT_CHECK_INTERVAL_MS
				return running_process.check_exit()
			elseif errno == c.EAGAIN then return end
		end
	end

	function RunningProcess:pause_reading()
		self.is_reading_paused = true
		for _, fd in pairs(self.output_descriptors) do socket_event_loop.watch_descriptor(fd, nil, nil) end
	end
	function RunningProcess:resume_reading()
		if not self.is_reading_paused then return end
		self.is_reading_paused = false
		for output_index, fd in pairs(self.output_descriptors) do socket_event_loop.watch_descriptor(fd, function() read_output(self, output_index) end) end
		-- If the program has ended in the meantime, the rest of its output is only read now, so OUTPUT_TIMEOUT_AFTER_EXIT_MS starts again.
		self.exited_at_ms = dependencies.now_ms()
		socket_event_loop.schedule(self.check_exit, self.exited_at_ms)
	end

	function RunningProcess:stop()
		if self.is_finished or self.kill_at_ms then return end
		self.kill_at_ms = dependencies.now_ms() + TERMINATION_TIMEOUT_MS
		c.kill(-self.process_id, c.SIGTERM)
		self:resume_reading()
		self.exit_check_interval_ms = MIN_EXIT_CHECK_INTERVAL_MS
		self.check_exit()
	end

	local Program = {}
	Program.__index = Program

	function Program:run(call, options, listener)
		--: is(call, argument_list.Call)
		--: is(options, RunOptions)
		--: is(listener, process_runner.ProcessListener)
		--: returns(Optional(RunningProcess), Optional(String), Optional(StartErrorCode))
		if call.program ~= self.name then return nil, "this is " .. self.name .. ", and the call is for " .. call.program, "wrong" end
		local writable_capabilities = {} --: is(writable_capabilities, List(PathCapability))
		local valid_capabilities = { options.process_working_directory } --: is(valid_capabilities, List(PathCapability))
		for _, path_capability in ipairs(call.path_capabilities) do valid_capabilities[#valid_capabilities + 1] = path_capability end
		for _, path_capability in ipairs(valid_capabilities) do
			if not capability_issuer.is_issued_capability(path_capability) then return nil, "nobody gave " .. path_capability.path, "not_allowed" end
			if path_capability.access == "write" then writable_capabilities[#writable_capabilities + 1] = path_capability end
		end
		local sandbox, limits, executable_path, arguments = dependencies.sandbox, options.resource_limits, self.path, { self.name }
		--: is(arguments, List(String))
		if sandbox then executable_path, arguments = sandbox.bubblewrap_path, create_bubblewrap_arguments(sandbox, self.path, options, valid_capabilities)
		elseif limits then
			executable_path, arguments = SHELL_PATH, create_limiting_shell_arguments(limits)
			arguments[#arguments + 1] = self.path
		end
		for _, argument in ipairs(call.arguments) do arguments[#arguments + 1] = argument end
		local environment = {} --: is(environment, List(String))
		for _, variable in ipairs(dependencies.environment) do environment[#environment + 1] = variable end
		for _, variable in ipairs(options.environment or {}) do environment[#environment + 1] = variable end

		local open_descriptor_entries, list_error = files.list_directory("/proc/self/fd")
		if not open_descriptor_entries then return nil, list_error, "wrong" end
		local snapshot_before = options.records_file_changes and create_file_snapshot(writable_capabilities) or nil
		local opened_descriptors = {} --: is(opened_descriptors, List(libc.Descriptor))
		local function fail_to_start(errno, failed_operation)
			--: is(errno, Optional(Number))
			--: is(failed_operation, String)
			--: returns(Optional(RunningProcess), String, StartErrorCode)
			for _, fd in ipairs(opened_descriptors) do c.close(fd) end
			return nil, failed_operation .. ": " .. (errno and c.strerror(errno) or "unknown error"), start_error_code_from_errno(errno)
		end
		-- With separate pipes, the program gets its pipes as 3 and 4. A pipe of ours with one of these numbers would be replaced before the
		-- program gets it. So if these numbers are free, this pipe occupies them.
		local placeholder_read_end, placeholder_write_end = nil, nil --: is(placeholder_read_end, Optional(libc.Descriptor)); is(placeholder_write_end, Optional(libc.Descriptor))
		if options.uses_separate_pipes then
			local placeholder_errno
			placeholder_read_end, placeholder_write_end, placeholder_errno = create_pipe("output")
			if not placeholder_read_end or not placeholder_write_end then return fail_to_start(placeholder_errno, "cannot make a pipe") end
			opened_descriptors[1], opened_descriptors[2] = placeholder_read_end, placeholder_write_end
		end
		local stdout_read_end, stdout_write_end, stdout_errno = create_pipe("output")
		if not stdout_read_end or not stdout_write_end then return fail_to_start(stdout_errno, "cannot make a pipe") end
		opened_descriptors[#opened_descriptors + 1] = stdout_read_end
		opened_descriptors[#opened_descriptors + 1] = stdout_write_end
		local stderr_read_end, stderr_write_end, stderr_errno = create_pipe("output")
		if not stderr_read_end or not stderr_write_end then return fail_to_start(stderr_errno, "cannot make a pipe") end
		opened_descriptors[#opened_descriptors + 1] = stderr_read_end
		opened_descriptors[#opened_descriptors + 1] = stderr_write_end
		local stdin_read_end, stdin_write_end, stdin_errno = nil, nil, nil
		if options.accepts_input then
			stdin_read_end, stdin_write_end, stdin_errno = create_pipe("input")
			if not stdin_read_end or not stdin_write_end then return fail_to_start(stdin_errno, "cannot make a pipe") end
			opened_descriptors[#opened_descriptors + 1] = stdin_read_end
			opened_descriptors[#opened_descriptors + 1] = stdin_write_end
		end

		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		-- With a session of its own, the program can be ended together with everything that it started, and nothing can ask for a password
		-- on the terminal from which this process was started.
		local has_succeeded, errno = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if has_succeeded then
			if stdin_read_end and not options.uses_separate_pipes then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdin_read_end, 0)
			else has_succeeded, errno = c.posix_spawn_file_actions_addopen(actions, 0, "/dev/null", c.O_RDONLY, 0) end
		end
		if has_succeeded then
			if options.uses_separate_pipes then has_succeeded, errno = c.posix_spawn_file_actions_addopen(actions, 1, "/dev/null", c.O_RDONLY, 0)
			else has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdout_write_end, 1) end
		end
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stderr_write_end, 2) end
		for _, entry in ipairs(open_descriptor_entries) do
			local fd = tonumber(entry.name) or 0
			if has_succeeded and fd > 2 then has_succeeded, errno = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		if options.uses_separate_pipes and stdin_read_end then
			if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdin_read_end, 3) end
			if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdout_write_end, 4) end
		end
		if has_succeeded and not sandbox then has_succeeded, errno = c.posix_spawn_file_actions_addchdir_np(actions, options.process_working_directory.path) end
		local started_at_ms = dependencies.now_ms()
		local started_process_id = nil --: is(started_process_id, Optional(Number))
		if has_succeeded then started_process_id, errno = signals.spawn_with_unblocked_signals(executable_path, actions, attributes, arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		if not started_process_id then return fail_to_start(errno, "cannot start " .. self.name) end
		local process_id = started_process_id
		if placeholder_read_end then c.close(placeholder_read_end) end
		if placeholder_write_end then c.close(placeholder_write_end) end
		c.close(stdout_write_end)
		c.close(stderr_write_end)
		if stdin_read_end then c.close(stdin_read_end) end

		-- kill_at_ms: nil until stop was called. exited_at_ms: 0 while the program is running.
		local running_process = setmetatable({ process_id = process_id, output_descriptors = { stdout_read_end, stderr_read_end }, output_listeners = {}, input_descriptor = stdin_write_end, queued_input = {}, queued_byte_count = 0, is_input_finished = false, is_reading_paused = false, is_finished = false,
			has_exceeded_time_limit = false, kill_at_ms = nil, exited_at_ms = 0, exit_check_interval_ms = MIN_EXIT_CHECK_INTERVAL_MS, check_exit = function() end, read_buffer = dependencies.memory.Bytes(READ_BUFFER_BYTES) }, RunningProcess)
		--: is(running_process.output_descriptors, Map(Number, libc.Descriptor))
		--: is(running_process.output_listeners, Map(Number, Function({ String }, {})))
		--: is(running_process.input_descriptor, Optional(libc.Descriptor))
		--: is(running_process.queued_input, List(String))
		--: is(running_process.kill_at_ms, Optional(Number))
		if listener.on_output then running_process.output_listeners[1] = listener.on_output end
		if listener.on_stderr then running_process.output_listeners[2] = listener.on_stderr end
		local process_result, stop_watching = nil, nil --: is(process_result, Optional(ProcessResult)); is(stop_watching, Optional(Function({}, {})))
		function running_process.check_exit()
			local current_ms = dependencies.now_ms()
			if running_process.is_finished then return end
			if not process_result then
				local exited_process_id, wait_status = c.waitpid(process_id, c.WNOHANG)
				if exited_process_id == 0 then
					local max_duration_seconds = limits and limits.max_duration_seconds
					if max_duration_seconds and not running_process.kill_at_ms and current_ms - started_at_ms >= max_duration_seconds * 1000 then
						running_process.has_exceeded_time_limit = true
						return running_process:stop()
					end
					if running_process.kill_at_ms and current_ms >= running_process.kill_at_ms then c.kill(-process_id, c.SIGKILL) end
					if stop_watching then
						local deadline_ms = running_process.kill_at_ms or max_duration_seconds and started_at_ms + max_duration_seconds * 1000
						return socket_event_loop.schedule(running_process.check_exit, deadline_ms and math.max(deadline_ms, current_ms + MAX_EXIT_CHECK_INTERVAL_MS) or nil)
					end
					socket_event_loop.schedule(running_process.check_exit, current_ms + running_process.exit_check_interval_ms)
					running_process.exit_check_interval_ms = math.min(running_process.exit_check_interval_ms * 2, MAX_EXIT_CHECK_INTERVAL_MS)
					return
				end
				-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
				local signal_number = (wait_status or 0) % 128
				running_process.exited_at_ms = current_ms
				process_result = { process_exit_code = signal_number == 0 and math.floor((wait_status or 0) / 256) % 256 or nil, termination_signal = signal_number > 0 and signal_number or nil, was_stopped = running_process.kill_at_ms ~= nil and not running_process.has_exceeded_time_limit, has_exceeded_time_limit = running_process.has_exceeded_time_limit, duration_ms = current_ms - started_at_ms, file_changes = nil }
				-- If the program was stopped, processes that it left behind are ended too.
				if running_process.kill_at_ms then c.kill(-process_id, c.SIGKILL) end
			end
			-- The last output can still be in the pipes.
			if next(running_process.output_descriptors) and running_process.is_reading_paused then return end
			if next(running_process.output_descriptors) and current_ms - running_process.exited_at_ms < OUTPUT_TIMEOUT_AFTER_EXIT_MS then return socket_event_loop.schedule(running_process.check_exit, current_ms + OUTPUT_CHECK_INTERVAL_MS) end
			running_process.is_finished = true
			socket_event_loop.schedule(running_process.check_exit, nil)
			for _, fd in pairs(running_process.output_descriptors) do
				socket_event_loop.watch_descriptor(fd, nil, nil)
				c.close(fd)
			end
			running_process.output_descriptors = {}
			running_process:finish_input()
			local final_result = process_result
			if snapshot_before and final_result then final_result.file_changes = compare_snapshots(snapshot_before, create_file_snapshot(writable_capabilities)) end
			if final_result then listener.on_exit(final_result) end
		end
		socket_event_loop.watch_descriptor(stdout_read_end, function() read_output(running_process, 1) end)
		socket_event_loop.watch_descriptor(stderr_read_end, function() read_output(running_process, 2) end)
		if dependencies.watch_process then stop_watching = dependencies.watch_process(process_id, running_process.check_exit) end
		socket_event_loop.schedule(running_process.check_exit, started_at_ms + MIN_EXIT_CHECK_INTERVAL_MS)
		return running_process
	end
	--: extends(RunningProcess, process_runner.RunningProcess); extends(Program, process_runner.Program)

	return { create_path_capability = capability_issuer.issue_capability, open = function(program_path)
		if not path.is_absolute(program_path) then return nil, "a program needs an absolute path", "wrong" end
		if files.find_file_type(program_path) ~= "file" then return nil, program_path .. " isn't there", "missing" end
		return setmetatable({ path = program_path, name = program_path:match("[^/]*$") or program_path, is_sandboxed = dependencies.sandbox ~= nil }, Program)
	end }
end

return M
