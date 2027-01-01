-- Converts stored pixels into pixels that can be drawn: reduces their size, converts their colors, premultiplies them and applies the
-- orientation. Runs here and not in the decoder's sandbox because Lua is slow there. An image can be large, so callers do this a few rows
-- at a time.
local colors = require("image.colors")
local memories = require("bind.memory")

local floor, min = math.floor, math.min


-- write_displayed_row(source, alpha, count, color_conversion, destination, offset, destination_step): Converts `count` stored pixels to
-- premultiplied sRGB, and writes them to destination[offset], destination[offset + destination_step] and so on.
--   source: 0xAARRGGBB, not premultiplied. alpha: The alpha if it's stored separately, or nil. color_conversion: nil if the colors are
--   already sRGB.
local function write_displayed_row(source, alpha, count, color_conversion, destination, offset, destination_step)
	--: is(source, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: is(count, Number)
	--: is(color_conversion, Optional(colors.ColorConversion))
	--: is(destination, memories.UInt32s)
	--: is(offset, Number)
	--: is(destination_step, Number)
	--: returns()
	for i = 0, count - 1 do
		local color = source:get(i)
		local a = alpha and alpha:get(i) or floor(color / 2 ^ 24)
		if a == 255 and not alpha then
			if color_conversion then color = 255 * 2 ^ 24 + colors.srgb_from_profile_rgb(color_conversion, color % 2 ^ 24) end
		else
			local r, g, b = floor(color / 65536) % 256, floor(color / 256) % 256, color % 256
			if color_conversion then r, g, b = colors.convert_channels(color_conversion, r, g, b) end
			if a < 255 then r, g, b = floor(r * a / 255 + 0.5), floor(g * a / 255 + 0.5), floor(b * a / 255 + 0.5) end
			color = a * 2 ^ 24 + r * 65536 + g * 256 + b
		end
		destination:set(offset + i * destination_step, color)
	end
end

-- write_stored_row(source, alpha, count, destination, offset, destination_step): Writes the pixels in the same way without converting the
-- colors.
local function write_stored_row(source, alpha, count, destination, offset, destination_step)
	--: is(source, memories.UInt32s); is(alpha, Optional(memories.Bytes)); is(count, Number); is(destination, memories.UInt32s); is(offset, Number); is(destination_step, Number)
	--: returns()
	for i = 0, count - 1 do
		local color = source:get(i)
		if alpha then color = color % 2 ^ 24 + alpha:get(i) * 2 ^ 24 end
		destination:set(offset + i * destination_step, color)
	end
end

-- has_partial_transparency(source, count): Returns whether one of the pixels is neither opaque nor fully transparent.
local function has_partial_transparency(source, count)
	--: is(source, memories.UInt32s); is(count, Number)
	--: returns(Boolean)
	for i = 0, count - 1 do
		local color = source:get(i)
		if color >= 2 ^ 24 and color < 255 * 2 ^ 24 then return true end
	end
	return false
end

local ImageReducer = {}
ImageReducer.__index = ImageReducer

-- Stores the completed output row and clears the sums.
local function finish_output_row(self)
	--: is(self, ImageReducer)
	--: returns()
	local pixel_sums, px, output_width = self.pixel_sums, self.output_pixels, self.output_width
	local source_pixels_per_output_pixel, first_offset = self.source_width / output_width * self.source_height / self.output_height, self.next_output_row * output_width
	for x = 0, output_width - 1 do
		local a = pixel_sums:get(x * 4)
		if a > 0 then
			-- The color sums are multiplied by the alpha.
			local r, g, b = floor(pixel_sums:get(x * 4 + 1) / a + 0.5), floor(pixel_sums:get(x * 4 + 2) / a + 0.5), floor(pixel_sums:get(x * 4 + 3) / a + 0.5)
			px:set(first_offset + x, min(255, floor(a / source_pixels_per_output_pixel + 0.5)) * 2 ^ 24 + min(255, r) * 65536 + min(255, g) * 256 + min(255, b))
		end
	end
	for i = 0, output_width * 4 - 1 do pixel_sums:set(i, 0) end
	self.next_output_row = self.next_output_row + 1
end

-- Adds a source row to the current output row. row_share: The part of the source row that is in the output row.
local function add_weighted_row(self, source_row, alpha, row_share)
	--: is(self, ImageReducer)
	--: is(source_row, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: is(row_share, Number)
	--: returns()
	local pixel_sums, horizontal_scale, output_width = self.pixel_sums, self.output_width / self.source_width, self.output_width
	for x = 0, self.source_width - 1 do
		local color = source_row:get(x)
		local a = alpha and alpha:get(x) or floor(color / 2 ^ 24)
		if a > 0 then
			local r, g, b = floor(color / 65536) % 256, floor(color / 256) % 256, color % 256
			local left, right = x * horizontal_scale, (x + 1) * horizontal_scale
			local column = floor(left)
			-- A source pixel overlaps at most two output pixels, because these are at least as wide.
			local next_column_share = right - column - 1
			if next_column_share < 1e-9 or column + 1 >= output_width then next_column_share = 0 end
			local weight = a * row_share * (right - left - next_column_share) / horizontal_scale
			local i = column * 4
			pixel_sums:set(i, pixel_sums:get(i) + weight) pixel_sums:set(i + 1, pixel_sums:get(i + 1) + weight * r)
			pixel_sums:set(i + 2, pixel_sums:get(i + 2) + weight * g) pixel_sums:set(i + 3, pixel_sums:get(i + 3) + weight * b)
			if next_column_share > 0 then
				weight, i = a * row_share * next_column_share / horizontal_scale, i + 4
				pixel_sums:set(i, pixel_sums:get(i) + weight) pixel_sums:set(i + 1, pixel_sums:get(i + 1) + weight * r)
				pixel_sums:set(i + 2, pixel_sums:get(i + 2) + weight * g) pixel_sums:set(i + 3, pixel_sums:get(i + 3) + weight * b)
			end
		end
	end
end

-- add_row(source_row, alpha): Adds the next row of the source. alpha: The alpha of its pixels if it's stored separately, or nil.
-- After the last row, output_pixels has the reduced image, not premultiplied.
function ImageReducer:add_row(source_row, alpha)
	--: is(source_row, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: returns()
	local top, bottom = self.next_source_row * self.output_height / self.source_height, (self.next_source_row + 1) * self.output_height / self.source_height
	self.next_source_row = self.next_source_row + 1
	local next_row_share = bottom - self.next_output_row - 1
	if self.next_source_row == self.source_height then next_row_share = 0 end
	local vertical_scale = self.output_height / self.source_height
	if next_row_share > -1e-9 then
		if next_row_share < 1e-9 then next_row_share = 0 end
		add_weighted_row(self, source_row, alpha, (bottom - top - next_row_share) / vertical_scale)
		finish_output_row(self)
		if next_row_share > 0 then add_weighted_row(self, source_row, alpha, next_row_share / vertical_scale) end
	else
		add_weighted_row(self, source_row, alpha, 1)
	end
end

-- create_image_reducer(memory, source_width, source_height, output_width, output_height): Returns an ImageReducer. Each output pixel is the
-- mean of the source pixels that it covers, weighted by the covered area and by opacity. Transparent pixels don't affect the color of their
-- neighbors.
local function create_image_reducer(memory, source_width, source_height, output_width, output_height)
	--: is(memory, memories.Memory)
	--: is(source_width, Number)
	--: is(source_height, Number)
	--: is(output_width, Number)
	--: is(output_height, Number)
	--: returns(ImageReducer)
	-- pixel_sums: For each pixel of the current output row, the sums of alpha, and of red, green and blue multiplied by alpha.
	return setmetatable({ source_width = source_width, source_height = source_height, output_width = output_width, output_height = output_height, next_source_row = 0, next_output_row = 0, pixel_sums = memory.Doubles(output_width * 4), output_pixels = memory.UInt32s(output_width * output_height) }, ImageReducer)
end

return { write_displayed_row = write_displayed_row, write_stored_row = write_stored_row, has_partial_transparency = has_partial_transparency, create_image_reducer = create_image_reducer }
