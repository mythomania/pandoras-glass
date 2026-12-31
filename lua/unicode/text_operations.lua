-- Operations on text that mean the same in UTF-8 and in UTF-16, for code that also runs in a page. There,
-- page/unicode/text_operations.js stands for this file. No position ever comes out of them, and no length but that of size.
--
--   starts(text, beginning) -> whether it begins with that
--   after(text, beginning) -> what follows that beginning, or nil if it begins with something else
--   fold(text) -> with small letters for A to Z, and nothing else changed
--   capital(text) -> with capital letters for a to z, and nothing else changed
--   repeats(text, part) -> whether it is part again and again, at least once
--   size(text) -> how many bytes it takes in UTF-8, to know how much is kept
--   first(text, count) -> its first characters, that many or all it has; characters are those of Unicode
--   last(text, count) -> its last characters, likewise
--   split_at_bytes(text, positions) -> its parts, cut where so many bytes of UTF-8 are before; positions: never falling, and each between two characters
local utf8 = require("unicode.utf8")

local M = {}

function M.starts(text, beginning)
	--: is(text, String)
	--: is(beginning, String)
	--: returns(Boolean)
	return text:sub(1, #beginning) == beginning
end

function M.strip_prefix(text, beginning)
	--: is(text, String)
	--: is(beginning, String)
	--: returns(Optional(String))
	return M.starts(text, beginning) and text:sub(#beginning + 1) or nil
end

function M.fold(text)
	--: is(text, String)
	--: returns(String)
	return text:lower()
end

function M.capital(text)
	--: is(text, String)
	--: returns(String)
	return text:upper()
end

function M.is_repetition_of(text, part)
	--: is(text, String)
	--: is(part, String)
	--: returns(Boolean)
	local times = #text / #part
	return part ~= "" and times >= 1 and times % 1 == 0 and text == part:rep(times)
end

function M.size(text)
	--: is(text, String)
	--: returns(Number)
	return #text
end

function M.first_characters(text, count)
	--: is(text, String)
	--: is(count, Number)
	--: returns(String)
	local _, starts = utf8.decode(text)
	return text:sub(1, starts[count + 1] or #text)
end

function M.last_characters(text, count)
	--: is(text, String)
	--: is(count, Number)
	--: returns(String)
	local _, starts = utf8.decode(text)
	local first = starts[#starts - count]
	return first and text:sub(first + 1) or text
end

function M.split_at_bytes(text, positions)
	--: is(text, String)
	--: is(positions, List(Number))
	--: returns(List(String))
	local parts, from = {}, 0
	--: is(parts, List(String))
	for i, to in ipairs(positions) do parts[i], from = text:sub(from + 1, to), to end
	parts[#parts + 1] = text:sub(from + 1)
	return parts
end

return M
