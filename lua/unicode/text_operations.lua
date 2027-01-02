-- Operations on texts that have the same result in UTF-8 and in UTF-16, for code that also runs in a page. There,
-- page/unicode/text_operations.js replaces this file. No operation returns a position, and byte counts
-- and offsets are those in UTF-8.
local utf8 = require("unicode.utf8")

local M = {}

function M.starts_with(text, prefix)
	--: is(text, String)
	--: is(prefix, String)
	--: returns(Boolean)
	return text:sub(1, #prefix) == prefix
end

-- Returns the text after the prefix, or nil if the text doesn't start with it.
function M.strip_prefix(text, prefix)
	--: is(text, String)
	--: is(prefix, String)
	--: returns(Optional(String))
	return M.starts_with(text, prefix) and text:sub(#prefix + 1) or nil
end

-- Returns the text with the first occurrence of `searched`, taken literally, replaced. The text itself if there is none.
function M.replace_first_occurrence(text, searched, replacement)
	--: is(text, String)
	--: is(searched, String)
	--: is(replacement, String)
	--: returns(String)
	local first_byte, last_byte = text:find(searched, 1, true)
	if not first_byte or not last_byte then return text end
	return text:sub(1, first_byte - 1) .. replacement .. text:sub(last_byte + 1)
end

-- Converts A to Z to lowercase, and nothing else.
function M.lowercase_ascii(text)
	--: is(text, String)
	--: returns(String)
	return text:lower()
end

-- Converts a to z to uppercase, and nothing else.
function M.uppercase_ascii(text)
	--: is(text, String)
	--: returns(String)
	return text:upper()
end

-- Returns whether the text consists of one or more repetitions of `part`.
function M.is_repetition_of(text, part)
	--: is(text, String)
	--: is(part, String)
	--: returns(Boolean)
	local repetition_count = #text / #part
	return part ~= "" and repetition_count >= 1 and repetition_count % 1 == 0 and text == part:rep(repetition_count)
end

-- Returns the length in bytes that the text has in UTF-8.
function M.utf8_byte_count(text)
	--: is(text, String)
	--: returns(Number)
	return #text
end

-- Returns the first `count` code points, or the whole text if it has fewer.
function M.first_code_points(text, count)
	--: is(text, String)
	--: is(count, Number)
	--: returns(String)
	local _, byte_offsets = utf8.decode_lossy(text)
	return text:sub(1, byte_offsets[count + 1] or #text)
end

-- Returns the last `count` code points, or the whole text if it has fewer.
function M.last_code_points(text, count)
	--: is(text, String)
	--: is(count, Number)
	--: returns(String)
	local _, byte_offsets = utf8.decode_lossy(text)
	local start_offset = byte_offsets[#byte_offsets - count]
	return start_offset and text:sub(start_offset + 1) or text
end

-- Splits the text at byte offsets in UTF-8, which must be in ascending order and between code points. Returns one part more than there are
-- offsets.
function M.split_at_utf8_byte_offsets(text, byte_offsets)
	--: is(text, String)
	--: is(byte_offsets, List(Number))
	--: returns(List(String))
	local parts, part_start = {}, 0
	--: is(parts, List(String))
	for i, byte_offset in ipairs(byte_offsets) do parts[i], part_start = text:sub(part_start + 1, byte_offset), byte_offset end
	parts[#parts + 1] = text:sub(part_start + 1)
	return parts
end

return M
