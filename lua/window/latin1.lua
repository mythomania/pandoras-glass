-- ISO 8859-1 (Latin-1) to and from UTF-8, for selections offered as
-- STRING, whose text is Latin-1 (ICCCM).
local M = {}

local char = string.char

-- The characters from 0x80 on.
local as_utf8, as_latin1 = {}, {}
for code = 0x80, 0xff do
	local utf8, latin1 = char(0xc0 + math.floor(code / 64), 0x80 + code % 64), char(code)
	as_utf8[latin1], as_latin1[utf8] = utf8, latin1
end

function M.to_utf8(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub("[\128-\255]", as_utf8))
end

-- Characters that Latin-1 lacks and invalid UTF-8 become "?".
function M.from_utf8(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub("[\192-\255][\128-\191]*", function(c) return as_latin1[c] or "?" end))
end

return M
