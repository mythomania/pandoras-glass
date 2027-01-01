-- An index for finding the boxes of a list that may overlap a given box, without testing all of them.
-- Each group of GROUP_SIZE consecutive boxes has a bounding box, each GROUP_SIZE of those have another one, and so on. It's fast if
-- consecutive boxes are close to each other, such as those of the lines of a text.
local min, max, huge = math.min, math.max, math.huge

--: BoundingBox = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- entries_per_box: How many boxes of the original list each box of this level contains.
--: BoundingBoxLevel = { entries_per_box = Number, boxes = List(BoundingBox) }

local GROUP_SIZE = 16

local BoundingBoxIndex = {}
BoundingBoxIndex.__index = BoundingBoxIndex

-- Returns the position of the first box, from index on, that may overlap the given box; nil if there is none. The result can be a box that
-- doesn't overlap it.
function BoundingBoxIndex:find_next_candidate(index, x0, y0, x1, y1)
	--: is(index, Number); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(Optional(Number))
	while index <= self.count do
		if (index - 1) % GROUP_SIZE ~= 0 then return index end
		local next_index = index
		for _, level in ipairs(self.levels) do
			if (index - 1) % level.entries_per_box == 0 then
				local box = level.boxes[(index - 1) / level.entries_per_box + 1]
				if box and (box.x0 > x1 or box.x1 < x0 or box.y0 > y1 or box.y1 < y0) then
					next_index = index + level.entries_per_box
					break
				end
			end
		end
		if next_index == index then return index end
		index = next_index
	end
	return nil
end

return function(list)
	--: is(list, List(BoundingBox))
	--: returns(BoundingBoxIndex)
	-- Ordered from the largest boxes to the smallest.
	local levels, lower_boxes, entries_per_box = {}, list, 1
	--: is(levels, List(BoundingBoxLevel))
	--: is(lower_boxes, List(BoundingBox))
	while #lower_boxes > 1 do
		local boxes = {}
		--: is(boxes, List(BoundingBox))
		for first = 1, #lower_boxes, GROUP_SIZE do
			local x0, y0, x1, y1 = huge, huge, -huge, -huge
			for index = first, min(first + GROUP_SIZE - 1, #lower_boxes) do
				local box = lower_boxes[index]
				if box then x0, y0, x1, y1 = min(x0, box.x0), min(y0, box.y0), max(x1, box.x1), max(y1, box.y1) end
			end
			boxes[#boxes + 1] = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 }
		end
		entries_per_box = entries_per_box * GROUP_SIZE
		table.insert(levels, 1, { entries_per_box = entries_per_box, boxes = boxes })
		lower_boxes = boxes
	end
	return setmetatable({ levels = levels, count = #list }, BoundingBoxIndex)
end
