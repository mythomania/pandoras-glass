-- Writes files in chunks to a destination (saving.NewFileDestination).
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local saving = require("media.saving")

local M = {}

-- Returns a destination for a new file in a folder. If the folder doesn't support writing in chunks, the content is kept in memory until
-- the end.
function M.create_folder_destination(entry_destination)
	--: is(entry_destination, folders.EntryDestination)
	--: returns(saving.NewFileDestination)
	return { begin_writing = function(expected_size, callback)
		local add_file_in_chunks, add_file = entry_destination.folder.add_file_in_chunks, entry_destination.folder.add_file
		local operation_sequence = results.create_operation_sequence()
		if add_file_in_chunks then
			operation_sequence.set_current_operation(add_file_in_chunks({ name = entry_destination.name, size_bytes = expected_size.size_bytes }, function(begin_result)
				if begin_result.discriminator ~= "done" then return callback(begin_result) end
				local writing = begin_result.value
				local destination_writing = { write = writing.write, cancel = writing.cancel, finish = function(on_finished)
					return writing.finish(function(result)
						if result.discriminator ~= "done" then return on_finished(result) end
						on_finished(results.success(result.value.file))
					end)
				end } --: is(destination_writing, files.FileContentWriter)
				callback(results.success(destination_writing))
			end))
			return operation_sequence.operation
		end
		if not add_file then
			operation_sequence.set_current_operation(entry_destination.folder.list(function() callback(results.failed("nothing can be added there")) end))
			return operation_sequence.operation
		end
		local add_whole_file, chunks = add_file, {}
		--: is(chunks, List(String))
		-- Listing the folder calls back later without needing an event loop.
		local function call_back_later(on_called_back)
			--: is(on_called_back, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			return entry_destination.folder.list(function() on_called_back(results.success_without_value) end)
		end
		local writing = { write = function(bytes, on_written)
			chunks[#chunks + 1] = bytes
			return call_back_later(on_written)
		end, cancel = function(on_canceled)
			chunks = {}
			return call_back_later(on_canceled)
		end, finish = function(on_finished)
			return add_whole_file({ name = entry_destination.name, content = table.concat(chunks) }, function(result)
				if result.discriminator ~= "done" then return on_finished(result) end
				on_finished(results.success(result.value.file))
			end)
		end } --: is(writing, files.FileContentWriter)
		operation_sequence.set_current_operation(call_back_later(function() callback(results.success(writing)) end))
		return operation_sequence.operation
	end }
end

-- request_chunk(provide_chunk): called for each chunk after the previous one was written. Call provide_chunk(bytes, nil) with the next
-- chunk, provide_chunk(nil, nil) after the last one, or provide_chunk(nil, error_result) to discard the file.
function M.write_file(destination, expected_size, request_chunk, callback)
	--: is(destination, saving.NewFileDestination)
	--: is(expected_size, files.ExpectedContentSize)
	--: is(request_chunk, Function({ Function({ Optional(String), Optional(results.ErrorResult) }, {}) }, {}))
	--: is(callback, results.ResultCallback(files.File))
	--: returns(results.Operation)
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(destination.begin_writing(expected_size, function(begin_result)
		if begin_result.discriminator ~= "done" then return callback(begin_result) end
		local writing = begin_result.value
		local function discard(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			writing.cancel(function() callback(error_result) end)
		end
		local function write_next_chunk()
			--: returns()
			if operation_sequence.is_canceled() then return discard({ discriminator = "stopped" }) end
			request_chunk(function(bytes, error_result)
				if error_result then return discard(error_result) end
				if not bytes then
					return operation_sequence.set_current_operation(writing.finish(function(finish_result)
						if finish_result.discriminator ~= "done" then return discard(finish_result) end
						callback(finish_result)
					end))
				end
				operation_sequence.set_current_operation(writing.write(bytes, function(write_result)
					if write_result.discriminator ~= "done" then return discard(write_result) end
					write_next_chunk()
				end))
			end)
		end
		write_next_chunk()
	end))
	return operation_sequence.operation
end

-- Copies the content and reports the progress.
function M.copy_file(file, destination, callback)
	--: is(file, files.File)
	--: is(destination, saving.NewFileDestination)
	--: is(callback, results.ResultCallback(files.File))
	--: returns(results.Operation)
	return files.copy_content(file, function(on_begun) return destination.begin_writing({ size_bytes = file.size_bytes }, on_begun) end, callback)
end

return M
