-- Converts between ISO 8859-1 (Latin-1) and UTF-8, for clipboard data of the type STRING, whose text is Latin-1 (ICCCM).
local M = {}

local char = string.char

-- Only for the characters from 0x80.
local utf8_by_latin1, latin1_by_utf8 = {}, {}
for code_point = 0x80, 0xff do
	local utf8, latin1 = char(0xc0 + math.floor(code_point / 64), 0x80 + code_point % 64), char(code_point)
	utf8_by_latin1[latin1], latin1_by_utf8[utf8] = utf8, latin1
end

function M.to_utf8(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[\128-\255]", utf8_by_latin1))
end

-- Characters that Latin-1 lacks and invalid UTF-8 become "?".
function M.from_utf8(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[\192-\255][\128-\191]*", function(character) return latin1_by_utf8[character] or "?" end))
end

return M
