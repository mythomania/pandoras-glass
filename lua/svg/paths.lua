-- The outlines of SVG: "d" of <path> and the basic shapes (SVG 2, 9 and 10), as numbers in one row: MOVE x y, LINE x y, CURVE x1 y1 x2 y2 x y, CLOSE. All places are absolute, and arcs and quadratic curves are cubic ones.
--
--   paths.read(text) -> a Path: up to the first mistake, as the standard wants it
--   paths.rectangle(x, y, w, h, rx, ry), paths.ellipse(x, y, rx, ry), paths.lines(points, is_closed), paths.numbers(text) -> List(Number)
--   paths.box(path) -> x0, y0, x1, y1 of its ink without a stroke, or nil if it has no points
--   paths.moved(path, by) -> transformed. by: a draw.affine
--   paths.inverse(by) -> as draw.affine's, also for the very small scales that large units have; nil if it flattens everything onto a line
--   paths.flattened(path, by, tolerance) -> List(Line): as straight lines, after `by`. points: x and y in turn. is_corner: whether a point is one of the path's own, and not only one of a curve
local harfbuzz = require("text.harfbuzz")

local M = {}

--: Path = List(Number)
--: Line = { points = List(Number), is_corner = List(Boolean), is_closed = Boolean }
--: local Affine = harfbuzz.Affine

local MOVE, LINE, CURVE, CLOSE = 1, 2, 3, 4
M.MOVE, M.LINE, M.CURVE, M.CLOSE = MOVE, LINE, CURVE, CLOSE
-- How many numbers come after each.
local COUNTS = { 2, 2, 6, 0 } --: is(COUNTS, List(Number))
M.COUNTS = COUNTS

local abs, acos, cos, max, min, pi, sin, sqrt, tan = math.abs, math.acos, math.cos, math.max, math.min, math.pi, math.sin, math.sqrt, math.tan
-- Of a cubic curve that is a quarter of a circle.
local QUARTER = 0.5522847498

local function put(out, kind, a, b, c, d, e, f)
	--: is(out, Path); is(kind, Number); is(a, Optional(Number)); is(b, Optional(Number)); is(c, Optional(Number)); is(d, Optional(Number)); is(e, Optional(Number)); is(f, Optional(Number))
	local n = #out
	out[n + 1] = kind
	if a and b then out[n + 2], out[n + 3] = a, b end
	if c and d and e and f then out[n + 4], out[n + 5], out[n + 6], out[n + 7] = c, d, e, f end
end

function M.numbers(text)
	--: is(text, String)
	local out, at = {}, 1 --: is(out, List(Number))
	while true do
		local number, after = text:match("^[%s,]*([+-]?%d*%.?%d*)()", at)
		local place = tonumber(after)
		if not number or not place or not number:find("%d") then break end
		local exponent, past = text:match("^([eE][+-]?%d+)()", place)
		if exponent then number, place = number .. exponent, tonumber(past) or place end
		local value = tonumber((number:gsub("^%+", "")))
		if not value or value ~= value or abs(value) == math.huge then break end
		out[#out + 1], at = value, place
	end
	return out
end
--: is_function(M.numbers, { String }, { List(Number) })

-- SVG 2, B.2.4 and B.2.5.
local function arc(out, x1, y1, rx, ry, turn, is_large, sweeps, x2, y2)
	--: is(out, Path); is(x1, Number); is(y1, Number); is(rx, Number); is(ry, Number); is(turn, Number); is(is_large, Boolean); is(sweeps, Boolean); is(x2, Number); is(y2, Number)
	if x1 == x2 and y1 == y2 then return end
	rx, ry = abs(rx), abs(ry)
	if rx < 1e-12 or ry < 1e-12 then return put(out, LINE, x2, y2) end
	local c, s = cos(turn * pi / 180), sin(turn * pi / 180)
	local dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
	local px, py = c * dx + s * dy, -s * dx + c * dy
	local size = px * px / (rx * rx) + py * py / (ry * ry)
	if size > 1 then rx, ry = rx * sqrt(size), ry * sqrt(size) end
	local a, b = rx * rx * py * py + ry * ry * px * px, rx * rx * ry * ry
	local by = a == 0 and 0 or sqrt(max(0, (b - a) / a)) * (is_large == sweeps and -1 or 1)
	local qx, qy = by * rx * py / ry, -by * ry * px / rx
	local cx, cy = c * qx - s * qy + (x1 + x2) / 2, s * qx + c * qy + (y1 + y2) / 2
	local from, to = math.atan2((py - qy) / ry, (px - qx) / rx), math.atan2((-py - qy) / ry, (-px - qx) / rx)
	local over = to - from
	if sweeps and over < 0 then over = over + 2 * pi elseif not sweeps and over > 0 then over = over - 2 * pi end
	local count = max(1, math.ceil(abs(over) / (pi / 2) - 1e-6))
	local step = over / count
	local reach = 4 / 3 * tan(step / 4)
	for i = 1, count do
		local a0, a1 = from + (i - 1) * step, from + i * step
		local c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
		local ax, ay = rx * (c0 - reach * s0), ry * (s0 + reach * c0)
		local bx, by_ = rx * (c1 + reach * s1), ry * (s1 - reach * c1)
		local ex, ey = rx * c1, ry * s1
		local x, y = c * ex - s * ey + cx, s * ex + c * ey + cy
		-- The next one begins exactly where this ends.
		if i == count then x, y = x2, y2 end
		put(out, CURVE, c * ax - s * ay + cx, s * ax + c * ay + cy, c * bx - s * by_ + cx, s * bx + c * by_ + cy, x, y)
	end
end

local ARGUMENTS = { m = 2, l = 2, h = 1, v = 1, c = 6, s = 4, q = 4, t = 2, a = 7, z = 0 } --: is(ARGUMENTS, Map(String, Number))

function M.read(text)
	--: is(text, String)
	local out, at = {}, 1 --: is(out, Path)
	local x, y, start_x, start_y = 0, 0, 0, 0
	-- Where the last curve came from, for one that goes on smoothly.
	local last, last_x, last_y = "", 0, 0
	local got = { 0, 0, 0, 0, 0, 0, 0 } --: is(got, List(Number))
	while true do
		local letter, after = text:match("^[%s,]*([a-zA-Z])()", at)
		if not letter then break end
		at = tonumber(after) or at + 1
		local small = letter:lower()
		local count, is_first, is_near = ARGUMENTS[small], true, small == letter
		if not count or #out == 0 and small ~= "m" then break end
		if count == 0 then
			put(out, CLOSE)
			x, y, last = start_x, start_y, ""
		end
		while count > 0 do
			local is_there = true
			for i = 1, count do
				local value, place = nil, nil --: is(value, Optional(Number)); is(place, Optional(Number))
				if small == "a" and (i == 4 or i == 5) then
					-- The two flags can be written without anything between them and what follows.
					local flag, past = text:match("^[%s,]*([01])()", at)
					value, place = tonumber(flag), tonumber(past)
				else
					local number, past = text:match("^[%s,]*([+-]?%d*%.?%d*)()", at)
					place = tonumber(past)
					if number and place and number:find("%d") then
						local exponent, over = text:match("^([eE][+-]?%d+)()", place)
						if exponent then number, place = number .. exponent, tonumber(over) or place end
						value = tonumber((number:gsub("^%+", "")))
					end
				end
				if not value or not place or abs(value) > 1e30 then
					is_there = false
					break
				end
				got[i], at = value, place
			end
			if not is_there then
				-- A letter needs at least one set of numbers.
				if is_first then return out end
				break
			end
			local a, b, c, d, e, f, g = got[1] or 0, got[2] or 0, got[3] or 0, got[4] or 0, got[5] or 0, got[6] or 0, got[7] or 0
			local ox, oy = is_near and x or 0, is_near and y or 0
			if small == "m" and is_first then
				x, y = ox + a, oy + b
				start_x, start_y, last = x, y, ""
				put(out, MOVE, x, y)
			elseif small == "m" or small == "l" then
				x, y, last = ox + a, oy + b, ""
				put(out, LINE, x, y)
			elseif small == "h" then
				x, last = ox + a, ""
				put(out, LINE, x, y)
			elseif small == "v" then
				y, last = oy + a, ""
				put(out, LINE, x, y)
			elseif small == "c" or small == "s" then
				local x1, y1, x2, y2 = ox + a, oy + b, ox + c, oy + d
				if small == "s" then
					x1, y1, x2, y2, e, f = x, y, x1, y1, c, d
					if last == "c" then x1, y1 = 2 * x - last_x, 2 * y - last_y end
				end
				x, y, last, last_x, last_y = ox + e, oy + f, "c", x2, y2
				put(out, CURVE, x1, y1, x2, y2, x, y)
			elseif small == "q" or small == "t" then
				local x1, y1, to_x, to_y = ox + a, oy + b, ox + c, oy + d
				if small == "t" then
					to_x, to_y, x1, y1 = x1, y1, x, y
					if last == "q" then x1, y1 = 2 * x - last_x, 2 * y - last_y end
				end
				put(out, CURVE, x + 2 / 3 * (x1 - x), y + 2 / 3 * (y1 - y), to_x + 2 / 3 * (x1 - to_x), to_y + 2 / 3 * (y1 - to_y), to_x, to_y)
				x, y, last, last_x, last_y = to_x, to_y, "q", x1, y1
			elseif small == "a" then
				arc(out, x, y, a, b, c, d ~= 0, e ~= 0, ox + f, oy + g)
				x, y, last = ox + f, oy + g, ""
			end
			is_first = false
		end
	end
	return out
end
--: is_function(M.read, { String }, { Path })

function M.ellipse(x, y, rx, ry)
	--: is(x, Number); is(y, Number); is(rx, Number); is(ry, Number)
	local out, a, b = {}, rx * QUARTER, ry * QUARTER --: is(out, Path)
	put(out, MOVE, x + rx, y)
	put(out, CURVE, x + rx, y + b, x + a, y + ry, x, y + ry)
	put(out, CURVE, x - a, y + ry, x - rx, y + b, x - rx, y)
	put(out, CURVE, x - rx, y - b, x - a, y - ry, x, y - ry)
	put(out, CURVE, x + a, y - ry, x + rx, y - b, x + rx, y)
	put(out, CLOSE)
	return out
end

function M.rectangle(x, y, w, h, rx, ry)
	--: is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(rx, Number); is(ry, Number)
	local out = {} --: is(out, Path)
	rx, ry = min(rx, w / 2), min(ry, h / 2)
	if rx <= 0 or ry <= 0 then
		put(out, MOVE, x, y)
		put(out, LINE, x + w, y)
		put(out, LINE, x + w, y + h)
		put(out, LINE, x, y + h)
		put(out, CLOSE)
		return out
	end
	local a, b = rx * (1 - QUARTER), ry * (1 - QUARTER)
	put(out, MOVE, x + rx, y)
	put(out, LINE, x + w - rx, y)
	put(out, CURVE, x + w - a, y, x + w, y + b, x + w, y + ry)
	put(out, LINE, x + w, y + h - ry)
	put(out, CURVE, x + w, y + h - b, x + w - a, y + h, x + w - rx, y + h)
	put(out, LINE, x + rx, y + h)
	put(out, CURVE, x + a, y + h, x, y + h - b, x, y + h - ry)
	put(out, LINE, x, y + ry)
	put(out, CURVE, x, y + b, x + a, y, x + rx, y)
	put(out, CLOSE)
	return out
end

function M.lines(points, is_closed)
	--: is(points, List(Number)); is(is_closed, Boolean)
	local out = {} --: is(out, Path)
	for i = 1, #points - 1, 2 do put(out, i == 1 and MOVE or LINE, points[i], points[i + 1]) end
	if is_closed and #out > 0 then put(out, CLOSE) end
	return out
end

-- Where a cubic curve is furthest in one direction, as parts of it from 0 to 1.
local function extremes(a, b, c, d, take)
	--: is(a, Number); is(b, Number); is(c, Number); is(d, Number); is(take, Function({ Number }, {}))
	local function at(t)
		--: is(t, Number)
		if t > 0 and t < 1 then
			local u = 1 - t
			take(u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d)
		end
	end
	local p, q, r = d - 3 * c + 3 * b - a, 2 * (c - 2 * b + a), b - a
	if abs(p) < 1e-12 then
		if abs(q) > 1e-12 then at(-r / q) end
		return
	end
	local inside = q * q - 4 * p * r
	if inside < 0 then return end
	at((-q + sqrt(inside)) / (2 * p))
	at((-q - sqrt(inside)) / (2 * p))
end

function M.box(path)
	--: is(path, Path)
	if #path == 0 then return nil end
	local x0, y0, x1, y1, x, y = math.huge, math.huge, -math.huge, -math.huge, 0, 0
	local function take_x(value) x0, x1 = min(x0, value), max(x1, value) end
	--: is_function(take_x, { Number }, {})
	local function take_y(value) y0, y1 = min(y0, value), max(y1, value) end
	--: is_function(take_y, { Number }, {})
	local at = 1
	while at <= #path do
		local kind = path[at] or CLOSE
		local count = COUNTS[kind] or 0
		if count > 0 then
			local to_x, to_y = path[at + count - 1] or 0, path[at + count] or 0
			if kind == CURVE then
				local ax, ay, bx, by = path[at + 1] or 0, path[at + 2] or 0, path[at + 3] or 0, path[at + 4] or 0
				if min(ax, bx) < min(x, to_x) or max(ax, bx) > max(x, to_x) then extremes(x, ax, bx, to_x, take_x) end
				if min(ay, by) < min(y, to_y) or max(ay, by) > max(y, to_y) then extremes(y, ay, by, to_y, take_y) end
			end
			x, y = to_x, to_y
			take_x(x)
			take_y(y)
		end
		at = at + 1 + count
	end
	return x0, y0, x1, y1
end
--: is_function(M.box, { Path }, { Optional(Number), Optional(Number), Optional(Number), Optional(Number) })

function M.moved(path, by)
	--: is(path, Path); is(by, Affine)
	local out, at, a, b, c, d, e, f = {}, 1, by.a, by.b, by.c, by.d, by.e, by.f --: is(out, Path)
	while at <= #path do
		local kind = path[at] or CLOSE
		local count = COUNTS[kind] or 0
		out[at] = kind
		for i = at + 1, at + count - 1, 2 do
			local x, y = path[i] or 0, path[i + 1] or 0
			out[i], out[i + 1] = a * x + c * y + e, b * x + d * y + f
		end
		at = at + 1 + count
	end
	return out
end
--: is_function(M.moved, { Path, Affine }, { Path })

function M.inverse(by)
	--: is(by, Affine)
	local a, b, c, d = by.a, by.b, by.c, by.d
	local det = a * d - b * c
	if not (abs(det) > 1e-12 * (abs(a * d) + abs(b * c))) then return nil end
	return { a = d / det, b = -b / det, c = -c / det, d = a / det, e = (c * by.f - d * by.e) / det, f = (b * by.e - a * by.f) / det }
end
--: is_function(M.inverse, { Affine }, { Optional(Affine) })

-- The pieces of one curve at most.
local MOST_PIECES = 200

function M.flattened(path, by, tolerance)
	--: is(path, Path); is(by, Affine); is(tolerance, Number)
	local out, one = {}, nil --: is(out, List(Line)); is(one, Optional(Line))
	local a, b, c, d, e, f = by.a, by.b, by.c, by.d, by.e, by.f
	local x, y, start_x, start_y, at = 0, 0, 0, 0, 1
	local function begin()
		local new = { points = { x, y }, is_corner = { true }, is_closed = false } --: is(new, Line)
		one, out[#out + 1] = new, new
		return new
	end
	--: is_function(begin, {}, { Line })
	while at <= #path do
		local kind = path[at] or CLOSE
		local count = COUNTS[kind] or 0
		if kind == CLOSE then
			if one then one.is_closed = true end
			one, x, y = nil, start_x, start_y
		else
			local ux, uy = path[at + count - 1] or 0, path[at + count] or 0
			local to_x, to_y = a * ux + c * uy + e, b * ux + d * uy + f
			if kind == MOVE then
				one, x, y, start_x, start_y = nil, to_x, to_y, to_x, to_y
				-- One without any lines still has caps.
				begin()
			else
				local own = one or begin()
				local points, is_corner = own.points, own.is_corner
				if kind == CURVE then
					local vx, vy, wx, wy = path[at + 1] or 0, path[at + 2] or 0, path[at + 3] or 0, path[at + 4] or 0
					local x1, y1, x2, y2 = a * vx + c * vy + e, b * vx + d * vy + f, a * wx + c * wy + e, b * wx + d * wy + f
					-- How far it's from a straight line at most, which halves twice with twice the pieces.
					local far = max(abs(x - 2 * x1 + x2) + abs(y - 2 * y1 + y2), abs(x1 - 2 * x2 + to_x) + abs(y1 - 2 * y2 + to_y))
					local pieces = max(1, min(MOST_PIECES, math.ceil(sqrt(0.75 * far / tolerance))))
					for i = 1, pieces - 1 do
						local t = i / pieces
						local u = 1 - t
						local p, q, r, s = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
						points[#points + 1], points[#points + 2] = p * x + q * x1 + r * x2 + s * to_x, p * y + q * y1 + r * y2 + s * to_y
						is_corner[#is_corner + 1] = false
					end
				end
				points[#points + 1], points[#points + 2] = to_x, to_y
				is_corner[#is_corner + 1] = true
				x, y = to_x, to_y
			end
		end
		at = at + 1 + count
	end
	return out
end
--: is_function(M.flattened, { Path, Affine, Number }, { List(Line) })

return M
