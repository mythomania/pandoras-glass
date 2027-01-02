-- A file: content with metadata and properties. It has no name and no location, because a file can have several or none. What contains
-- files is in files.collection and folders.folder, and what is inside a file in files.container_formats. docs/interfaces.md, "Files", has
-- the reasons.
local property = require("search.property")
local results = require("results")

local M = {}

-- The limit of File.read, 256 MB.
M.MAX_BYTES_AT_ONCE = 2 ^ 28
M.COPY_CHUNK_BYTES = 8 * 2 ^ 20

--: local Operation = results.Operation
--: local NoValue = results.NoValue
-- nil if unknown, which fails if File.is_size_needed_first is true. A wrong size fails at the end.
--: ExpectedContentSize = { size_bytes = Optional(Number) }
--: Range = { from_byte = Number, byte_count = Number }
-- write(chunk, callback): Appends. The next call has to wait for the result.
-- finish(callback): Only this makes the file visible, if nothing has prevented it by then.
-- cancel(callback): Discards everything. After an error, this is the only function that may be called.
--: FileContentWriter = results.ContentWriter(File)
-- A snapshot, which doesn't change with later events. A change of the file either fails and leaves it as it was, or is complete.
--
-- is_same_as(other_file): Returns whether both are known to be the same file, maybe at different times or under different names. Most
--   servers don't tell that two names are one file.
-- size_bytes: nil if it's only known after reading the whole file. For a file in an archive, it's what the archive says, and reading fails
--   if that is wrong.
-- changed_at_unix_seconds: When the content was last changed. nil if unknown.
-- version: Changes with the content or any metadata, like the ETag of a server. nil if there is only the size and the time.
-- is_program: Whether the file is executable. nil if the storage doesn't have that.
-- unpacked_bytes_before_start: nil if each part can be read directly. Otherwise, everything before a part has to be decompressed first, and
--   for the start of the file that is at least as many bytes. Reading on after the last part doesn't start again.
-- data_losses_on_change: What every change of the content destroys, such as a signature. Includes those of the files that contain this one.
-- read(callback): Returns the whole content. Fails if it's larger than MAX_BYTES_AT_ONCE.
-- read_part(range, callback): Returns fewer bytes only at the end of the file. Fails if others have changed the file since this snapshot,
--   so that all parts belong together.
--
-- These return a new File, which is the same file. They fail if others have changed the file, or if this File was already used for a
-- change:
-- replace(content, callback), replace_in_chunks(expected_size, callback), set_is_program(is_program, callback)
-- set_changed_at(unix_seconds, callback): Sets changed_at_unix_seconds, for a copy that keeps the time of its original.
--
-- After these, this File can still be used:
-- delete_everywhere(callback): Deletes the file under all its names. nil if they aren't all known.
-- list_properties(callback): Returns tags and other metadata.
-- list_conversion_data_losses(callback): Returns what the content lacks of what it was converted from, such as transparency. Converts it if that
--   hasn't happened yet. nil if the content wasn't converted, or if nobody knows.
-- set_property(property, callback): Replaces all properties with this name.
-- add_another_property(property, callback): Keeps the others. Succeeds if the file already has it, and fails if the storage has each name
--   only once.
-- remove_property(property, callback): Removes exactly this one. Succeeds if the file doesn't have it.
local File = {} --: is_interface(File)
function File.is_same_as(other_file)
	--: is(other_file, File)
	--: returns(Boolean)
end
File.size_bytes = {} --: is_interface_field(File.size_bytes, Optional(Number))
File.changed_at_unix_seconds = {} --: is_interface_field(File.changed_at_unix_seconds, Optional(Number))
File.version = {} --: is_interface_field(File.version, Optional(String))
File.is_program = {} --: is_interface_field(File.is_program, Optional(Boolean))
File.unpacked_bytes_before_start = {} --: is_interface_field(File.unpacked_bytes_before_start, Optional(Number))
File.data_losses_on_change = {} --: is_interface_field(File.data_losses_on_change, List(results.DataLoss))
function File.read(on_file_read_result)
	--: is(on_file_read_result, results.ResultCallback(results.Content(String)))
	--: returns(Operation)
end
function File.read_part(read_byte_range, on_file_read_part_result)
	--: is(read_byte_range, Range)
	--: is(on_file_read_part_result, results.ResultCallback(results.Content(String)))
	--: returns(Operation)
end
File.replace = {} --: is_interface_field(File.replace, Optional(Function({ results.Content(String), results.ResultCallback(File) }, { Operation })))
File.replace_in_chunks = {} --: is_interface_field(File.replace_in_chunks, Optional(Function({ ExpectedContentSize, results.ResultCallback(FileContentWriter) }, { Operation })))
File.is_size_needed_first = {} --: is_interface_field(File.is_size_needed_first, Optional(Boolean))
File.set_is_program = {} --: is_interface_field(File.set_is_program, Optional(Function({ Boolean, results.ResultCallback(File) }, { Operation })))
File.set_changed_at = {} --: is_interface_field(File.set_changed_at, Optional(Function({ Number, results.ResultCallback(File) }, { Operation })))
File.delete_everywhere = {} --: is_interface_field(File.delete_everywhere, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
File.list_properties = {} --: is_interface_field(File.list_properties, Optional(Function({ results.ResultCallback(List(property.Property)) }, { Operation })))
File.list_conversion_data_losses = {} --: is_interface_field(File.list_conversion_data_losses, Optional(Function({ results.ResultCallback(List(results.DataLoss)) }, { Operation })))
File.set_property = {} --: is_interface_field(File.set_property, Optional(Function({ property.Property, results.ResultCallback(NoValue) }, { Operation })))
File.add_another_property = {} --: is_interface_field(File.add_another_property, Optional(Function({ property.Property, results.ResultCallback(NoValue) }, { Operation })))
File.remove_property = {} --: is_interface_field(File.remove_property, Optional(Function({ property.Property, results.ResultCallback(NoValue) }, { Operation })))

-- Returns an error message if this is too much to load at once, or nil.
function M.find_size_error(bytes)
	--: is(bytes, Number)
	--: returns(Optional(String))
	if bytes > M.MAX_BYTES_AT_ONCE then return ("it's too large to load at once (%.0f bytes)"):format(bytes) end
	return nil
end

local function finish_writing(operation_sequence, writer, callback)
	--: is(operation_sequence, results.OperationSequenceWithProgress)
	--: is(writer, results.ContentWriter(T))
	--: is(callback, results.ResultCallback(T))
	--: returns()
	operation_sequence.set_current_operation(writer.finish(function(result)
		if result.discriminator == "done" then return callback(result) end
		writer.cancel(function() callback(result) end)
	end))
end

-- Writes content that is already in memory. open_writer(callback): Returns the writer.
function M.write_in_chunks(open_writer, content, max_chunk_bytes, callback)
	--: is(open_writer, Function({ results.ResultCallback(results.ContentWriter(T)) }, { Operation }))
	--: is(content, String)
	--: is(max_chunk_bytes, Number)
	--: is(callback, results.ResultCallback(T))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence_with_progress()
	operation_sequence.set_current_operation(open_writer(function(writer_result)
		--: is(writer_result, results.Result(results.ContentWriter(T)))
		if writer_result.discriminator ~= "done" then return callback(writer_result) end
		local writer, position = writer_result.value, 0
		local function write_next_chunk()
			--: returns()
			if operation_sequence.is_canceled() then
				writer.cancel(function() callback({ discriminator = "stopped" }) end)
				return
			end
			if position >= #content then return finish_writing(operation_sequence, writer, callback) end
			operation_sequence.set_current_operation(writer.write(content:sub(position + 1, position + max_chunk_bytes), function(result)
				if result.discriminator ~= "done" then return writer.cancel(function() callback(result) end) end
				position = math.min(position + max_chunk_bytes, #content)
				operation_sequence.report_progress({ completed_count = position, total_count = #content, unit = "bytes" })
				write_next_chunk()
			end))
		end
		write_next_chunk()
	end))
	return operation_sequence.operation
end

-- Calls process_chunk(chunk, callback) for each chunk of the file, and continues when that has called back. The operation reports its
-- progress.
function M.read_in_chunks(file, max_chunk_bytes, process_chunk, callback)
	--: is(file, File)
	--: is(max_chunk_bytes, Number)
	--: is(process_chunk, Function({ String, results.ResultCallback(NoValue) }, { Operation }))
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local operation_sequence, byte_count, expected_byte_count = results.create_operation_sequence_with_progress(), 0, file.size_bytes
	local function read_next_chunk()
		--: returns()
		if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
		operation_sequence.set_current_operation(file.read_part({ from_byte = byte_count, byte_count = max_chunk_bytes }, function(part_result)
			if part_result.discriminator ~= "done" then return callback(part_result) end
			local chunk = part_result.value
			if chunk == "" then
				if expected_byte_count and byte_count < expected_byte_count then return callback(results.failed("the file is shorter than expected")) end
				return callback(results.success_without_value)
			end
			operation_sequence.set_current_operation(process_chunk(chunk, function(process_result)
				if process_result.discriminator ~= "done" then return callback(process_result) end
				byte_count = byte_count + #chunk
				operation_sequence.report_progress({ completed_count = byte_count, total_count = expected_byte_count, unit = "bytes" })
				if expected_byte_count and byte_count >= expected_byte_count then return callback(results.success_without_value) end
				read_next_chunk()
			end))
		end))
	end
	read_next_chunk()
	return operation_sequence.operation
end

-- Implements File.read with read_part.
function M.read_whole_file(file, callback)
	--: is(file, File)
	--: is(callback, results.ResultCallback(String))
	--: returns(Operation)
	local operation_sequence, chunks, byte_count = results.create_operation_sequence_with_progress(), {}, 0
	--: is(chunks, List(String))
	local function read_next_chunk()
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = byte_count, byte_count = M.COPY_CHUNK_BYTES }, function(part_result)
			if part_result.discriminator ~= "done" then return callback(part_result) end
			local chunk = part_result.value
			chunks[#chunks + 1] = chunk
			byte_count = byte_count + #chunk
			local size_error = M.find_size_error(byte_count)
			if size_error then return callback(results.failed(size_error)) end
			operation_sequence.report_progress({ completed_count = byte_count, total_count = file.size_bytes, unit = "bytes" })
			if #chunk < M.COPY_CHUNK_BYTES then return callback(results.success(table.concat(chunks))) end
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			read_next_chunk()
		end))
	end
	read_next_chunk()
	return operation_sequence.operation
end

-- Returns size_bytes, or reads the whole file to find its size.
function M.find_file_size(file, callback)
	--: is(file, File)
	--: is(callback, results.ResultCallback(Number))
	--: returns(Operation)
	local operation_sequence, byte_count, known_byte_count = results.create_operation_sequence(), 0, file.size_bytes
	local function read_next_chunk()
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = byte_count, byte_count = known_byte_count and 1 or M.COPY_CHUNK_BYTES }, function(part_result)
			if part_result.discriminator ~= "done" then return callback(part_result) end
			if known_byte_count then return callback(results.success(known_byte_count)) end
			byte_count = byte_count + #part_result.value
			if #part_result.value < M.COPY_CHUNK_BYTES then return callback(results.success(byte_count)) end
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			read_next_chunk()
		end))
	end
	read_next_chunk()
	return operation_sequence.operation
end

-- Copies the content of a file to the writer that open_writer(callback) returns.
function M.copy_content(source_file, open_writer, callback)
	--: is(source_file, File)
	--: is(open_writer, Function({ results.ResultCallback(results.ContentWriter(T)) }, { Operation }))
	--: is(callback, results.ResultCallback(T))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence_with_progress()
	operation_sequence.set_current_operation(open_writer(function(writer_result)
		--: is(writer_result, results.Result(results.ContentWriter(T)))
		if writer_result.discriminator ~= "done" then return callback(writer_result) end
		local writer = writer_result.value
		local read_operation = M.read_in_chunks(source_file, M.COPY_CHUNK_BYTES, writer.write, function(result)
			if result.discriminator == "done" then return finish_writing(operation_sequence, writer, callback) end
			writer.cancel(function() callback(result) end)
		end)
		local subscribe_to_progress = read_operation.subscribe_to_progress
		if subscribe_to_progress then subscribe_to_progress(operation_sequence.report_progress) end
		operation_sequence.set_current_operation(read_operation)
	end))
	return operation_sequence.operation
end

M.File = File
M.file_interface_function_effects = {
	[File.read] = { changes_nothing_observable = true, always_returns_same_result = true },
	[File.read_part] = { changes_nothing_observable = true },
	[File.replace] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[File.set_is_program] = { is_safe_to_repeat = true },
	[File.set_changed_at] = { is_safe_to_repeat = true },
	[File.delete_everywhere] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[File.list_properties] = { changes_nothing_observable = true },
	[File.list_conversion_data_losses] = { changes_nothing_observable = true },
	[File.set_property] = { is_safe_to_repeat = true },
	[File.add_another_property] = { is_safe_to_repeat = true },
	[File.remove_property] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
}
--: is(M.file_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
