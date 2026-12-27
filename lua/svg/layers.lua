-- Pixels that are being painted: rectangles of the picture with 4 numbers for each pixel, red, green, blue and alpha, from 0 to 1 and multiplied by the alpha, or with 1, how much of it is seen.
--
--   layers.new(memory, most) -> Layers. most: how many bytes all that are used at the same time may have
--   Layers:layer(x0, y0, x1, y1), Layers:mask(x0, y0, x1, y1) -> a Layer of these pixels, all 0. Layers:free(layer): it can be used for another one
local memories = require("bind.memory")

local M = {}

local floor, max = math.floor, math.max

--: Layer = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, w = Number, h = Number, px = memories.Floats }
local Layers = {}
Layers.__index = Layers

function M.new(memory, most)
	--: is(memory, memories.Memory); is(most, Number)
	local free_ones = {} --: is(free_ones, List(memories.Floats))
	return setmetatable({ memory = memory, most = most, used = 0, free_ones = free_ones }, Layers)
end
--: is_function(M.new, { memories.Memory, Number }, { Layers })

function Layers:take(x0, y0, x1, y1, numbers)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(numbers, Number)
	local w, h = max(0, x1 - x0), max(0, y1 - y0)
	local size = w * h * numbers
	local found = nil --: is(found, Optional(memories.Floats))
	for i = #self.free_ones, 1, -1 do
		local one = self.free_ones[i]
		if not found and one and one:size() >= size and one:size() <= 2 * size + 4096 then
			found = one
			table.remove(self.free_ones, i)
			one:fill(0, size, 0)
		end
	end
	local px = found or self.memory.Floats(max(1, floor(size)))
	self.used = self.used + px:size() * 4
	if self.used > self.most then error("its filters, masks and groups need too much memory", 0) end
	return { x0 = x0, y0 = y0, x1 = x0 + w, y1 = y0 + h, w = w, h = h, px = px }
end
--: is_function(Layers.take, { Layers, Number, Number, Number, Number, Number }, { Layer })

function Layers:layer(x0, y0, x1, y1) return self:take(x0, y0, x1, y1, 4) end
--: is_function(Layers.layer, { Layers, Number, Number, Number, Number }, { Layer })
function Layers:mask(x0, y0, x1, y1) return self:take(x0, y0, x1, y1, 1) end
--: is_function(Layers.mask, { Layers, Number, Number, Number, Number }, { Layer })

function Layers:free(layer)
	--: is(layer, Layer)
	self.used = self.used - layer.px:size() * 4
	-- A few are enough, as what is drawn next to each other needs layers of about the same size.
	if #self.free_ones >= 6 then table.remove(self.free_ones, 1) end
	self.free_ones[#self.free_ones + 1] = layer.px
end

M.Layers = Layers

return M
