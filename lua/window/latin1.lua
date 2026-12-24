-- ISO 8859-1 (Latin-1) to and from UTF-8, for selections offered as
-- STRING, whose text is Latin-1 (ICCCM).
local M = {}

local char = string.char

-- The characters from 0x80 on.
local as_utf8, as_latin1 = {}, {}
for first = 0xc0, 0xc3 do
	for second = 0x80, 0xbf do
		local utf8, latin1 = char(first, second), char((first - 0xc0) * 64 + second - 0x80)
		as_latin1[utf8] = latin1
		-- 0xc0 and 0xc1 only begin overlong forms of ASCII.
		if first >= 0xc2 then as_utf8[latin1] = utf8 end
	end
end

function M.to_utf8(s)
	--: is(s, String)
	return (s:gsub("[\128-\255]", as_utf8))
end

-- Characters Latin-1 lacks become "?".
function M.from_utf8(s)
	--: is(s, String)
	return (s:gsub("[\192-\255][\128-\191]*", function(c) return as_latin1[c] or "?" end))
end

return M
