-- Runs programs, on Windows. Nothing here waits: what a program writes and how it ends is told while the program waits for something.
--
--   commands(opts) -> commands.process_runner's Commands; opts: { c, memory, turns, files, random, notes, now_ms, environment, is_shut_in, log }: as windows.system has them.
--     environment: "NAME=value", what every program gets; without SystemRoot, most don't start. is_shut_in: whether each runs in an AppContainer of its own, which gets at nothing but the
--     places that it's given and the network, if it may. What it can use is noted in the access lists of these files while it runs, and in `notes`, a folder where windows.system finds it after a crash. What Windows can't shut in isn't run
-- A program and all that it starts are in a job object, so they end together.
local hash = require("web.hash")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local path = require("path")
local path_capability_issuers = require("commands.path_capabilities")
local process_runner = require("commands.process_runner")
local process_starters = require("windows.starting")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")
local argument_list = require("commands.argument_list")

--: local Call = argument_list.Call
--: local PathCapability = path_capability_issuers.PathCapability
--: local StartErrorCode = process_runner.StartErrorCode
--: local RunOptions = process_runner.RunOptions
--: local ProcessFileChange = process_runner.ProcessFileChange
--: local FileChanges = process_runner.FileChanges
--: local ProcessResult = process_runner.ProcessResult
--: local ProcessListener = process_runner.ProcessListener
--: ProgramOpenerDependencies = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, files = on_disk.Files, random_bytes = Function({ Number }, { String }), container_records_path = String, now_ms = Function({}, { Number }), environment = List(String), is_sandboxed = Boolean, log = Function({ String }, {}) }
--: FileFingerprint = { size = Number, mtime = Number, mtime_nsec = Number }
--: FolderSnapshot = { files = Map(String, FileFingerprint), is_complete = Boolean }

local READ_CHUNK_BYTES, MAX_BYTES_PER_TURN = 65536, 1048576
local POLL_INTERVAL_MS = 10
-- How long it has to end by itself after stop, and how long its pipes may stay open after it ended.
local STOP_GRACE_MS, PIPE_GRACE_MS = 3000, 500
local MAX_SNAPSHOT_FILES = 5000

-- winerror.h
local ERROR_CODE_BY_WIN32_ERROR = { [2] = "missing", [3] = "missing", [5] = "not_allowed", [8] = "not_now", [14] = "not_now", [32] = "not_now", [1260] = "not_allowed", [1455] = "not_now" }
--: is(ERROR_CODE_BY_WIN32_ERROR, Map(Number, StartErrorCode))
local function get_start_error_code(win32_error)
	--: is(win32_error, Optional(Number))
	--: returns(StartErrorCode)
	return ERROR_CODE_BY_WIN32_ERROR[math.abs(win32_error or 0)] or "wrong"
end

return function(dependencies)
	--: is(dependencies, ProgramOpenerDependencies)
	local c, event_loop, files = dependencies.c, dependencies.event_loop, dependencies.files
	local capability_issuer, start_process = path_capability_issuers(), process_starters(c, dependencies.memory, event_loop).start_process
	local text_reader = buffer_strings(c, dependencies.memory)
	local error_message_from_code = text_reader.error_message_from_code

	-- What is there now, in the places that a program may write to.
	local function take_snapshot(path_capabilities)
		--: is(path_capabilities, List(PathCapability))
		--: returns(FolderSnapshot)
		local fingerprint_by_path = {} --: is(fingerprint_by_path, Map(String, FileFingerprint))
		local count, is_whole = 0, true
		local function visit(file_path)
			--: is(file_path, String)
			--: returns()
			local status = files.status(file_path)
			if not status then return end
			count = count + 1
			if count > MAX_SNAPSHOT_FILES then
				is_whole = false
				return
			end
			if status.file_type == "dir" then
				for _, entry in ipairs(files.list(file_path) or {}) do
					if count <= MAX_SNAPSHOT_FILES then visit(path.join(file_path, entry.name)) end
				end
			else fingerprint_by_path[file_path] = { size = status.size, mtime = status.mtime, mtime_nsec = status.mtime_nsec } end
		end
		for _, path_capability in ipairs(path_capabilities) do visit(path_capability.path) end
		return { files = fingerprint_by_path, is_complete = is_whole }
	end
	local function compare_snapshots(before, after)
		--: is(before, FolderSnapshot); is(after, FolderSnapshot)
		--: returns(FileChanges)
		local changed_files = {} --: is(changed_files, List(ProcessFileChange))
		for file_path, fingerprint in pairs(after.files) do
			local previous_fingerprint = before.files[file_path]
			if not previous_fingerprint then changed_files[#changed_files + 1] = { path = file_path, change_type = "new" }
			elseif previous_fingerprint.size ~= fingerprint.size or previous_fingerprint.mtime ~= fingerprint.mtime or previous_fingerprint.mtime_nsec ~= fingerprint.mtime_nsec then changed_files[#changed_files + 1] = { path = file_path, change_type = "changed" } end
		end
		for file_path in pairs(before.files) do
			if not after.files[file_path] then changed_files[#changed_files + 1] = { path = file_path, change_type = "gone" } end
		end
		table.sort(changed_files, function(change, other_change) return change.path < other_change.path end)
		return { changed_files = changed_files, is_complete = before.is_complete and after.is_complete }
	end

	local function create_container(program_path, path_capabilities, has_network)
		--: is(program_path, String); is(path_capabilities, List(PathCapability)); is(has_network, Boolean)
		--: returns(Optional(win.win_container), Optional(String), Optional(StartErrorCode))
		local container, win32_error = c.win_shut("pdog." .. hash.hex_from_bytes(dependencies.random_bytes(16)), has_network and 1 or 0, dependencies.container_records_path)
		if not container then return nil, "it can't be shut in: " .. error_message_from_code(win32_error), get_start_error_code(win32_error) end
		-- What comes with it is usually beside it.
		local allowed_paths, access_modes = { path.dirname(program_path) }, { "read" } --: is(access_modes, List(String))
		for _, path_capability in ipairs(path_capabilities) do allowed_paths[#allowed_paths + 1], access_modes[#access_modes + 1] = path_capability.root_path, path_capability.access end
		for index, allowed_path in ipairs(allowed_paths) do
			local has_succeeded, access_error = c.win_let_at(container, allowed_path, access_modes[index] == "write" and 1 or 0)
			-- Programs of Windows itself can be read by every container, and nobody but Windows may change that.
			if not has_succeeded and index > 1 then
				c.win_unshut(container)
				return nil, "it can't be given " .. allowed_path .. ": " .. error_message_from_code(access_error), get_start_error_code(access_error)
			end
		end
		return container, nil, nil
	end

	local RunningProcess = {}
	RunningProcess.__index = RunningProcess
	local function flush_input(self)
		--: is(self, RunningProcess)
		--: returns()
		local input = self.started_process.input
		while #self.input_queue > 0 do
			local first_chunk = self.input_queue[1] or ""
			local byte_count = input:write(first_chunk)
			if byte_count == 0 then return input:watch(function() flush_input(self) end, "write") end
			if byte_count then
				self.buffered_byte_count = self.buffered_byte_count - byte_count
				if byte_count == #first_chunk then table.remove(self.input_queue, 1) else self.input_queue[1] = first_chunk:sub(byte_count + 1) end
			else
				-- It doesn't read any more, which is no failure.
				self.input_queue, self.buffered_byte_count, self.is_input_done = {}, 0, true
			end
		end
		input:watch(nil)
		-- What was given to the pipe still arrives.
		if self.is_input_done then input:close() end
	end
	function RunningProcess:write(bytes)
		--: is(bytes, String)
		--: returns()
		if self.is_input_done or bytes == "" then return end
		self.input_queue[#self.input_queue + 1] = bytes
		self.buffered_byte_count = self.buffered_byte_count + #bytes
		flush_input(self)
	end
	function RunningProcess:finish_input()
		if self.is_input_done then return end
		self.is_input_done = true
		flush_input(self)
	end
	function RunningProcess:get_buffered_byte_count() return self.buffered_byte_count end

	-- Takes what a pipe has. told: nil if nobody wants it, but it has to be taken, or the program stands still.
	local function read_output(self, output_index)
		--: is(self, RunningProcess); is(output_index, Number)
		--: returns()
		local output = output_index == 1 and self.started_process.output or self.started_process.stderr
		local callback, byte_count = self.output_callbacks[output_index], 0
		while byte_count < MAX_BYTES_PER_TURN and not self.is_reading_paused do
			local chunk = output:read(READ_CHUNK_BYTES)
			if not chunk then
				output:close()
				self.open_outputs[output_index] = nil
				return self.update()
			end
			if chunk == "" then return end
			byte_count = byte_count + #chunk
			if callback then callback(chunk) end
		end
	end
	local function update_output_watches(self)
		--: is(self, RunningProcess)
		--: returns()
		for output_index in pairs(self.open_outputs) do
			local output = output_index == 1 and self.started_process.output or self.started_process.stderr
			output:watch(not self.is_reading_paused and function() read_output(self, output_index) end or nil, "read")
		end
	end
	function RunningProcess:pause_reading()
		self.is_reading_paused = true
		update_output_watches(self)
	end
	function RunningProcess:resume_reading()
		if not self.is_reading_paused then return end
		self.is_reading_paused = false
		update_output_watches(self)
	end
	function RunningProcess:stop()
		if self.has_reported_exit or self.kill_at_ms then return end
		-- Only what has a window can be asked to end.
		self.kill_at_ms = dependencies.now_ms() + (c.win_ask_to_end(self.started_process.win_program) ~= 0 and STOP_GRACE_MS or 0)
		self:resume_reading()
		self.update()
	end
	--: extends(RunningProcess, process_runner.RunningProcess)

	local Program = {}
	Program.__index = Program
	function Program:run(call, options, listener)
		--: is(call, Call); is(options, RunOptions); is(listener, ProcessListener)
		--: returns(Optional(RunningProcess), Optional(String), Optional(StartErrorCode))
		if call.program ~= self.name then return nil, "this is " .. self.name .. ", and the call is for " .. call.program, "wrong" end
		local writable_capabilities, path_capabilities = {}, { options.process_working_directory } --: is(writable_capabilities, List(PathCapability)); is(path_capabilities, List(PathCapability))
		for _, path_capability in ipairs(call.path_capabilities) do path_capabilities[#path_capabilities + 1] = path_capability end
		for _, path_capability in ipairs(path_capabilities) do
			if not capability_issuer.is_issued_capability(path_capability) then return nil, "nobody gave " .. path_capability.path, "not_allowed" end
			if path_capability.access == "write" then writable_capabilities[#writable_capabilities + 1] = path_capability end
		end
		local container = nil --: is(container, Optional(win.win_container))
		if dependencies.is_sandboxed then
			local new_container, error_message, start_error_code = create_container(self.path, path_capabilities, options.allows_network == true)
			if not new_container then return nil, error_message, start_error_code end
			container = new_container
		end
		local environment = {} --: is(environment, List(String))
		for _, entry in ipairs(dependencies.environment) do environment[#environment + 1] = entry end
		for _, entry in ipairs(options.environment or {}) do environment[#environment + 1] = entry end
		-- Without it, Windows doesn't start what is in a container (ERROR_ENVVAR_NOT_FOUND). The program gets the path of a folder that only its container has.
		if container then
			local local_data_path = text_reader.read_text(function(buffer) return c.win_about(c.WIN_LOCAL_DATA, buffer) end)
			environment[#environment + 1] = "LOCALAPPDATA=" .. files.native_path_from_path(local_data_path or "/C:/")
		end
		local resource_limits, snapshot_before, started_at_ms = options.resource_limits, options.records_file_changes and take_snapshot(writable_capabilities) or nil, dependencies.now_ms()
		local program, error_message, win32_error = start_process({ program_path = self.path, arguments = call.arguments, working_directory_path = options.process_working_directory.path, environment = environment, container = container,
			max_memory_bytes = resource_limits and resource_limits.max_memory_bytes, pipe_mode = options.uses_separate_pipes and c.WIN_PIPES_3_AND_4 or c.WIN_USUAL_PIPES })
		if not program then
			if container then c.win_unshut(container) end
			return nil, error_message, get_start_error_code(win32_error)
		end
		local run = setmetatable({ started_process = program, open_outputs = { true, true }, output_callbacks = {}, input_queue = {}, buffered_byte_count = 0, is_input_done = false, is_reading_paused = false, has_reported_exit = false, has_exceeded_time_limit = false, kill_at_ms = nil,
			update = function() end }, RunningProcess)
		--: is(run.open_outputs, Map(Number, Boolean)); is(run.output_callbacks, Map(Number, Function({ String }, {}))); is(run.input_queue, List(String)); is(run.kill_at_ms, Optional(Number))
		if listener.on_output then run.output_callbacks[1] = listener.on_output end
		if listener.on_stderr then run.output_callbacks[2] = listener.on_stderr end
		local process_result, ended_at_ms, stop_watching = nil, 0, function() end --: is(process_result, Optional(ProcessResult))
		function run.update()
			if run.has_reported_exit then return end
			local now_ms = dependencies.now_ms()
			if not process_result then
				local exit_code = c.win_program_result(program.win_program)
				if exit_code < 0 then
					local max_duration_seconds = resource_limits and resource_limits.max_duration_seconds
					if max_duration_seconds and not run.kill_at_ms and now_ms - started_at_ms >= max_duration_seconds * 1000 then
						run.has_exceeded_time_limit = true
						return run:stop()
					end
					if run.kill_at_ms and now_ms >= run.kill_at_ms then c.win_end(program.win_program) end
					local next_update_at_ms = run.kill_at_ms and now_ms + POLL_INTERVAL_MS or max_duration_seconds and started_at_ms + max_duration_seconds * 1000 or nil
					return event_loop.schedule(run.update, next_update_at_ms)
				end
				ended_at_ms = now_ms
				process_result = { process_exit_code = exit_code, termination_signal = nil, was_stopped = run.kill_at_ms ~= nil and not run.has_exceeded_time_limit, has_exceeded_time_limit = run.has_exceeded_time_limit, duration_ms = now_ms - started_at_ms, file_changes = nil }
			end
			-- The last it wrote may still be in the pipes.
			if next(run.open_outputs) and (run.is_reading_paused or now_ms - ended_at_ms < PIPE_GRACE_MS) then return event_loop.schedule(run.update, now_ms + POLL_INTERVAL_MS) end
			run.has_reported_exit = true
			event_loop.schedule(run.update, nil)
			stop_watching()
			run.open_outputs, run.input_queue, run.buffered_byte_count = {}, {}, 0
			run.is_input_done = true
			program.close()
			if container then c.win_unshut(container) end
			local reported_result = process_result
			if snapshot_before and reported_result then reported_result.file_changes = compare_snapshots(snapshot_before, take_snapshot(writable_capabilities)) end
			if reported_result then listener.on_exit(reported_result) end
		end
		stop_watching = event_loop.watch(function() return process_result == nil and c.win_program_result(program.win_program) >= 0 end, run.update)
		update_output_watches(run)
		if not options.accepts_input then run:finish_input() end
		run.update()
		return run, nil, nil
	end
	--: extends(Program, process_runner.Program)

	-- The name of a program can go without its ending, as people write it.
	local function open_program(requested_path)
		--: is(requested_path, String)
		--: returns(Optional(process_runner.Program), Optional(String), Optional(StartErrorCode))
		if not path.is_absolute(requested_path) then return nil, "a program needs an absolute path", "wrong" end
		-- What has no ending could be a script for another system beside it.
		local program_path = files.find_file_type(requested_path .. ".exe") == "file" and requested_path .. ".exe" or files.find_file_type(requested_path) == "file" and requested_path or nil
		if not program_path then return nil, requested_path .. " isn't there", "missing" end
		return setmetatable({ path = program_path, name = requested_path:match("[^/]*$") or requested_path, is_sandboxed = dependencies.is_sandboxed }, Program), nil, nil
	end
	return { create_path_capability = capability_issuer.issue_capability, open = open_program }
end
