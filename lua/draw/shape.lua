-- Shapes as a look gives them, and what they and their paints come to in device
-- pixels.
--
-- A shape is a table that nobody changes any more, in the coordinates of its list:
--   x, y, w, h   a box
--   round        the radius of its corners, or
--   corners      eight radii, across and down, for top left, top right,
--                bottom right and bottom left
--   border       only its edge, so wide inward: a number, or { top, right,
--                bottom, left }
--   blur         as CSS has it for shadows: twice the deviation of the Gaussian that
--                it's blurred with
--   hole         another shape without a hole, which is left out of it
-- or
--   path         contours as text.harfbuzz has them, y down; they may lie within each
--                other the other way around, but not cross
local bit = require("bit")
local covers = require("draw.cover")
local harfbuzz = require("text.harfbuzz")
local paints = require("draw.paint")
local raster = require("draw.raster")

local rshift = bit.rshift
local floor, ceil, min, max, sqrt, abs, huge = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs, math.huge

--: local Affine = harfbuzz.Affine
--: local Contour = harfbuzz.Contour
--: Solid = { x = Optional(Number), y = Optional(Number), w = Optional(Number), h = Optional(Number), round = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)) }
--: Shape = { x = Optional(Number), y = Optional(Number), w = Optional(Number), h = Optional(Number), round = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)), border = Optional(OneOf(Number, List(Number))), hole = Optional(Solid) }
-- Where a list is drawn: by, from its coordinates to device pixels. snap: nothing but an
-- origin (ox, oy) and a scale, so that boxes are rounded to whole pixels as draw.list
-- does it.
--: Snap = { ox = Number, oy = Number, scale = Number }
--: Place = { by = Affine, snap = Optional(Snap) }

--: extends(Shape, Solid)

local M = {}

local function round(v) return floor(v + 0.5) end

-- Affines ------------------------------------------------------------------------------

-- First b, then a.
function M.times(a, b)
	--: is(a, Affine)
	--: is(b, Affine)
	return { a = a.a * b.a + a.c * b.b, b = a.b * b.a + a.d * b.b, c = a.a * b.c + a.c * b.d, d = a.b * b.c + a.d * b.d,
		e = a.a * b.e + a.c * b.f + a.e, f = a.b * b.e + a.d * b.f + a.f }
end
--: is_function(M.times, { Affine, Affine }, { Affine })

-- nil if all of it comes to lie on a line.
function M.inverse(m)
	--: is(m, Affine)
	local det = m.a * m.d - m.b * m.c
	if abs(det) < 1e-12 then return nil end
	return { a = m.d / det, b = -m.b / det, c = -m.c / det, d = m.a / det, e = (m.c * m.f - m.d * m.e) / det,
		f = (m.b * m.e - m.a * m.f) / det }
end
--: is_function(M.inverse, { Affine }, { Optional(Affine) })

-- The box around a box.
function M.around(m, x0, y0, x1, y1)
	--: is(m, Affine)
	local ax, bx, cy, dy = m.a * x0, m.a * x1, m.c * y0, m.c * y1
	local ex, fx, gy, hy = m.b * x0, m.b * x1, m.d * y0, m.d * y1
	return min(ax, bx) + min(cy, dy) + m.e, min(ex, fx) + min(gy, hy) + m.f, max(ax, bx) + max(cy, dy) + m.e,
		max(ex, fx) + max(gy, hy) + m.f
end

function M.place(ox, oy, scale)
	local place = { by = { a = scale, b = 0, c = 0, d = scale, e = ox * scale, f = oy * scale }, snap = { ox = ox, oy = oy, scale = scale } }
	--: is(place, Place)
	return place
end
--: is_function(M.place, { Number, Number, Number }, { Place })

-- Boxes -----------------------------------------------------------------------------------

local function box_of(shape)
	--: is(shape, Solid)
	local x, y, w, h = shape.x, shape.y, shape.w, shape.h
	if not (x and y and w and h) then error("a shape needs x, y, w and h, or a path", 0) end
	local r, corners = shape.round or 0, shape.corners
	return { x0 = x, y0 = y, x1 = x + w, y1 = y + h, corners = corners or r > 0 and { r, r, r, r, r, r, r, r } or nil }
end
--: is_function(box_of, { Solid }, { covers.Box })

-- What lies within its border of these widths; nil if nothing does.
local function inner_of(b, top, right, bottom, left)
	--: is(b, covers.Box)
	local x0, y0, x1, y1 = b.x0 + left, b.y0 + top, b.x1 - right, b.y1 - bottom
	if x0 >= x1 or y0 >= y1 then return nil end
	local r = covers.fitting(b)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1, corners = { r.tlx - left, r.tly - top, r.trx - right, r.try - top, r.brx - right,
		r.bry - bottom, r.blx - left, r.bly - bottom } }
end
--: is_function(inner_of, { covers.Box, Number, Number, Number, Number }, { Optional(covers.Box) })

local function widths(border)
	--: is(border, OneOf(Number, List(Number)))
	if type(border) == "number" then return border, border, border, border end
	return border[1] or 0, border[2] or 0, border[3] or 0, border[4] or 0
end

-- The width of an edge in whole pixels, at least one if it has any: CSS Values 4, "snap
-- a length as a border width".
local function edge(v)
	if v <= 0 then return 0 end
	return max(1, floor(v + 1e-6))
end

-- x0, y0, x1, y1 of all that is seen of a shape, before it's put anywhere.
function M.bounds(shape)
	--: is(shape, Solid)
	local path = shape.path
	if path then
		local x0, y0, x1, y1 = huge, huge, -huge, -huge
		for _, contour in ipairs(path) do
			for _, p in ipairs(contour) do
				x0, y0, x1, y1 = min(x0, p[1]), min(y0, p[2]), max(x1, p[1]), max(y1, p[2])
			end
		end
		return x0, y0, x1, y1
	end
	local b, reach = box_of(shape), max(0, shape.blur or 0) / 2 * covers.REACH
	return b.x0 - reach, b.y0 - reach, b.x1 + reach, b.y1 + reach
end

-- A box smaller by `by` on every side, or larger if that's below 0, with corners as CSS makes
-- them for paddings and for the spread of shadows (Backgrounds 3, 4.2 and 6.1.1): a sharp one stays sharp.
function M.inset(shape, by)
	--: is(shape, Solid)
	local b = box_of(shape)
	local r = covers.fitting(b)
	local corners = { r.tlx, r.tly, r.trx, r.try, r.brx, r.bry, r.blx, r.bly }
	for i, v in ipairs(corners) do
		local grown = -by
		if by < 0 and v < grown then grown = grown * (1 + (v / grown - 1) ^ 3) end
		corners[i] = max(0, v + grown)
	end
	return { x = b.x0 + by, y = b.y0 + by, w = b.x1 - b.x0 - 2 * by, h = b.y1 - b.y0 - 2 * by, corners = corners, blur = shape.blur }
end
--: is_function(M.inset, { Solid, Number }, { Solid })

-- A quarter of an ellipse as a cubic curve.
local K = 0.5522847498

local function outline_of(b)
	--: is(b, covers.Box)
	local r, x0, y0, x1, y1 = covers.fitting(b), b.x0, b.y0, b.x1, b.y1
	local c = {}
	--: is(c, Contour)
	local function to(x, y, kind) c[#c + 1] = { x, y, kind } end
	to(x0 + r.tlx, y0, 1)
	to(x1 - r.trx, y0, 1)
	if r.trx > 0 then
		to(x1 - r.trx * (1 - K), y0, 2) to(x1, y0 + r.try * (1 - K), 2) to(x1, y0 + r.try, 1)
	end
	to(x1, y1 - r.bry, 1)
	if r.brx > 0 then
		to(x1, y1 - r.bry * (1 - K), 2) to(x1 - r.brx * (1 - K), y1, 2) to(x1 - r.brx, y1, 1)
	end
	to(x0 + r.blx, y1, 1)
	if r.blx > 0 then
		to(x0 + r.blx * (1 - K), y1, 2) to(x0, y1 - r.bly * (1 - K), 2) to(x0, y1 - r.bly, 1)
	end
	to(x0, y0 + r.tly, 1)
	if r.tlx > 0 then
		to(x0, y0 + r.tly * (1 - K), 2) to(x0 + r.tlx * (1 - K), y0, 2) to(x0 + r.tlx, y0, 1)
	end
	return c
end
--: is_function(outline_of, { covers.Box }, { Contour })

-- Coverage ------------------------------------------------------------------------------------

-- What an outline covers, drawn no larger than what of it is seen on s. Across it's cut
-- by the surface and not by its clip, so that the same comes out whatever that is.
function M.outline(s, contours, by, x0, y0, x1, y1)
	--: is(s, raster.Surface)
	--: is(contours, List(Contour))
	--: is(by, Affine)
	local a, b, c, d = M.around(by, x0, y0, x1, y1)
	return s.cover:outline(contours, by, max(0, floor(a)), max(s.y0, floor(b)), min(s.w, ceil(c)), min(s.y1, ceil(d)))
end
--: is_function(M.outline, { raster.Surface, List(Contour), Affine, Number, Number, Number, Number }, { covers.Source })

local function straight(by)
	--: is(by, Affine)
	return by.b == 0 and by.c == 0 and by.a > 0 and by.d > 0
end

-- A box where it's drawn, if its sides still lie along the device's.
local function placed(b, place)
	--: is(b, covers.Box)
	--: is(place, Place)
	local by, snap, corners = place.by, place.snap, b.corners
	local scaled = nil
	if corners then
		scaled = {}
		--: is(scaled, List(Number))
		for i, r in ipairs(corners) do scaled[i] = r * (i % 2 == 1 and by.a or by.d) end
	end
	if snap then
		local ox, oy, k = snap.ox, snap.oy, snap.scale
		return { x0 = round((ox + b.x0) * k), y0 = round((oy + b.y0) * k), x1 = round((ox + b.x1) * k), y1 = round((oy + b.y1) * k),
			corners = scaled }
	end
	return { x0 = by.a * b.x0 + by.e, y0 = by.d * b.y0 + by.f, x1 = by.a * b.x1 + by.e, y1 = by.d * b.y1 + by.f, corners = scaled }
end
--: is_function(placed, { covers.Box, Place }, { covers.Box })

local function within(a, b)
	--: is(a, covers.Box)
	--: is(b, covers.Box)
	return a.x0 >= b.x0 and a.y0 >= b.y0 and a.x1 <= b.x1 and a.y1 <= b.y1
end

-- A shape without its hole: what it covers, and if it's a sharp box along the
-- device's sides, that one.
local function simple(s, shape, place)
	--: is(s, raster.Surface)
	--: is(shape, Solid)
	--: is(place, Place)
	local by, path = place.by, shape.path
	if path then
		local x0, y0, x1, y1 = M.bounds(shape)
		return M.outline(s, path, by, x0, y0, x1, y1), nil
	end
	local b, sigma = box_of(shape), max(0, shape.blur or 0) / 2
	if b.x0 >= b.x1 or b.y0 >= b.y1 then return nil, nil end
	if straight(by) and (sigma == 0 or by.a == by.d) then
		local p = placed(b, place)
		if p.x0 >= p.x1 or p.y0 >= p.y1 then return nil, nil end
		if sigma > 0 then return s.cover:soft(p, sigma * by.a), nil end
		return s.cover:box(p), p
	end
	if sigma == 0 then return M.outline(s, { outline_of(b) }, by, b.x0, b.y0, b.x1, b.y1), nil end
	-- Soft and turned: as it is before that, in pixels as large as those here, and that bent.
	local back = M.inverse(by)
	if not back then return nil, nil end
	local k = sqrt(abs(by.a * by.d - by.b * by.c))
	local reach = sigma * covers.REACH + 1 / k
	local gx, gy = b.x0 - reach, b.y0 - reach
	local corners = nil
	if b.corners then
		corners = {}
		--: is(corners, List(Number))
		for i, r in ipairs(b.corners) do corners[i] = r * k end
	end
	local soft = s.cover:soft({ x0 = reach * k, y0 = reach * k, x1 = (reach + b.x1 - b.x0) * k, y1 = (reach + b.y1 - b.y0) * k,
		corners = corners }, sigma * k)
	local x0, y0, x1, y1 = M.around(by, gx, gy, b.x1 + reach, b.y1 + reach)
	return s.cover:bent(soft, floor(x0), floor(y0), ceil(x1), ceil(y1), { a = back.a * k, b = back.b * k, c = back.c * k, d = back.d * k,
		e = (back.e - gx) * k, f = (back.f - gy) * k }, ceil((b.x1 - b.x0 + 2 * reach) * k), ceil((b.y1 - b.y0 + 2 * reach) * k)), nil
end
--: is_function(simple, { raster.Surface, Solid, Place }, { Optional(covers.Source), Optional(covers.Box) })

-- What shape covers of s when it's drawn at place; nil if that is nothing.
function M.source(s, shape, place)
	--: is(s, raster.Surface)
	--: is(shape, Shape)
	--: is(place, Place)
	local source, box = simple(s, shape, place)
	if not source then return nil end
	local border, hole = shape.border, shape.hole
	if border and not shape.path then
		if (shape.blur or 0) > 0 then error("a border can't be blurred", 0) end
		local top, right, bottom, left = widths(border)
		if box then
			local across, down = place.by.a, place.by.d
			top, right, bottom, left = top * down, right * across, bottom * down, left * across
			if place.snap then top, right, bottom, left = edge(top), edge(right), edge(bottom), edge(left) end
			local inner = inner_of(box, top, right, bottom, left)
			if inner then source = s.cover:without(source, s.cover:box(inner), true) end
		else
			local inner = inner_of(box_of(shape), top, right, bottom, left)
			if inner then
				source = s.cover:without(source, M.outline(s, { outline_of(inner) }, place.by, inner.x0, inner.y0, inner.x1, inner.y1), true)
			end
		end
		box = nil
	end
	if hole then
		if border then error("a shape has a border or a hole", 0) end
		local out, inner = simple(s, hole, place)
		if out then source = s.cover:without(source, out, box and inner and within(inner, box) or false) end
	end
	return source
end
--: is_function(M.source, { raster.Surface, Shape, Place }, { Optional(covers.Source) })

-- What paint puts into the pixels [s.x0, s.x1) when it's drawn at place.
function M.rows(s, paint, place)
	--: is(s, raster.Surface)
	--: is(paint, paints.Paint)
	--: is(place, Place)
	local snap = place.snap
	if paint.kind == "picture" and snap then
		-- Whole pixels, so that one drawn as large as it is stays as it is.
		local k, x, y, w, h = snap.scale, round((snap.ox + paint.x) * snap.scale), round((snap.oy + paint.y) * snap.scale), 0, 0
		if paint.tiled and not paint.cut then
			w, h = paint.w * k, paint.h * k
		else
			w, h = round((snap.ox + paint.x + paint.w) * k) - x, round((snap.oy + paint.y + paint.h) * k) - y
		end
		local sides, wide = paint.sides, nil
		if sides then
			wide = {}
			--: is(wide, List(Number))
			for i, v in ipairs(sides) do wide[i] = edge(v * k) end
		end
		local there = { kind = "picture", image = paint.image, x = x, y = y, w = w, h = h, tiled = paint.tiled, cut = paint.cut, sides = wide }
		--: is(there, paints.Paint)
		return raster.paints(s):rows(there, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, s.x0, s.x1)
	end
	local back = M.inverse(place.by)
	if not back then return nil end
	return raster.paints(s):rows(paint, back, s.x0, s.x1)
end
--: is_function(M.rows, { raster.Surface, paints.Paint, Place }, { Optional(paints.Source) })

-- Draws it.
function M.draw(s, shape, paint, place)
	--: is(s, raster.Surface)
	--: is(shape, Shape)
	--: is(paint, OneOf(Number, paints.Paint))
	--: is(place, Place)
	if type(paint) == "number" then
		if rshift(paint, 24) == 0 then return end
		local source = M.source(s, shape, place)
		if source then raster.paint(s, source, s.x0, s.y0, s.x1, s.y1, paint, nil) end
	else
		local source, rows = M.source(s, shape, place), M.rows(s, paint, place)
		if source and rows then raster.paint(s, source, s.x0, s.y0, s.x1, s.y1, 0, rows) end
	end
end
--: is_function(M.draw, { raster.Surface, Shape, OneOf(Number, paints.Paint), Place }, {})

return M
