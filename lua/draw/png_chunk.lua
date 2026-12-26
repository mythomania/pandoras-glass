-- A chunk of a PNG file (PNG, third edition, 5.3).
--
--   png_chunk(memory) -> chunk(kind, data) -> its bytes: length, kind, data and checksum
local inflates = require("inflate")
local memories = require("bind.memory")

local floor = math.floor

local function four(value)
	--: is(value, Number)
	return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
end

return function(memory)
	--: is(memory, memories.Memory)
	local crc32 = inflates(memory).crc32
	local function chunk(kind, data)
		--: is(kind, String); is(data, String)
		return four(#data) .. kind .. data .. four(crc32(crc32(0, kind), data) % 2 ^ 32)
	end
	--: is_function(chunk, { String, String }, { String })
	return chunk
end
