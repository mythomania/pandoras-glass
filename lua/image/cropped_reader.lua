-- A part of a picture as a picture of its own, for who reads it (image.large_image).
--
--   cropped.new(picture, part) -> source; picture: what image.large_image takes; part: in its pixels, whole numbers
local larges = require("image.large_image")
local pictures = require("image.image")

local M = {}

local Cropped = {}
Cropped.__index = Cropped

function M.new(picture, part)
	--: is(picture, larges.ImageSource)
	--: is(part, pictures.ImageRectangle)
	--: returns(Cropped)
	local cropped = setmetatable({ of = picture, part = part, width = part.width, height = part.height, frame_count = picture.frame_count, has_alpha = picture.has_alpha, finest_mipmap_level = picture.finest_mipmap_level }, Cropped)
	larges.register_cropped_source(cropped, picture, part)
	return cropped
end

function Cropped:read(wanted, done)
	--: is(wanted, pictures.ImageReadOptions)
	--: is(done, pictures.ImageReadCallback)
	local part, of = self.part, wanted.crop_rectangle
	local all = { frame_number = wanted.frame_number, output_size = wanted.output_size, max_output_size = wanted.max_output_size, should_keep_stored_colors = wanted.should_keep_stored_colors, should_average_pixels = wanted.should_average_pixels, should_read_16_bit_channels = wanted.should_read_16_bit_channels,
		crop_rectangle = { x = part.x + (of and of.x or 0), y = part.y + (of and of.y or 0), width = of and of.width or part.width, height = of and of.height or part.height } }
	--: is(all, pictures.ImageReadOptions)
	return self.of:read(all, done)
end
--: extends(Cropped, larges.ImageSource)

M.Cropped = Cropped

return M
