-- UTF-8 byte strings as code points. Malformed bytes decode as U+FFFD,
-- one per byte as HarfBuzz decodes them, so every byte belongs to exactly
-- one code point.
--
--   decode(s) -> cps, offsets: the code points, and the byte offset (from
--     0) each starts at; offsets[#cps + 1] = #s
--   char(cp) -> the UTF-8 bytes of cp
local M = {}

local byte, char, floor = string.byte, string.char, math.floor

function M.char(cp)
	if cp < 0x80 then return char(cp) end
	if cp < 0x800 then return char(0xC0 + floor(cp / 0x40), 0x80 + cp % 0x40) end
	if cp < 0x10000 then
		return char(0xE0 + floor(cp / 0x1000), 0x80 + floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
	end
	return char(0xF0 + floor(cp / 0x40000), 0x80 + floor(cp / 0x1000) % 0x40, 0x80 + floor(cp / 0x40) % 0x40,
		0x80 + cp % 0x40)
end

-- The code point at byte i of s and the byte after it.
local function at(s, i, n)
	local b = byte(s, i)
	if b < 0x80 then return b, i + 1 end
	local need, cp, min
	if b >= 0xF0 and b < 0xF5 then
		need, cp, min = 3, b - 0xF0, 0x10000
	elseif b >= 0xE0 then
		need, cp, min = 2, b - 0xE0, 0x800
	elseif b >= 0xC2 and b < 0xE0 then
		need, cp, min = 1, b - 0xC0, 0x80
	else
		return 0xFFFD, i + 1
	end
	if b >= 0xF5 or i + need > n then return 0xFFFD, i + 1 end
	for k = 1, need do
		local c = byte(s, i + k)
		if c < 0x80 or c >= 0xC0 then return 0xFFFD, i + 1 end
		cp = cp * 64 + (c - 0x80)
	end
	if cp < min or cp > 0x10FFFF or (cp >= 0xD800 and cp < 0xE000) then return 0xFFFD, i + 1 end
	return cp, i + need + 1
end

function M.decode(s)
	local cps, starts = {}, {}
	local i, n, k = 1, #s, 0
	while i <= n do
		k = k + 1
		starts[k] = i - 1
		local cp, nxt = at(s, i, n)
		cps[k] = cp
		i = nxt
	end
	starts[k + 1] = n
	return cps, starts
end

return M
