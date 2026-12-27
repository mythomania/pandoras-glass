-- How much of each pixel polygons cover, where they may cross and cover each other: draw.area is only for outlines that don't. In each row of pixels, SUB lines are looked at, each exactly across.
--
--   cover.new(memory, x0, y0, x1, y1) -> Cover, for these pixels
--   cover:add(points): a polygon, x and y in turn, in pixels. cover:clear(): none any more
--   cover:rows(is_even_odd, take): take(y, row, from, to) for each row with something in it: row:get(x - x0) is what is covered of pixel x, from 0 to 1, for x from `from` to before `to`; nothing elsewhere
local memories = require("bind.memory")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local SUB = 16

local Cover = {}
Cover.__index = Cover

function M.new(memory, x0, y0, x1, y1)
	--: is(memory, memories.Memory); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	local w = max(0, x1 - x0)
	local top, bottom, x, slope, turn, after, heads = {}, {}, {}, {}, {}, {}, {} --: is(top, List(Number)); is(bottom, List(Number)); is(x, List(Number)); is(slope, List(Number)); is(turn, List(Number)); is(after, List(Number)); is(heads, Map(Number, Number))
	return setmetatable({ x0 = x0, y0 = y0, x1 = x1, y1 = y1, count = 0, top = top, bottom = bottom, x = x, slope = slope, turn = turn, heads = heads, after = after, delta = memory.Floats(w + 2), row = memory.Floats(w + 2) }, Cover)
end
--: is_function(M.new, { memories.Memory, Number, Number, Number, Number }, { Cover })

function Cover:clear()
	self.count, self.heads = 0, {}
end

function Cover:add(points)
	--: is(points, List(Number))
	local size = #points
	if size < 4 then return end
	local x0, y0, y1 = self.x0, self.y0, self.y1
	local tops, bottoms, xs, slopes, turns, heads, after, count = self.top, self.bottom, self.x, self.slope, self.turn, self.heads, self.after, self.count
	local ax, ay = (points[size - 1] or 0) - x0, points[size] or 0
	for i = 1, size - 1, 2 do
		local bx, by = (points[i] or 0) - x0, points[i + 1] or 0
		if ay ~= by then
			local turn, px, py, qx, qy = 1, ax, ay, bx, by
			if ay > by then turn, px, py, qx, qy = -1, bx, by, ax, ay end
			if qy > y0 and py < y1 then
				local slope = (qx - px) / (qy - py)
				local row = max(y0, floor(py))
				count = count + 1
				tops[count], bottoms[count], xs[count], slopes[count], turns[count] = py, qy, px, slope, turn
				after[count] = heads[row] or 0
				heads[row] = count
			end
		end
		ax, ay = bx, by
	end
	self.count = count
end

function Cover:rows(is_even_odd, take)
	--: is(is_even_odd, Boolean); is(take, Function({ Number, memories.Floats, Number, Number }, {}))
	if self.count == 0 then return end
	local w, x0, y1, delta, row = self.x1 - self.x0, self.x0, self.y1, self.delta, self.row
	local tops, bottoms, xs, slopes, turns, heads, after = self.top, self.bottom, self.x, self.slope, self.turn, self.heads, self.after
	local active, size = {}, 0 --: is(active, List(Number))
	local at, turned = {}, {} --: is(at, List(Number)); is(turned, List(Number))
	if w <= 0 then return end
	for y = self.y0, y1 - 1 do
		-- Those that are over leave, and those that begin here come.
		local kept = 0
		for i = 1, size do
			local edge = active[i] or 0
			if (bottoms[edge] or 0) > y then
				kept = kept + 1
				active[kept] = edge
			end
		end
		size = kept
		local edge = heads[y] or 0
		while edge > 0 do
			size = size + 1
			active[size] = edge
			edge = after[edge] or 0
		end
		if size > 0 then
			-- Nothing changes within the row if all its edges go straight down through all of it.
			local lines = 1
			for i = 1, size do
				local one = active[i] or 0
				if (slopes[one] or 0) ~= 0 or (tops[one] or 0) > y or (bottoms[one] or 0) < y + 1 then
					lines = SUB
					break
				end
			end
			local part, low, high = 1 / lines, w, 0
			for line = 0, lines - 1 do
				local place, count = y + (line + 0.5) * part, 0
				for i = 1, size do
					local one = active[i] or 0
					local top = tops[one] or 0
					if top <= place and (bottoms[one] or 0) > place then
						local x, turn = max(0, min(w, (xs[one] or 0) + (slopes[one] or 0) * (place - top))), turns[one] or 0
						local k = count
						while k > 0 and (at[k] or 0) > x do
							at[k + 1], turned[k + 1] = at[k] or 0, turned[k] or 0
							k = k - 1
						end
						at[k + 1], turned[k + 1] = x, turn
						count = count + 1
					end
				end
				local winding, from = 0, 0
				for i = 1, count do
					local was = winding
					winding = is_even_odd and 1 - winding or winding + (turned[i] or 0)
					if was == 0 then from = at[i] or 0
					elseif winding == 0 then
						local to = at[i] or 0
						if to > from then
							local a, b = floor(from), floor(to)
							local p, q = (from - a) * part, (to - b) * part
							delta:set(a, delta:get(a) + part - p)
							delta:set(a + 1, delta:get(a + 1) + p)
							delta:set(b, delta:get(b) - part + q)
							delta:set(b + 1, delta:get(b + 1) - q)
							if a < low then low = a end
							if b + 2 > high then high = b + 2 end
						end
					end
				end
			end
			if low < high then
				local sum, to = 0, min(w, high)
				for x = low, to - 1 do
					sum = sum + delta:get(x)
					row:set(x, sum < 1e-4 and 0 or sum > 0.9999 and 1 or sum)
				end
				delta:fill(low, min(w + 2, high) - low, 0)
				if low < to then take(y, row, x0 + low, x0 + to) end
			end
		end
	end
end
--: is_function(Cover.rows, { Cover, Boolean, Function({ Number, memories.Floats, Number, Number }, {}) }, {})

M.Cover = Cover

return M
