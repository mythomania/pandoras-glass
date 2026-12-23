-- ISO 8859-1 (Latin-1) to and from UTF-8, for selections offered as
-- STRING, whose text is Latin-1 (ICCCM).
local M = {}

function M.to_utf8(s)
	return (s:gsub("[\128-\255]", function(c)
		local b = c:byte()
		return string.char(0xc0 + math.floor(b / 64), 0x80 + b % 64)
	end))
end

-- Characters Latin-1 lacks become "?".
function M.from_utf8(s)
	return (s:gsub("[\192-\255][\128-\191]*", function(c)
		local b1, b2 = c:byte(1, 2)
		if #c == 2 and b1 < 0xc4 then return string.char((b1 % 32) * 64 + b2 % 64) end
		return "?"
	end))
end

return M
