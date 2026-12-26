-- Values in Wayland messages: 32-bit words in native (here little-endian)
-- order, strings with their length and a zero byte padded to words. Offsets
-- are in bytes, from 0.
local M = {}

-- What the registry has announced. name: a number, which stands for it.
--: Global = { name = Number, interface = String, version = Number }

local floor = math.floor

function M.u32(v)
	v = v % 4294967296
	return string.char(v % 256, floor(v / 256) % 256, floor(v / 65536) % 256, floor(v / 16777216) % 256)
end

function M.string(s)
	--: is(s, String)
	local n = #s + 1
	return M.u32(n) .. s .. "\0" .. string.rep("\0", (4 - n % 4) % 4)
end

-- Fails if s ends before.
function M.read_u32(s, o)
	--: is(s, String)
	local a, b, c, d = s:byte(o + 1, o + 4)
	if not (a and b and c and d) then error("a Wayland message ends too early") end
	return a + b * 256 + c * 65536 + d * 16777216
end

function M.read_i32(s, o)
	local v = M.read_u32(s, o)
	return v >= 2147483648 and v - 4294967296 or v
end

-- A signed 24.8 fixed-point number.
function M.read_fixed(s, o) return M.read_i32(s, o) / 256 end

-- The string at o and the offset after it.
function M.read_string(s, o)
	--: is(s, String)
	local n = M.read_u32(s, o)
	return s:sub(o + 5, o + 4 + n - 1), o + 4 + n + (4 - n % 4) % 4
end

return M
