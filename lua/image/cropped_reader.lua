-- Presents a part of an image as an image of its own, for image.large_image.
local image_orientation = require("image.orientation")
local large_image = require("image.large_image")
local image_reader = require("image.image_reader")

local M = {}

local CroppedImageSource = {}
CroppedImageSource.__index = CroppedImageSource

-- create_cropped_source(source, crop_rectangle): Returns an ImageSource with this part of `source`. crop_rectangle: Integers in pixels of
-- `source`.
function M.create_cropped_source(source, crop_rectangle)
	--: is(source, large_image.ImageSource)
	--: is(crop_rectangle, image_orientation.ImageRectangle)
	--: returns(CroppedImageSource)
	local cropped = setmetatable({ source = source, crop_rectangle = crop_rectangle, width = crop_rectangle.width, height = crop_rectangle.height, frame_count = source.frame_count, has_alpha = source.has_alpha, finest_mipmap_level = source.finest_mipmap_level }, CroppedImageSource)
	large_image.register_cropped_source(cropped, source, crop_rectangle)
	return cropped
end

function CroppedImageSource:read(read_options, callback)
	--: is(read_options, image_reader.ImageReadOptions)
	--: is(callback, image_reader.ImageReadCallback)
	--: returns(large_image.CancelableRequest)
	local source_rectangle, requested_rectangle = self.crop_rectangle, read_options.crop_rectangle
	local source_options = { frame_number = read_options.frame_number, output_size = read_options.output_size, max_output_size = read_options.max_output_size, should_keep_stored_colors = read_options.should_keep_stored_colors, should_average_pixels = read_options.should_average_pixels, should_read_16_bit_channels = read_options.should_read_16_bit_channels,
		crop_rectangle = { x = source_rectangle.x + (requested_rectangle and requested_rectangle.x or 0), y = source_rectangle.y + (requested_rectangle and requested_rectangle.y or 0), width = requested_rectangle and requested_rectangle.width or source_rectangle.width, height = requested_rectangle and requested_rectangle.height or source_rectangle.height } }
	--: is(source_options, image_reader.ImageReadOptions)
	return self.source:read(source_options, callback)
end
--: extends(CroppedImageSource, large_image.ImageSource)

return M
