-- Rotates a video frame clockwise by 90, 180 or 270 degrees. Phones store videos sideways.
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local min = math.min
-- The pixels are copied in square blocks of this side length, because rows of the source are columns of the target. A frame of 1920x1080
-- takes 9 ms.
local BLOCK_SIDE_LENGTH = 32

-- Returns a new image. Its memory comes from `allocate_pixels`, which receives the number of pixels.
local function rotate_frame(allocate_pixels, image, degrees_clockwise)
	--: is(allocate_pixels, Function({ Number }, { memories.UInt32s })); is(image, pixel_images.PixelImage); is(degrees_clockwise, Number)
	--: returns(pixel_images.PixelImage)
	local pixels, width, height, rotated_pixels = image.pixels, image.width, image.height, allocate_pixels(image.width * image.height)
	-- The target index of the first pixel, and the distance in the target between neighbors in a row and in a column of the source.
	local first_target, row_step, column_step = height - 1, height, -1
	if degrees_clockwise == 180 then first_target, row_step, column_step = width * height - 1, -1, -width elseif degrees_clockwise == 270 then first_target, row_step, column_step = (width - 1) * height, -height, 1 end
	for block_y = 0, height - 1, BLOCK_SIDE_LENGTH do
		for block_x = 0, width - 1, BLOCK_SIDE_LENGTH do
			for y = block_y, min(height, block_y + BLOCK_SIDE_LENGTH) - 1 do
				local source_row, target_row = y * width, first_target + y * column_step
				for x = block_x, min(width, block_x + BLOCK_SIDE_LENGTH) - 1 do rotated_pixels:set(target_row + x * row_step, pixels:get(source_row + x)) end
			end
		end
	end
	if degrees_clockwise == 180 then return { pixels = rotated_pixels, width = width, height = height } end
	return { pixels = rotated_pixels, width = height, height = width }
end

return rotate_frame
