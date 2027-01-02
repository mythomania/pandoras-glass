-- Encodes images in memory as QOI files (https://qoiformat.org/qoi-specification.pdf), which takes a small fraction of the
-- time that PNG takes.
local bit = require("bit")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift

local OP_INDEX, OP_DIFF, OP_LUMA, OP_RUN, OP_RGB, OP_RGBA = 0, 0x40, 0x80, 0xc0, 0xfe, 0xff
local MAX_RUN, HEADER_BYTES, END_MARKER = 62, 14, "\0\0\0\0\0\0\0\1"
local PIXELS_BETWEEN_PAUSES = 65536

local M = {}

-- image: every pixel is either opaque or fully transparent (all four channels 0), as the pixels of a screenshot are. The file
-- is in sRGB, with an alpha channel only if a pixel is transparent. pause: called regularly, as a large image takes a fraction of
-- a second.
function M.encode_binary_alpha_image_as_qoi(memory, image, pause)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage); is(pause, Function({}, {}))
	--: returns(String)
	local pixels, width, height = image.pixels, image.width, image.height
	local pixel_count = width * height
	-- The worst case is 5 bytes for each pixel.
	local bytes = memory.Bytes(HEADER_BYTES + pixel_count * 5 + #END_MARKER)
	local function put_u32(offset, value)
		--: is(offset, Number); is(value, Number)
		--: returns()
		for index = 0, 3 do bytes:set(offset + index, band(rshift(value, 24 - 8 * index), 255)) end
	end
	bytes:write_string(0, "qoif")
	put_u32(4, width)
	put_u32(8, height)
	bytes:set(13, 0)
	local has_transparent_pixels = false
	-- The pixels that were seen, by their hash. As the specification says, an empty entry is transparent black.
	local seen = memory.UInt32s(64)
	local offset, previous, run = HEADER_BYTES, 0xff000000, 0
	for index = 0, pixel_count - 1 do
		if index % PIXELS_BETWEEN_PAUSES == PIXELS_BETWEEN_PAUSES - 1 then pause() end
		local pixel = pixels:get(index)
		if pixel == previous then
			run = run + 1
			if run == MAX_RUN then
				bytes:set(offset, OP_RUN + run - 1)
				offset, run = offset + 1, 0
			end
		else
			if run > 0 then
				bytes:set(offset, OP_RUN + run - 1)
				offset, run = offset + 1, 0
			end
			local alpha, red, green, blue = rshift(pixel, 24), band(rshift(pixel, 16), 255), band(rshift(pixel, 8), 255), band(pixel, 255)
			if alpha == 0 then has_transparent_pixels = true end
			-- The hash of the specification.
			local hash = band(red * 3 + green * 5 + blue * 7 + alpha * 11, 63)
			if seen:get(hash) == pixel then
				bytes:set(offset, OP_INDEX + hash)
				offset = offset + 1
			else
				seen:set(hash, pixel)
				-- Differences wrap around, from -128 to 127.
				local red_step = band(red - band(rshift(previous, 16), 255) + 128, 255) - 128
				local green_step = band(green - band(rshift(previous, 8), 255) + 128, 255) - 128
				local blue_step = band(blue - band(previous, 255) + 128, 255) - 128
				local red_from_green, blue_from_green = red_step - green_step, blue_step - green_step
				if alpha ~= rshift(previous, 24) then
					bytes:set(offset, OP_RGBA)
					bytes:set(offset + 1, red)
					bytes:set(offset + 2, green)
					bytes:set(offset + 3, blue)
					bytes:set(offset + 4, alpha)
					offset = offset + 5
				elseif red_step >= -2 and red_step <= 1 and green_step >= -2 and green_step <= 1 and blue_step >= -2 and blue_step <= 1 then
					bytes:set(offset, bor(OP_DIFF, lshift(red_step + 2, 4), lshift(green_step + 2, 2), blue_step + 2))
					offset = offset + 1
				elseif green_step >= -32 and green_step <= 31 and red_from_green >= -8 and red_from_green <= 7 and blue_from_green >= -8 and blue_from_green <= 7 then
					bytes:set(offset, OP_LUMA + green_step + 32)
					bytes:set(offset + 1, bor(lshift(red_from_green + 8, 4), blue_from_green + 8))
					offset = offset + 2
				else
					bytes:set(offset, OP_RGB)
					bytes:set(offset + 1, red)
					bytes:set(offset + 2, green)
					bytes:set(offset + 3, blue)
					offset = offset + 4
				end
			end
			previous = pixel
		end
	end
	if run > 0 then
		bytes:set(offset, OP_RUN + run - 1)
		offset = offset + 1
	end
	bytes:set(12, has_transparent_pixels and 4 or 3)
	bytes:write_string(offset, END_MARKER)
	return bytes:text(0, offset + #END_MARKER)
end

return M
