-- Regions of device pixels: lists of rectangles that don't touch each other.

-- x0, y0, x1, y1. The pixels at x1 and y1 aren't included.
--: PixelBounds = { Number, Number, Number, Number }

local M = {}

local min, max = math.min, math.max

-- With more rectangles, two are replaced by their bounding box. That repaints slightly more pixels, but limits the number of operations for
-- each frame.
local MAX_RECTANGLES = 16

local function are_touching(rect, other_rect)
	--: is(rect, PixelBounds)
	--: is(other_rect, PixelBounds)
	--: returns(Boolean)
	return rect[1] <= other_rect[3] and other_rect[1] <= rect[3] and rect[2] <= other_rect[4] and other_rect[2] <= rect[4]
end

local function calculate_union(rect, other_rect)
	--: is(rect, PixelBounds); is(other_rect, PixelBounds)
	--: returns(PixelBounds)
	return { min(rect[1], other_rect[1]), min(rect[2], other_rect[2]), max(rect[3], other_rect[3]), max(rect[4], other_rect[4]) }
end

local function calculate_area(rect)
	--: is(rect, PixelBounds)
	--: returns(Number)
	return (rect[3] - rect[1]) * (rect[4] - rect[2])
end

local function find_touching(region, pixel_bounds)
	for index, other_bounds in ipairs(region) do
		if are_touching(other_bounds, pixel_bounds) then return index, other_bounds end
	end
	return nil, nil
end

-- Returns the positions of the two rectangles whose bounding box adds the least area, and that box.
local function find_cheapest_merge(region)
	local best, first, second, merged
	for index, rect in ipairs(region) do
		for other_index, other_rect in ipairs(region) do
			if other_index > index then
				local bounding_box = calculate_union(rect, other_rect)
				local cost = calculate_area(bounding_box) - calculate_area(rect) - calculate_area(other_rect)
				if not best or cost < best then best, first, second, merged = cost, index, other_index, bounding_box end
			end
		end
	end
	return first, second, merged
end

-- Merges the added rectangle with those that it touches. Does nothing if it is nil or empty.
function M.add_rect(region, added_rect)
	--: is(region, List(PixelBounds))
	--: is(added_rect, Optional(PixelBounds))
	--: returns()
	if not added_rect or added_rect[1] >= added_rect[3] or added_rect[2] >= added_rect[4] then return end
	local rect = { added_rect[1], added_rect[2], added_rect[3], added_rect[4] }
	--: is(rect, PixelBounds)
	local index, other_rect = find_touching(region, rect)
	while index and other_rect do
		table.remove(region, index)
		rect = calculate_union(other_rect, rect)
		index, other_rect = find_touching(region, rect)
	end
	region[#region + 1] = rect
	if #region > MAX_RECTANGLES then
		local first, second, merged = find_cheapest_merge(region)
		table.remove(region, second)
		table.remove(region, first)
		M.add_rect(region, merged)
	end
end

function M.add_rects(region, added_rects)
	--: is(region, List(PixelBounds))
	--: is(added_rects, List(PixelBounds))
	--: returns()
	for _, rect in ipairs(added_rects) do M.add_rect(region, rect) end
end

-- Returns the region of rects, rounded outward to whole pixels, within a surface of this size.
function M.clip_to_size(rects, width, height)
	--: is(rects, List(PixelBounds))
	--: is(width, Number)
	--: is(height, Number)
	--: returns(List(PixelBounds))
	local clipped_rects = {}
	--: is(clipped_rects, List(PixelBounds))
	for _, rect in ipairs(rects) do
		M.add_rect(clipped_rects, { max(0, math.floor(rect[1])), max(0, math.floor(rect[2])), min(width, math.ceil(rect[3])), min(height, math.ceil(rect[4])) })
	end
	return clipped_rects
end

return M
