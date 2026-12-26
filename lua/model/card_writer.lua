-- Where model.card_drawer writes an order for the process that has the graphics card (gpu.orders), as draw.on_card
-- does for windows. Whoever has the process sends what `finish` gives.
--
--   card_writer.new(memory, costs) -> a Writer
--     costs: gpu.solid's, of the card. An order whose triangles could cost more than gpu.solid.LONGEST_MS is refused, and
--       the process ends
--     steps: the list that orders.code adds to
--     new_id() -> a number for a picture or for records, which no other has in this process
--     give(words) -> the word of the order's memory at which these begin. They aren't copied: nothing may write to
--       them until the order is sent
--     finish() -> the order, and the Writer is empty again
local memories = require("bind.memory")
local orders = require("gpu.orders")
local solid = require("gpu.solid")

local M = {}

local Writer = {}
Writer.__index = Writer

function Writer:new_id()
	self.last = self.last + 1
	return self.last
end
--: is_function(Writer.new_id, { Writer }, { Number })

function Writer:give(words)
	--: is(words, memories.UInt32s)
	local at = self.size
	self.given[#self.given + 1], self.size = words, at + words:size()
	return at
end
--: is_function(Writer.give, { Writer, memories.UInt32s }, { Number })

function Writer:finish()
	local order = orders.pack(self.memory, self.own, 1, self.steps, self.given)
	self.steps, self.given, self.size = {}, {}, 1
	return order
end
--: is_function(Writer.finish, { Writer }, { List(memories.Bytes) })

function M.new(memory, costs)
	--: is(memory, memories.Memory); is(costs, solid.Costs)
	-- own: an order has at least one word of its own, so what is given begins at word 1.
	local self = setmetatable({ memory = memory, own = memory.UInt32s(1), steps = {}, given = {}, size = 1, last = 0, costs = costs }, Writer)
	--: is(self.steps, List(Number)); is(self.given, List(memories.UInt32s))
	return self
end
--: is_function(M.new, { memories.Memory, solid.Costs }, { Writer })

M.Writer = Writer
return M
