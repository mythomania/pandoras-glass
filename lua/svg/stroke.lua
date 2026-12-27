-- The area that a stroke covers (SVG 2, 13.5 to 13.7): polygons that all turn the same way and may cover each other, to be filled where the winding number isn't zero.
--
--   stroke.polygons(lines, o) -> List(polygon), each the x and y of its points in turn. lines: of svg.paths' flattened, in the units of o.width
--     o: width; cap: "butt", "round" or "square"; join: "miter", "round" or "bevel" ("miter-clip" and "arcs" are miters); limit: of miters; dashes: lengths, on and off in turn, or none; offset: into them;
--     tolerance: how far round parts may be from round
local paths = require("svg.paths")

local M = {}

--: local Line = paths.Line
--: Polygon = List(Number)
--: Options = { width = Number, cap = String, join = String, limit = Number, dashes = List(Number), offset = Number, tolerance = Number }

local abs, acos, atan2, ceil, cos, floor, max, min, pi, sin, sqrt = math.abs, math.acos, math.atan2, math.ceil, math.cos, math.floor, math.max, math.min, math.pi, math.sin, math.sqrt

-- Dashes of one stroke at most: with more, it's drawn without gaps, as they are too small to be seen, or somebody means harm.
local MOST_DASHES = 100000

local function dashed(lines, o)
	--: is(lines, List(Line)); is(o, Options)
	local period = 0
	for _, one in ipairs(o.dashes) do period = period + one end
	if #o.dashes == 0 or not (period > 0) then return lines end
	local total = 0
	for _, line in ipairs(lines) do
		local points = line.points
		for i = 3, #points - 1, 2 do total = total + sqrt(((points[i] or 0) - (points[i - 2] or 0)) ^ 2 + ((points[i + 1] or 0) - (points[i - 1] or 0)) ^ 2) end
	end
	if total / period * #o.dashes > MOST_DASHES then return lines end
	local dashes = {} --: is(dashes, List(Number))
	-- An odd number of them goes through twice.
	for _ = 1, #o.dashes % 2 + 1 do for _, one in ipairs(o.dashes) do dashes[#dashes + 1] = one end end
	local out = {} --: is(out, List(Line))
	for _, line in ipairs(lines) do
		local whole = #o.dashes % 2 == 1 and 2 * period or period
		local at, left = 1, o.offset - floor(o.offset / whole) * whole
		while left >= (dashes[at] or 0) and left > 0 do left, at = left - (dashes[at] or 0), at % #dashes + 1 end
		left = (dashes[at] or 0) - left
		local points, is_corner, count = line.points, line.is_corner, #line.points / 2
		local first, one = nil, nil --: is(first, Optional(Line)); is(one, Optional(Line))
		local x, y = points[1] or 0, points[2] or 0
		local function begin()
			local new = { points = { x, y }, is_corner = { true }, is_closed = false } --: is(new, Line)
			one, out[#out + 1] = new, new
			return new
		end
		--: is_function(begin, {}, { Line })
		if at % 2 == 1 then first = begin() end
		for i = 2, line.is_closed and count + 1 or count do
			local k = (i - 1) % count
			local to_x, to_y = points[2 * k + 1] or 0, points[2 * k + 2] or 0
			local far = sqrt((to_x - x) ^ 2 + (to_y - y) ^ 2)
			while far > left do
				local t = left / far
				x, y, far = x + (to_x - x) * t, y + (to_y - y) * t, far - left
				if one then
					one.points[#one.points + 1], one.points[#one.points + 2], one.is_corner[#one.is_corner + 1] = x, y, true
					one = nil
				else begin() end
				at = at % #dashes + 1
				left = dashes[at] or 0
				if left == 0 and far <= 0 then break end
			end
			left, x, y = left - far, to_x, to_y
			if one and far > 0 then one.points[#one.points + 1], one.points[#one.points + 2], one.is_corner[#one.is_corner + 1] = x, y, is_corner[k + 1] or false end
		end
		-- The last dash goes on into the first one.
		local last = one
		if line.is_closed and first and last and first ~= last then
			for i = 3, #first.points do last.points[#last.points + 1] = first.points[i] or 0 end
			for i = 2, #first.is_corner do last.is_corner[#last.is_corner + 1] = first.is_corner[i] or false end
			first.points = {}
		end
	end
	return out
end
--: is_function(dashed, { List(Line), Options }, { List(Line) })

function M.polygons(given, o)
	--: is(given, List(Line)); is(o, Options)
	local out, half = {}, o.width / 2 --: is(out, List(Polygon))
	if not (half > 0) then return out end
	-- The angle between the points of a round part.
	local step = max(0.05, min(pi / 4, 2 * acos(max(0, 1 - o.tolerance / half))))

	-- The part of a circle from one direction to another, the points between them only.
	local function around(polygon, x, y, from, over)
		--: is(polygon, Polygon); is(x, Number); is(y, Number); is(from, Number); is(over, Number)
		local pieces = ceil(abs(over) / step)
		for i = 1, pieces - 1 do
			local angle = from + over * i / pieces
			polygon[#polygon + 1], polygon[#polygon + 2] = x + half * cos(angle), y + half * sin(angle)
		end
	end
	-- dx, dy: the direction in which the line ends there.
	local function cap(x, y, dx, dy)
		--: is(x, Number); is(y, Number); is(dx, Number); is(dy, Number)
		local nx, ny = -dy * half, dx * half
		if o.cap == "square" then
			local ex, ey = dx * half, dy * half
			out[#out + 1] = { x + nx, y + ny, x + nx + ex, y + ny + ey, x - nx + ex, y - ny + ey, x - nx, y - ny }
		elseif o.cap == "round" then
			local own = { x + nx, y + ny } --: is(own, Polygon)
			around(own, x, y, atan2(ny, nx), -pi)
			own[#own + 1], own[#own + 2] = x - nx, y - ny
			out[#out + 1] = own
		end
	end
	local function join(x, y, ax, ay, bx, by, is_corner)
		--: is(x, Number); is(y, Number); is(ax, Number); is(ay, Number); is(bx, Number); is(by, Number); is(is_corner, Boolean)
		local cross, dot = ax * by - ay * bx, ax * bx + ay * by
		if abs(cross) < 1e-9 and dot > 0 then return end
		-- The outer side is the one that the line turns away from.
		local side = cross > 0 and -half or half
		local px, py, qx, qy = x - ay * side, y + ax * side, x - by * side, y + bx * side
		local kind = is_corner and o.join or dot > 0.8 and "bevel" or "round"
		local own = { x, y, px, py } --: is(own, Polygon)
		if kind == "round" then
			local over = atan2(cross, dot)
			if over == 0 then over = pi end
			around(own, x, y, atan2(py - y, px - x), over)
		elseif kind ~= "bevel" then
			-- 1 / sin(half of the angle between the lines) is how long the miter is, in widths.
			local inside = (1 + dot) / 2
			if inside > 0 and 1 / inside <= o.limit * o.limit then
				own[5], own[6] = x + (px + qx - 2 * x) / (2 * inside), y + (py + qy - 2 * y) / (2 * inside)
			end
		end
		own[#own + 1], own[#own + 2] = qx, qy
		if side > 0 then out[#out + 1] = own else
			local turned = {} --: is(turned, Polygon)
			for i = #own - 1, 1, -2 do turned[#turned + 1], turned[#turned + 2] = own[i] or 0, own[i + 1] or 0 end
			out[#out + 1] = turned
		end
	end

	for _, line in ipairs(dashed(given, o)) do
		local points = line.points
		local count = #points / 2
		local first_x, first_y, first_dx, first_dy = points[1] or 0, points[2] or 0, nil, nil --: is(first_dx, Optional(Number)); is(first_dy, Optional(Number))
		local x, y, dx, dy, was_corner = first_x, first_y, 0, 0, true
		for i = 2, line.is_closed and count + 1 or count do
			local k = (i - 1) % count
			local to_x, to_y = points[2 * k + 1] or 0, points[2 * k + 2] or 0
			local far = sqrt((to_x - x) ^ 2 + (to_y - y) ^ 2)
			if far > 1e-9 * half then
				local ex, ey = (to_x - x) / far, (to_y - y) / far
				local nx, ny = -ey * half, ex * half
				out[#out + 1] = { x + nx, y + ny, to_x + nx, to_y + ny, to_x - nx, to_y - ny, x - nx, y - ny }
				if first_dx then join(x, y, dx, dy, ex, ey, was_corner) else first_dx, first_dy = ex, ey end
				x, y, dx, dy, was_corner = to_x, to_y, ex, ey, line.is_corner[k + 1] or false
			else was_corner = was_corner or line.is_corner[k + 1] or false end
		end
		if not first_dx or not first_dy then
			-- Only a point: its caps show, as those of a line to the right.
			if count > 0 and o.cap ~= "butt" then
				cap(first_x, first_y, 1, 0)
				cap(first_x, first_y, -1, 0)
			end
		elseif line.is_closed then join(x, y, dx, dy, first_dx, first_dy, true)
		else
			cap(x, y, dx, dy)
			cap(first_x, first_y, -first_dx, -first_dy)
		end
	end
	return out
end
--: is_function(M.polygons, { List(Line), Options }, { List(Polygon) })

return M
