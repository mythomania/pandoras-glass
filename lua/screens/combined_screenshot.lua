-- One picture of several that were taken of screens (screens.capturing), each where its screen is.
--
--   joined(memory, parts) -> image, is_resampled; or nil if there is no part. image: premultiplied 0xAARRGGBB, transparent where no screen is
--     One part is returned as it is. Several are drawn at the scale of the densest screen among them, so that one's pixels stay as they are; a screen with another scale is resampled (the nearest pixel), and
--     is_resampled says so. Parts without a place are put side by side, from left to right.
local capturing = require("screens.capturing")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local floor, max, min = math.floor, math.max, math.min

return function(memory, parts)
	--: is(memory, memories.Memory); is(parts, List(capturing.ScreenImage))
	local first = parts[1]
	if not first then return nil, false end
	if #parts == 1 then return first.image, false end
	local placed, beside = {}, 0 --: is(placed, List({ picture = pixel_images.PixelImage, place = capturing.ScreenRectangle }))
	for _, part in ipairs(parts) do if not part.logical_rectangle then beside = beside + 1 end end
	local next_x = 0
	for _, part in ipairs(parts) do
		-- If the system says of some where they are and of others not, nothing is known about how they lie to each other.
		local place = beside == 0 and part.logical_rectangle or { x = next_x, y = 0, width = part.image.width, height = part.image.height } --: is(place, capturing.ScreenRectangle)
		next_x = next_x + part.image.width
		if place.width > 0 and place.height > 0 then placed[#placed + 1] = { picture = part.image, place = place } end
	end
	if #placed == 0 then return first.image, false end
	local scale, left, top, right, bottom = 0, math.huge, math.huge, -math.huge, -math.huge
	for _, one in ipairs(placed) do
		local place = one.place
		scale = max(scale, one.picture.width / place.width)
		left, top, right, bottom = min(left, place.x), min(top, place.y), max(right, place.x + place.width), max(bottom, place.y + place.height)
	end
	local w, h = max(1, floor((right - left) * scale + 0.5)), max(1, floor((bottom - top) * scale + 0.5))
	local px, is_resampled = memory.UInt32s(w * h), false
	px:fill(0, w * h, 0)
	for _, one in ipairs(placed) do
		local from, place = one.picture, one.place
		local x0, y0 = floor((place.x - left) * scale + 0.5), floor((place.y - top) * scale + 0.5)
		local to_w, to_h = min(w - x0, floor(place.width * scale + 0.5)), min(h - y0, floor(place.height * scale + 0.5))
		if to_w == from.width and to_h == from.height then
			for y = 0, to_h - 1 do px:copy((y0 + y) * w + x0, from.pixels, y * from.width, to_w) end
		else
			is_resampled = true
			for y = 0, to_h - 1 do
				local row, to = min(from.height - 1, floor((y + 0.5) * from.height / to_h)) * from.width, (y0 + y) * w + x0
				for x = 0, to_w - 1 do px:set(to + x, from.pixels:get(row + min(from.width - 1, floor((x + 0.5) * from.width / to_w)))) end
			end
		end
	end
	local image = { pixels = px, width = w, height = h } --: is(image, pixel_images.PixelImage)
	return image, is_resampled
end
