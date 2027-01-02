-- Saves the app's own small files without blocking the thread that draws: fsync, and even a plain write, can take a second while other
-- programs write a lot. A worker process (files.save_worker) does it. If that process can't be started or keeps exiting, the app does the
-- work itself.
--
-- Everything is carried out in the order in which it was requested. Of several replacements of the same file that are waiting, only the
-- last one is written.
local worker_processes = require("worker_process")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local streams = require("net.streams")
local index_protocol = require("search.index_protocol")
local save_worker_tasks = require("files.save_worker_tasks")

-- Takes whether the file was saved, and the error message if it wasn't.
--: SaveCallback = Function({ Boolean, Optional(String) }, {})
-- append(text)
-- call_when_written(callback): Calls back when everything that was appended so far is written, with true, or with false if something
--   couldn't be written.
--: FileWriter = { append = Function({ String }, {}), call_when_written = Function({ Function({ Boolean }, {}) }, {}), close = Function({}, {}) }
-- wait(timeout_ms): Waits for the next event and handles it, like linux.socket_event_loop.
-- on_write_failure_changed(path, is_failing): Called when a file couldn't be written, and when it could be written again or was removed.
--: SaveQueueOptions = { start = worker_processes.StartWorkerProcess, files = file_system.FileSystem, memory = memories.Memory, wait = Function({ Number }, { Boolean }), log = Function({ String }, {}), on_write_failure_changed = Optional(Function({ String, Boolean }, {})) }
--: is_data_type(SaveQueueOptions)
-- replace(path, bytes, callback): Replaces the file atomically, also if the power fails. Calls back once the disk has it, or when it
--   failed. This can happen before replace returns.
-- create_file_writer(path, on_failed): Creates an empty file that only this user can access, and removes an existing one. Calls
--   on_failed(error_message) once if something couldn't be written. Nothing is written after that.
-- remove(path)
-- read(path), read_range(path, start_offset, byte_count): Also return what isn't on the disk yet. They return nil if there is no such file.
-- get_unsaved_byte_count(): Returns how many bytes are only in memory.
-- finish(): Waits until everything is saved and ends the worker process. For the end of the app, when no window is open any more.
--: SaveQueue = { replace = Function({ String, String, SaveCallback }, {}), create_file_writer = Function({ String, Function({ String }, {}) }, { FileWriter }), remove = Function({ String }, {}), read = Function({ String }, { Optional(String) }),
--:   read_range = Function({ String, Number, Number }, { Optional(String) }), get_unsaved_byte_count = Function({}, { Number }), finish = Function({}, {}) }
--: SaveCommand = { parameters = List(String), bytes = Number, done = Function({ String }, {}), on_answered = List(Function({}, {})) }
-- next_replacement: What replaces the file after this.
--: PendingReplacement = { bytes = String, next_replacement = Optional({ bytes = String, done = List(SaveCallback) }) }
--: UnsavedPart = { start_offset = Number, text = String }
-- A file that is written in parts.
-- size: Includes the unsaved parts.
-- saved_byte_count: How much the worker process has confirmed. -1 until the file exists.
--: GrowingFile = { size = Number, saved_byte_count = Number, unsaved_parts = List(UnsavedPart), first_part_index = Number, error_message = Optional(String), is_closed = Boolean, is_removed = Boolean }

-- How many processes may exit in a row without having answered a command.
local MAX_FAILED_PROCESSES = 2

return function(options)
	--: is(options, SaveQueueOptions)
	--: returns(SaveQueue)
	local run_save_task = save_worker_tasks(options.files, options.memory)
	-- The commands from first_number to last_number aren't confirmed yet.
	local command_by_number, first_number, last_number, unsaved_byte_count = {}, 1, 0, 0 --: is(command_by_number, Map(Number, SaveCommand))
	local worker_link, failed_process_count, is_saving_here = nil, 0, false --: is(worker_link, Optional(streams.Link))
	local pending_replacement_by_path, growing_file_by_path = {}, {} --: is(pending_replacement_by_path, Map(String, PendingReplacement)); is(growing_file_by_path, Map(String, GrowingFile))
	local start_worker

	local function handle_response(error_message)
		--: is(error_message, String)
		--: returns()
		local command = command_by_number[first_number]
		if not command then return end
		command_by_number[first_number], first_number, unsaved_byte_count = nil, first_number + 1, unsaved_byte_count - command.bytes
		command.done(error_message)
		for _, callback in ipairs(command.on_answered) do callback() end
	end
	-- A loop, because the callback of a command can add more.
	local is_performing = false
	local function perform_commands()
		if is_performing then return end
		is_performing = true
		while true do
			local command = command_by_number[first_number]
			if not command then break end
			handle_response(run_save_task(command.parameters))
		end
		is_performing = false
	end
	local function send_command(command)
		--: is(command, SaveCommand)
		--: returns()
		local current_link = worker_link
		if current_link then current_link:send(index_protocol.encode_texts({ index_protocol.encode_texts(command.parameters) })) end
	end
	-- Whichever process continues hasn't opened the files that were created.
	local function continue_files()
		for path, growing_file in pairs(growing_file_by_path) do
			if growing_file.saved_byte_count >= 0 and not growing_file.error_message and not growing_file.is_removed then
				local file = options.files.open_file_for_reading(path)
				local bytes = file and file:read_at(0, growing_file.saved_byte_count)
				if file then file:close() end
				if bytes then
					first_number = first_number - 1
					command_by_number[first_number] = { parameters = { "continue", path, bytes:text(0, bytes:size()) }, bytes = 0, done = function() end, on_answered = {} }
				end
			end
		end
	end
	function start_worker()
		--: returns()
		local stream, error_message = options.start("files/save_worker_start.lua", {})
		if not stream then
			is_saving_here = true
			options.log("Files are saved without a helper process: " .. (error_message or ""))
			return
		end
		local decode_messages, new_link = index_protocol.create_decoder(), nil --: is(new_link, Optional(streams.Link))
		new_link = streams.create_link(stream, { on_data = function(data)
			for _, message in ipairs(decode_messages(data)) do
				failed_process_count = 0
				handle_response(index_protocol.decode_texts(message)[1] or "")
			end
		end, on_ended = function(reason)
			if worker_link ~= new_link then return end
			worker_link, failed_process_count = nil, failed_process_count + 1
			options.log("The process that saves files has ended: " .. reason)
			if failed_process_count >= MAX_FAILED_PROCESSES then is_saving_here = true end
			continue_files()
			if not is_saving_here and first_number <= last_number then
				start_worker()
				-- It's unknown which of them were carried out, but repeating them does no harm.
				local current_link = worker_link
				for i = first_number, last_number do
					local command = command_by_number[i]
					-- The process can exit while a command is sent. Then this function has already been called again.
					if command and current_link == worker_link then send_command(command) end
				end
			end
			if is_saving_here then perform_commands() end
		end })
		worker_link = new_link
	end
	local function add_command(parameters, on_response)
		--: is(parameters, List(String)); is(on_response, Function({ String }, {}))
		--: returns()
		if not worker_link and not is_saving_here then start_worker() end
		local command = { parameters = parameters, bytes = #(parameters[#parameters] or ""), done = on_response, on_answered = {} } --: is(command, SaveCommand)
		last_number, unsaved_byte_count = last_number + 1, unsaved_byte_count + command.bytes
		command_by_number[last_number] = command
		if is_saving_here then perform_commands() else send_command(command) end
	end

	local is_failing_by_path = {} --: is(is_failing_by_path, Set(String))
	local function report_write_failure(path, is_failing)
		--: is(path, String); is(is_failing, Boolean)
		--: returns()
		if (is_failing_by_path[path] or false) == is_failing then return end
		is_failing_by_path[path] = is_failing or nil
		local on_changed = options.on_write_failure_changed
		if on_changed then on_changed(path, is_failing) end
	end
	local function start_replacement(path, bytes, callbacks)
		--: is(path, String); is(bytes, String); is(callbacks, List(SaveCallback))
		--: returns()
		local replacement = { bytes = bytes, next_replacement = nil } --: is(replacement, PendingReplacement)
		pending_replacement_by_path[path] = replacement
		add_command({ "replace", path, bytes }, function(error_message)
			local next_replacement = replacement.next_replacement
			pending_replacement_by_path[path] = nil
			report_write_failure(path, error_message ~= "")
			if next_replacement then start_replacement(path, next_replacement.bytes, next_replacement.done) end
			for _, callback in ipairs(callbacks) do callback(error_message == "", error_message ~= "" and error_message or nil) end
		end)
	end

	local function forget_saved_file(path, growing_file)
		--: is(path, String); is(growing_file, GrowingFile)
		--: returns()
		if growing_file_by_path[path] == growing_file and growing_file.saved_byte_count == growing_file.size and (growing_file.is_closed or growing_file.is_removed) then growing_file_by_path[path] = nil end
	end
	local function read_range(path, start_offset, byte_count)
		--: is(path, String); is(start_offset, Number); is(byte_count, Number)
		--: returns(Optional(String))
		local growing_file = growing_file_by_path[path]
		if growing_file and growing_file.is_removed then return nil end
		local parts, end_offset = {}, start_offset + byte_count --: is(parts, List(String))
		local saved_part_byte_count = growing_file and math.min(end_offset, growing_file.saved_byte_count) - start_offset or byte_count
		if not growing_file or saved_part_byte_count > 0 then
			local file = options.files.open_file_for_reading(path)
			if not file then return nil end
			local bytes = file:read_at(start_offset, saved_part_byte_count)
			file:close()
			if not bytes then return nil end
			parts[1] = bytes:text(0, bytes:size())
		end
		if growing_file then
			for i = growing_file.first_part_index, #growing_file.unsaved_parts do
				local unsaved_part = growing_file.unsaved_parts[i]
				if unsaved_part and unsaved_part.start_offset < end_offset and unsaved_part.start_offset + #unsaved_part.text > start_offset then parts[#parts + 1] = unsaved_part.text:sub(math.max(start_offset - unsaved_part.start_offset, 0) + 1, end_offset - unsaved_part.start_offset) end
			end
		end
		return table.concat(parts)
	end

	local save_queue = { replace = function(path, bytes, callback)
		local replacement = pending_replacement_by_path[path]
		if not replacement then return start_replacement(path, bytes, { callback }) end
		local callbacks = replacement.next_replacement and replacement.next_replacement.done or {} --: is(callbacks, List(SaveCallback))
		callbacks[#callbacks + 1] = callback
		replacement.next_replacement = { bytes = bytes, done = callbacks }
	end, read = function(path)
		local replacement = pending_replacement_by_path[path]
		if replacement then return replacement.next_replacement and replacement.next_replacement.bytes or replacement.bytes end
		return (options.files.read_file(path))
	end, read_range = read_range, get_unsaved_byte_count = function() return unsaved_byte_count end, remove = function(path)
		local removed_file = { size = 0, saved_byte_count = -1, unsaved_parts = {}, first_part_index = 1, error_message = nil, is_closed = true, is_removed = true } --: is(removed_file, GrowingFile)
		growing_file_by_path[path] = removed_file
		add_command({ "remove", path }, function()
			report_write_failure(path, false)
			removed_file.saved_byte_count = 0
			forget_saved_file(path, removed_file)
		end)
	end, create_file_writer = function(path, on_failed)
		local growing_file = { size = 0, saved_byte_count = -1, unsaved_parts = {}, first_part_index = 1, error_message = nil, is_closed = false, is_removed = false } --: is(growing_file, GrowingFile)
		growing_file_by_path[path] = growing_file
		local function create_response_callback(size)
			--: is(size, Number)
			--: returns(Function({ String }, {}))
			return function(error_message)
				--: is(error_message, String)
				if growing_file.error_message then return end
				if error_message ~= "" then
					growing_file.error_message = error_message
					report_write_failure(path, true)
					return on_failed(error_message)
				end
				growing_file.saved_byte_count = size
				-- Creating the empty file has no part.
				if size > 0 then
					growing_file.unsaved_parts[growing_file.first_part_index] = { start_offset = 0, text = "" }
					growing_file.first_part_index = growing_file.first_part_index + 1
					if growing_file.first_part_index > #growing_file.unsaved_parts then growing_file.unsaved_parts, growing_file.first_part_index = {}, 1 end
				end
				forget_saved_file(path, growing_file)
			end
		end
		add_command({ "create", path }, create_response_callback(0))
		return { append = function(text)
			if text == "" or growing_file.error_message then return end
			local offset = growing_file.size
			growing_file.unsaved_parts[#growing_file.unsaved_parts + 1], growing_file.size = { start_offset = offset, text = text }, offset + #text
			add_command({ "write", path, ("%.0f"):format(offset), text }, create_response_callback(growing_file.size))
		end, call_when_written = function(callback)
			local command = command_by_number[last_number]
			if first_number > last_number or not command then return callback(growing_file.error_message == nil) end
			command.on_answered[#command.on_answered + 1] = function() callback(growing_file.error_message == nil) end
		end, close = function()
			growing_file.is_closed = true
			add_command({ "close", path }, function() forget_saved_file(path, growing_file) end)
		end }
	end, finish = function()
		while first_number <= last_number do options.wait(-1) end
		local current_link = worker_link
		worker_link = nil
		if current_link then current_link:close() end
	end } --: is(save_queue, SaveQueue)
	return save_queue
end
