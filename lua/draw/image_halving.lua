-- Reduces an image to half its width and height.
local bit = require("bit")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local ceil, min = math.ceil, math.min

local M = {}

-- Each pixel is the mean of up to four. pause is called after each row, so that the calculation can be interrupted there
-- (media.sliced_computation).
function M.create_half_size_image(memory, image, pause)
	--: is(memory, memories.Memory)
	--: is(image, pixel_images.PixelImage)
	--: is(pause, Function({}, {}))
	--: returns(pixel_images.PixelImage)
	local half_width, half_height, source_pixels = ceil(image.width / 2), ceil(image.height / 2), image.pixels
	local pixels, width = memory.UInt32s(half_width * half_height), image.width
	for y = 0, half_height - 1 do
		local upper_offset, lower_offset = 2 * y * width, min(2 * y + 1, image.height - 1) * width
		for x = 0, half_width - 1 do
			local left_column, right_column = 2 * x, min(2 * x + 1, width - 1)
			local color00, color10, color01, color11 = source_pixels:get(upper_offset + left_column), source_pixels:get(upper_offset + right_column), source_pixels:get(lower_offset + left_column), source_pixels:get(lower_offset + right_column)
			local red_blue = band(color00, 0xff00ff) + band(color10, 0xff00ff) + band(color01, 0xff00ff) + band(color11, 0xff00ff) + 0x20002
			local alpha_green = band(rshift(color00, 8), 0xff00ff) + band(rshift(color10, 8), 0xff00ff) + band(rshift(color01, 8), 0xff00ff) + band(rshift(color11, 8), 0xff00ff) + 0x20002
			pixels:set(y * half_width + x, bor(band(rshift(red_blue, 2), 0xff00ff), lshift(band(rshift(alpha_green, 2), 0xff00ff), 8)))
		end
		pause()
	end
	return { pixels = pixels, width = half_width, height = half_height }
end

return M
