-- Runs programs and changes files for the scripts that build, download, check and generate things. No shell is involved: a program receives
-- its arguments unchanged. Runs outside the sandbox (lua/sandbox.lua); sandboxed code can be given what it returns.
--
--   dofile(root .. "/lua/script_host.lua")(root, modules, has_sqlite) -> script_host. modules: sandbox.modules() of root's lua/, which this installs
--
-- Functions raise an error if they fail, unless their comment says otherwise. A command is a list: the program, then its arguments.
--
-- Fields besides the functions below:
--   root: absolute path of the repository
--   files: files.file_system of this computer
--   memory: bind.memory
--   c: the C library; on Windows, the library win
--   sqlite: c.sqlite, if has_sqlite: the scripts that build it have to run without it
--   native_path_from_path(path): the path as other programs take it
--   os, arch: jit.os and jit.arch
--
-- Options of a command, all optional:
--   working_directory
--   environment_changes: { NAME = text, or false to remove it }, relative to this process's environment
--   input: text for the standard input. Default: this process's standard input
--   output: where the standard output goes. Default: this process's standard output
--     "text": returned after the exit code
--     "error": the standard error
--     "nothing": discarded
--     { path }: a file, which is replaced
--   stderr: the same for the standard error, or "output": wherever the standard output goes
--   timeout_seconds: ends the program after this time, with exit code 124
--   max_memory_bytes: only on Windows. On Linux, use limit_address_space
local ffi = require("ffi")

return function(native_root, modules, has_sqlite)
	modules.install()
	local is_windows = jit.os == "Windows"
	local system = dofile(native_root .. (is_windows and "/lua/windows.lua" or "/lua/linux.lua"))({ root = native_root, only_c = true, libraries = { is_windows and "win" or has_sqlite and "sqlite" or nil, is_windows and has_sqlite and "sqlite" or nil } })
	local c, memory = is_windows and system.libraries.win or system.c, system.memory
	local system_files = modules.require(is_windows and "windows.files" or "linux.files")(c, memory)
	local files = is_windows and system_files.files or system_files.get_file_system()
	local path, hash = modules.require("path"), modules.require("web.hash")
	local script_host = { files = files, memory = memory, c = c, sqlite = system.libraries.sqlite, native_path_from_path = files.native_path_from_path, os = jit.os, arch = jit.arch }

	local ScriptError = {}
	ScriptError.__index = ScriptError
	function ScriptError:__tostring() return self.error_message end
	-- Ends the body of run_main_and_exit, which prints error_message without a traceback.
	local function fail(error_message) error(setmetatable({ error_message = error_message }, ScriptError), 0) end
	script_host.fail = fail
	-- Writes to the standard error.
	function script_host.write_error(text) io.stderr:write(text) end
	local function require_value(value, error_message)
		if not value then fail(tostring(error_message)) end
		return value
	end
	script_host.root = require_value(files.realpath(require_value(files.path_from_native_path(native_root), native_root)))

	-- Returns nil if the variable is missing or, unless allows_empty, empty.
	function script_host.find_environment_variable(name, allows_empty)
		local value = os.getenv(name)
		return (value ~= "" or allows_empty) and value or nil
	end
	-- Returns the command that runs a Lua file with the repository's LuaJIT. arguments: the file, then its arguments.
	function script_host.create_luajit_command(arguments)
		local command = { script_host.native_path_from_path(script_host.root .. "/bin/luajit" .. (is_windows and ".exe" or "")) }
		for _, argument in ipairs(arguments) do command[#command + 1] = argument end
		return command
	end
	-- Returns the command that runs a program of lua/annotated_lua/. arguments: the program, relative to that folder, then its arguments.
	-- start.lua finds its folder by the "/" before its name, on Windows, too.
	function script_host.create_annotated_lua_command(arguments) return script_host.create_luajit_command({ (script_host.native_path_from_path(script_host.root):gsub("\\", is_windows and "/" or "%0")) .. "/lua/pdog/start.lua", "start=annotated_lua.run", unpack(arguments) }) end

	-- Files ------------------------------------------------------------------------------------------

	function script_host.read_file(file_path) return require_value(files.read_file(file_path)) end
	function script_host.replace_file(file_path, text) require_value(files.replace_file_without_sync(file_path, text)) end
	function script_host.append_to_file(file_path, text)
		local file = assert(io.open(script_host.native_path_from_path(file_path), "ab"))
		assert(file:write(text))
		assert(file:close())
	end
	-- Creates the folder and its missing parents.
	function script_host.make_dirs(folder_path)
		if files.find_file_type(folder_path) == "dir" then return end
		local parent_path = path.dirname(folder_path)
		if parent_path ~= folder_path then script_host.make_dirs(parent_path) end
		local is_created, error_message = (files.create_directory_without_sync or files.create_directory)(folder_path)
		if not is_created and files.find_file_type(folder_path) ~= "dir" then fail(error_message) end
	end
	-- Returns the sorted names in a folder, only those that match the Lua pattern if there is one.
	function script_host.list_names(folder, pattern)
		local names = {}
		for _, entry in ipairs(require_value(files.list_directory(folder))) do
			if not pattern or entry.name:find(pattern) then names[#names + 1] = entry.name end
		end
		return names
	end
	-- Removes a file, a link, or a folder with its content. Does nothing if the path does not exist.
	function script_host.remove_all(removed_path)
		if not files.is_link(removed_path) then
			local file_type = files.find_file_type(removed_path)
			if not file_type then return end
			if file_type == "dir" then
				for _, name in ipairs(script_host.list_names(removed_path)) do script_host.remove_all(path.join(removed_path, name)) end
				require_value(files.remove_empty_directory(removed_path))
				return
			end
		end
		require_value(files.remove_file_or_link(removed_path))
	end
	-- Copies a file or a folder with its content. Keeps links as they are and files executable.
	function script_host.copy_all(source_path, destination_path)
		if files.is_link(source_path) then
			require_value((files.create_link_without_sync or files.create_link)(require_value(files.read_link(source_path)), destination_path))
		elseif files.find_file_type(source_path) == "dir" then
			script_host.make_dirs(destination_path)
			for _, name in ipairs(script_host.list_names(source_path)) do script_host.copy_all(path.join(source_path, name), path.join(destination_path, name)) end
		else
			script_host.replace_file(destination_path, script_host.read_file(source_path))
			local status = not is_windows and files.status(source_path)
			if status and math.floor(status.permission_bits / 64) % 2 == 1 then require_value(files.set_permissions(destination_path, 493)) end -- 0755
		end
	end
	-- Returns the hash in hexadecimal.
	function script_host.sha256_hex_from_file(file_path)
		local file, digest = require_value(files.open_file_for_reading(file_path)), hash.create_sha256_digest()
		while true do
			local bytes = require_value(file:read(1048576))
			if bytes == "" then break end
			digest.add_bytes(bytes)
		end
		file:close()
		return hash.hex_from_bytes(digest.finish())
	end

	-- Programs ---------------------------------------------------------------------------------------

	local TIMEOUT_EXIT_CODE, NOT_FOUND_EXIT_CODE = 124, 127
	-- start_process(command, options) -> poll_process(is_blocking) -> the exit code and the output text, or nil while the program runs.
	-- A program that is missing or cannot be started ends with NOT_FOUND_EXIT_CODE.
	local start_process, wait_ms
	if is_windows then
		ffi.cdef("int _putenv(const char *);")
		local event_loop = modules.require("windows.event_loop")(c, function(message) io.stderr:write(message, "\n") end)
		local start_native_process = modules.require("windows.starting")(c, memory, event_loop).start_process
		function wait_ms(ms) event_loop.wait(ms) end
		-- Returns the path of a program found through PATH, or nil.
		function script_host.find_program(name)
			if name:find("[/\\]") then return files.path_from_native_path(name) end
			if not name:lower():find("%.exe$") then name = name .. ".exe" end
			for folder in (os.getenv("PATH") or ""):gmatch("[^;]+") do
				local program_path = files.path_from_native_path(folder .. "\\" .. name)
				if program_path and files.find_file_type(program_path) == "file" then return program_path end
			end
		end
		function start_process(command, options)
			local program_path = script_host.find_program(command[1])
			if not program_path then
				if options.stderr ~= "nothing" then io.stderr:write("there is no ", command[1], "\n") end
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			-- The program inherits this process's environment.
			local previous_values = {}
			for name, value in pairs(options.environment_changes or {}) do
				previous_values[name] = os.getenv(name) or ""
				ffi.C._putenv(name .. "=" .. (value or ""))
			end
			local process, error_message = start_native_process({ program_path = program_path, arguments = { unpack(command, 2) }, working_directory_path = options.working_directory or require_value(files.get_working_directory()), max_memory_bytes = options.max_memory_bytes, pipe_mode = c.WIN_USUAL_PIPES })
			for name, value in pairs(previous_values) do ffi.C._putenv(name .. "=" .. value) end
			if not process then
				io.stderr:write(error_message, "\n")
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			local deadline_ms = options.timeout_seconds and c.win_now_ms() + options.timeout_seconds * 1000
			local remaining_input, output_parts, is_timed_out = options.input or "", {}, false
			local function write_input()
				if remaining_input ~= "" then
					local written_byte_count = process.input:write(remaining_input)
					-- A write fails if the program has closed its input, which is no error.
					remaining_input = written_byte_count and remaining_input:sub(written_byte_count + 1) or ""
				end
				if remaining_input == "" then process.input:close() else process.input:watch(write_input, "write") end
			end
			local open_pipe_count = 2
			-- The C library on Windows writes "\n" as "\r\n", in the program and again in this process, so "\r\n" becomes "\n" here.
			local function forward_output(pipe, output_target, file)
				local pending_text = ""
				pipe:watch(function()
					local text = pipe:read(65536)
					if not text then
						pipe:close()
						open_pipe_count = open_pipe_count - 1
						text = pending_text
						pending_text = ""
					elseif type(output_target) ~= "table" then
						text = pending_text .. text
						pending_text = text:sub(-1) == "\r" and "\r" or ""
						text = text:sub(1, #text - #pending_text):gsub("\r\n", "\n")
					end
					if output_target == "text" then output_parts[#output_parts + 1] = text elseif output_target ~= "nothing" then file:write(text) end
				end)
			end
			local output = options.output
			local output_file = type(output) == "table" and assert(io.open(script_host.native_path_from_path(output[1]), "wb"))
			forward_output(process.output, output, output == "error" and io.stderr or output_file or io.stdout)
			-- With "output", the two streams still use separate pipes, so their relative order may be lost.
			local stderr_file = type(options.stderr) == "table" and assert(io.open(script_host.native_path_from_path(options.stderr[1]), "wb"))
			if options.stderr == "output" then forward_output(process.stderr, output, output == "error" and io.stderr or output_file or io.stdout) else forward_output(process.stderr, options.stderr, stderr_file or io.stderr) end
			write_input()
			return function(is_blocking)
				repeat
					local exit_code = c.win_program_result(process.win_program)
					if deadline_ms and exit_code < 0 and c.win_now_ms() >= deadline_ms then
						is_timed_out, deadline_ms = true, nil
						c.win_end(process.win_program)
					end
					if exit_code >= 0 and open_pipe_count == 0 or is_timed_out then
						process.close()
						if output_file then output_file:close() end
						if stderr_file then stderr_file:close() end
						return is_timed_out and TIMEOUT_EXIT_CODE or exit_code, table.concat(output_parts)
					end
					if is_blocking then event_loop.wait(10) end
				until not is_blocking
			end
		end
	else
		local termination_signals = modules.require("linux.termination_signals").create_termination_signals(c)
		ffi.cdef("int execve(const char *path, char *const *words, char *const *environment); int dup2(int from, int to); int fcntl(int fd, int what, ...); int close(int fd); int open(const char *path, int how, ...);")
		-- Never written to, so polling it only waits.
		local silent_pipe = assert(c.pipe2(c.O_CLOEXEC))
		local poll_descriptors = c.new.pollfd(1)
		poll_descriptors:set_fd(0, silent_pipe)
		poll_descriptors:set_events(0, c.POLLIN)
		function wait_ms(ms) c.poll(poll_descriptors, ms) end
		-- Returns the path of a program found through PATH, or nil. Returns a name with "/" unchecked.
		function script_host.find_program(name)
			if name:find("/", 1, true) then return name end
			for folder in (os.getenv("PATH") or ""):gmatch("[^:]+") do
				local program_path = folder .. "/" .. name
				if files.find_file_type(program_path) == "file" and c.access(program_path, c.X_OK) then return program_path end
			end
		end
		local function list_environment(changes)
			local entries = {}
			for entry in script_host.read_file("/proc/self/environ"):gmatch("[^%z]+") do
				if (changes or {})[entry:match("^[^=]*")] == nil then entries[#entries + 1] = entry end
			end
			local names = {}
			for name, value in pairs(changes or {}) do names[#names + 1] = value and name or nil end
			table.sort(names)
			for _, name in ipairs(names) do entries[#entries + 1] = name .. "=" .. changes[name] end
			return entries
		end
		local function c_string_array(strings)
			local pointers = ffi.new("const char *[?]", #strings + 1)
			for index, text in ipairs(strings) do pointers[index - 1] = text end
			return ffi.cast("char *const *", pointers), pointers
		end
		-- Replaces this process with the program, which keeps the process id. Only on Linux. Of the options, uses only environment_changes.
		function script_host.replace_process(command, options)
			local program_path = script_host.find_program(command[1]) or fail("there is no " .. command[1])
			io.stdout:flush()
			local environment_entries = list_environment(options and options.environment_changes)
			local argument_array, argument_pointers = c_string_array(command)
			local environment_array, environment_pointers = c_string_array(environment_entries)
			ffi.C.execve(program_path, argument_array, environment_array)
			fail("cannot start " .. program_path .. (argument_pointers and environment_pointers and ""))
		end
		-- Limits the address space of this process and of all that it starts from then on. Only on Linux.
		function script_host.limit_address_space(bytes)
			local memory_limit = c.new.rlimit(1)
			memory_limit:set_rlim_cur(0, bytes)
			memory_limit:set_rlim_max(0, bytes)
			require_value(c.setrlimit(c.RLIMIT_AS, memory_limit), "cannot limit the memory")
		end
		function start_process(command, options)
			local program_path = script_host.find_program(command[1])
			if not program_path then
				if options.stderr ~= "nothing" then io.stderr:write("there is no ", command[1], "\n") end
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			io.stdout:flush()
			-- As in a shell, this process's descriptors 0 to 2 are redirected while the program is started: the binding can neither pass one
			-- descriptor twice, which "output" needs, nor pass this process's own.
			local child_files, saved_descriptors, captured_output, null_descriptor = {}, {}, nil, nil
			local function redirect(target_descriptor, source_descriptor)
				saved_descriptors[target_descriptor] = saved_descriptors[target_descriptor] or ffi.C.fcntl(target_descriptor, c.F_DUPFD_CLOEXEC, ffi.new("int", 3))
				assert(ffi.C.dup2(source_descriptor, target_descriptor) == target_descriptor, "cannot lead a descriptor elsewhere")
			end
			-- Does not report failures, as the standard error may still be redirected.
			local function restore_descriptors()
				for descriptor, saved_descriptor in pairs(saved_descriptors) do
					ffi.C.dup2(saved_descriptor, descriptor)
					ffi.C.close(saved_descriptor)
				end
			end
			local function open_output_target(output_target)
				if output_target == "error" then return c.STDERR_FILENO end
				if output_target == "nothing" then
					null_descriptor = null_descriptor or ffi.C.open("/dev/null", c.O_WRONLY + c.O_CLOEXEC)
					return null_descriptor
				end
				local file
				if output_target == "text" then
					file = require_value(files.create_memory_file("output", ""))
					captured_output = file
				else
					if files.find_file_type(output_target[1]) then require_value(files.remove_file_or_link(output_target[1])) end
					file = require_value(files.create_private_file(output_target[1]))
					require_value(files.set_permissions(output_target[1], 420)) -- 0644
					child_files[#child_files + 1] = file
				end
				return file.fd:get_number()
			end
			if options.input then
				child_files[1] = require_value(files.create_memory_file("input", options.input))
				require_value(child_files[1]:seek(0))
			end
			local stdout_descriptor = options.output and open_output_target(options.output) or c.STDOUT_FILENO
			local stderr_descriptor = options.stderr and (options.stderr == "output" and stdout_descriptor or open_output_target(options.stderr))
			local environment_entries = list_environment(options.environment_changes)
			if options.input then redirect(0, child_files[1].fd:get_number()) end
			if options.output then redirect(1, stdout_descriptor) end
			if stderr_descriptor then redirect(2, stderr_descriptor) end
			local _, file_actions = c.posix_spawn_file_actions_init()
			if options.working_directory then assert(c.posix_spawn_file_actions_addchdir_np(file_actions, options.working_directory)) end
			local process_id, errno = termination_signals.spawn_with_unblocked_signals(program_path, file_actions, nil, command, environment_entries)
			restore_descriptors()
			c.posix_spawn_file_actions_destroy(file_actions)
			for _, file in ipairs(child_files) do file:close() end
			if null_descriptor then ffi.C.close(null_descriptor) end
			if not process_id then
				if errno == c.EAGAIN then fail("asked to end") end
				io.stderr:write("cannot start ", program_path, ": ", c.strerror(errno), "\n")
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			local deadline_ms, is_timed_out = options.timeout_seconds and script_host.now_ms() + options.timeout_seconds * 1000, false
			return function(is_blocking)
				repeat
					local exited_process_id, status = c.waitpid(process_id, (is_blocking and not deadline_ms) and 0 or c.WNOHANG)
					if exited_process_id and exited_process_id ~= 0 then
						-- WTERMSIG and WEXITSTATUS of sys/wait.h
						local signal, output_text = status % 128, ""
						if captured_output then
							require_value(captured_output:seek(0))
							output_text = require_value(captured_output:read(require_value(captured_output:size())))
							captured_output:close()
						end
						return is_timed_out and TIMEOUT_EXIT_CODE or signal > 0 and 128 + signal or math.floor(status / 256) % 256, output_text
					end
					if deadline_ms and script_host.now_ms() >= deadline_ms then
						is_timed_out, deadline_ms = true, nil
						c.kill(process_id, c.SIGTERM)
					elseif is_blocking and deadline_ms then wait_ms(5) end
				until not is_blocking
			end
		end
		local timespec = c.new.timespec(1)
		function script_host.now_ms()
			c.clock_gettime(c.CLOCK_MONOTONIC, timespec)
			return timespec:get_tv_sec(0) * 1000 + timespec:get_tv_nsec(0) / 1e6
		end
	end

	-- Runs a program and returns its exit code, and its output if options.output is "text". As in shells, the code is 128 plus the signal if a
	-- signal ended it, and 127 if the program is missing.
	function script_host.run(command, options) return start_process(command, options or {})(true) end
	-- Starts a program without waiting for it.
	function script_host.start_without_waiting(command, options) start_process(command, options or {}) end
	-- Like run, but fails unless the exit code is 0, and returns only the output.
	function script_host.run_or_fail(command, options)
		local exit_code, output_text = script_host.run(command, options)
		if exit_code ~= 0 then fail(command[1] .. " ended with " .. exit_code) end
		return output_text
	end
	-- Runs jobs ({ command =, options = }) in their order, at most max_concurrent_jobs at a time. Returns whether all exit codes were 0.
	-- Calls on_job_ended(job, exit_code, output_text) after each; once that returns false, starts no more.
	function script_host.run_all(jobs, max_concurrent_jobs, on_job_ended)
		local running_jobs, next_job_index, all_succeeded, is_starting_jobs = {}, 1, true, true
		while true do
			while is_starting_jobs and #running_jobs < max_concurrent_jobs and jobs[next_job_index] do
				local job = jobs[next_job_index]
				local is_ok, poll_process = pcall(start_process, job.command, job.options or {})
				if not is_ok then
					-- The caller may remove the files that the running jobs write to.
					for _, running_job in ipairs(running_jobs) do running_job.poll_process(true) end
					error(poll_process, 0)
				end
				running_jobs[#running_jobs + 1] = { job = job, poll_process = poll_process }
				next_job_index = next_job_index + 1
			end
			if #running_jobs == 0 then return all_succeeded end
			local has_ended = false
			for index = #running_jobs, 1, -1 do
				local running_job = running_jobs[index]
				local exit_code, output_text = running_job.poll_process(false)
				if exit_code then
					table.remove(running_jobs, index)
					has_ended, all_succeeded = true, all_succeeded and exit_code == 0
					if on_job_ended and on_job_ended(running_job.job, exit_code, output_text) == false then is_starting_jobs = false end
				end
			end
			if not has_ended then wait_ms(5) end
		end
	end

	-- Returns how many processors this process may use.
	function script_host.count_available_processors()
		if is_windows then return tonumber(os.getenv("NUMBER_OF_PROCESSORS")) or 1 end
		local count = 0
		for processor_range in script_host.read_file("/proc/self/status"):match("\nCpus_allowed_list:%s*([^\n]*)"):gmatch("[^,]+") do
			local first_processor, last_processor = processor_range:match("^(%d+)%-(%d+)$")
			count = count + (first_processor and last_processor - first_processor + 1 or 1)
		end
		return count
	end

	-- Waits until fewer than max_lock_count other processes of this user hold a lock of this name, then takes one. The lock is released when
	-- this process and all that it starts from then on have ended. Does nothing on Windows.
	function script_host.acquire_user_semaphore(name, max_lock_count)
		if is_windows then return end
		local lock_descriptors = {}
		for index = 1, max_lock_count do
			local lock_path = ("/tmp/%s-%d-%d"):format(name, c.getuid(), index)
			local lock_file = files.create_private_file(lock_path)
			if lock_file then lock_file:close() end
			-- Without O_CLOEXEC: started programs inherit the lock and hold it as long as they run.
			lock_descriptors[index] = assert(c.open(lock_path, c.O_RDONLY), "cannot open " .. lock_path)
		end
		for _, lock_descriptor in ipairs(lock_descriptors) do if c.flock(lock_descriptor, c.LOCK_EX + c.LOCK_NB) then return end end
		c.flock(lock_descriptors[1], c.LOCK_EX)
	end

	-- Creates a folder that only this user can access. parent_folder defaults to the folder for temporary files.
	function script_host.create_temporary_folder(parent_folder)
		parent_folder = parent_folder or require_value(files.path_from_native_path(is_windows and os.getenv("TEMP") or script_host.find_environment_variable("TMPDIR") or "/tmp"))
		local folder = parent_folder .. "/pdog." .. hash.hex_from_bytes((is_windows and system_files.random_bytes or system_files.random)(8))
		require_value(files.create_private_directories(folder))
		return folder
	end
	local depth = 0
	-- Returns what body(folder) returns. Removes the folder afterwards, also if body fails or this process is asked to end: then it waits for
	-- the running program and starts no more.
	function script_host.with_temporary_folder(body, parent_folder)
		local termination_signals = not is_windows and modules.require("linux.termination_signals").create_termination_signals(c)
		if termination_signals and depth == 0 then termination_signals.set_termination_deferred(true) end
		local folder = script_host.create_temporary_folder(parent_folder)
		depth = depth + 1
		local pcall_results = { pcall(body, folder) }
		local is_removed, error_message = pcall(script_host.remove_all, folder)
		depth = depth - 1
		-- Ends this process if it was asked to end meanwhile.
		if termination_signals and depth == 0 then termination_signals.set_termination_deferred(false) end
		if not pcall_results[1] then error(pcall_results[2], 0) end
		if not is_removed then error(error_message, 0) end
		return unpack(pcall_results, 2, table.maxn(pcall_results))
	end

	-- Runs body and ends this process with the exit code that it returns, or 0. If body fails, prints "name: error" and ends with 1.
	function script_host.run_main_and_exit(name, body)
		local is_ok, exit_code_or_error = xpcall(body, function(error_value)
			return getmetatable(error_value) == ScriptError and error_value or debug.traceback(tostring(error_value), 2)
		end)
		if not is_ok then io.stderr:write(name, ": ", tostring(exit_code_or_error), "\n") end
		os.exit(is_ok and (exit_code_or_error or 0) or 1)
	end
	return script_host
end
