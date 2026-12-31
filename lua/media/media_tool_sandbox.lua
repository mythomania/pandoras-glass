-- Runs command-line programs such as FFmpeg on temporary files. Input files can come from anybody, so a program only runs in a sandbox
-- (linux.commands) without network access, and can only read the files that it is given. Programs without a sandbox aren't started.
local process_runner = require("commands.process_runner")
local files = require("files.file")
local folders = require("folders.folder")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local argument_list = require("commands.argument_list")

local M = {}

-- How much of the input can wait for the program. BUFFER_CHECK_INTERVAL_MS: how often this is checked.
local MAX_BUFFERED_BYTES, BUFFER_CHECK_INTERVAL_MS = 2 ^ 24, 5
-- Folders of other programs, or of an earlier run that crashed, can have the same names.
local MAX_NAME_ATTEMPTS = 1000
-- Changing an image of 16384 x 16384 px with 16 bits per channel needs twice its 2 GB.
M.MAX_MEMORY_BYTES, M.MAX_DURATION_SECONDS = 4 * 2 ^ 30, 600

-- path_capability, folder: the same folder, only for such temporary files. Several sandboxes can share it.
--: ToolSandboxOptions = { event_loop = results.EventLoop, program = process_runner.Program, path_capability = path_capabilities.PathCapability, folder = folders.Folder, environment = List(String) }
--: ToolSandbox = { event_loop = results.EventLoop, program = process_runner.Program, path_capability = path_capabilities.PathCapability, folder = folders.Folder, environment = List(String), max_duration_seconds = Number, temporary_folder_count = Number }
--: ToolInput = { file_extension = String, content = String }
-- output: the standard output.
--: ToolOutput = { output = String, error_output = String }
-- folder, path_capability: a temporary folder, which is the working directory of the program, so file names are sufficient as arguments.
-- input_names: the names of the input files, in their order.
-- create_file_name(file_extension): returns an unused name for a file that the program will write.
-- add_file(name, content, on_success)
-- run_tool(call, input, on_success): on_success(output, error_output) is called if the program succeeds. Otherwise the session ends with
-- its error. input: for the standard input, or nil.
-- run_tool_with_streamed_input(call, request_chunk, on_success): for input that doesn't fit in memory. request_chunk(provide_chunk) is
-- called whenever the program has read most of the input so far. Call provide_chunk(bytes) with the next chunk, at any later time, or
-- provide_chunk(nil) after the last one. The program can succeed before it has read everything.
-- find_file(name, on_success): gets a file that the program has written.
-- finish(result): ends the session with this result.
--: function ToolSession(T) return { folder = folders.Folder, path_capability = path_capabilities.PathCapability, operation_sequence = results.OperationSequence, input_names = List(String), create_file_name = Function({ String }, { String }), add_file = Function({ String, String, Function({}, {}) }, {}), run_tool = Function({ argument_list.Call, Optional(String), Function({ String, String }, {}) }, {}), run_tool_with_streamed_input = Function({ argument_list.Call, Function({ Function({ Optional(String) }, {}) }, {}), Function({ String, String }, {}) }, {}), find_file = Function({ String, Function({ files.File }, {}) }, {}), finish = results.ResultCallback(T) } end

function M.create_tool_sandbox(options)
	--: is(options, ToolSandboxOptions)
	--: returns(ToolSandbox)
	return { event_loop = options.event_loop, program = options.program, path_capability = options.path_capability, folder = options.folder, environment = options.environment, max_duration_seconds = M.MAX_DURATION_SECONDS, temporary_folder_count = 0 }
end

-- Returns the same sandbox for operations that can take longer than MAX_DURATION_SECONDS.
function M.extend_time_limit(tool_sandbox, max_duration_seconds)
	--: is(tool_sandbox, ToolSandbox)
	--: is(max_duration_seconds, Number)
	--: returns(ToolSandbox)
	return { event_loop = tool_sandbox.event_loop, program = tool_sandbox.program, path_capability = tool_sandbox.path_capability, folder = tool_sandbox.folder, environment = tool_sandbox.environment, max_duration_seconds = math.max(M.MAX_DURATION_SECONDS, max_duration_seconds), temporary_folder_count = 0 }
end

-- Starts the program, and reports how it ended. max_duration_seconds: nil if the caller that writes the input limits the time.
local function start_program(tool_sandbox, path_capability, tool_call, has_input, max_duration_seconds, callback)
	--: is(tool_sandbox, ToolSandbox)
	--: is(path_capability, path_capabilities.PathCapability)
	--: is(tool_call, argument_list.Call)
	--: is(has_input, Boolean)
	--: is(max_duration_seconds, Optional(Number))
	--: is(callback, results.ResultCallback(ToolOutput))
	--: returns(Optional(process_runner.RunningProcess))
	local program, output_parts, error_output_parts = tool_sandbox.program, {}, {}
	--: is(output_parts, List(String))
	--: is(error_output_parts, List(String))
	local function fail_later(error_result)
		--: is(error_result, results.ErrorResult)
		--: returns(Optional(process_runner.RunningProcess))
		tool_sandbox.event_loop.schedule(function() callback(error_result) end, tool_sandbox.event_loop.now_ms())
		return nil
	end
	if not program.is_sandboxed then return fail_later(results.failed(program.name .. " isn't shut in, and it's given what may come from strangers")) end
	local running_program, error_message, failure_kind = program:run(tool_call, { process_working_directory = path_capability, environment = tool_sandbox.environment, accepts_input = has_input, allows_network = false, records_file_changes = nil, resource_limits = { max_memory_bytes = M.MAX_MEMORY_BYTES, max_duration_seconds = max_duration_seconds } }, {
		on_output = function(bytes) output_parts[#output_parts + 1] = bytes end, on_stderr = function(bytes) error_output_parts[#error_output_parts + 1] = bytes end, on_exit = function(exit)
			local error_text = table.concat(error_output_parts):gsub("%s+$", "")
			local tool_output = { output = table.concat(output_parts), error_output = table.concat(error_output_parts) } --: is(tool_output, ToolOutput)
			if exit.process_exit_code == 0 then return callback(results.success(tool_output)) end
			if exit.has_exceeded_time_limit then return callback(results.failed(("%s took longer than %.0f s"):format(program.name, max_duration_seconds or 0))) end
			if exit.was_stopped then return callback({ discriminator = "stopped" }) end
			if error_text ~= "" then return callback(results.failed(error_text)) end
			callback(results.failed(program.name .. " ended before it was done"))
		end })
	if running_program then return running_program end
	local reason = error_message or "it can't be started"
	return fail_later(failure_kind == "not_now" and { discriminator = "not now", error_message = reason, retry_after_ms = nil } or results.failed(reason))
end

-- Some programs handle the signal and exit with a status of their own, such as FFmpeg with 255. All output is deleted, so the outcome isn't
-- uncertain.
local function canceled_if_requested(operation_sequence, result)
	--: is(operation_sequence, results.OperationSequence)
	--: is(result, results.Result(T))
	--: returns(results.Result(T))
	if result.discriminator ~= "done" and operation_sequence.is_canceled() then return { discriminator = "stopped" } end
	return result
end

-- Runs the program in a folder that exists already.
function M.run_tool(tool_sandbox, path_capability, tool_call, callback)
	--: is(tool_sandbox, ToolSandbox)
	--: is(path_capability, path_capabilities.PathCapability)
	--: is(tool_call, argument_list.Call)
	--: is(callback, results.ResultCallback(ToolOutput))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	local running_program = start_program(tool_sandbox, path_capability, tool_call, false, tool_sandbox.max_duration_seconds, function(result) callback(canceled_if_requested(operation_sequence, result)) end)
	if running_program then
		local started_program = running_program
		operation_sequence.set_current_operation({ cancel = function() started_program:stop() end })
	end
	return operation_sequence.operation
end

-- Creates a folder, writes the inputs there and calls start(session). The operation completes when the folder has been removed.
function M.run_in_temporary_folder(tool_sandbox, inputs, start, callback)
	--: is(tool_sandbox, ToolSandbox)
	--: is(inputs, List(ToolInput))
	--: is(start, Function({ ToolSession(T) }, {}))
	--: is(callback, results.ResultCallback(T))
	--: returns(results.Operation)
	local operation_sequence, input_names, file_count, attempt_count, is_finished = results.create_operation_sequence(), {}, 0, 0, false
	--: is(input_names, List(String))
	local function run_session(folder, path_capability)
		--: is(folder, folders.Subfolder)
		--: is(path_capability, path_capabilities.PathCapability)
		--: returns()
		local function create_file_name(file_extension)
			--: is(file_extension, String)
			--: returns(String)
			file_count = file_count + 1
			return ("%d.%s"):format(file_count, file_extension)
		end
		-- The cleanup can't be canceled, because it would leave files behind.
		local function finish(result)
			--: is(result, results.Result(T))
			if is_finished then return end
			is_finished = true
			folders.remove_with_contents(folder, function() callback(canceled_if_requested(operation_sequence, result)) end)
		end
		--: is(finish, results.ResultCallback(T))
		local function start_tool(tool_call, max_duration_seconds, has_input, on_success)
			--: is(tool_call, argument_list.Call)
			--: is(max_duration_seconds, Optional(Number))
			--: is(has_input, Boolean)
			--: is(on_success, Function({ String, String }, {}))
			--: returns(Optional(process_runner.RunningProcess))
			local running_program = start_program(tool_sandbox, path_capability, tool_call, has_input, max_duration_seconds, function(result)
				if result.discriminator ~= "done" then return finish(result) end
				on_success(result.value.output, result.value.error_output)
			end)
			if running_program then
				local started_program = running_program
				operation_sequence.set_current_operation({ cancel = function() started_program:stop() end })
			end
			return running_program
		end
		local function add_file(name, content, on_success)
			--: is(name, String)
			--: is(content, String)
			--: is(on_success, Function({}, {}))
			--: returns()
			local add_to_folder = folder.add_file
			if not add_to_folder then return finish(results.failed("nothing can be added there")) end
			operation_sequence.set_current_operation(add_to_folder({ name = name, content = content }, function(add_result)
				if add_result.discriminator ~= "done" then return finish(add_result) end
				on_success()
			end))
		end
		local session = { folder = folder, path_capability = path_capability, operation_sequence = operation_sequence, input_names = input_names, create_file_name = create_file_name, add_file = add_file, finish = finish, run_tool = function(tool_call, input, on_success)
			local running_program = start_tool(tool_call, tool_sandbox.max_duration_seconds, input ~= nil, on_success)
			if not running_program or not input then return end
			running_program:write(input)
			running_program:finish_input()
		end, run_tool_with_streamed_input = function(tool_call, request_chunk, on_success)
			local has_ended, event_loop = false, tool_sandbox.event_loop
			local new_program = start_tool(tool_call, nil, true, function(output_parts, error_output)
				has_ended = true
				on_success(output_parts, error_output)
			end)
			if not new_program then return end
			local running_program, last_buffered_bytes, last_progress_ms = new_program, 0, event_loop.now_ms()
			local function is_stuck()
				--: returns(Boolean)
				local buffered_bytes = running_program:get_buffered_byte_count()
				if buffered_bytes ~= last_buffered_bytes then last_buffered_bytes, last_progress_ms = buffered_bytes, event_loop.now_ms() end
				if event_loop.now_ms() - last_progress_ms < tool_sandbox.max_duration_seconds * 1000 then return false end
				has_ended = true
				running_program:stop()
				finish(results.failed(("%s stood still for %.0f s"):format(tool_sandbox.program.name, tool_sandbox.max_duration_seconds)))
				return true
			end
			local function watch_until_end()
				--: returns()
				if has_ended or is_finished or operation_sequence.is_canceled() or is_stuck() then return end
				event_loop.schedule(watch_until_end, event_loop.now_ms() + 1000)
			end
			local function write_next_chunk()
				--: returns()
				if has_ended or is_finished or operation_sequence.is_canceled() then return end
				if running_program:get_buffered_byte_count() > MAX_BUFFERED_BYTES then
					if is_stuck() then return end
					return event_loop.schedule(write_next_chunk, event_loop.now_ms() + BUFFER_CHECK_INTERVAL_MS)
				end
				local has_chunk = false
				request_chunk(function(bytes)
					if has_chunk or has_ended then return end
					has_chunk, last_progress_ms = true, event_loop.now_ms()
					if not bytes then
						running_program:finish_input()
						return watch_until_end()
					end
					running_program:write(bytes)
					event_loop.schedule(write_next_chunk, event_loop.now_ms())
				end)
			end
			write_next_chunk()
		end, find_file = function(name, on_success)
			operation_sequence.set_current_operation(folders.get_entry_by_name(folder, name, function(entry_result)
				if entry_result.discriminator ~= "done" then return finish(entry_result) end
				local entry = entry_result.value
				if entry.discriminator ~= "file" then return finish(results.failed("the program made something else than a file")) end
				on_success(entry.file)
			end))
		end } --: is(session, ToolSession(T))
		local function write_next_input()
			--: returns()
			if operation_sequence.is_canceled() then return finish({ discriminator = "stopped" }) end
			local input = inputs[#input_names + 1]
			if not input then return start(session) end
			local name = create_file_name(input.file_extension)
			add_file(name, input.content, function()
				input_names[#input_names + 1] = name
				write_next_input()
			end)
		end
		write_next_input()
	end
	local add_folder = tool_sandbox.folder.add_folder
	if not add_folder then return results.deliver_later(tool_sandbox.event_loop, callback, results.failed("nothing can be added there")) end
	local add = add_folder
	local function create_folder()
		--: returns()
		tool_sandbox.temporary_folder_count, attempt_count = tool_sandbox.temporary_folder_count + 1, attempt_count + 1
		local name = ("%d"):format(tool_sandbox.temporary_folder_count)
		operation_sequence.set_current_operation(add(name, function(add_result)
			if add_result.discriminator == "failed" and attempt_count < MAX_NAME_ATTEMPTS and not operation_sequence.is_canceled() then return create_folder() end
			if add_result.discriminator ~= "done" then return callback(add_result) end
			local folder, path_capability = add_result.value, tool_sandbox.path_capability.create_restricted_child(name, "write")
			if path_capability then return run_session(folder, path_capability) end
			folders.remove_with_contents(folder, function() callback(results.failed("this place can't be given to a program that writes")) end)
		end))
	end
	create_folder()
	return operation_sequence.operation
end

return M
