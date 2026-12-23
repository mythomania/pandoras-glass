-- Values in Wayland messages: 32-bit words in native (here little-endian)
-- order, strings with their length and a zero byte padded to words. Offsets
-- are in bytes, from 0.
local M = {}

local floor = math.floor

function M.u32(v)
	v = v % 4294967296
	return string.char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256)
end

function M.string(s)
	local n = #s + 1
	return M.u32(n) .. s .. "\0" .. string.rep("\0", (4 - n % 4) % 4)
end

function M.read_u32(s, o)
	return s:byte(o + 1) + s:byte(o + 2) * 256 + s:byte(o + 3) * 65536 + s:byte(o + 4) * 16777216
end

function M.read_i32(s, o)
	local v = M.read_u32(s, o)
	return v >= 2147483648 and v - 4294967296 or v
end

-- A signed 24.8 fixed-point number.
function M.read_fixed(s, o) return M.read_i32(s, o) / 256 end

-- The string at o and the offset after it.
function M.read_string(s, o)
	local n = M.read_u32(s, o)
	return s:sub(o + 5, o + 4 + n - 1), o + 4 + n + (4 - n % 4) % 4
end

return M
