-- A part of a picture as a picture of its own, for who reads it (image.large_image).
--
--   cropped.new(picture, part) -> source; picture: what image.large_image takes; part: in its pixels, whole numbers
local larges = require("image.large_image")
local pictures = require("image.image")

local M = {}

local Cropped = {}
Cropped.__index = Cropped

function M.new(picture, part)
	--: is(picture, larges.Source)
	--: is(part, pictures.ImageRectangle)
	--: returns(Cropped)
	local cropped = setmetatable({ of = picture, part = part, width = part.width, height = part.height, count = picture.count, has_alpha = picture.has_alpha, finest = picture.finest }, Cropped)
	larges.say_part(cropped, picture, part)
	return cropped
end

function Cropped:read(wanted, done)
	--: is(wanted, pictures.ImageReadOptions)
	--: is(done, pictures.ImageReadCallback)
	local part, of = self.part, wanted.crop_rectangle
	local all = { number = wanted.number, size = wanted.size, fit = wanted.fit, is_stored = wanted.is_stored, should_average_pixels = wanted.should_average_pixels,
		crop_rectangle = { x = part.x + (of and of.x or 0), y = part.y + (of and of.y or 0), width = of and of.width or part.width, height = of and of.height or part.height } }
	--: is(all, pictures.ImageReadOptions)
	return self.of:read(all, done)
end
--: extends(Cropped, larges.Source)

M.Cropped = Cropped

return M
