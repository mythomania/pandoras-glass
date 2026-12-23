-- Regions of device pixels as lists of rectangles { x0, y0, x1, y1 }
-- (half-open: x0 <= x < x1), kept few by merging.
local M = {}

local min, max = math.min, math.max

-- Most rectangles a region keeps; more are merged into their bounding
-- boxes, which repaints a little more but keeps each repaint and each
-- present to a few operations.
M.LIMIT = 16

local function touches(a, b)
	return a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4]
end

local function union(a, b)
	return { min(a[1], b[1]), min(a[2], b[2]), max(a[3], b[3]), max(a[4], b[4]) }
end

local function area(r) return (r[3] - r[1]) * (r[4] - r[2]) end

-- Adds rectangle r (nil or empty: nothing) to the region, merging it with
-- rectangles it overlaps or touches.
function M.add(region, r)
	if not r or r[1] >= r[3] or r[2] >= r[4] then return end
	r = { r[1], r[2], r[3], r[4] }
	local i = 1
	while i <= #region do
		if touches(region[i], r) then
			r = union(table.remove(region, i), r)
			i = 1
		else
			i = i + 1
		end
	end
	region[#region + 1] = r
	while #region > M.LIMIT do
		local bi, bj, best = 1, 2, math.huge
		for a = 1, #region do
			for b = a + 1, #region do
				local cost = area(union(region[a], region[b])) - area(region[a]) - area(region[b])
				if cost < best then bi, bj, best = a, b, cost end
			end
		end
		local merged = union(region[bi], region[bj])
		table.remove(region, bj)
		table.remove(region, bi)
		M.add(region, merged)
	end
end

function M.add_all(region, other)
	for _, r in ipairs(other) do M.add(region, r) end
end

return M
