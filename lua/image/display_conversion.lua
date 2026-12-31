-- The last steps from a picture as it's stored to one that can be drawn: smaller, its colors for the screen, times its alpha, and turned.
-- Here and not where it's decoded, since Lua is slow there. A picture can be large, so all of it goes on for a while and then again.
--
--   finish(from, alpha, count, change, to, at, right, is_stored): from: count pixels in a row (as bind.memory's UInt32s, 0xAARRGGBB, not
--     premultiplied). They go to `to`, premultiplied, the first one to at and each next one `right` further. alpha: their alpha
--     from another picture, or nil. change: of image.colors, or nil. is_stored (optional): not premultiplied and no color changed
--   is_mixed(from, count): whether one of these pixels is neither opaque nor fully transparent
--   reducer(memory, w, h, to_w, to_h) -> Reducer, which makes a picture smaller. Each new pixel is the mean of the old ones
--     that it covers, by how much, and by how opaque they are. So what is transparent gives its neighbors no color:
--     row(from, alpha): the next row; px: the new picture, not premultiplied, there after the last one
local colors = require("image.colors")
local memories = require("bind.memory")

local floor, min = math.floor, math.min


local function convert_row(source, alpha, count, color_conversion, destination, offset, destination_step, is_stored)
	--: is(is_stored, Optional(Boolean))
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
		if is_stored then
			if alpha then color = color % 2 ^ 24 + a * 2 ^ 24 end
		elseif a == 255 and not alpha then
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

-- The row that is complete, and an empty one.
local function finish_output_row(self)
	--: is(self, ImageReducer)
	--: returns()
	local pixel_sums, px, output_width = self.pixel_sums, self.output_pixels, self.output_width
	local source_pixels_per_output_pixel, first_offset = self.source_width / output_width * self.source_height / self.output_height, self.next_output_row * output_width
	for x = 0, output_width - 1 do
		local a = pixel_sums:get(x * 4)
		if a > 0 then
			-- The sums of the colors are times the alpha.
			local r, g, b = floor(pixel_sums:get(x * 4 + 1) / a + 0.5), floor(pixel_sums:get(x * 4 + 2) / a + 0.5), floor(pixel_sums:get(x * 4 + 3) / a + 0.5)
			px:set(first_offset + x, min(255, floor(a / source_pixels_per_output_pixel + 0.5)) * 2 ^ 24 + min(255, r) * 65536 + min(255, g) * 256 + min(255, b))
		end
	end
	for i = 0, output_width * 4 - 1 do pixel_sums:set(i, 0) end
	self.next_output_row = self.next_output_row + 1
end

-- Adds a row of pixels to the new row, by that share of its height.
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
			-- At most two new pixels, as they're at least as wide.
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

local function create_image_reducer(memory, source_width, source_height, output_width, output_height)
	--: is(memory, memories.Memory)
	--: is(source_width, Number)
	--: is(source_height, Number)
	--: is(output_width, Number)
	--: is(output_height, Number)
	--: returns(ImageReducer)
	-- sums: of the new row to_y: for each pixel the alpha, and red, green and blue times it. y: which row comes next.
	return setmetatable({ source_width = source_width, source_height = source_height, output_width = output_width, output_height = output_height, next_source_row = 0, next_output_row = 0, pixel_sums = memory.Doubles(output_width * 4), output_pixels = memory.UInt32s(output_width * output_height) }, ImageReducer)
end

return { finish = convert_row, is_mixed = has_partial_transparency, reducer = create_image_reducer }
