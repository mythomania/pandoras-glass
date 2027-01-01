-- Random access to the entries of an archive that can only be read sequentially (files.libarchive). All readers share one pass, so reading the files in order needs only one. Going back,
-- or reading two at the same time, starts again from the beginning.
--
--   entries(tools, open) -> stream(index) -> a files.decompressed_random_access Stream of the content of the index-th entry. open() -> an Archive of files.libarchive at its beginning
local libarchives = require("files.libarchive")
local results = require("results")
local random_access = require("files.decompressed_random_access")

return function(tools, open_archive)
	--: is(tools, results.EventLoop)
	--: is(open_archive, Function({}, { libarchives.Archive }))
	-- at: the index of the current entry. given: how many bytes of its content were read
	local archive, current_entry_index, entry_bytes_read = nil, 0, 0
	--: is(archive, Optional(libarchives.Archive))
	local waiting_reads, is_busy = {}, false
	--: is(waiting_reads, List(Function({}, {})))
	local function restart()
		if archive then archive.close() end
		archive, current_entry_index, entry_bytes_read = nil, 0, 0
	end
	local function finish_read()
		is_busy = false
		local next_read = table.remove(waiting_reads, 1)
		if next_read then
			is_busy = true
			tools.schedule(next_read, tools.now_ms())
		end
	end
	return function(entry_index)
		--: is(entry_index, Number)
		-- How many bytes this stream has returned.
		local stream_bytes_read, is_closed = 0, false
		local stream = { close = function() is_closed = true end, read = function(callback)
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
				if archive and (archive.is_closed() or current_entry_index > entry_index or current_entry_index == entry_index and entry_bytes_read > stream_bytes_read) then restart() end
				local current_archive = archive or open_archive()
				archive = current_archive
				if current_entry_index < entry_index then
					return operation_sequence.set_current_operation(current_archive.next_entry(function(result)
						if result.discriminator == "done" and result.value.entry then
							current_entry_index, entry_bytes_read = current_entry_index + 1, 0
							return continue_reading()
						end
						restart()
						if result.discriminator == "done" then finish_with_result(results.failed("it's no longer in the archive")) else finish_with_result(result) end
					end))
				end
				operation_sequence.set_current_operation(current_archive.read(function(result)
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
				tools.schedule(continue_reading, tools.now_ms())
			end
			return operation_sequence.operation
		end } --: is(stream, random_access.Stream)
		return stream
	end
end
