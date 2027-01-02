-- Encodes images that are in memory as a whole as PNG files (PNG, third edition; RFC 1950).
-- draw.png_row_encoder writes larger ones in parts.
local bit = require("bit")
local create_deflate = require("deflate")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local png_chunks = require("draw.png_chunk")

local band, rshift = bit.band, bit.rshift
local floor, min = math.floor, math.min

-- pause: called every few milliseconds, as create_step_function in sandbox.lua needs it. nil: the image is encoded without a pause.
-- chunks: written before the pixels. The colors are sRGB, unless one of these says something else. nil: none.
-- has_straight_alpha: whether the pixels are not premultiplied, so that their values are written exactly. nil: they are premultiplied.
--: PngEncodingOptions = {
--:   pause = Optional(Function({}, {})), chunks = Optional(List(png_chunks.PngChunk)), has_straight_alpha = Optional(Boolean),
--: }
--: is_data_type(PngEncodingOptions)
-- The file only has an alpha channel if the image has pixels that aren't opaque.
--: PngEncoder = { encode_image = Function({ pixel_images.PixelImage, PngEncodingOptions }, { String }) }

local COMPRESSED_PART_BYTES, ROWS_PER_PAUSE = 16384, 32
-- The filter type "Sub" (9.2): each byte is stored as its difference to the previous pixel, which compresses
-- photographs and flat graphics better.
local FILTER_TYPE_SUB = 1

return function(memory)
	--: is(memory, memories.Memory)
	--: returns(PngEncoder)
	local deflate_chunk, chunk_encoder = create_deflate(memory).deflate_chunk, png_chunks.create_encoder(memory)

	return { encode_image = function(image, options)
		local pixels, width, height, pause, is_opaque = image.pixels, image.width, image.height, options.pause, true
		for index = 0, width * height - 1 do
			if rshift(pixels:get(index), 24) ~= 255 then
				is_opaque = false
				break
			end
		end
		local bytes_per_pixel = is_opaque and 3 or 4
		local bytes_per_row = 1 + width * bytes_per_pixel
		local size_bytes = bytes_per_row * height
		local bytes = memory.Bytes(size_bytes)
		for y = 0, height - 1 do
			local offset, previous_red, previous_green, previous_blue, previous_alpha = y * bytes_per_row, 0, 0, 0, 0
			bytes:set(offset, FILTER_TYPE_SUB)
			offset = offset + 1
			for x = 0, width - 1 do
				local color = pixels:get(y * width + x)
				local alpha, red, green, blue = rshift(color, 24), band(rshift(color, 16), 255), band(rshift(color, 8), 255), band(color, 255)
				if alpha ~= 255 and alpha ~= 0 and not options.has_straight_alpha then
					red, green = min(255, floor(red * 255 / alpha + 0.5)), min(255, floor(green * 255 / alpha + 0.5))
					blue = min(255, floor(blue * 255 / alpha + 0.5))
				end
				bytes:set(offset, band(red - previous_red, 255))
				bytes:set(offset + 1, band(green - previous_green, 255))
				bytes:set(offset + 2, band(blue - previous_blue, 255))
				if not is_opaque then bytes:set(offset + 3, band(alpha - previous_alpha, 255)) end
				offset, previous_red, previous_green, previous_blue, previous_alpha = offset + bytes_per_pixel, red, green, blue, alpha
			end
			if pause and y % ROWS_PER_PAUSE == ROWS_PER_PAUSE - 1 then pause() end
		end
		local compressed_parts = {} --: is(compressed_parts, List(String))
		for offset = 0, size_bytes - 1, COMPRESSED_PART_BYTES do
			local count = min(COMPRESSED_PART_BYTES, size_bytes - offset)
			compressed_parts[#compressed_parts + 1] = deflate_chunk(bytes:text(offset, count), offset + count == size_bytes)
			if pause then pause() end
		end
		local checksum = png_chunks.encode_adler32(png_chunks.update_adler32(1, 0, bytes, 0, size_bytes))
		-- 11.2.1: 8 bits per channel, and truecolor with or without alpha.
		local header = png_chunks.encode_u32(width) .. png_chunks.encode_u32(height) .. "\8" .. (is_opaque and "\2" or "\6") .. "\0\0\0"
		return png_chunks.SIGNATURE .. chunk_encoder.encode_chunk("IHDR", header)
			.. png_chunks.encode_leading_chunks(chunk_encoder, options.chunks or {})
			.. chunk_encoder.encode_chunk("IDAT", "\120\1" .. table.concat(compressed_parts) .. checksum) .. chunk_encoder.encode_chunk("IEND", "")
	end }
end
