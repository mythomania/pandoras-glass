-- Creates a ContainerFormat for files with a single compressed content, such as gzip.
local files = require("files.file")
local container_formats = require("files.container_formats")
local property = require("search.property")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: local Operation = results.Operation
-- compress_chunk(bytes, callback), finish_compression(callback): Return the compressed bytes to write next.
-- cancel_compression(): Releases what the compressor uses.
local Compressor = {} --: is_interface(Compressor)
function Compressor.compress_chunk(content_chunk, on_compressed)
	--: is(content_chunk, String); is(on_compressed, results.ResultCallback(String))
	--: returns(Operation)
end
function Compressor.finish_compression(on_compressed)
	--: is(on_compressed, results.ResultCallback(String))
	--: returns(Operation)
end
function Compressor.cancel_compression()
	--: returns()
end
-- What the file says about its content, and how to read and write it.
-- open_content_stream(): Returns a stream from the beginning.
-- create_compressor: nil if the format can't be written.
--: CompressedFileInfo = { size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), content_properties = List(property.Property), open_content_stream = Function({}, { decompressed_random_access.ChunkStream }), create_compressor = Optional(Function({}, { Compressor })) }
--: is_data_type(CompressedFileInfo)
-- Takes the operation sequence, the file, on_failed and the continuation.
--: ReadCompressedFileInfo = Function({ results.OperationSequence, files.File, Function({ results.ErrorResult }, {}), Function({ CompressedFileInfo }, {}) }, {})
--: CompressionFormatOptions = { event_loop = results.EventLoop, name = String, is_recognized = Function({ files.File, results.ResultCallback(Boolean) }, { Operation }), read_compressed_file_info = Function({ results.OperationSequence, files.File, Function({ results.ErrorResult }, {}), Function({ CompressedFileInfo }, {}) }, {}) }
--: is_data_type(CompressionFormatOptions)

local function create_compression_format(options)
	--: is(options, CompressionFormatOptions)
	--: returns(container_formats.ContainerFormat)
	local event_loop = options.event_loop
	-- Two contents are the same file if their outer files are.
	local outer_file_by_content = weak_map() --: is(outer_file_by_content, Map(files.File, files.File))

	local content_from_outer_file
	function content_from_outer_file(outer_file, file_info)
		--: is(outer_file, files.File)
		--: is(file_info, CompressedFileInfo)
		--: returns(files.File)
		local read_part = decompressed_random_access.create_range_reader(event_loop, file_info.open_content_stream, file_info.size_bytes)
		local replace_outer_file, replace_outer_file_in_chunks, create_compressor = outer_file.replace, outer_file.replace_in_chunks, file_info.create_compressor
		local content = { is_same_as = function(other_file)
			local other_outer_file = outer_file_by_content[other_file]
			return other_outer_file ~= nil and outer_file.is_same_as(other_outer_file)
		end, size_bytes = file_info.size_bytes, changed_at_unix_seconds = file_info.changed_at_unix_seconds, is_program = nil, unpacked_bytes_before_start = outer_file.unpacked_bytes_before_start or 0, data_losses_on_change = outer_file.data_losses_on_change,
			read_part = read_part, read = function() error("it's set below") end } --: is(content, files.File)
		outer_file_by_content[content] = outer_file
		content.read = function(callback) return files.read_whole_file(content, callback) end
		if #file_info.content_properties > 0 then content.list_properties = function(callback) return results.deliver_later(event_loop, callback, results.success(file_info.content_properties)) end end
		local function create_replacement_callback(operation_sequence, callback)
			--: is(operation_sequence, results.OperationSequence)
			--: is(callback, results.ResultCallback(files.File))
			--: returns(results.ResultCallback(files.File))
			return function(result)
				--: is(result, results.Result(files.File))
				if result.discriminator ~= "done" then return callback(result) end
				local create_compression_format = result.value
				options.read_compressed_file_info(operation_sequence, create_compression_format, function(error_result) callback({ discriminator = "unclear", error_message = "it was written, but can't be read back: " .. results.error_message_from_result(error_result) }) end, function(new_file_info) callback(results.success(content_from_outer_file(create_compression_format, new_file_info))) end)
			end
		end
		if create_compressor and (replace_outer_file or replace_outer_file_in_chunks) then
			local can_replace_in_chunks = replace_outer_file_in_chunks ~= nil and not outer_file.is_size_needed_first
			if replace_outer_file_in_chunks and can_replace_in_chunks then
				content.is_size_needed_first = false
				content.replace_in_chunks = function(expected_size, callback)
					local opening_sequence = results.create_operation_sequence()
					opening_sequence.set_current_operation(replace_outer_file_in_chunks({ size_bytes = nil }, function(writer_result)
						if writer_result.discriminator ~= "done" then return callback(writer_result) end
						local outer_writer, compressor, received_byte_count = writer_result.value, create_compressor(), 0
						local content_writer = { write = function(bytes, write_callback)
							local operation_sequence = results.create_operation_sequence()
							received_byte_count = received_byte_count + #bytes
							operation_sequence.set_current_operation(compressor.compress_chunk(bytes, function(compression_result) if compression_result.discriminator == "done" then operation_sequence.set_current_operation(outer_writer.write(compression_result.value, write_callback)) else write_callback(compression_result) end end))
							return operation_sequence.operation
						end, finish = function(finish_callback)
							if expected_size.size_bytes and received_byte_count ~= expected_size.size_bytes then return results.deliver_later(event_loop, finish_callback, results.failed(("received %.0f bytes instead of %.0f"):format(received_byte_count, expected_size.size_bytes))) end
							local finish_sequence = results.create_operation_sequence_with_progress()
							finish_sequence.set_current_operation(compressor.finish_compression(function(compression_result)
								if compression_result.discriminator ~= "done" then return finish_callback(compression_result) end
								finish_sequence.set_current_operation(outer_writer.write(compression_result.value, function(write_result)
									if write_result.discriminator ~= "done" then return finish_callback(write_result) end
									finish_sequence.set_current_operation(outer_writer.finish(create_replacement_callback(finish_sequence, finish_callback)))
								end))
							end))
							return finish_sequence.operation
						end, cancel = function(cancel_callback)
							compressor.cancel_compression()
							return outer_writer.cancel(cancel_callback)
						end } --: is(content_writer, files.FileContentWriter)
						callback(results.success(content_writer))
					end))
					return opening_sequence.operation
				end
			end
			content.replace = function(bytes, callback)
				local replace_in_chunks = content.replace_in_chunks
				if replace_in_chunks then return files.write_in_chunks(function(writer_result) return replace_in_chunks({ size_bytes = #bytes }, writer_result) end, bytes, files.COPY_CHUNK_BYTES, callback) end
				local operation_sequence, compressor = results.create_operation_sequence_with_progress(), create_compressor()
				operation_sequence.set_current_operation(compressor.compress_chunk(bytes, function(first_result)
					if first_result.discriminator ~= "done" then return callback(first_result) end
					operation_sequence.set_current_operation(compressor.finish_compression(function(last_result)
						if last_result.discriminator ~= "done" then return callback(last_result) end
						local compressed_bytes = first_result.value .. last_result.value
						if replace_outer_file then return operation_sequence.set_current_operation(replace_outer_file(compressed_bytes, create_replacement_callback(operation_sequence, callback))) end
						if replace_outer_file_in_chunks then operation_sequence.set_current_operation(files.write_in_chunks(function(writer_result) return replace_outer_file_in_chunks({ size_bytes = #compressed_bytes }, writer_result) end, compressed_bytes, files.COPY_CHUNK_BYTES, create_replacement_callback(operation_sequence, callback))) end
					end))
				end))
				return operation_sequence.operation
			end
		end
		return content
	end

	return { name = options.name, is_recognized = options.is_recognized, read_inner_content = function(file, callback)
		local operation_sequence = results.create_operation_sequence()
		options.read_compressed_file_info(operation_sequence, file, callback, function(file_info)
			local inner_content = { discriminator = "one content", file = content_from_outer_file(file, file_info) } --: is(inner_content, container_formats.InnerContent)
			callback(results.success(inner_content))
		end)
		return operation_sequence.operation
	end }
end

return create_compression_format
