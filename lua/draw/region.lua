-- Regions of device pixels: lists of rectangles that don't touch each other.

-- x0, y0, x1, y1. The pixels at x1 and y1 aren't included.
--: PixelBounds = { Number, Number, Number, Number }

local M = {}

local min, max = math.min, math.max

-- With more rectangles, two are replaced by their bounding box. That repaints slightly more pixels, but limits the number of operations for
-- each frame.
local MAX_RECTANGLES = 16

local function touches(a, b)
	--: is(a, PixelBounds)
	--: is(b, PixelBounds)
	--: returns(Boolean)
	return a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4]
end

local function union(a, b)
	--: is(a, PixelBounds); is(b, PixelBounds)
	--: returns(PixelBounds)
	return { min(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3]), max(a[4], b[4]) }
end

local function area(r)
	--: is(r, PixelBounds)
	--: returns(Number)
	return (r[3] - r[1]) * (r[4] - r[2])
end

local function first_touching(region, pixel_bounds)
	for i, other_bounds in ipairs(region) do
		if touches(other_bounds, pixel_bounds) then return i, other_bounds end
	end
	return nil, nil
end

-- Returns the positions of the two rectangles whose bounding box adds the least area, and that box.
local function find_cheapest_merge(region)
	local best, first, second, merged
	for i, a in ipairs(region) do
		for j, b in ipairs(region) do
			if j > i then
				local both = union(a, b)
				local cost = area(both) - area(a) - area(b)
				if not best or cost < best then best, first, second, merged = cost, i, j, both end
			end
		end
	end
	return first, second, merged
end

-- Adds r to region, merged with the rectangles that it touches. Does nothing if r is nil or empty.
function M.add_rect(region, r)
	--: is(region, List(PixelBounds))
	--: is(r, Optional(PixelBounds))
	--: returns()
	if not r or r[1] >= r[3] or r[2] >= r[4] then return end
	local rect = { r[1], r[2], r[3], r[4] }
	--: is(rect, PixelBounds)
	local i, other_rect = first_touching(region, rect)
	while i and other_rect do
		table.remove(region, i)
		rect = union(other_rect, rect)
		i, other_rect = first_touching(region, rect)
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
	for _, r in ipairs(added_rects) do M.add_rect(region, r) end
end

-- Returns the region of rects, rounded outward to whole pixels, within a surface of w x h pixels.
function M.clip_to_size(rects, w, h)
	--: is(rects, List(PixelBounds))
	--: is(w, Number)
	--: is(h, Number)
	--: returns(List(PixelBounds))
	local clipped_rects = {}
	--: is(clipped_rects, List(PixelBounds))
	for _, r in ipairs(rects) do
		M.add_rect(clipped_rects, { max(0, math.floor(r[1])), max(0, math.floor(r[2])), min(w, math.ceil(r[3])), min(h, math.ceil(r[4])) })
	end
	return clipped_rects
end

return M
