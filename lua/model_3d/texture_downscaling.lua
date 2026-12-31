-- Textures downscaled, for a GPU or a device that can't hold them at full size. Colors aren't multiplied
-- with alpha here.
--
--   smaller.halve(memory, image) -> one of half the width and height
--   smaller.fit(memory, image, side) -> the image, halved until neither side is longer than `side`
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local M = {}

local floor, max = math.floor, math.max

-- A picture at half the width and height: each pixel the mean of four, colors weighted by their alpha as they aren't
-- multiplied with it.
function M.halve(memory, image)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage)
	--: returns(pixel_images.PixelImage)
	local w, h = max(1, floor(image.width / 2)), max(1, floor(image.height / 2))
	local out = memory.UInt32s(w * h)
	local from, to = image.pixels:bytes(), out:bytes()
	local right, below = image.width > 1 and 4 or 0, image.height > 1 and 4 * image.width or 0
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local at, into = 4 * (2 * y * image.width + 2 * x), 4 * (y * w + x)
			local a1, a2, a3, a4 = from:get(at + 3), from:get(at + right + 3), from:get(at + below + 3), from:get(at + below + right + 3)
			local alpha = a1 + a2 + a3 + a4
			for part = 0, 2 do
				local sum = alpha == 0 and from:get(at + part) + from:get(at + right + part) + from:get(at + below + part) + from:get(at + below + right + part)
					or (from:get(at + part) * a1 + from:get(at + right + part) * a2 + from:get(at + below + part) * a3 + from:get(at + below + right + part) * a4) * 4 / alpha
				to:set(into + part, floor(sum / 4 + 0.5))
			end
			to:set(into + 3, floor(alpha / 4 + 0.5))
		end
	end
	return { pixels = out, width = w, height = h }
end

function M.fit(memory, image, side)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage); is(side, Number)
	--: returns(pixel_images.PixelImage)
	while (image.width > side or image.height > side) and (image.width > 1 or image.height > 1) do image = M.halve(memory, image) end
	return image
end

return M
