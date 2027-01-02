-- Images as they are passed between rendering steps, with 16 bits for each channel.
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local results = require("results")

local floor, min, max, abs = math.floor, math.min, math.max, math.abs

local M = {}

-- In an RgbaImage, all are integers. In an ImageComposition they can have fractions.
--: ImageBounds = { left_px = Number, top_px = Number, width_px = Number, height_px = Number }
-- bounds: where the image is on the plane.
-- rgba_values: red, green, blue and opacity of each pixel, from 0 to 65535, in rows from top to bottom. Encoded as sRGB (IEC 61966-2-1),
-- not premultiplied. Must not be changed, because images are shared.
--: RgbaImage = { bounds = ImageBounds, rgba_values = results.Content(memories.UInt16s) }
-- Channels from 0 to 1, encoded as sRGB, not premultiplied.
--: RgbaColor = { red = Number, green = Number, blue = Number, opacity = Number }
-- Differences are from 0 to 1. max_x_px, max_y_px: the pixel with the largest difference, from the top left pixel of the images.
--: ImageDifference = { max_difference = Number, mean_difference = Number, max_x_px = Number, max_y_px = Number }

-- Returns a transparent image.
function M.create_image(memory, bounds)
	--: is(memory, memories.Memory)
	--: is(bounds, ImageBounds)
	--: returns(RgbaImage)
	return { bounds = bounds, rgba_values = memory.UInt16s(max(1, bounds.width_px * bounds.height_px * 4)) }
end

-- Returns nil if the number of bytes doesn't match the size. rgba_bytes: 16 bits per channel, little-endian, as rgba16_bytes_from_image()
-- returns them.
function M.image_from_rgba16_bytes(memory, bounds, bytes)
	--: is(memory, memories.Memory)
	--: is(bounds, ImageBounds)
	--: is(bytes, String)
	--: returns(Optional(RgbaImage))
	if #bytes ~= bounds.width_px * bounds.height_px * 8 then return nil end
	local image = M.create_image(memory, bounds)
	image.rgba_values:bytes():write_string(0, bytes)
	return image
end
function M.rgba16_bytes_from_image(image)
	--: is(image, RgbaImage)
	--: returns(String)
	return image.rgba_values:bytes():text(0, image.bounds.width_px * image.bounds.height_px * 8)
end

function M.has_same_bounds(a, b)
	--: is(a, ImageBounds)
	--: is(b, ImageBounds)
	--: returns(Boolean)
	return a.left_px == b.left_px and a.top_px == b.top_px and a.width_px == b.width_px and a.height_px == b.height_px
end
function M.intersect_bounds(a, b)
	--: is(a, ImageBounds)
	--: is(b, ImageBounds)
	--: returns(ImageBounds)
	local left_px, top_px = max(a.left_px, b.left_px), max(a.top_px, b.top_px)
	return { left_px = left_px, top_px = top_px, width_px = max(0, min(a.left_px + a.width_px, b.left_px + b.width_px) - left_px), height_px = max(0, min(a.top_px + a.height_px, b.top_px + b.height_px) - top_px) }
end
-- Returns the bounds with a margin added on every side.
function M.expand_bounds(bounds, px)
	--: is(bounds, ImageBounds)
	--: is(px, Number)
	--: returns(ImageBounds)
	return { left_px = bounds.left_px - px, top_px = bounds.top_px - px, width_px = bounds.width_px + 2 * px, height_px = bounds.height_px + 2 * px }
end
-- Returns the scaled bounds with edges rounded to integers. The result is at least 1 px wide and high.
function M.scale_bounds(bounds, scale)
	--: is(bounds, ImageBounds)
	--: is(scale, Number)
	--: returns(ImageBounds)
	local left_px, top_px = floor(bounds.left_px * scale + 0.5), floor(bounds.top_px * scale + 0.5)
	return { left_px = left_px, top_px = top_px, width_px = max(1, floor((bounds.left_px + bounds.width_px) * scale + 0.5) - left_px), height_px = max(1, floor((bounds.top_px + bounds.height_px) * scale + 0.5) - top_px) }
end

-- Returns the pixels within the bounds. Where the image has none, the result is transparent. Returns the same image if it already has these
-- bounds.
function M.crop_image(memory, image, bounds)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: is(bounds, ImageBounds)
	--: returns(RgbaImage)
	local image_bounds = image.bounds
	if M.has_same_bounds(image_bounds, bounds) then return image end
	local rgba_image, common_bounds = M.create_image(memory, bounds), M.intersect_bounds(image_bounds, bounds)
	if common_bounds.width_px > 0 then
		for y = common_bounds.top_px, common_bounds.top_px + common_bounds.height_px - 1 do
			rgba_image.rgba_values:copy(((y - bounds.top_px) * bounds.width_px + common_bounds.left_px - bounds.left_px) * 4, image.rgba_values, ((y - image_bounds.top_px) * image_bounds.width_px + common_bounds.left_px - image_bounds.left_px) * 4, common_bounds.width_px * 4)
		end
	end
	return rgba_image
end

function M.create_filled_image(memory, bounds, color)
	--: is(memory, memories.Memory)
	--: is(bounds, ImageBounds)
	--: is(color, RgbaColor)
	--: returns(RgbaImage)
	local rgba_image = M.create_image(memory, bounds)
	for channel, channel_value in ipairs({ color.red, color.green, color.blue, color.opacity }) do
		local stored_value = floor(max(0, min(1, channel_value)) * 65535 + 0.5)
		for i = channel - 1, bounds.width_px * bounds.height_px * 4 - 1, 4 do rgba_image.rgba_values:set(i, stored_value) end
	end
	return rgba_image
end

-- Returns an image in which each pixel is a copy of another one. get_source_position(x_px, y_px): returns the position of the pixel to
-- copy. Both positions count from the top left pixel of their image.
function M.remap_image(memory, image, bounds, get_source_position)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: is(bounds, ImageBounds)
	--: is(get_source_position, Function({ Number, Number }, { Number, Number }))
	--: returns(RgbaImage)
	local rgba_image, width = M.create_image(memory, bounds), image.bounds.width_px
	for y = 0, bounds.height_px - 1 do
		for x = 0, bounds.width_px - 1 do
			local source_x, source_y = get_source_position(x, y)
			rgba_image.rgba_values:copy((y * bounds.width_px + x) * 4, image.rgba_values, (source_y * width + source_x) * 4, 4)
		end
	end
	return rgba_image
end

-- Compares the premultiplied colors and the opacity of two images of the same size. Raises an error if the sizes differ.
function M.measure_difference(a, b)
	--: is(a, RgbaImage)
	--: is(b, RgbaImage)
	--: returns(ImageDifference)
	local width, height = a.bounds.width_px, a.bounds.height_px
	if b.bounds.width_px ~= width or b.bounds.height_px ~= height then error("these images have different sizes", 0) end
	local max_difference, difference_sum, max_pixel_index = 0, 0, 0
	for i = 0, width * height - 1 do
		local opacity_a, opacity_b = a.rgba_values:get(i * 4 + 3), b.rgba_values:get(i * 4 + 3)
		local difference = abs(opacity_a - opacity_b) / 65535
		for channel = 0, 2 do difference = max(difference, abs(a.rgba_values:get(i * 4 + channel) * opacity_a - b.rgba_values:get(i * 4 + channel) * opacity_b) / 65535 ^ 2) end
		difference_sum = difference_sum + difference
		if difference > max_difference then max_difference, max_pixel_index = difference, i end
	end
	return { max_difference = max_difference, mean_difference = difference_sum / max(1, width * height), max_x_px = max_pixel_index % max(1, width), max_y_px = floor(max_pixel_index / max(1, width)) }
end

-- Returns the image on an opaque black background, mixed in linear light. Returns the same image if it is already opaque.
function M.composite_on_black(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: returns(RgbaImage)
	local values, pixel_count, is_transparent = image.rgba_values, image.bounds.width_px * image.bounds.height_px, false
	for i = 0, pixel_count - 1 do
		if values:get(i * 4 + 3) < 65535 then
			is_transparent = true
			break
		end
	end
	if not is_transparent then return image end
	local rgba_image = M.create_image(memory, image.bounds)
	for i = 0, pixel_count - 1 do
		local opacity = values:get(i * 4 + 3) / 65535
		for channel = 0, 2 do rgba_image.rgba_values:set(i * 4 + channel, floor(65535 * M.srgb_from_linear(M.linear_from_srgb(values:get(i * 4 + channel) / 65535) * opacity) + 0.5)) end
		rgba_image.rgba_values:set(i * 4 + 3, 65535)
	end
	return rgba_image
end

-- Rounds to 8 bits, for programs whose own conversion adds noise.
function M.rgba8_bytes_from_image(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: returns(String)
	local value_count, values = image.bounds.width_px * image.bounds.height_px * 4, image.rgba_values
	local bytes = memory.Bytes(max(1, value_count))
	for i = 0, value_count - 1 do bytes:set(i, floor(values:get(i) / 257 + 0.5)) end
	return bytes:text(0, value_count)
end

-- Returns the luma of each pixel from 0 to 1, with the weights of ITU-R BT.709, multiplied by the opacity.
function M.measure_luma(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: returns(memories.Floats)
	local pixel_count, values = image.bounds.width_px * image.bounds.height_px, image.rgba_values
	local luma = memory.Floats(max(1, pixel_count))
	for i = 0, pixel_count - 1 do
		luma:set(i, (0.2126 * values:get(i * 4) + 0.7152 * values:get(i * 4 + 1) + 0.0722 * values:get(i * 4 + 2)) / 65535 * values:get(i * 4 + 3) / 65535)
	end
	return luma
end

-- Writes one channel of each pixel to premultiplied_values, from 0 to 1. channel_index: 0 to 2 for red, green and blue, 3 for the opacity.
function M.copy_premultiplied_channel(image, channel_index, premultiplied_values)
	--: is(image, RgbaImage)
	--: is(channel_index, Number)
	--: is(premultiplied_values, memories.Doubles)
	--: returns()
	local pixel_count, values = image.bounds.width_px * image.bounds.height_px, image.rgba_values
	if channel_index == 3 then for i = 0, pixel_count - 1 do premultiplied_values:set(i, values:get(i * 4 + 3) / 65535) end
	else for i = 0, pixel_count - 1 do premultiplied_values:set(i, values:get(i * 4 + channel_index) / 65535 * (values:get(i * 4 + 3) / 65535)) end end
end

-- Converts a channel from 0 to 1 (IEC 61966-2-1).
function M.linear_from_srgb(srgb_value)
	--: is(srgb_value, Number)
	--: returns(Number)
	return srgb_value <= 0.04045 and srgb_value / 12.92 or ((srgb_value + 0.055) / 1.055) ^ 2.4
end
function M.srgb_from_linear(linear_value)
	--: is(linear_value, Number)
	--: returns(Number)
	return linear_value <= 0.0031308 and linear_value * 12.92 or 1.055 * linear_value ^ (1 / 2.4) - 0.055
end

function M.pixel_image_from_image(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, RgbaImage)
	--: returns(pixel_images.PixelImage)
	local width, height, values = image.bounds.width_px, image.bounds.height_px, image.rgba_values
	local pixels = memory.UInt32s(max(1, width * height))
	for i = 0, width * height - 1 do
		local opacity = values:get(i * 4 + 3)
		local premultiplying_factor = opacity / (257 * 65535)
		pixels:set(i, floor(opacity / 257 + 0.5) * 2 ^ 24 + floor(values:get(i * 4) * premultiplying_factor + 0.5) * 65536 + floor(values:get(i * 4 + 1) * premultiplying_factor + 0.5) * 256 + floor(values:get(i * 4 + 2) * premultiplying_factor + 0.5))
	end
	return { pixels = pixels, width = width, height = height }
end

-- left_px, top_px: where the image is on the plane.
function M.image_from_pixel_image(memory, pixel_image, left_px, top_px)
	--: is(memory, memories.Memory)
	--: is(pixel_image, pixel_images.PixelImage)
	--: is(left_px, Number); is(top_px, Number)
	--: returns(RgbaImage)
	local image = M.create_image(memory, { left_px = left_px, top_px = top_px, width_px = pixel_image.width, height_px = pixel_image.height })
	local values = image.rgba_values
	for i = 0, pixel_image.width * pixel_image.height - 1 do
		local pixel = pixel_image.pixels:get(i)
		local opacity = floor(pixel / 2 ^ 24)
		if opacity > 0 then
			local unmultiplying_factor = 65535 / opacity
			values:set(i * 4, min(65535, floor(floor(pixel / 65536) % 256 * unmultiplying_factor + 0.5)))
			values:set(i * 4 + 1, min(65535, floor(floor(pixel / 256) % 256 * unmultiplying_factor + 0.5)))
			values:set(i * 4 + 2, min(65535, floor(pixel % 256 * unmultiplying_factor + 0.5)))
			values:set(i * 4 + 3, opacity * 257)
		end
	end
	return image
end

return M
