-- What a program and the process that helps it with a store say to each other: texts, each with its length before it, as a socket keeps no
-- borders between them.
--
--   messages.framed(text) -> what is sent for it
--   messages.reader() -> read(bytes) -> the messages that are whole now, however the bytes were cut
-- The first letter says what it is.
--   To the helper: "t" there may be something to do; "s" all that was written until now has to be on the disk; "c<name>\0<path>" a new
--     content (object_store.blob_files:taking), the path may be missing
--   From it: "s" it is; "t" something is sorted that wasn't; "c<hash><size>" the next content is in, "x<why>" the next one can't be; "e<why>"
--     it ends. Answers of a kind come in the order of what was asked
local M = {}

function M.encode_message(text)
	--: is(text, String)
	--: returns(String)
	return ("%d:"):format(#text) .. text
end

function M.create_message_decoder()
	-- wanted: how many bytes there have to be before there is anything to do, so that a long message isn't copied with each piece of it that comes.
	local parts, size, wanted = {}, 0, 0
	--: is(parts, List(String))
	return function(bytes)
		--: is(bytes, String)
		local list, at = {}, 1
		--: is(list, List(String))
		parts[#parts + 1], size = bytes, size + #bytes
		if size < wanted then return list end
		local rest = table.concat(parts)
		wanted = 0
		while true do
			local count, after = rest:match("^(%d+):()", at)
			local length, from = tonumber(count), tonumber(after)
			if not length or not from then break end
			if from + length - 1 > #rest then
				wanted = from + length - at
				break
			end
			list[#list + 1] = rest:sub(from, from + length - 1)
			at = from + length
		end
		rest = rest:sub(at)
		parts, size = { rest }, #rest
		return list
	end
end

return M
