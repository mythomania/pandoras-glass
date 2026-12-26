-- Pictures as PNG files, for other programs (PNG, third edition; RFC 1950). draw.png reads them.
--
--   png_file(memory) -> write; memory: bind.memory
--   write(image, pause, texts) -> the bytes of the file. image: { px, w, h } with the premultiplied 0xAARRGGBB of draw.raster, in sRGB. Without
--     transparent pixels it has none of that in it, either. pause (optional): called every few ms, as sandbox.lua's in_pieces has it. texts
--     (optional): what it says about itself (11.3.3.2, tEXt), each as "Name\0text", in ASCII
local bit = require("bit")
local deflates = require("deflate")
local inflates = require("inflate")
local memories = require("bind.memory")
local raster = require("draw.raster")

local band, rshift = bit.band, bit.rshift
local floor, min = math.floor, math.min

-- RFC 1950, section 8.2: the largest prime below 65536, and after how many bytes a sum has to be taken modulo it.
local PRIME, AT_ONCE = 65521, 5552
-- How much is compressed at once (bytes).
local PART = 16384

return function(memory)
	--: is(memory, memories.Memory)
	local pack, crc32 = deflates(memory).pack, inflates(memory).crc32

	local function four(value)
		--: is(value, Number)
		return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
	end

	local function chunk(kind, data)
		--: is(kind, String)
		--: is(data, String)
		return four(#data) .. kind .. data .. four(crc32(crc32(0, kind), data) % 2 ^ 32)
	end

	local function adler(bytes, count)
		--: is(bytes, memories.Bytes)
		--: is(count, Number)
		local a, b, at = 1, 0, 0
		while at < count do
			local stop = min(count, at + AT_ONCE)
			for i = at, stop - 1 do
				a = a + bytes:get(i)
				b = b + a
			end
			a, b, at = a % PRIME, b % PRIME, stop
		end
		return four(b * 65536 + a)
	end

	return function(image, pause, texts)
		--: is(image, raster.Image)
		--: is(pause, Optional(Function({}, {})))
		--: is(texts, Optional(List(String)))
		local px, w, h, is_opaque = image.px, image.w, image.h, true
		for i = 0, w * h - 1 do
			if rshift(px:get(i), 24) ~= 255 then
				is_opaque = false
				break
			end
		end
		local size = is_opaque and 3 or 4
		local row = 1 + w * size
		local bytes = memory.Bytes(row * h)
		-- Each row as the differences to the pixel before, which photographs and flat pictures both compress better with.
		for y = 0, h - 1 do
			local at, before_r, before_g, before_b, before_a = y * row, 0, 0, 0, 0
			bytes:set(at, 1)
			at = at + 1
			for x = 0, w - 1 do
				local v = px:get(y * w + x)
				local a, r, g, b = rshift(v, 24), band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)
				if a ~= 255 and a ~= 0 then
					r, g, b = min(255, floor(r * 255 / a + 0.5)), min(255, floor(g * 255 / a + 0.5)), min(255, floor(b * 255 / a + 0.5))
				end
				bytes:set(at, band(r - before_r, 255))
				bytes:set(at + 1, band(g - before_g, 255))
				bytes:set(at + 2, band(b - before_b, 255))
				if not is_opaque then bytes:set(at + 3, band(a - before_a, 255)) end
				at, before_r, before_g, before_b, before_a = at + size, r, g, b, a
			end
			if pause and y % 32 == 31 then pause() end
		end
		local parts, all = {}, row * h
		--: is(parts, List(String))
		for at = 0, all - 1, PART do
			local count = min(PART, all - at)
			parts[#parts + 1] = pack(bytes:text(at, count), at + count == all)
			if pause then pause() end
		end
		local said = ""
		for _, one in ipairs(texts or {}) do said = said .. chunk("tEXt", one) end
		return "\137PNG\r\n\26\n" .. chunk("IHDR", four(w) .. four(h) .. "\8" .. (is_opaque and "\2" or "\6") .. "\0\0\0")
			.. chunk("sRGB", "\0") .. said .. chunk("IDAT", "\120\1" .. table.concat(parts) .. adler(bytes, all)) .. chunk("IEND", "")
	end
end
