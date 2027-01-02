-- Random access to the entries of an archive that can only be read sequentially (files.libarchive). All streams share one pass through the
-- archive, so reading the entries in order needs only one. Reading an earlier entry, or two at the same time, starts again from the
-- beginning.
local libarchives = require("files.libarchive")
local results = require("results")
local random_access = require("files.decompressed_random_access")

-- open_archive(): Returns the archive at its beginning.
-- Returns a function that creates the stream of an entry from its index.
return function(event_loop, open_archive)
	--: is(event_loop, results.EventLoop)
	--: is(open_archive, Function({}, { libarchives.SequentialArchive }))
	--: returns(Function({ Number }, { random_access.ChunkStream }))
	-- entry_bytes_read: How much of the content of the current entry was read.
	local archive, current_entry_index, entry_bytes_read = nil, 0, 0
	--: is(archive, Optional(libarchives.SequentialArchive))
	local waiting_reads, is_busy = {}, false
	--: is(waiting_reads, List(Function({}, {})))
	local function restart()
		if archive then archive.close_archive() end
		archive, current_entry_index, entry_bytes_read = nil, 0, 0
	end
	local function finish_read()
		is_busy = false
		local next_read = table.remove(waiting_reads, 1)
		if next_read then
			is_busy = true
			event_loop.schedule(next_read, event_loop.now_ms())
		end
	end
	return function(entry_index)
		--: is(entry_index, Number)
		local stream_bytes_read, is_closed = 0, false
		local stream = { close_chunk_stream = function() is_closed = true end, read_next_chunk = function(callback)
			local operation_sequence = results.create_operation_sequence()
			local function finish_with_result(result)
				--: is(result, results.Result(String))
				finish_read()
				callback(result)
			end
			--: is(finish_with_result, results.ResultCallback(String))
			local function continue_reading()
				--: returns()
				if operation_sequence.is_canceled() or is_closed then return finish_with_result({ discriminator = "stopped" }) end
				if archive and (archive.is_archive_closed() or current_entry_index > entry_index or current_entry_index == entry_index and entry_bytes_read > stream_bytes_read) then restart() end
				local current_archive = archive or open_archive()
				archive = current_archive
				if current_entry_index < entry_index then
					return operation_sequence.set_current_operation(current_archive.read_next_entry(function(result)
						if result.discriminator == "done" and result.value.entry then
							current_entry_index, entry_bytes_read = current_entry_index + 1, 0
							return continue_reading()
						end
						restart()
						if result.discriminator == "done" then finish_with_result(results.failed("it's no longer in the archive")) else finish_with_result(result) end
					end))
				end
				operation_sequence.set_current_operation(current_archive.read_content_chunk(function(result)
					if result.discriminator ~= "done" then
						restart()
						return finish_with_result(result)
					end
					local previous_bytes_read = entry_bytes_read
					entry_bytes_read = entry_bytes_read + #result.value
					if result.value ~= "" and entry_bytes_read <= stream_bytes_read then return continue_reading() end
					local new_bytes = result.value:sub(math.max(0, stream_bytes_read - previous_bytes_read) + 1)
					stream_bytes_read = math.max(stream_bytes_read, entry_bytes_read)
					finish_with_result(results.success(new_bytes))
				end))
			end
			if is_busy then waiting_reads[#waiting_reads + 1] = continue_reading
			else
				is_busy = true
				event_loop.schedule(continue_reading, event_loop.now_ms())
			end
			return operation_sequence.operation
		end } --: is(stream, random_access.ChunkStream)
		return stream
	end
end
