-- The coverage of each pixel by a shape, row by row: boxes with round corners,
-- sharp or blurred, outlines, and any of these with another one cut out.
--
--   cover.new(memory, w) -> cover, for rows of w pixels
--   cover:box(b): b: { x0, y0, x1, y1, corners } in device pixels; corners: eight
--     radii, horizontal and vertical, for top left, top right, bottom right, bottom left;
--     nil: sharp corners
--   cover:soft(b, sigma): the same box after a Gaussian blur with this deviation
--   cover:outline(contours, by, x0, y0, x1, y1): contours as in text.harfbuzz.
--     by: from their coordinates to device pixels; only the part within the box
--   cover:bent(source, x0, y0, x1, y1, by, w, h): transforms the pixels [0, w) x [0, h) of
--     source. The result at x, y is the source at by(x, y). For blurred shapes that are turned
--   cover:without(source, hole, nested): nested: hole lies within source and both are
--     sharp, so the remaining coverage is the difference
--   source:write_row(y, out, x0, x1) -> a, b, m0, m1, v: the coverage in pixel row y from x0
--     to x1: 0 outside of [a, b), v in [m0, m1), and out[x], from 0 to 1, in the rest.
--     Rows can be requested in any order.
--   source.shape_parameters: the parameters, for callers that do the calculation themselves: a box and its
--     radii, the slices and deviation of a blurred one, a source and its hole, or only the
--     bounds
local area = require("draw.area")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, sqrt, exp, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.exp, math.abs
local acos, cos, sin, huge = math.acos, math.cos, math.sin, math.huge
local QUARTER = math.pi / 2

--: local Doubles = memories.Doubles
--: local Floats = memories.Floats
--: local Affine = harfbuzz.Affine
--: RoundedBox = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, corners = Optional(List(Number)) }
-- The eight radii, named by top, bottom; left, right; and x, y.
--: CornerRadii = { top_left_x = Number, top_left_y = Number, top_right_x = Number, top_right_y = Number, bottom_right_x = Number, bottom_right_y = Number, bottom_left_x = Number, bottom_left_y = Number }
--: BlurSlice = { top = Number, bottom = Number, x0 = Number, x1 = Number }
--: Extent = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: extends(RoundedBox, Extent)
--: BoxParameters = { discriminator = "box", bounds = Extent, corner_radii = CornerRadii }
--: BlurredBoxParameters = { discriminator = "soft", bounds = Extent, blur_standard_deviation = Number, slices = List(BlurSlice) }
--: RowsParameters = { discriminator = "rows", bounds = Extent }
--: HoleParameters = { discriminator = "hole", source = Coverage, hole = Coverage, is_hole_inside_source = Boolean }
--: Coverage = { write_row = Method({ Number, Doubles, Number, Number }, { Number, Number, Number, Number, Number }), shape_parameters = OneOf(BoxParameters, BlurredBoxParameters, RowsParameters, HoleParameters) }

local M = {}

local CoverageFactory = {}
CoverageFactory.__index = CoverageFactory

function M.new(memory, w)
	--: is(memory, memories.Memory)
	--: returns(CoverageFactory)
	return setmetatable({ memory = memory, w = w, acc = memory.Floats(area.get_accumulation_stride(w)), other = nil }, CoverageFactory)
end

-- Reduces the radii as CSS does: all by the same factor if two on one side are longer
-- than the side (Backgrounds 3, 4.5).
function M.calculate_corner_radii(b)
	--: is(b, RoundedBox)
	--: returns(CornerRadii)
	local c = b.corners or {}
	local w, h = b.x1 - b.x0, b.y1 - b.y0
	-- A corner with a width or height of 0 is sharp.
	local function radius(i, other) return max(0, (c[other] or 0) > 0 and c[i] or 0) end
	local tlx, tly, trx, try = radius(1, 2), radius(2, 1), radius(3, 4), radius(4, 3)
	local brx, bry, blx, bly = radius(5, 6), radius(6, 5), radius(7, 8), radius(8, 7)
	local f = min(1, w / max(tlx + trx, 1e-9), w / max(blx + brx, 1e-9), h / max(tly + bly, 1e-9), h / max(try + bry, 1e-9))
	return { top_left_x = tlx * f, top_left_y = tly * f, top_right_x = trx * f, top_right_y = try * f, bottom_right_x = brx * f, bottom_right_y = bry * f, bottom_left_x = blx * f, bottom_left_y = bly * f }
end

-- Boxes ---------------------------------------------------------------------------

local BoxRows = {}
BoxRows.__index = BoxRows

function CoverageFactory:create_box(b)
	--: is(b, RoundedBox)
	--: returns(BoxRows)
	local r = M.calculate_corner_radii(b)
	local upper, lower = max(r.top_left_y, r.top_right_y), max(r.bottom_left_y, r.bottom_right_y)
	local is = { discriminator = "box", bounds = b, corner_radii = r }
	--: is(is, BoxParameters)
	return setmetatable({ acc = self.acc, w = self.w, x0 = b.x0, y0 = b.y0, x1 = b.x1, y1 = b.y1, r = r, top = b.y0 + upper,
		bottom = b.y1 - lower, square = upper == 0 and lower == 0, shape_parameters = is }, BoxRows)
end

-- Accumulates the part between heights ya and yb of an edge of the box that is a
-- quarter of an ellipse, with center cx, cy and radii rx (negative: to the left) and
-- ry (negative: upward). down: the direction of the edge.
local function arc(acc, w, y, cx, cy, rx, ry, ya, yb, down)
	--: is(acc, Floats)
	--: is(down, Boolean)
	--: returns()
	-- The angles at the two heights. The arc between them is split into chords with an error
	-- of less than 1/250 pixel.
	local from, to = acos(max(-1, min(1, (ya - cy) / ry))), acos(max(-1, min(1, (yb - cy) / ry)))
	local n = 1 + floor(abs(to - from) * 6 * sqrt(max(abs(rx), abs(ry))))
	local px, py = cx + rx * sin(from), ya - y
	for i = 1, n do
		local t = from + (to - from) * i / n
		local qx, qy = cx + rx * sin(t), i == n and yb - y or cy + ry * cos(t) - y
		if down then area.accumulate_line_segment(acc, w, 1, px, py, qx, qy) else area.accumulate_line_segment(acc, w, 1, qx, qy, px, py) end
		px, py = qx, qy
	end
end

-- The left or right side within pixel row y: the arc of the upper corner, a straight part, and the arc of the lower corner.
local function side(acc, w, y, x, top, bottom, rx, ry, qx, qy, down)
	--: is(acc, Floats)
	--: is(down, Boolean)
	--: returns()
	local ya, yb = max(y, top), min(y + 1, bottom)
	local ta, tb = top + ry, bottom - qy
	if ry > 0 and ya < ta then arc(acc, w, y, x + rx, ta, -rx, -ry, ya, min(yb, ta), down) end
	local sa, sb = max(ya, ta), min(yb, tb)
	if sa < sb then
		if down then area.accumulate_line_segment(acc, w, 1, x, sa - y, x, sb - y) else area.accumulate_line_segment(acc, w, 1, x, sb - y, x, sa - y) end
	end
	if qy > 0 and yb > tb then arc(acc, w, y, x + qx, tb, -qx, qy, max(ya, tb), yb, down) end
end

-- How far a corner is inset from the side, at distance d from the center of its ellipse.
local function inset(rx, ry, d)
	if d <= 0 or ry <= 0 then return 0 end
	if d >= ry then return rx end
	return rx * (1 - sqrt(1 - d * d / (ry * ry)))
end

function BoxRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local bx0, bx1, high = self.x0, self.x1, min(y + 1, self.y1) - max(y, self.y0)
	local a, b = max(x0, floor(bx0)), min(x1, ceil(bx1))
	if high <= 0 or a >= b then return x0, x0, x0, x0, 0 end
	if self.square or y >= self.top and y + 1 <= self.bottom then
		local m0, m1 = max(a, ceil(bx0)), min(b, floor(bx1))
		if m0 >= m1 then
			for x = a, b - 1 do out:set(x, high * max(0, min(x + 1, bx1) - max(x, bx0))) end
			return a, b, b, b, 0
		end
		if a < m0 then out:set(a, high * (m0 - bx0)) end
		if b > m1 then out:set(m1, high * (bx1 - m1)) end
		return a, b, m0, m1, high
	end
	-- The maximum inset of the corners within the row.
	local r = self.r
	local ya, yb = max(y, self.y0), min(y + 1, self.y1)
	local up, low = self.y0 - ya, yb - self.y1
	local left = max(inset(r.top_left_x, r.top_left_y, up + r.top_left_y), inset(r.bottom_left_x, r.bottom_left_y, low + r.bottom_left_y))
	local right = max(inset(r.top_right_x, r.top_right_y, up + r.top_right_y), inset(r.bottom_right_x, r.bottom_right_y, low + r.bottom_right_y))
	-- Always accumulates the whole row. If it started at the requested part, there would be
	-- visible differences at the boundaries.
	local acc, w = self.acc, self.w
	local from, to = max(0, floor(bx0)), min(w, ceil(bx1))
	local m0, m1 = max(from, ceil(bx0 + left)), min(to, floor(bx1 - right))
	if m0 >= m1 then m0, m1 = to, to end
	-- Only the cells to the left and right of the middle are written.
	acc:fill(from, m0 - from + 2, 0)
	acc:fill(m1, to - m1 + 2, 0)
	side(acc, w, y, bx0, self.y0, self.y1, r.top_left_x, r.top_left_y, r.bottom_left_x, r.bottom_left_y, true)
	side(acc, w, y, bx1, self.y0, self.y1, -r.top_right_x, r.top_right_y, -r.bottom_right_x, r.bottom_right_y, false)
	local sum = 0
	for x = from, m0 - 1 do
		sum = sum + acc:get(x)
		if x >= a and x < b then out:set(x, max(0, min(1, sum))) end
	end
	if m1 < to then
		sum = high
		for x = m1, to - 1 do
			sum = sum + acc:get(x)
			if x >= a and x < b then out:set(x, max(0, min(1, sum))) end
		end
	end
	m0, m1 = max(a, m0), min(b, m1)
	if m0 >= m1 then m0, m1 = b, b end
	return a, b, m0, m1, high
end

--: extends(BoxRows, Coverage)

-- Blurred boxes ----------------------------------------------------------------------

-- The cumulative normal distribution at v: Abramowitz and Stegun 7.1.26,
-- with an error of up to 1.5e-7.
local function below(v)
	local z = abs(v) * 0.7071067811865476
	local t = 1 / (1 + 0.3275911 * z)
	local tail = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-z * z) / 2
	return v < 0 and tail or 1 - tail
end

local SoftRows = {}
SoftRows.__index = SoftRows
-- The number of deviations after which a blur is cut off. The remaining 0.13 % is less than
-- half of 1/255.
M.BLUR_CUTOFF_DEVIATIONS = 3

-- A blurred box is a sum of horizontal slices, each the product of a function of x and one of y.
-- Corners are cut into slices of equal angle; the part between the corners is a single slice.
function CoverageFactory:create_blurred_box(b, sigma)
	--: is(b, RoundedBox)
	--: returns(SoftRows)
	local r = M.calculate_corner_radii(b)
	-- A pixel shows the mean over its area, which is equivalent to an additional blur with
	-- a deviation of 1 / sqrt(12).
	local s = sqrt(sigma * sigma + 1 / 12)
	local slices = {}
	--: is(slices, List(BlurSlice))
	local function add(top, bottom)
		if bottom > top then
			local mid = (top + bottom) / 2
			local up, low = b.y0 - mid, mid - b.y1
			local slice = { top = top, bottom = bottom,
				x0 = b.x0 + max(inset(r.top_left_x, r.top_left_y, up + r.top_left_y), inset(r.bottom_left_x, r.bottom_left_y, low + r.bottom_left_y)),
				x1 = b.x1 - max(inset(r.top_right_x, r.top_right_y, up + r.top_right_y), inset(r.bottom_right_x, r.bottom_right_y, low + r.bottom_right_y)) }
			--: is(slice, BlurSlice)
			slices[#slices + 1] = slice
		end
	end
	local upper, lower = max(r.top_left_y, r.top_right_y), max(r.bottom_left_y, r.bottom_right_y)
	local top, bottom = b.y0 + upper, max(b.y0 + upper, b.y1 - lower)
	local n = upper > 0 and 6 + min(40, ceil(2.5 * upper / s)) or 0
	for i = 1, n do
		add(b.y0 + upper * (1 - cos((i - 1) / n * QUARTER)), b.y0 + upper * (1 - cos(i / n * QUARTER)))
	end
	add(top, bottom)
	n = lower > 0 and 6 + min(40, ceil(2.5 * lower / s)) or 0
	local high = b.y1 - bottom
	for i = n, 1, -1 do
		add(b.y1 - high * (1 - cos(i / n * QUARTER)), b.y1 - high * (1 - cos((i - 1) / n * QUARTER)))
	end
	local reach = M.BLUR_CUTOFF_DEVIATIONS * s
	local a, e = floor(b.x0 - reach), ceil(b.x1 + reach)
	-- Where every slice has reached its maximum.
	local m0, m1 = ceil(b.x0 + max(r.top_left_x, r.bottom_left_x) + reach), floor(b.x1 - max(r.top_right_x, r.bottom_right_x) - reach)
	if m0 >= m1 then m0, m1 = e, e end
	local is = { discriminator = "soft", bounds = { x0 = a, y0 = floor(b.y0 - reach), x1 = e, y1 = ceil(b.y1 + reach) }, blur_standard_deviation = s, slices = slices }
	--: is(is, BlurredBoxParameters)
	return setmetatable({ memory = self.memory, s = s, slices = slices, a = a, b = e, m0 = m0, m1 = m1, y0 = b.y0 - reach, y1 = b.y1 + reach,
		from = 0, to = 0, table = nil, shape_parameters = is }, SoftRows)
end

-- Calculates each slice for the pixels [x0, x1), except those between m0 and m1.
function SoftRows:prepare(x0, x1)
	local n, w, s = #self.slices, x1 - x0, self.s
	local t = self.memory.Doubles(max(1, n * w))
	for i, slice in ipairs(self.slices) do
		local row, from, to = (i - 1) * w - x0, slice.x0, slice.x1
		for x = x0, min(x1, self.m0) - 1 do t:set(row + x, below((x + 0.5 - from) / s) - below((x + 0.5 - to) / s)) end
		for x = max(x0, self.m1), x1 - 1 do t:set(row + x, below((x + 0.5 - from) / s) - below((x + 0.5 - to) / s)) end
	end
	self.table, self.from, self.to = t, x0, x1
	return t
end

function SoftRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local a, b = max(x0, self.a), min(x1, self.b)
	if a >= b or y + 1 <= self.y0 or y >= self.y1 then return x0, x0, x0, x0, 0 end
	local t = self.table
	if not t or a < self.from or b > self.to then t = self:prepare(a, b) end
	local s, w, from = self.s, self.to - self.from, self.from
	local m0, m1 = min(b, max(a, self.m0)), max(a, min(b, self.m1))
	if m0 >= m1 then m0, m1 = b, b end
	out:fill(a, m0 - a, 0)
	out:fill(m1, b - m1, 0)
	local all = 0
	for i, slice in ipairs(self.slices) do
		local weight = below((slice.bottom - y - 0.5) / s) - below((slice.top - y - 0.5) / s)
		if weight > 1e-6 then
			all = all + weight
			local row = (i - 1) * w - from
			for x = a, m0 - 1 do out:set(x, out:get(x) + weight * t:get(row + x)) end
			for x = m1, b - 1 do out:set(x, out:get(x) + weight * t:get(row + x)) end
		end
	end
	return a, b, m0, m1, min(1, all)
end

--: extends(SoftRows, Coverage)

-- Outlines -------------------------------------------------------------------------------

local function within(x0, y0, x1, y1)
	local is = { discriminator = "rows", bounds = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 } }
	--: is(is, RowsParameters)
	return is
end

local MaskRows = {}
MaskRows.__index = MaskRows

function CoverageFactory:create_outline(contours, by, x0, y0, x1, y1)
	--: is(contours, List(harfbuzz.Contour))
	--: is(by, Affine)
	--: returns(MaskRows)
	local w, h = max(0, x1 - x0), max(0, y1 - y0)
	local shape = area.create_outline_points(self.memory, contours, area.include_every_point)
	local at = shape.point_data
	for o = 0, at:size() - 3, 3 do
		local x, y = at:get(o), at:get(o + 1)
		at:set(o, by.a * x + by.c * y + by.e - x0)
		at:set(o + 1, by.b * x + by.d * y + by.f - y0)
	end
	local acc = self.memory.Floats(area.get_accumulation_stride(w) * h)
	area.accumulate_outline(acc, w, h, shape, 25)
	return setmetatable({ acc = acc, x0 = x0, y0 = y0, x1 = x1, y1 = y1, stride = area.get_accumulation_stride(w), shape_parameters = within(x0, y0, x1, y1) }, MaskRows)
end

function MaskRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local a, b = max(x0, self.x0), min(x1, self.x1)
	if y < self.y0 or y >= self.y1 or a >= b then return x0, x0, x0, x0, 0 end
	local acc, o = self.acc, (y - self.y0) * self.stride - self.x0
	-- The sum starts at 0 in each row, so the result doesn't depend on which rows are requested.
	local sum, from, to, first, last = 0, b, a, b, b
	for x = self.x0, b - 1 do
		sum = sum + acc:get(o + x)
		if x >= a then
			local c = abs(sum)
			-- Because of float rounding, the sums aren't exactly 0 and 1.
			if c < 1e-4 then
				c = 0
			else
				if from == b then from = x end
				to = x + 1
				if c > 0.9999 then
					c = 1
					-- Uses the first run of full pixels. The longest would be better, but shapes with several are rare.
					if first == b then first, last = x, x + 1 elseif last == x then last = x + 1 end
				end
			end
			out:set(x, c)
		end
	end
	if from >= to then return x0, x0, x0, x0, 0 end
	return from, to, first, last, 1
end

--: extends(MaskRows, Coverage)

-- Turned pictures of coverage ----------------------------------------------------------------

local BentRows = {}
BentRows.__index = BentRows

-- by: from the center of a device pixel to coordinates in the source, in its pixels.
function CoverageFactory:create_transformed(source, x0, y0, x1, y1, by, w, h)
	--: is(source, Coverage)
	--: is(by, Affine)
	--: returns(BentRows)
	-- With an empty border, for samples outside of the source.
	local mask, line = self.memory.Floats((w + 2) * (h + 2)), self.memory.Doubles(max(1, w))
	for y = 0, h - 1 do
		local a, b, m0, m1, v = source:write_row(y, line, 0, w)
		local o = (y + 1) * (w + 2) + 1
		for x = a, b - 1 do mask:set(o + x, x >= m0 and x < m1 and v or line:get(x)) end
	end
	return setmetatable({ mask = mask, by = by, w = w + 2, h = h + 2, x0 = x0, y0 = y0, x1 = x1, y1 = y1, shape_parameters = within(x0, y0, x1, y1) }, BentRows)
end

-- The part of [lo, hi] in which 0 <= from + t * step <= to.
local function between(lo, hi, from, step, to)
	--: is(lo, Number); is(hi, Number); is(from, Number); is(step, Number); is(to, Number)
	--: returns(Number, Number)
	if step == 0 then
		if from < 0 or from > to then return huge, -huge end
		return lo, hi
	end
	local p, q = -from / step, (to - from) / step
	return max(lo, min(p, q)), min(hi, max(p, q))
end
M.between = between

function BentRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	if y < self.y0 or y >= self.y1 then return x0, x0, x0, x0, 0 end
	local by, mask, w, h = self.by, self.mask, self.w, self.h
	-- In pixels of the mask, with their centers at whole numbers.
	local u0 = by.a * 0.5 + by.c * (y + 0.5) + by.e + 0.5
	local v0 = by.b * 0.5 + by.d * (y + 0.5) + by.f + 0.5
	local du, dv = by.a, by.b
	local lo, hi = between(max(x0, self.x0), min(x1, self.x1) - 1, u0, du, w - 1.001)
	lo, hi = between(lo, hi, v0, dv, h - 1.001)
	if lo > hi then return x0, x0, x0, x0, 0 end
	local a, b = ceil(lo), floor(hi) + 1
	if a >= b then return x0, x0, x0, x0, 0 end
	for x = a, b - 1 do
		local u, v = u0 + x * du, v0 + x * dv
		local iu, iv = floor(u), floor(v)
		local fu, fv = u - iu, v - iv
		local o = iv * w + iu
		out:set(x, (mask:get(o) * (1 - fu) + mask:get(o + 1) * fu) * (1 - fv) + (mask:get(o + w) * (1 - fu) + mask:get(o + w + 1) * fu) * fv)
	end
	return a, b, b, b, 0
end

--: extends(BentRows, Coverage)

-- Holes ------------------------------------------------------------------------------------

local HoleRows = {}
HoleRows.__index = HoleRows

function CoverageFactory:create_with_hole(source, hole, nested)
	--: is(source, Coverage)
	--: is(hole, Coverage)
	--: is(nested, Boolean)
	--: returns(HoleRows)
	local line = self.other
	if not line then
		line = self.memory.Doubles(self.w)
		self.other = line
	end
	local is = { discriminator = "hole", source = source, hole = hole, is_hole_inside_source = nested }
	--: is(is, HoleParameters)
	return setmetatable({ source = source, hole = hole, line = line, nested = nested, shape_parameters = is }, HoleRows)
end

function HoleRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local source, hole, line, nested = self.source, self.hole, self.line, self.nested
	local a, b, m0, m1, v = source:write_row(y, out, x0, x1)
	if a >= b then return a, b, m0, m1, v end
	local c, d, n0, n1, u = hole:write_row(y, line, a, b)
	if c >= d then return a, b, m0, m1, v end
	local p0, p1, q = b, b, 0
	if n0 < n1 and u >= 0.9999 then
		-- The hole is completely solid here, so nothing of the source remains.
		p0, p1 = n0, n1
	elseif max(m0, n0) < min(m1, n1) then
		p0, p1, q = max(m0, n0), min(m1, n1), nested and max(0, v - u) or v * (1 - u)
	end
	for part = 1, 2 do
		local from, to = a, p0
		if part == 2 then from, to = p1, b end
		for x = from, to - 1 do
			local s = x >= m0 and x < m1 and v or out:get(x)
			local t = (x < c or x >= d) and 0 or x >= n0 and x < n1 and u or line:get(x)
			out:set(x, nested and max(0, s - t) or s * (1 - t))
		end
	end
	return a, b, p0, p1, q
end

--: extends(HoleRows, Coverage)

return M
