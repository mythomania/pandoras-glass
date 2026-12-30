-- Where model_3d.card_drawer writes an order for the GPU process (gpu.command_protocol), as draw.gpu_painter
-- does for windows. Whoever has the process sends what `finish` gives.
--
--   card_writer.new(memory, costs) -> a Writer
--     costs: gpu.triangle_pipeline's, of the GPU. An order whose triangles could cost more than their `longest` is refused, and
--       the process ends
--     steps: the list that orders.code adds to
--     new_id() -> a number for a frame, a texture or records, which no other has in this process
--     give(words) -> the word of the order's memory at which these begin. They aren't copied: nothing may write to
--       them until the order is sent
--     finish() -> the order, and the Writer is empty again
local memories = require("bind.memory")
local orders = require("gpu.command_protocol")
local solid = require("gpu.triangle_pipeline")

local M = {}

local Writer = {}
Writer.__index = Writer

function Writer:new_id()
	--: returns(Number)
	self.last = self.last + 1
	return self.last
end

function Writer:give(words)
	--: is(words, memories.UInt32s)
	--: returns(Number)
	local at = self.size
	self.given[#self.given + 1], self.size = words, at + words:size()
	return at
end

function Writer:finish()
	--: returns(List(memories.Bytes))
	local order = orders.pack(self.memory, self.own, 1, self.steps, self.given)
	self.steps, self.given, self.size = {}, {}, 1
	return order
end

function M.new(memory, costs)
	--: is(memory, memories.Memory); is(costs, solid.Costs)
	--: returns(Writer)
	-- own: an order has at least one word of its own, so what is given begins at word 1.
	local self = setmetatable({ memory = memory, own = memory.UInt32s(1), steps = {}, given = {}, size = 1, last = 0, costs = costs }, Writer)
	--: is(self.steps, List(Number)); is(self.given, List(memories.UInt32s))
	return self
end

M.Writer = Writer
return M
