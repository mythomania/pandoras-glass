-- Encodes images in memory as BMP files (https://learn.microsoft.com/en-us/windows/win32/gdi/bitmap-storage). The pixels are
-- copied as they are, so it takes hardly any time, and FFmpeg reads the result.
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local floor = math.floor

local FILE_HEADER_BYTES, BITMAPINFOHEADER_BYTES, BITMAPV4HEADER_BYTES = 14, 40, 108
local BI_RGB, BI_BITFIELDS, LCS_SRGB = 0, 3, "BGRs"
local PIXELS_PER_METER = 2835
local PIXELS_BETWEEN_PAUSES = 65536

local M = {}

local function encode_u32(value)
	--: is(value, Number)
	--: returns(String)
	value = value % 2 ^ 32
	return string.char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 2 ^ 24))
end

-- image: every pixel is either opaque or fully transparent (all four channels 0), as the pixels of a screenshot are. pause: called
-- regularly, as tens of megabytes are copied for a large image.
function M.encode_binary_alpha_image_as_bmp(memory, image, pause)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage); is(pause, Function({}, {}))
	--: returns(String)
	local pixels, width, height = image.pixels, image.width, image.height
	local has_transparent_pixels = false
	for index = 0, width * height - 1 do
		if index % PIXELS_BETWEEN_PAUSES == PIXELS_BETWEEN_PAUSES - 1 then pause() end
		if pixels:get(index) < 2 ^ 24 then
			has_transparent_pixels = true
			break
		end
	end
	-- BI_RGB has no alpha channel. Only BITMAPV4HEADER and later say which bits are alpha.
	local info_header_bytes = has_transparent_pixels and BITMAPV4HEADER_BYTES or BITMAPINFOHEADER_BYTES
	local pixel_offset, pixel_bytes = FILE_HEADER_BYTES + info_header_bytes, width * height * 4
	local header = "BM" .. encode_u32(pixel_offset + pixel_bytes) .. encode_u32(0) .. encode_u32(pixel_offset)
		-- A negative height means that the first row is the top one. 1 plane, 32 bits per pixel.
		.. encode_u32(info_header_bytes) .. encode_u32(width) .. encode_u32(-height) .. "\1\0\32\0"
		.. encode_u32(has_transparent_pixels and BI_BITFIELDS or BI_RGB) .. encode_u32(pixel_bytes)
		.. encode_u32(PIXELS_PER_METER) .. encode_u32(PIXELS_PER_METER) .. encode_u32(0) .. encode_u32(0)
	if has_transparent_pixels then
		-- The masks of red, green, blue and alpha, the color space, and its unused endpoints and gamma values.
		header = header .. encode_u32(0x00ff0000) .. encode_u32(0x0000ff00) .. encode_u32(0x000000ff) .. encode_u32(0xff000000)
			.. LCS_SRGB .. string.rep("\0", 48)
	end
	local pixel_memory, parts = pixels:bytes(), { header } --: is(parts, List(String))
	for offset = 0, pixel_bytes - 1, PIXELS_BETWEEN_PAUSES * 4 do
		parts[#parts + 1] = pixel_memory:text(offset, math.min(PIXELS_BETWEEN_PAUSES * 4, pixel_bytes - offset))
		pause()
	end
	return table.concat(parts)
end

-- The width, height and pixels of a BMP file that encode_binary_alpha_image_as_bmp wrote.
function M.decode_bmp_written_by_bmp_encoder(memory, bmp_bytes)
	--: is(memory, memories.Memory); is(bmp_bytes, String)
	--: returns(pixel_images.PixelImage)
	local function read_u32(offset)
		--: is(offset, Number)
		--: returns(Number)
		local first, second, third, fourth = bmp_bytes:byte(offset + 1, offset + 4)
		return (first or 0) + (second or 0) * 256 + (third or 0) * 65536 + (fourth or 0) * 2 ^ 24
	end
	local width, height = read_u32(18), 2 ^ 32 - read_u32(22)
	return { pixels = memory.uint32s_from_string(bmp_bytes:sub(read_u32(10) + 1)), width = width, height = height }
end

return M
