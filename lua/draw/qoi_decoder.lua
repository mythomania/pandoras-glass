-- Decodes QOI files (https://qoiformat.org/qoi-specification.pdf) in this process. Only for files that the app wrote itself:
-- files from elsewhere are decoded in a sandboxed process (image.image_reader).
local bit = require("bit")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift

local HEADER_BYTE_COUNT, END_MARKER_BYTE_COUNT = 14, 8
local PIXELS_BETWEEN_PAUSES = 65536

local M = {}

-- Returns the image and whether a pixel is transparent, or nil and what is wrong with the file. pause: called regularly, as a
-- large image takes a fraction of a second.
function M.decode_qoi_file(memory, qoi_bytes, pause)
	--: is(memory, memories.Memory); is(qoi_bytes, String); is(pause, Function({}, {}))
	--: returns(Optional(pixel_images.PixelImage), Boolean, Optional(String))
	if qoi_bytes:sub(1, 4) ~= "qoif" or #qoi_bytes < HEADER_BYTE_COUNT + END_MARKER_BYTE_COUNT then return nil, false, "not a QOI file" end
	local function get_u32_big_endian(offset)
		--: is(offset, Number)
		--: returns(Number)
		local first, second, third, fourth = qoi_bytes:byte(offset + 1, offset + 4)
		return (first or 0) * 2 ^ 24 + (second or 0) * 65536 + (third or 0) * 256 + (fourth or 0)
	end
	local width, height = get_u32_big_endian(4), get_u32_big_endian(8)
	local pixel_count, byte_count = width * height, #qoi_bytes - END_MARKER_BYTE_COUNT
	-- One byte stands for 62 pixels at most.
	if pixel_count == 0 or pixel_count > byte_count * 62 then return nil, false, "the QOI file is damaged" end
	local bytes, pixels, seen = memory.Bytes(#qoi_bytes), memory.UInt32s(pixel_count), memory.UInt32s(64)
	bytes:write_string(0, qoi_bytes)
	local offset, run = HEADER_BYTE_COUNT, 0
	local red, green, blue, alpha, pixel = 0, 0, 0, 255, 0xff000000
	for index = 0, pixel_count - 1 do
		if index % PIXELS_BETWEEN_PAUSES == PIXELS_BETWEEN_PAUSES - 1 then pause() end
		if run > 0 then
			run = run - 1
		else
			if offset >= byte_count then return nil, false, "the QOI file is cut off" end
			local first = bytes:get(offset)
			offset = offset + 1
			if first >= 0xfe then
				red, green, blue = bytes:get(offset), bytes:get(offset + 1), bytes:get(offset + 2)
				offset = offset + 3
				if first == 0xff then
					alpha = bytes:get(offset)
					offset = offset + 1
				end
			elseif first >= 0xc0 then
				run = first - 0xc0
			elseif first >= 0x80 then
				local second, green_step = bytes:get(offset), first - 0x80 - 32
				offset = offset + 1
				red = band(red + green_step + rshift(second, 4) - 8, 255)
				green = band(green + green_step, 255)
				blue = band(blue + green_step + band(second, 15) - 8, 255)
			elseif first >= 0x40 then
				red = band(red + band(rshift(first, 4), 3) - 2, 255)
				green = band(green + band(rshift(first, 2), 3) - 2, 255)
				blue = band(blue + band(first, 3) - 2, 255)
			else
				local earlier = seen:get(first)
				alpha, red, green, blue = band(rshift(earlier, 24), 255), band(rshift(earlier, 16), 255), band(rshift(earlier, 8), 255), band(earlier, 255)
			end
			pixel = bor(lshift(alpha, 24), lshift(red, 16), lshift(green, 8), blue)
			seen:set(band(red * 3 + green * 5 + blue * 7 + alpha * 11, 63), pixel)
		end
		pixels:set(index, pixel)
	end
	return { pixels = pixels, width = width, height = height }, qoi_bytes:byte(13) == 4, nil
end

return M
