-- Textures made smaller, for a card or a device that can't hold them as large as they are. Colors aren't multiplied
-- with alpha here.
--
--   smaller.halve(memory, image) -> one of half the width and height
--   smaller.fit(memory, image, side) -> the image, halved until neither side is longer than `side`
local memories = require("bind.memory")
local raster = require("draw.raster")

local M = {}

local floor, max = math.floor, math.max

-- A picture at half the width and height: each pixel the mean of four, colors weighted by their alpha as they aren't
-- multiplied with it.
function M.halve(memory, image)
	--: is(memory, memories.Memory); is(image, raster.Image)
	local w, h = max(1, floor(image.w / 2)), max(1, floor(image.h / 2))
	local out = memory.UInt32s(w * h)
	local from, to = image.px:bytes(), out:bytes()
	local right, below = image.w > 1 and 4 or 0, image.h > 1 and 4 * image.w or 0
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local at, into = 4 * (2 * y * image.w + 2 * x), 4 * (y * w + x)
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
	return { px = out, w = w, h = h }
end
--: is_function(M.halve, { memories.Memory, raster.Image }, { raster.Image })

function M.fit(memory, image, side)
	--: is(memory, memories.Memory); is(image, raster.Image); is(side, Number)
	while (image.w > side or image.h > side) and (image.w > 1 or image.h > 1) do image = M.halve(memory, image) end
	return image
end
--: is_function(M.fit, { memories.Memory, raster.Image, Number }, { raster.Image })

return M
