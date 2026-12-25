-- What a program and the process that helps it with a store say to each other: texts, each with its length before it, as a socket keeps no
-- borders between them.
--
--   messages.framed(text) -> what is sent for it
--   messages.reader() -> read(bytes) -> the messages that are whole now, however the bytes were cut
-- The first letter says what it is.
--   To the helper: "t" there may be something to do; "s" all that was written until now has to be on the disk; "c<name>\0<path>" a new
--     content (things.contents:taking), the path may be missing
--   From it: "s" it is; "t" something is sorted that wasn't; "c<hash><size>" the next content is in, "x<why>" the next one can't be; "e<why>"
--     it ends. Answers of a kind come in the order of what was asked
local M = {}

function M.framed(text)
	--: is(text, String)
	return ("%d:"):format(#text) .. text
end

function M.reader()
	local rest = ""
	return function(bytes)
		--: is(bytes, String)
		rest = rest .. bytes
		local list, at = {}, 1
		--: is(list, List(String))
		while true do
			local count, after = rest:match("^(%d+):()", at)
			local size, from = tonumber(count), tonumber(after)
			if not size or not from or from + size - 1 > #rest then break end
			list[#list + 1] = rest:sub(from, from + size - 1)
			at = from + size
		end
		rest = rest:sub(at)
		return list
	end
end

return M
