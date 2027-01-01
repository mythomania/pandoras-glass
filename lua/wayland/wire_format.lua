-- Encodes and decodes the arguments of Wayland messages: 32-bit words in native byte order, which is little-endian here, and strings.
-- Offsets are in bytes, from 0. The read functions raise an error if the payload ends too early.
local M = {}

-- A global that the registry has announced. name: Its numeric name.
--: Global = { name = Number, interface = String, version = Number }

local floor = math.floor

-- Encodes a signed or unsigned integer.
function M.u32(value)
	--: is(value, Number)
	--: returns(String)
	value = value % 4294967296
	return string.char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 16777216) % 256)
end

function M.string(text)
	--: is(text, String)
	--: returns(String)
	local size = #text + 1
	return M.u32(size) .. text .. "\0" .. string.rep("\0", (4 - size % 4) % 4)
end

function M.read_u32(payload, offset)
	--: is(payload, String); is(offset, Number)
	--: returns(Number)
	local a, b, c, d = payload:byte(offset + 1, offset + 4)
	if not (a and b and c and d) then error("a Wayland message ends too early") end
	return a + b * 256 + c * 65536 + d * 16777216
end

function M.read_i32(payload, offset)
	--: is(payload, String); is(offset, Number)
	--: returns(Number)
	local value = M.read_u32(payload, offset)
	return value >= 2147483648 and value - 4294967296 or value
end

-- Decodes a signed 24.8 fixed-point number.
function M.read_fixed(payload, offset)
	--: is(payload, String); is(offset, Number)
	--: returns(Number)
	return M.read_i32(payload, offset) / 256
end

-- Returns the string, and the offset of the next argument.
function M.read_string(payload, offset)
	--: is(payload, String); is(offset, Number)
	--: returns(String, Number)
	local size = M.read_u32(payload, offset)
	return payload:sub(offset + 5, offset + 4 + size - 1), offset + 4 + size + (4 - size % 4) % 4
end

return M
