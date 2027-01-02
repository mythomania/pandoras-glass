-- Random access to compressed content that can only be read sequentially.
local files = require("files.file")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: InflateDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), memory = memories.Memory }
--: is_data_type(InflateDependencies)
--: extends(InflateDependencies, results.EventLoop)
-- read_next_chunk(callback): Returns a chunk of any size, and "" only at the end. Must not be called again before it has called back.
-- close_chunk_stream(): Stops reading.
local ChunkStream = {} --: is_interface(ChunkStream)
function ChunkStream.read_next_chunk(on_chunk_read)
	--: is(on_chunk_read, results.ResultCallback(String))
	--: returns(Operation)
end
function ChunkStream.close_chunk_stream()
	--: returns()
end

-- How many bytes are processed before other tasks run. Compressed data can expand to a thousand times its size.
M.BYTES_PER_STEP, M.COMPRESSED_BYTES_PER_STEP = 131072, 16384
local READ_CHUNK_BYTES = 2 ^ 20

-- Calls process_slice(slice) for each slice of the bytes, and lets other tasks run in between. process_slice returns an error message or
-- nil. Then calls continuation with the first error message, or nil.
function M.process_in_steps(event_loop, operation_sequence, bytes, process_slice, continuation)
	--: is(event_loop, results.EventLoop)
	--: is(operation_sequence, results.OperationSequence)
	--: is(bytes, String)
	--: is(process_slice, Function({ String }, { Optional(String) }))
	--: is(continuation, Function({ Optional(String) }, {}))
	--: returns()
	local position = 0
	local function process_next_slice()
		--: returns()
		if position >= #bytes then return continuation(nil) end
		local error_message = process_slice(bytes:sub(position + 1, position + M.BYTES_PER_STEP))
		position = position + M.BYTES_PER_STEP
		if error_message or position >= #bytes then return continuation(error_message) end
		if operation_sequence.is_canceled() then return continuation("it was stopped") end
		event_loop.schedule(process_next_slice, event_loop.now_ms())
	end
	process_next_slice()
end

-- Decompresses a range of the file, as if the prefix came before and the suffix after it. byte_count: nil for everything up to the end of
-- the file.
function M.create_inflate_stream(dependencies, file, from_byte, byte_count, prefix, suffix)
	--: is(dependencies, InflateDependencies)
	--: is(file, files.File)
	--: is(from_byte, Number)
	--: is(byte_count, Optional(Number))
	--: is(prefix, String); is(suffix, String)
	--: returns(ChunkStream)
	local decoder, compressed_bytes, processed_byte_count, read_byte_count, is_last_chunk, is_closed = create_inflate(dependencies.memory).create_decoder(), prefix, 0, 0, false, false
	return { close_chunk_stream = function() is_closed = true end, read_next_chunk = function(callback)
		local operation_sequence, parts = results.create_operation_sequence(), {}
		--: is(parts, List(String))
		local function emit(chunk)
			--: is(chunk, String)
			--: returns()
			parts[#parts + 1] = chunk
		end
		local function continue_reading()
			--: returns()
			if is_closed then return callback(results.success("")) end
			if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
			if processed_byte_count < #compressed_bytes then
				local slice = compressed_bytes:sub(processed_byte_count + 1, processed_byte_count + M.COMPRESSED_BYTES_PER_STEP)
				processed_byte_count = processed_byte_count + #slice
				local is_valid, error_message = decoder:push(slice, emit)
				if not is_valid then return callback(results.failed("it's damaged: " .. (error_message or "unknown error"))) end
				if #parts > 0 then return callback(results.success(table.concat(parts))) end
				return dependencies.schedule(continue_reading, dependencies.now_ms())
			end
			if is_last_chunk then
				is_closed = true
				local is_complete, error_message = decoder:finish()
				if not is_complete then return callback(results.failed("it's damaged: " .. (error_message or "unknown error"))) end
				return callback(results.success(""))
			end
			local requested_byte_count = math.min(READ_CHUNK_BYTES, byte_count and byte_count - read_byte_count or READ_CHUNK_BYTES)
			local function on_part_read(part_result)
				--: is(part_result, results.Result(String))
				if part_result.discriminator ~= "done" then return callback(part_result) end
				compressed_bytes, processed_byte_count, read_byte_count = part_result.value, 0, read_byte_count + #part_result.value
				is_last_chunk = #part_result.value < requested_byte_count or read_byte_count == byte_count
				if is_last_chunk then compressed_bytes = compressed_bytes .. suffix end
				dependencies.schedule(continue_reading, dependencies.now_ms())
			end
			--: is(on_part_read, results.ResultCallback(String))
			operation_sequence.set_current_operation(file.read_part({ from_byte = from_byte + read_byte_count, byte_count = requested_byte_count }, on_part_read))
		end
		dependencies.schedule(continue_reading, dependencies.now_ms())
		return operation_sequence.operation
	end }
end

-- Implements File.read_part. open_stream(): Returns a new stream from the beginning. expected_size_bytes: nil if unknown. If more or fewer
-- bytes come, reading fails.
--
-- Reading on, or further ahead, continues the same stream. Going back opens a new one. The calls are carried out one at a time.
function M.create_range_reader(event_loop, open_stream, expected_size_bytes)
	--: is(event_loop, results.EventLoop)
	--: is(open_stream, Function({}, { ChunkStream }))
	--: is(expected_size_bytes, Optional(Number))
	--: returns(Function({ files.Range, results.ResultCallback(String) }, { Operation }))
	-- buffered_bytes: Received, but not returned yet. They begin at buffer_start.
	local stream, buffered_bytes, buffer_start, received_byte_count, is_at_end = nil, "", 0, 0, false
	--: is(stream, Optional(ChunkStream))
	local waiting_reads, is_busy = {}, false
	--: is(waiting_reads, List(Function({}, {})))
	local function restart()
		local previous_stream = stream
		if previous_stream then previous_stream.close_chunk_stream() end
		stream, buffered_bytes, buffer_start, received_byte_count, is_at_end = nil, "", 0, 0, false
	end
	local function start_next_read()
		is_busy = false
		local next_read = table.remove(waiting_reads, 1)
		if next_read then
			is_busy = true
			event_loop.schedule(next_read, event_loop.now_ms())
		end
	end
	return function(range, callback)
		local operation_sequence, parts, remaining_byte_count, next_byte = results.create_operation_sequence(), {}, range.byte_count, range.from_byte
		--: is(parts, List(String))
		local function finish(result)
			--: is(result, results.Result(String))
			start_next_read()
			callback(result)
		end
		--: is(finish, results.ResultCallback(String))
		local function finish_with_error(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			restart()
			finish(error_result)
		end
		local function continue_reading()
			--: returns()
			if operation_sequence.is_canceled() then return finish_with_error({ discriminator = "stopped" }) end
			if buffer_start < next_byte then
				local skipped_byte_count = math.min(next_byte - buffer_start, #buffered_bytes)
				buffered_bytes, buffer_start = buffered_bytes:sub(skipped_byte_count + 1), buffer_start + skipped_byte_count
			end
			if buffer_start == next_byte and #buffered_bytes > 0 then
				local available_bytes = remaining_byte_count < #buffered_bytes and buffered_bytes:sub(1, remaining_byte_count) or buffered_bytes
				parts[#parts + 1], buffered_bytes = available_bytes, buffered_bytes:sub(#available_bytes + 1)
				buffer_start, next_byte, remaining_byte_count = buffer_start + #available_bytes, next_byte + #available_bytes, remaining_byte_count - #available_bytes
			end
			-- If the range ends where the content ends, read the stream to its end, because its checksum is only checked there.
			if is_at_end or remaining_byte_count <= 0 and received_byte_count ~= expected_size_bytes then return finish(results.success(table.concat(parts))) end
			local current_stream = stream or open_stream()
			stream = current_stream
			operation_sequence.set_current_operation(current_stream.read_next_chunk(function(result)
				if result.discriminator ~= "done" then return finish_with_error(result) end
				received_byte_count = received_byte_count + #result.value
				if expected_size_bytes and received_byte_count > expected_size_bytes then return finish_with_error(results.failed(("it's damaged: it unpacks to more than the expected %.0f bytes"):format(expected_size_bytes))) end
				if result.value == "" then
					is_at_end = true
					if expected_size_bytes and received_byte_count < expected_size_bytes then return finish_with_error(results.failed(("it's damaged: it unpacks to only %.0f of %.0f bytes"):format(received_byte_count, expected_size_bytes))) end
				else buffered_bytes = buffered_bytes .. result.value end
				continue_reading()
			end))
		end
		local function start_read()
			if next_byte < buffer_start then restart() end
			continue_reading()
		end
		local size_error = files.find_size_error(range.byte_count)
		if size_error then return results.deliver_later(event_loop, callback, results.failed(size_error)) end
		if is_busy then waiting_reads[#waiting_reads + 1] = start_read
		else
			is_busy = true
			event_loop.schedule(start_read, event_loop.now_ms())
		end
		return operation_sequence.operation
	end
end

M.ChunkStream = ChunkStream
return M
