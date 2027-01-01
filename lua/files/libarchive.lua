-- Reads and writes the formats that only libarchive supports. Because it's C code that processes untrusted data, each open archive has a
-- process of its own (lua/library_process/archives.lua), which only receives the bytes that it asks for.
local files = require("files.file")
local libraries = require("library_process.libraries")
local single_file_compression = require("files.single_file_compression")
local results = require("results")
local process_protocol = require("library_process.protocol")

--: local Operation = results.Operation
-- mode: The permission bits, as in chmod(2).
-- hard_link_path: The path of an earlier entry that is the same file.
--: LibarchiveEntry = { path = String, discriminator = OneOf("file", "folder", "link", "other"), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), mode = Number, link_target = Optional(String), hard_link_path = Optional(String), is_encrypted = Boolean }
--: ProcessValues = List(process_protocol.Value)
-- entry: nil after the last one.
--: NextEntry = { entry = Optional(LibarchiveEntry) }
-- read_next_entry(callback)
-- read_content_chunk(callback): Returns the next chunk of the current entry, or "" at its end.
-- Only one call at a time. The archive closes by itself when it hasn't been used for IDLE_MS, so calling close_archive isn't necessary.
--: SequentialArchive = { read_next_entry = Function({ results.ResultCallback(NextEntry) }, { Operation }), read_content_chunk = Function({ results.ResultCallback(String) }, { Operation }), close_archive = Function({}, {}), is_archive_closed = Function({}, { Boolean }) }
--: StartLibraryProcess = Function({}, { Optional(libraries.Library), Optional(String) })
-- open_sequential_archive(file, size_bytes, format_names, filter_names): The names are those of libarchive, such as "7zip" and "zstd".
--   size_bytes: nil if unknown. libarchive can't seek then, which some formats need.
-- create_filter_compressor(filter_name)
--: Libarchive = { open_sequential_archive = Function({ files.File, Optional(Number), List(String), List(String) }, { SequentialArchive }), create_filter_compressor = Function({ String }, { single_file_compression.Compressor }) }

local IDLE_MS = 30000

local function protocol_items_from_texts(list)
	--: is(list, List(String))
	--: returns(process_protocol.Items)
	local items = {}
	--: is(items, List(process_protocol.Value))
	for i, text in ipairs(list) do items[i] = text end
	return { discriminator = "items", items = items }
end

local function entry_from_value(value)
	--: is(value, Optional(process_protocol.Value))
	--: returns(Optional(LibarchiveEntry))
	if type(value) ~= "table" or value.discriminator ~= "fields" then return nil end
	local fields = value.fields
	local path, entry_type, size, changed_at_unix_seconds, mode, link_target, hard_link_path = fields.path, fields.is, fields.size, fields.seconds, fields.mode, fields.leads_to, fields.same_as
	return { path = type(path) == "string" and path or "", discriminator = entry_type == "file" and "file" or entry_type == "folder" and "folder" or entry_type == "link" and "link" or "other", size_bytes = type(size) == "number" and size >= 0 and size or nil,
		changed_at_unix_seconds = type(changed_at_unix_seconds) == "number" and changed_at_unix_seconds or nil, mode = type(mode) == "number" and mode or 0, link_target = type(link_target) == "string" and link_target or nil, hard_link_path = type(hard_link_path) == "string" and hard_link_path or nil,
		is_encrypted = fields.is_encrypted == true }
end

return function(event_loop, start_library)
	--: is(event_loop, results.EventLoop)
	--: is(start_library, StartLibraryProcess)
	--: returns(Libarchive)

	-- The process ends when it hasn't been used for IDLE_MS.
	local function create_archive_process()
		local library, error_message = start_library()
		local call_count, is_closed = 0, false
		local function close()
			is_closed = true
			if library then library:close() end
		end
		local function call(name, values, callback)
			--: is(name, String)
			--: is(values, List(process_protocol.Value))
			--: is(callback, results.ResultCallback(ProcessValues))
			--: returns(Operation)
			call_count = call_count + 1
			local call_number, is_stopped = call_count, false
			if not library or is_closed then return results.deliver_later(event_loop, callback, results.failed(error_message and "libarchive can't be used: " .. error_message or "the archive was closed")) end
			library:call(name, values, function(response_values, call_error)
				if call_error then
					close()
					if is_stopped then return callback({ discriminator = "stopped" }) end
					-- The process can have been ended for other reasons, so the file isn't necessarily damaged.
					if call_error.discriminator == "gone" then return callback({ discriminator = "not now", error_message = "the process that unpacks it ended unexpectedly: " .. call_error.text }) end
					return callback(results.failed(call_error.discriminator == "missing" and "libarchive wasn't found: " .. call_error.text or "it's damaged or in an unsupported format: " .. call_error.text))
				end
				event_loop.schedule(function() if call_count == call_number then close() end end, event_loop.now_ms() + IDLE_MS)
				callback(results.success(response_values or {}))
			end)
			-- The process can be waiting for data for any length of time, so ending it is the only way to cancel the call.
			return { cancel = function()
				is_stopped = true
				close()
			end }
		end
		return { call = call, close = close, library = library, is_closed = function() return is_closed end }
	end

	-- find_file_error(): Returns the error that reading the file has caused, which is more specific than that of libarchive, or nil.
	local function create_result_converter(callback, convert_values, find_file_error)
		--: is(callback, results.ResultCallback(T))
		--: is(convert_values, Function({ ProcessValues }, { T }))
		--: is(find_file_error, Function({}, { Optional(results.ErrorResult) }))
		--: returns(results.ResultCallback(ProcessValues))
		return function(result)
			--: is(result, results.Result(ProcessValues))
			if result.discriminator == "done" then return callback(results.success(convert_values(result.value))) end
			callback(result.discriminator == "failed" and find_file_error() or result)
		end
	end
	local function text_from_values(values)
		--: is(values, ProcessValues)
		--: returns(String)
		local first_value = values[1]
		return type(first_value) == "string" and first_value or ""
	end
	local function next_entry_from_values(values)
		--: is(values, ProcessValues)
		--: returns(NextEntry)
		return { entry = entry_from_value(values[1]) }
	end
	local function find_no_error()
		--: returns(Optional(results.ErrorResult))
		return nil
	end

	local function open_archive(file, size, formats, filters)
		--: is(file, files.File)
		--: is(size, Optional(Number))
		--: is(formats, List(String)); is(filters, List(String))
		--: returns(SequentialArchive)
		local archive_process, file_error, is_open = create_archive_process(), nil, false
		--: is(file_error, Optional(results.ErrorResult))
		local library = archive_process.library
		local function get_file_error()
			--: returns(Optional(results.ErrorResult))
			return file_error
		end
		local function run_when_open(callback, continuation)
			--: is(callback, Function({ results.ErrorResult }, {}))
			--: is(continuation, Function({}, { Operation }))
			--: returns(Operation)
			local operation_sequence = results.create_operation_sequence()
			local function on_opened(result)
				--: is(result, results.Result(ProcessValues))
				if result.discriminator ~= "done" then return callback(file_error or result) end
				is_open = true
				operation_sequence.set_current_operation(continuation())
			end
			--: is(on_opened, results.ResultCallback(ProcessValues))
			if is_open or not library then return continuation() end
			local read_file_range = library:later_hearer(function(values, respond)
				local from_byte, byte_count = values[1], values[2]
				file.read_part({ from_byte = type(from_byte) == "number" and from_byte or 0, byte_count = type(byte_count) == "number" and byte_count or 0 }, function(part_result)
					if part_result.discriminator == "done" then return respond(part_result.value) end
					file_error = file_error or part_result
					respond(process_protocol.NONE)
				end)
			end)
			operation_sequence.set_current_operation(archive_process.call("read", { read_file_range, size or process_protocol.NONE, protocol_items_from_texts(formats), protocol_items_from_texts(filters) }, on_opened))
			return operation_sequence.operation
		end
		return { read_next_entry = function(callback)
			return run_when_open(callback, function()
				return archive_process.call("next", {}, create_result_converter(callback, next_entry_from_values, get_file_error))
			end)
		end, read_content_chunk = function(callback)
			return archive_process.call("content", {}, create_result_converter(callback, text_from_values, get_file_error))
		end, close_archive = archive_process.close, is_archive_closed = archive_process.is_closed }
	end

	local function create_compressor(filter)
		--: is(filter, String)
		--: returns(single_file_compression.Compressor)
		local archive_process, is_open = create_archive_process(), false
		local function call(name, values, callback)
			--: is(name, String); is(values, List(process_protocol.Value)); is(callback, results.ResultCallback(String))
			--: returns(Operation)
			if is_open then return archive_process.call(name, values, create_result_converter(callback, text_from_values, find_no_error)) end
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(archive_process.call("write", { filter }, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				is_open = true
				operation_sequence.set_current_operation(archive_process.call(name, values, create_result_converter(callback, text_from_values, find_no_error)))
			end))
			return operation_sequence.operation
		end
		return { compress_chunk = function(bytes, callback) return call("pack", { bytes }, callback) end, finish_compression = function(callback)
			return call("finish", {}, function(result)
				archive_process.close()
				callback(result)
			end)
		end, cancel_compression = archive_process.close }
	end

	local libarchive = { open_sequential_archive = open_archive, create_filter_compressor = create_compressor } --: is(libarchive, Libarchive)
	return libarchive
end
