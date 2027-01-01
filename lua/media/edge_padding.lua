-- Pads images for programs that resize as docs/making.md defines it, but treat the edges differently.
local pixel_buffer = require("media.pixel_buffer")
local kernels = require("media.kernels")
local memories = require("bind.memory")
local rendering = require("media.rendering")

local max, min = math.max, math.min

local M = {}

-- Returns the image of the step, extended with the color of its edges, and x, y, width, height: resize the padded image to this width and
-- height, then crop the bounds of the step at x, y.
function M.pad_resize_input(memory, step)
	--: is(memory, memories.Memory)
	--: is(step, rendering.ResizeStep)
	--: returns(pixel_buffer.RgbaImage, Number, Number, Number, Number)
	local image_bounds, bounds = step.image.bounds, step.bounds
	local source_padding_x, result_padding_x = kernels.measure_padding(step.kernel, image_bounds.width_px, bounds.width_px)
	local source_padding_y, result_padding_y = kernels.measure_padding(step.kernel, image_bounds.height_px, bounds.height_px)
	local padded_bounds = { left_px = 0, top_px = 0, width_px = image_bounds.width_px + 2 * source_padding_x, height_px = image_bounds.height_px + 2 * source_padding_y } --: is(padded_bounds, pixel_buffer.ImageBounds)
	local padded = pixel_buffer.remap_image(memory, step.image, padded_bounds, function(x, y) return max(0, min(image_bounds.width_px - 1, x - source_padding_x)), max(0, min(image_bounds.height_px - 1, y - source_padding_y)) end)
	return padded, result_padding_x, result_padding_y, bounds.width_px + 2 * result_padding_x, bounds.height_px + 2 * result_padding_y
end

return M
