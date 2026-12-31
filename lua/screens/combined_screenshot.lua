-- Combines the images of several screens (screens.screen_capture) into one, as the screens are arranged.
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local screen_capture = require("screens.screen_capture")

local floor, max, min = math.floor, math.max, math.min

local M = {}

--: PlacedScreenImage = { captured_image = pixel_images.PixelImage, rectangle = screen_capture.ScreenRectangle }

-- Returns the combined image, which is transparent where no screen is, and whether a screen was resampled. The scale is that of the densest
-- screen, so that its pixels stay as they are. Screens with another scale are resampled by taking the nearest pixel.
-- If the position of any screen is unknown, they are put side by side. nil: there are no images.
function M.combine_screen_images(memory, screen_images)
	--: is(memory, memories.Memory); is(screen_images, List(screen_capture.ScreenImage))
	--: returns(Optional(pixel_images.PixelImage), Boolean)
	local first_image = screen_images[1]
	if not first_image then return nil, false end
	if #screen_images == 1 then return first_image.image, false end
	local has_all_positions = true
	for _, screen_image in ipairs(screen_images) do has_all_positions = has_all_positions and screen_image.logical_rectangle ~= nil end
	local placed_images, next_x = {}, 0 --: is(placed_images, List(PlacedScreenImage))
	for _, screen_image in ipairs(screen_images) do
		local image = screen_image.image
		local rectangle = has_all_positions and screen_image.logical_rectangle
			or { x = next_x, y = 0, width = image.width, height = image.height }
		--: is(rectangle, screen_capture.ScreenRectangle)
		next_x = next_x + image.width
		if rectangle.width > 0 and rectangle.height > 0 then
			placed_images[#placed_images + 1] = { captured_image = image, rectangle = rectangle }
		end
	end
	if #placed_images == 0 then return first_image.image, false end
	local scale, left, top, right, bottom = 0, math.huge, math.huge, -math.huge, -math.huge
	for _, placed_image in ipairs(placed_images) do
		local rectangle = placed_image.rectangle
		scale = max(scale, placed_image.captured_image.width / rectangle.width)
		left, top = min(left, rectangle.x), min(top, rectangle.y)
		right, bottom = max(right, rectangle.x + rectangle.width), max(bottom, rectangle.y + rectangle.height)
	end
	local width, height = max(1, floor((right - left) * scale + 0.5)), max(1, floor((bottom - top) * scale + 0.5))
	local pixels, is_resampled = memory.UInt32s(width * height), false
	pixels:fill(0, width * height, 0)
	for _, placed_image in ipairs(placed_images) do
		local source, rectangle = placed_image.captured_image, placed_image.rectangle
		local x0, y0 = floor((rectangle.x - left) * scale + 0.5), floor((rectangle.y - top) * scale + 0.5)
		local scaled_width = min(width - x0, floor(rectangle.width * scale + 0.5))
		local scaled_height = min(height - y0, floor(rectangle.height * scale + 0.5))
		if scaled_width == source.width and scaled_height == source.height then
			for y = 0, scaled_height - 1 do pixels:copy((y0 + y) * width + x0, source.pixels, y * source.width, scaled_width) end
		else
			is_resampled = true
			for y = 0, scaled_height - 1 do
				local source_offset = min(source.height - 1, floor((y + 0.5) * source.height / scaled_height)) * source.width
				local target_offset = (y0 + y) * width + x0
				for x = 0, scaled_width - 1 do
					local source_x = min(source.width - 1, floor((x + 0.5) * source.width / scaled_width))
					pixels:set(target_offset + x, source.pixels:get(source_offset + source_x))
				end
			end
		end
	end
	return { pixels = pixels, width = width, height = height }, is_resampled
end

return M
