-- Finds which of many boxes, in their order, may touch one, without looking at
-- all of them: 16 neighbors have a box around them, 16 of those the next, and
-- so on. That's fast where neighbors in the list lie near each other, as what
-- is written from top to bottom does.
--
--   boxes(list) -> tree. list: each { x0, y0, x1, y1 }, by these names
--   tree:next(index, x0, y0, x1, y1): the first from index on that may touch
--     this box, or nil
local min, max, huge = math.min, math.max, math.huge

--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- each: how many of the list one of its boxes is around
--: Level = { each = Number, boxes = List(Box) }

local EACH = 16

local Tree = {}
Tree.__index = Tree

function Tree:next(index, x0, y0, x1, y1)
	while index <= self.count do
		if (index - 1) % EACH ~= 0 then return index end
		local on = index
		for _, level in ipairs(self.levels) do
			if (index - 1) % level.each == 0 then
				local box = level.boxes[(index - 1) / level.each + 1]
				if box and (box.x0 > x1 or box.x1 < x0 or box.y0 > y1 or box.y1 < y0) then
					on = index + level.each
					break
				end
			end
		end
		if on == index then return index end
		index = on
	end
	return nil
end
--: is_function(Tree.next, { Tree, Number, Number, Number, Number, Number }, { Optional(Number) })

return function(list)
	--: is(list, List(Box))
	-- From the largest boxes to the smallest
	local levels, below, each = {}, list, 1
	--: is(levels, List(Level))
	--: is(below, List(Box))
	while #below > 1 do
		local boxes = {}
		--: is(boxes, List(Box))
		for first = 1, #below, EACH do
			local x0, y0, x1, y1 = huge, huge, -huge, -huge
			for index = first, min(first + EACH - 1, #below) do
				local box = below[index]
				if box then x0, y0, x1, y1 = min(x0, box.x0), min(y0, box.y0), max(x1, box.x1), max(y1, box.y1) end
			end
			boxes[#boxes + 1] = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
		end
		each = each * EACH
		table.insert(levels, 1, { each = each, boxes = boxes })
		below = boxes
	end
	return setmetatable({ levels = levels, count = #list }, Tree)
end
