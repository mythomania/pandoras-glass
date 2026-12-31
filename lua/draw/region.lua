-- Regions of device pixels as lists of rectangles { x0, y0, x1, y1 }
-- (half-open: x0 <= x < x1), kept few by merging.
--: Rect = { Number, Number, Number, Number }

local M = {}

local min, max = math.min, math.max

-- The maximum number of rectangles in a region. Beyond that, some are merged into
-- their bounding boxes, which repaints slightly more but limits the number of operations
-- for each repaint and present.
M.LIMIT = 16

local function touches(a, b)
	--: is(a, Rect)
	--: is(b, Rect)
	--: returns(Boolean)
	return a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4]
end

local function union(a, b)
	--: is(a, Rect); is(b, Rect)
	--: returns(Rect)
	return { min(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3]), max(a[4], b[4]) }
end

local function area(r)
	--: is(r, Rect)
	--: returns(Number)
	return (r[3] - r[1]) * (r[4] - r[2])
end

local function first_touching(region, r)
	for i, other in ipairs(region) do
		if touches(other, r) then return i, other end
	end
	return nil, nil
end

-- The two rectangles whose bounding box adds the least area, and that box.
local function closest(region)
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

-- Adds rectangle r (nothing if nil or empty) to the region, merging it with
-- rectangles it overlaps or touches.
function M.add_rect(region, r)
	--: is(region, List(Rect))
	--: is(r, Optional(Rect))
	--: returns()
	if not r or r[1] >= r[3] or r[2] >= r[4] then return end
	local rect = { r[1], r[2], r[3], r[4] }
	--: is(rect, Rect)
	local i, other_rect = first_touching(region, rect)
	while i and other_rect do
		table.remove(region, i)
		rect = union(other_rect, rect)
		i, other_rect = first_touching(region, rect)
	end
	region[#region + 1] = rect
	if #region > M.LIMIT then
		local first, second, merged = closest(region)
		table.remove(region, second)
		table.remove(region, first)
		M.add_rect(region, merged)
	end
end

function M.add_all(region, other)
	--: is(region, List(Rect))
	--: is(other, List(Rect))
	--: returns()
	for _, r in ipairs(other) do M.add_rect(region, r) end
end

-- Clips the rectangles to w x h pixels and rounds them outward to whole pixels.
function M.clip_to_size(rects, w, h)
	--: is(rects, List(Rect))
	--: is(w, Number)
	--: is(h, Number)
	--: returns(List(Rect))
	local out = {}
	--: is(out, List(Rect))
	for _, r in ipairs(rects) do
		M.add_rect(out, { max(0, math.floor(r[1])), max(0, math.floor(r[2])), min(w, math.ceil(r[3])), min(h, math.ceil(r[4])) })
	end
	return out
end

return M
