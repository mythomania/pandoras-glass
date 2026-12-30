-- Starts programs and changes files, for the Lua here and in lua/annotated_lua/ that builds, fetches, checks or arranges things. No shell is in between: the words reach a
-- program as they are. It is outside (lua/sandbox.lua); what it returns can be handed inside.
--
--   dofile(root .. "/lua/script_host.lua")(root, modules) -> programs. modules: sandbox.modules() of root's lua/, which it installs
--
--   root: of the repository, absolute. files: files.file_system of this computer. memory: bind.memory. c: the C library, or on Windows win. shown(path): as other programs take it. os, arch: LuaJIT's jit.os and jit.arch
--   get(name) -> of the environment, or nil if it's missing or empty; get(name, true): also ""
--   find(name) -> its path by PATH, or nil
--   run(words, how?) -> its exit code; 128 and the signal if one ended it, as shells have it; 127 if there is no such program. how, each if wanted:
--     at: the folder it runs in. set: { NAME = text, or false for none }: other than in this environment
--     input: a text that it reads; without, it reads what this program does. seconds: it's ended after so many, with 124
--     output: "text": returned after the code; "error": to the standard error; "nothing": nowhere; { path }: into that file, which is made anew. said: the same for its standard error; "output": where the output goes
--     most_bytes: only on Windows, how much memory it can have. For Linux: limit_memory(bytes), which holds for this process and all that it starts from then on
--   must(words, how?) -> like run, but fails unless it's 0, and returns only the text
--   each(jobs, most, ended?) -> whether all returned 0. job: { words = , how = }. So many run at the same time, in this order; ended(job, code, text) is called as each ends, and nothing more
--     is started once it returns false
--   leave(words, how?): starts it, and nobody waits for it
--   luajit(words) -> the words that run a Lua file with this repository's LuaJIT. checking(words) -> those that run a program of lua/annotated_lua/ (run.lua there)
--   replace(words, how): this process becomes that program, with the same id. Only returns if it can't. Only on Linux
--   processors() -> how many this process may use. lock_of_user(name, count): waits until fewer than `count` others of this user have a lock of this name, and takes one, which is
--     given back when this process and all that it starts from then on have ended. On Windows it does nothing
--   fresh(within?) -> a new folder that only this user can look into, in that one or where temporary files go
--   temporary(body, within?) -> what body(folder) returns. The folder is new, and gone afterwards, also if body fails or this program is asked to end: then what runs is waited for, nothing more is started
--   write(path, text), append(path, text), read(path), copy(from, to), make_dirs(path), remove_all(path), names(folder, pattern?) -> sorted: they fail if they can't
--     copy takes folders too, links as they are, and with whatever can be run
--   sha256(path) -> as hex
--   tell(text): to the standard error. fail(text): ends what main runs. main(name, body): runs it, and ends this process with the number that it returns, or 0; a failure is told as "name: text", with 1
local ffi = require("ffi")

return function(native_root, modules)
	modules.install()
	local is_windows = jit.os == "Windows"
	local system = dofile(native_root .. (is_windows and "/lua/windows.lua" or "/lua/linux.lua"))({ root = native_root, only_c = true, libraries = is_windows and { "win" } or nil })
	local c, memory = is_windows and system.libraries.win or system.c, system.memory
	local system_files = modules.require(is_windows and "windows.files" or "linux.files")(c, memory)
	local files = is_windows and system_files.on_disk or system_files.on_disk()
	local path, hash = modules.require("path"), modules.require("web.hash")
	local script_host = { files = files, memory = memory, c = c, shown = files.native_path_from_path, os = jit.os, arch = jit.arch }

	local ScriptError = {}
	ScriptError.__index = ScriptError
	function ScriptError:__tostring() return self.text end
	local function fail(error_message) error(setmetatable({ text = error_message }, ScriptError), 0) end
	script_host.fail = fail
	function script_host.tell(text) io.stderr:write(text) end
	local function require_value(value, error_message)
		if not value then fail(tostring(error_message)) end
		return value
	end
	script_host.root = require_value(files.realpath(require_value(files.path_from_native_path(native_root), native_root)))

	function script_host.get(name, allows_empty)
		local value = os.getenv(name)
		return (value ~= "" or allows_empty) and value or nil
	end
	function script_host.luajit(arguments)
		local command = { script_host.shown(script_host.root .. "/bin/luajit" .. (is_windows and ".exe" or "")) }
		for _, argument in ipairs(arguments) do command[#command + 1] = argument end
		return command
	end
	-- start.lua finds its folder by the "/" before its name, on Windows, too.
	function script_host.checking(arguments) return script_host.luajit({ (script_host.shown(script_host.root):gsub("\\", is_windows and "/" or "%0")) .. "/lua/pdog/start.lua", "start=annotated_lua.run", unpack(arguments) }) end

	-- Files ------------------------------------------------------------------------------------------

	function script_host.read(file_path) return require_value(files.read_file(file_path)) end
	function script_host.write(file_path, text) require_value(files.replace_file(file_path, text, true)) end
	function script_host.append(file_path, text)
		local file = assert(io.open(script_host.shown(file_path), "ab"))
		assert(file:write(text))
		assert(file:close())
	end
	function script_host.make_dirs(folder_path)
		if files.find_file_type(folder_path) == "dir" then return end
		local parent_path = path.dirname(folder_path)
		if parent_path ~= folder_path then script_host.make_dirs(parent_path) end
		local is_created, error_message = (files.make_unsynced_dir or files.make_dir)(folder_path)
		if not is_created and files.find_file_type(folder_path) ~= "dir" then fail(error_message) end
	end
	function script_host.names(folder, pattern)
		local names = {}
		for _, entry in ipairs(require_value(files.list(folder))) do
			if not pattern or entry.name:find(pattern) then names[#names + 1] = entry.name end
		end
		return names
	end
	function script_host.remove_all(removed_path)
		if not files.is_link(removed_path) then
			local file_type = files.find_file_type(removed_path)
			if not file_type then return end
			if file_type == "dir" then
				for _, name in ipairs(script_host.names(removed_path)) do script_host.remove_all(path.join(removed_path, name)) end
				require_value(files.remove_dir(removed_path))
				return
			end
		end
		require_value(files.remove(removed_path))
	end
	function script_host.copy(source_path, destination_path)
		if files.is_link(source_path) then
			require_value((files.make_unsynced_link or files.make_link)(require_value(files.read_link(source_path)), destination_path))
		elseif files.find_file_type(source_path) == "dir" then
			script_host.make_dirs(destination_path)
			for _, name in ipairs(script_host.names(source_path)) do script_host.copy(path.join(source_path, name), path.join(destination_path, name)) end
		else
			script_host.write(destination_path, script_host.read(source_path))
			local status = not is_windows and files.status(source_path)
			if status and math.floor(status.rights / 64) % 2 == 1 then require_value(files.set_rights(destination_path, 493)) end -- 0755
		end
	end
	function script_host.sha256(file_path)
		local file, digest = require_value(files.open(file_path)), hash.sha256_in_pieces()
		while true do
			local bytes = require_value(file:read(1048576))
			if bytes == "" then break end
			digest.add(bytes)
		end
		file:close()
		return hash.hex(digest.finish())
	end

	-- Programs ---------------------------------------------------------------------------------------

	local TIMEOUT_EXIT_CODE, NOT_FOUND_EXIT_CODE = 124, 127
	-- start(words, how) -> look(may_wait) -> its code once it has ended, and the text; or MISSING
	local start_process, wait_ms
	if is_windows then
		ffi.cdef("int _putenv(const char *);")
		local event_loop = modules.require("windows.event_loop")(c, function(message) io.stderr:write(message, "\n") end)
		local start_program = modules.require("windows.starting")(c, memory, event_loop).program
		function wait_ms(ms) event_loop.wait(ms) end
		function script_host.find(name)
			if name:find("[/\\]") then return files.path_from_native_path(name) end
			if not name:lower():find("%.exe$") then name = name .. ".exe" end
			for folder in (os.getenv("PATH") or ""):gmatch("[^;]+") do
				local program_path = files.path_from_native_path(folder .. "\\" .. name)
				if program_path and files.find_file_type(program_path) == "file" then return program_path end
			end
		end
		function start_process(command, options)
			local program_path = script_host.find(command[1])
			if not program_path then
				if options.said ~= "nothing" then io.stderr:write("there is no ", command[1], "\n") end
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			-- What is started takes this process' environment.
			local previous_values = {}
			for name, value in pairs(options.set or {}) do
				previous_values[name] = os.getenv(name) or ""
				ffi.C._putenv(name .. "=" .. (value or ""))
			end
			local process, error_message = start_program({ path = program_path, words = { unpack(command, 2) }, directory = options.at or require_value(files.cwd()), most_bytes = options.most_bytes, pipes = c.WIN_USUAL_PIPES })
			for name, value in pairs(previous_values) do ffi.C._putenv(name .. "=" .. value) end
			if not process then
				io.stderr:write(error_message, "\n")
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			local deadline_ms = options.seconds and c.win_now_ms() + options.seconds * 1000
			local remaining_input, output_parts, is_timed_out = options.input or "", {}, false
			local function write_input()
				if remaining_input ~= "" then
					local written_byte_count = process.to:write(remaining_input)
					-- It reads no more, which is no failure.
					remaining_input = written_byte_count and remaining_input:sub(written_byte_count + 1) or ""
				end
				if remaining_input == "" then process.to:close() else process.to:watch(write_input, "write") end
			end
			local open_pipe_count = 2
			-- C's library there ends lines with "\r\n" in what a program prints, and would do it once more in what this one does.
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
			local output_file = type(output) == "table" and assert(io.open(script_host.shown(output[1]), "wb"))
			forward_output(process.from, output, output == "error" and io.stderr or output_file or io.stdout)
			-- These are two pipes there, so with "output" the order between the two isn't always the one in which they were written.
			local stderr_file = type(options.said) == "table" and assert(io.open(script_host.shown(options.said[1]), "wb"))
			if options.said == "output" then forward_output(process.said, output, output == "error" and io.stderr or output_file or io.stdout) else forward_output(process.said, options.said, stderr_file or io.stderr) end
			write_input()
			return function(is_blocking)
				repeat
					local exit_code = c.win_program_result(process.own)
					if deadline_ms and exit_code < 0 and c.win_now_ms() >= deadline_ms then
						is_timed_out, deadline_ms = true, nil
						c.win_end(process.own)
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
		local termination_signals = modules.require("linux.termination_signals")(c)
		ffi.cdef("int execve(const char *path, char *const *words, char *const *environment); int dup2(int from, int to); int fcntl(int fd, int what, ...); int close(int fd); int open(const char *path, int how, ...);")
		-- Nothing is ever written to it.
		local silent_pipe = assert(c.pipe2(c.O_CLOEXEC))
		local poll_descriptors = c.new.pollfd(1)
		poll_descriptors:set_fd(0, silent_pipe)
		poll_descriptors:set_events(0, c.POLLIN)
		function wait_ms(ms) c.poll(poll_descriptors, ms) end
		function script_host.find(name)
			if name:find("/", 1, true) then return name end
			for folder in (os.getenv("PATH") or ""):gmatch("[^:]+") do
				local program_path = folder .. "/" .. name
				if files.find_file_type(program_path) == "file" and c.access(program_path, c.X_OK) then return program_path end
			end
		end
		local function list_environment(changes)
			local entries = {}
			for entry in script_host.read("/proc/self/environ"):gmatch("[^%z]+") do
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
		function script_host.replace(command, options)
			local program_path = script_host.find(command[1]) or fail("there is no " .. command[1])
			io.stdout:flush()
			local environment_entries = list_environment(options and options.set)
			local argument_array, argument_pointers = c_string_array(command)
			local environment_array, environment_pointers = c_string_array(environment_entries)
			ffi.C.execve(program_path, argument_array, environment_array)
			fail("cannot start " .. program_path .. (argument_pointers and environment_pointers and ""))
		end
		function script_host.limit_memory(bytes)
			local memory_limit = c.new.rlimit(1)
			memory_limit:set_rlim_cur(0, bytes)
			memory_limit:set_rlim_max(0, bytes)
			require_value(c.setrlimit(c.RLIMIT_AS, memory_limit), "cannot limit the memory")
		end
		function start_process(command, options)
			local program_path = script_host.find(command[1])
			if not program_path then
				if options.said ~= "nothing" then io.stderr:write("there is no ", command[1], "\n") end
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			io.stdout:flush()
			-- The files that it's given. As a shell does it, this process' own 0 to 2 lead to them while it's started: the binding hands no descriptor to a program twice, as
			-- "output" needs it, nor this process' own. Each is a file that is made here, or one of these three.
			local child_files, saved_descriptors, captured_output, null_descriptor = {}, {}, nil, nil
			local function redirect(target_descriptor, source_descriptor)
				saved_descriptors[target_descriptor] = saved_descriptors[target_descriptor] or ffi.C.fcntl(target_descriptor, c.F_DUPFD_CLOEXEC, ffi.new("int", 3))
				assert(ffi.C.dup2(source_descriptor, target_descriptor) == target_descriptor, "cannot lead a descriptor elsewhere")
			end
			-- The standard error may lead elsewhere by then.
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
					file = require_value(files.in_memory("output", ""))
					captured_output = file
				else
					if files.find_file_type(output_target[1]) then require_value(files.remove(output_target[1])) end
					file = require_value(files.create(output_target[1]))
					require_value(files.set_rights(output_target[1], 420)) -- 0644
					child_files[#child_files + 1] = file
				end
				return file.fd:get_number()
			end
			if options.input then
				child_files[1] = require_value(files.in_memory("input", options.input))
				require_value(child_files[1]:seek(0))
			end
			local stdout_descriptor = options.output and open_output_target(options.output) or c.STDOUT_FILENO
			local stderr_descriptor = options.said and (options.said == "output" and stdout_descriptor or open_output_target(options.said))
			local environment_entries = list_environment(options.set)
			if options.input then redirect(0, child_files[1].fd:get_number()) end
			if options.output then redirect(1, stdout_descriptor) end
			if stderr_descriptor then redirect(2, stderr_descriptor) end
			local _, file_actions = c.posix_spawn_file_actions_init()
			if options.at then assert(c.posix_spawn_file_actions_addchdir_np(file_actions, options.at)) end
			local process_id, errno = termination_signals.spawn(program_path, file_actions, nil, command, environment_entries)
			restore_descriptors()
			c.posix_spawn_file_actions_destroy(file_actions)
			for _, file in ipairs(child_files) do file:close() end
			if null_descriptor then ffi.C.close(null_descriptor) end
			if not process_id then
				if errno == c.EAGAIN then fail("asked to end") end
				io.stderr:write("cannot start ", program_path, ": ", c.strerror(errno), "\n")
				return function() return NOT_FOUND_EXIT_CODE, "" end
			end
			local deadline_ms, is_timed_out = options.seconds and script_host.now_ms() + options.seconds * 1000, false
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

	function script_host.run(command, options) return start_process(command, options or {})(true) end
	function script_host.leave(command, options) start_process(command, options or {}) end
	function script_host.must(command, options)
		local exit_code, output_text = script_host.run(command, options)
		if exit_code ~= 0 then fail(command[1] .. " ended with " .. exit_code) end
		return output_text
	end
	function script_host.each(jobs, max_concurrent_jobs, on_job_ended)
		local running_jobs, next_job_index, all_succeeded, is_starting_jobs = {}, 1, true, true
		while true do
			while is_starting_jobs and #running_jobs < max_concurrent_jobs and jobs[next_job_index] do
				local job = jobs[next_job_index]
				local is_ok, poll_process = pcall(start_process, job.words, job.how or {})
				if not is_ok then
					-- What it writes to may be removed after this.
					for _, running_job in ipairs(running_jobs) do running_job.look(true) end
					error(poll_process, 0)
				end
				running_jobs[#running_jobs + 1] = { job = job, poll_process = poll_process }
				next_job_index = next_job_index + 1
			end
			if #running_jobs == 0 then return all_succeeded end
			local has_ended = false
			for index = #running_jobs, 1, -1 do
				local running_job = running_jobs[index]
				local exit_code, output_text = running_job.look(false)
				if exit_code then
					table.remove(running_jobs, index)
					has_ended, all_succeeded = true, all_succeeded and exit_code == 0
					if on_job_ended and on_job_ended(running_job.job, exit_code, output_text) == false then is_starting_jobs = false end
				end
			end
			if not has_ended then wait_ms(5) end
		end
	end

	function script_host.processors()
		if is_windows then return tonumber(os.getenv("NUMBER_OF_PROCESSORS")) or 1 end
		local count = 0
		for processor_range in script_host.read("/proc/self/status"):match("\nCpus_allowed_list:%s*([^\n]*)"):gmatch("[^,]+") do
			local first_processor, last_processor = processor_range:match("^(%d+)%-(%d+)$")
			count = count + (first_processor and last_processor - first_processor + 1 or 1)
		end
		return count
	end

	function script_host.lock_of_user(name, max_lock_count)
		if is_windows then return end
		local lock_descriptors = {}
		for index = 1, max_lock_count do
			local lock_path = ("/tmp/%s-%d-%d"):format(name, c.getuid(), index)
			local lock_file = files.create(lock_path)
			if lock_file then lock_file:close() end
			-- Without O_CLOEXEC: what is started has it, too, so it's locked as long as any of that runs.
			lock_descriptors[index] = assert(c.open(lock_path, c.O_RDONLY), "cannot open " .. lock_path)
		end
		for _, lock_descriptor in ipairs(lock_descriptors) do if c.flock(lock_descriptor, c.LOCK_EX + c.LOCK_NB) then return end end
		c.flock(lock_descriptors[1], c.LOCK_EX)
	end

	-- The rest ---------------------------------------------------------------------------------------

	function script_host.fresh(parent_folder)
		parent_folder = parent_folder or require_value(files.path_from_native_path(is_windows and os.getenv("TEMP") or script_host.get("TMPDIR") or "/tmp"))
		local folder = parent_folder .. "/pdog." .. hash.hex(system_files.random(8))
		require_value(files.make_private(folder))
		return folder
	end
	local depth = 0
	function script_host.temporary(body, parent_folder)
		local termination_signals = not is_windows and modules.require("linux.termination_signals")(c)
		if termination_signals and depth == 0 then termination_signals.hold(true) end
		local folder = script_host.fresh(parent_folder)
		depth = depth + 1
		local pcall_results = { pcall(body, folder) }
		local is_removed, error_message = pcall(script_host.remove_all, folder)
		depth = depth - 1
		-- Ends this process here if it was asked to.
		if termination_signals and depth == 0 then termination_signals.hold(false) end
		if not pcall_results[1] then error(pcall_results[2], 0) end
		if not is_removed then error(error_message, 0) end
		return unpack(pcall_results, 2, table.maxn(pcall_results))
	end

	function script_host.main(name, body)
		local is_ok, exit_code_or_error = xpcall(body, function(error_value)
			return getmetatable(error_value) == ScriptError and error_value or debug.traceback(tostring(error_value), 2)
		end)
		if not is_ok then io.stderr:write(name, ": ", tostring(exit_code_or_error), "\n") end
		os.exit(is_ok and (exit_code_or_error or 0) or 1)
	end
	return script_host
end
