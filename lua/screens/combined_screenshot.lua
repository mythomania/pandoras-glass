-- One picture of several that were taken of screens (screens.capturing), each where its screen is.
--
--   joined(memory, parts) -> image, is_resampled; or nil if there is no part. image: premultiplied 0xAARRGGBB, transparent where no screen is
--     One part is returned as it is. Several are drawn at the scale of the densest screen among them, so that one's pixels stay as they are; a screen with another scale is resampled (the nearest pixel), and
--     is_resampled says so. Parts without a place are put side by side, from left to right.
local capturing = require("screens.capturing")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local floor, max, min = math.floor, math.max, math.min

return function(memory, screen_images)
	--: is(memory, memories.Memory); is(screen_images, List(capturing.ScreenImage))
	local first_image = screen_images[1]
	if not first_image then return nil, false end
	if #screen_images == 1 then return first_image.image, false end
	local placed_images, unplaced_count = {}, 0 --: is(placed_images, List({ picture = pixel_images.PixelImage, place = capturing.ScreenRectangle }))
	for _, screen_image in ipairs(screen_images) do if not screen_image.logical_rectangle then unplaced_count = unplaced_count + 1 end end
	local next_x = 0
	for _, screen_image in ipairs(screen_images) do
		-- If the system says of some where they are and of others not, nothing is known about how they lie to each other.
		local rectangle = unplaced_count == 0 and screen_image.logical_rectangle or { x = next_x, y = 0, width = screen_image.image.width, height = screen_image.image.height } --: is(rectangle, capturing.ScreenRectangle)
		next_x = next_x + screen_image.image.width
		if rectangle.width > 0 and rectangle.height > 0 then placed_images[#placed_images + 1] = { picture = screen_image.image, place = rectangle } end
	end
	if #placed_images == 0 then return first_image.image, false end
	local scale, left, top, right, bottom = 0, math.huge, math.huge, -math.huge, -math.huge
	for _, placed_image in ipairs(placed_images) do
		local rectangle = placed_image.place
		scale = max(scale, placed_image.picture.width / rectangle.width)
		left, top, right, bottom = min(left, rectangle.x), min(top, rectangle.y), max(right, rectangle.x + rectangle.width), max(bottom, rectangle.y + rectangle.height)
	end
	local width, height = max(1, floor((right - left) * scale + 0.5)), max(1, floor((bottom - top) * scale + 0.5))
	local pixels, is_resampled = memory.UInt32s(width * height), false
	pixels:fill(0, width * height, 0)
	for _, placed_image in ipairs(placed_images) do
		local source, rectangle = placed_image.picture, placed_image.place
		local x0, y0 = floor((rectangle.x - left) * scale + 0.5), floor((rectangle.y - top) * scale + 0.5)
		local scaled_width, scaled_height = min(width - x0, floor(rectangle.width * scale + 0.5)), min(height - y0, floor(rectangle.height * scale + 0.5))
		if scaled_width == source.width and scaled_height == source.height then
			for y = 0, scaled_height - 1 do pixels:copy((y0 + y) * width + x0, source.pixels, y * source.width, scaled_width) end
		else
			is_resampled = true
			for y = 0, scaled_height - 1 do
				local source_offset, target_offset = min(source.height - 1, floor((y + 0.5) * source.height / scaled_height)) * source.width, (y0 + y) * width + x0
				for x = 0, scaled_width - 1 do pixels:set(target_offset + x, source.pixels:get(source_offset + min(source.width - 1, floor((x + 0.5) * source.width / scaled_width)))) end
			end
		end
	end
	local image = { pixels = pixels, width = width, height = height } --: is(image, pixel_images.PixelImage)
	return image, is_resampled
end
