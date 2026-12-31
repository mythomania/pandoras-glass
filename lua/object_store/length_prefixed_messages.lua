-- Sends messages over a byte stream. Each message is preceded by its length in bytes, as decimal digits and a colon.
--
-- The messages between a program and the worker process of a store (object_store.store_worker) start with a letter:
--   To the worker: "t": there may be work. "s": sync everything that was written so far to the disk. "c<name>\0<path>": store a content,
--     see create_store_step_function in object_store.content_files; "\0<path>" can be missing.
--   From the worker: "s": synced. "t": a field is now sorted. "c<hash><size>": the content was stored. "x<error message>": it couldn't be
--     stored. "e<error message>": the worker ends. Responses to "s" come in the order of the requests, and so do those to "c".
local M = {}

function M.encode_message(text)
	--: is(text, String)
	--: returns(String)
	return ("%d:"):format(#text) .. text
end

-- Returns decode(bytes), which takes the next bytes of the stream, split anywhere, and returns the messages that are now complete.
function M.create_message_decoder()
	--: returns(Function({ String }, { List(String) }))
	-- required_byte_count: Until so many bytes are buffered, nothing can be complete. Avoids copying a long message with each chunk.
	local parts, buffered_byte_count, required_byte_count = {}, 0, 0
	--: is(parts, List(String))
	return function(bytes)
		--: is(bytes, String)
		local messages, message_start = {}, 1
		--: is(messages, List(String))
		parts[#parts + 1], buffered_byte_count = bytes, buffered_byte_count + #bytes
		if buffered_byte_count < required_byte_count then return messages end
		local buffered_bytes = table.concat(parts)
		required_byte_count = 0
		while true do
			local length_digits, text_start_digits = buffered_bytes:match("^(%d+):()", message_start)
			local length, text_start = tonumber(length_digits), tonumber(text_start_digits)
			if not length or not text_start then break end
			if text_start + length - 1 > #buffered_bytes then
				required_byte_count = text_start + length - message_start
				break
			end
			messages[#messages + 1] = buffered_bytes:sub(text_start, text_start + length - 1)
			message_start = text_start + length
		end
		buffered_bytes = buffered_bytes:sub(message_start)
		parts, buffered_byte_count = { buffered_bytes }, #buffered_bytes
		return messages
	end
end

return M
