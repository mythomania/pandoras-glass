-- Allocates the pixel buffers into which an SVG is painted, reuses released ones, and limits their total size.
local memories = require("bind.memory")

local M = {}

local floor, max = math.floor, math.max

-- The pixels from x0, y0 to before x1, y1, row by row. An RGBA layer has four values per pixel: red, green, blue and alpha, from 0 to 1,
-- with the colors premultiplied by alpha. A coverage layer has one value per pixel, from 0 to 1.
-- values can be longer than the pixels need, because buffers are reused.
--: PixelLayer = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, width = Number, height = Number, values = memories.Floats }
local PixelLayerPool = {}
PixelLayerPool.__index = PixelLayerPool

-- max_bytes: The limit for all layers that are in use at the same time. Allocating more raises an error with a text for the user.
function M.create_pixel_layer_pool(memory, max_bytes)
	--: is(memory, memories.Memory); is(max_bytes, Number)
	--: returns(PixelLayerPool)
	local free_buffers = {} --: is(free_buffers, List(memories.Floats))
	return setmetatable({ memory = memory, max_bytes = max_bytes, used_bytes = 0, free_buffers = free_buffers }, PixelLayerPool)
end

function PixelLayerPool:allocate_layer(x0, y0, x1, y1, channel_count)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(channel_count, Number)
	--: returns(PixelLayer)
	local width, height = max(0, x1 - x0), max(0, y1 - y0)
	local value_count = width * height * channel_count
	local reused_buffer = nil --: is(reused_buffer, Optional(memories.Floats))
	for i = #self.free_buffers, 1, -1 do
		local free_buffer = self.free_buffers[i]
		if not reused_buffer and free_buffer and free_buffer:size() >= value_count and free_buffer:size() <= 2 * value_count + 4096 then
			reused_buffer = free_buffer
			table.remove(self.free_buffers, i)
			free_buffer:fill(0, value_count, 0)
		end
	end
	local values = reused_buffer or self.memory.Floats(max(1, floor(value_count)))
	self.used_bytes = self.used_bytes + values:size() * 4
	if self.used_bytes > self.max_bytes then error("its filters, masks and groups need too much memory", 0) end
	return { x0 = x0, y0 = y0, x1 = x0 + width, y1 = y0 + height, width = width, height = height, values = values }
end

-- Returns a layer whose values are all 0.
function PixelLayerPool:allocate_rgba_layer(x0, y0, x1, y1)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(PixelLayer)
	return self:allocate_layer(x0, y0, x1, y1, 4)
end
-- Returns a layer whose values are all 0.
function PixelLayerPool:allocate_coverage_layer(x0, y0, x1, y1)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(PixelLayer)
	return self:allocate_layer(x0, y0, x1, y1, 1)
end

-- Makes the layer's buffer available for new layers. The layer must not be used or released again.
function PixelLayerPool:release_layer(layer)
	--: is(layer, PixelLayer)
	--: returns()
	self.used_bytes = self.used_bytes - layer.values:size() * 4
	-- A few are enough, because layers that are needed soon after each other have about the same size.
	if #self.free_buffers >= 6 then table.remove(self.free_buffers, 1) end
	self.free_buffers[#self.free_buffers + 1] = layer.values
end

M.PixelLayerPool = PixelLayerPool

return M
