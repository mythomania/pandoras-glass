-- For programs that resize as docs/making.md says, but do something else at the edges.
--
--   padding.padded(memory, step) -> image, x, y, width, height: the image of a "resized" step with more of the color at its edges around it. Resized to width and height with the
--     step's kernel, the pixels from x, y on are those that are wanted, and none of them depends on what is beyond
local images = require("media.images")
local kernels = require("media.kernels")
local memories = require("bind.memory")
local painting = require("media.painting")

local max, min = math.max, math.min

local M = {}

function M.padded(memory, step)
	--: is(memory, memories.Memory)
	--: is(step, painting.ResizedStep)
	local own, frame = step.image.frame, step.frame
	local old_x, new_x = kernels.padding(step.kernel, own.width_px, frame.width_px)
	local old_y, new_y = kernels.padding(step.kernel, own.height_px, frame.height_px)
	local wide = { left_px = 0, top_px = 0, width_px = own.width_px + 2 * old_x, height_px = own.height_px + 2 * old_y } --: is(wide, images.Frame)
	local padded = images.copied(memory, step.image, wide, function(x, y) return max(0, min(own.width_px - 1, x - old_x)), max(0, min(own.height_px - 1, y - old_y)) end)
	return padded, new_x, new_y, frame.width_px + 2 * new_x, frame.height_px + 2 * new_y
end
--: is_function(M.padded, { memories.Memory, painting.ResizedStep }, { images.Image, Number, Number, Number, Number })

return M
