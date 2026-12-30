-- Finds the boxes of a list that may touch a given box, without looking at all of
-- them. Each group of 16 neighbors has a bounding box, each 16 of those have another
-- one, and so on. This is fast if neighbors in the list are close to each other, as
-- in text that is written from top to bottom.
--
--   boxes(list) -> tree. list: of tables with x0, y0, x1, y1
--   tree:next(index, x0, y0, x1, y1): the index of the first box, from index on,
--     that may touch this one, or nil
local min, max, huge = math.min, math.max, math.huge

--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- each: how many entries of the list a box of this level covers
--: Level = { each = Number, boxes = List(Box) }

local EACH = 16

local Tree = {}
Tree.__index = Tree

function Tree:next(index, x0, y0, x1, y1)
	--: is(index, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(Optional(Number))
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

return function(list)
	--: is(list, List(Box))
	-- Ordered from the largest boxes to the smallest.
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
