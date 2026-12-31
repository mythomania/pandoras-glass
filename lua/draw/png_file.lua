-- Encodes pictures as PNG files, for other programs (PNG, third edition; RFC 1950). draw.png decodes them.
--
--   png_file(memory) -> write; memory: bind.memory
--   write(image, pause, texts, more) -> the bytes of the file. image: { px, w, h } with premultiplied 0xAARRGGBB as in draw.raster, in sRGB. The file
--     only has an alpha channel if the image has transparent pixels. pause (optional): called every few ms, as for create_step_function in sandbox.lua. texts
--     (optional): metadata (11.3.3.2, tEXt), each as "Name\0text", in ASCII
--     more (optional): chunks: others to write before the pixels, each { kind, data }. is_straight: the image isn't premultiplied, so that its values are written exactly. has_color: these chunks say what the colors mean, so sRGB isn't written
local bit = require("bit")
local create_deflate = require("deflate")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local png_chunk = require("draw.png_chunk")

local band, rshift = bit.band, bit.rshift
local floor, min = math.floor, math.min

-- RFC 1950, section 8.2: the largest prime below 65536, and the number of bytes after which the sums have to be reduced modulo it.
local PRIME, AT_ONCE = 65521, 5552
-- Bytes that are compressed at a time.
local PART = 16384

--: Chunk = { chunk_type = String, data = String }
--: PngFileOptions = { chunks = List(Chunk), is_straight = Optional(Boolean), has_color = Optional(Boolean) }

return function(memory)
	--: is(memory, memories.Memory)
	local pack, chunk = create_deflate(memory).deflate_chunk, png_chunk(memory)

	local function four(value)
		--: is(value, Number)
		--: returns(String)
		return string.char(floor(value / 2 ^ 24) % 256, floor(value / 65536) % 256, floor(value / 256) % 256, value % 256)
	end


	local function adler(bytes, count)
		--: is(bytes, memories.Bytes)
		--: is(count, Number)
		--: returns(String)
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

	return function(image, pause, texts, more)
		--: is(more, Optional(PngFileOptions))
		--: is(image, pixel_images.PixelImage)
		--: is(pause, Optional(Function({}, {})))
		--: is(texts, Optional(List(String)))
		local px, w, h, is_opaque, is_straight = image.pixels, image.width, image.height, true, more ~= nil and more.is_straight == true
		for i = 0, w * h - 1 do
			if rshift(px:get(i), 24) ~= 255 then
				is_opaque = false
				break
			end
		end
		local size = is_opaque and 3 or 4
		local row = 1 + w * size
		local bytes = memory.Bytes(row * h)
		-- Stores each row as differences to the previous pixel, which makes both photographs and flat graphics compress better.
		for y = 0, h - 1 do
			local offset, before_r, before_g, before_b, before_a = y * row, 0, 0, 0, 0
			bytes:set(offset, 1)
			offset = offset + 1
			for x = 0, w - 1 do
				local v = px:get(y * w + x)
				local a, r, g, b = rshift(v, 24), band(rshift(v, 16), 255), band(rshift(v, 8), 255), band(v, 255)
				if a ~= 255 and a ~= 0 and not is_straight then
					r, g, b = min(255, floor(r * 255 / a + 0.5)), min(255, floor(g * 255 / a + 0.5)), min(255, floor(b * 255 / a + 0.5))
				end
				bytes:set(offset, band(r - before_r, 255))
				bytes:set(offset + 1, band(g - before_g, 255))
				bytes:set(offset + 2, band(b - before_b, 255))
				if not is_opaque then bytes:set(offset + 3, band(a - before_a, 255)) end
				offset, before_r, before_g, before_b, before_a = offset + size, r, g, b, a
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
		local said = more and more.has_color and "" or chunk("sRGB", "\0")
		for _, one in ipairs(more and more.chunks or {}) do said = said .. chunk(one.chunk_type, one.data) end
		for _, one in ipairs(texts or {}) do said = said .. chunk("tEXt", one) end
		return "\137PNG\r\n\26\n" .. chunk("IHDR", four(w) .. four(h) .. "\8" .. (is_opaque and "\2" or "\6") .. "\0\0\0")
			.. said .. chunk("IDAT", "\120\1" .. table.concat(parts) .. adler(bytes, all)) .. chunk("IEND", "")
	end
end
