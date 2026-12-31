-- Shapes as given by looks, and how they and their paints are converted to device
-- pixels.
--
-- A shape is an immutable table, in the coordinates of its list:
--   x, y, w, h   a box
--   round        the radius of its corners, or
--   corners      eight radii, horizontal and vertical, for top left, top right,
--                bottom right and bottom left
--   border       draws only the edge, with this width inward: a number, or { top,
--                right, bottom, left }
--   blur         as in CSS shadows: twice the standard deviation of the Gaussian
--   hole         another shape, without a hole, that is cut out of this one
-- or
--   path         contours as in text.harfbuzz, y down; they may contain each
--                other with opposite direction, but not intersect
local bit = require("bit")
local affines = require("draw.affine")
local covers = require("draw.shape_coverage")
local harfbuzz = require("text.harfbuzz")
local painters = require("draw.painter")
local paints = require("draw.gradients_and_images")

local rshift = bit.rshift
local floor, ceil, min, max, sqrt, abs, huge = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs, math.huge

--: local Affine = harfbuzz.Affine
--: local Contour = harfbuzz.Contour
--: local Painter = painters.Painter
--: FilledShape = { x = Optional(Number), y = Optional(Number), width = Optional(Number), height = Optional(Number), corner_radius = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)) }
--: Shape = { x = Optional(Number), y = Optional(Number), width = Optional(Number), height = Optional(Number), corner_radius = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)), border = Optional(OneOf(Number, List(Number))), hole = Optional(FilledShape) }
--: local Place = painters.ContentPlacement

--: extends(Shape, FilledShape)

local M = {}

local function round(v) return floor(v + 0.5) end

function M.create_aligned_placement(ox, oy, scale)
	--: is(ox, Number); is(oy, Number); is(scale, Number)
	--: returns(Place)
	local place = { to_device = { a = scale, b = 0, c = 0, d = scale, e = ox * scale, f = oy * scale }, pixel_alignment = { origin_x = ox, origin_y = oy, scale = scale } }
	--: is(place, Place)
	return place
end

-- Boxes -----------------------------------------------------------------------------------

local function box_of(shape)
	--: is(shape, FilledShape)
	--: returns(covers.RoundedBox)
	local x, y, w, h = shape.x, shape.y, shape.width, shape.height
	if not (x and y and w and h) then error("a shape needs x, y, w and h, or a path", 0) end
	local r, corners = shape.corner_radius or 0, shape.corners
	return { x0 = x, y0 = y, x1 = x + w, y1 = y + h, corners = corners or r > 0 and { r, r, r, r, r, r, r, r } or nil }
end

-- The box inside a border with these widths; nil if it's empty.
local function inner_of(b, top, right, bottom, left)
	--: is(b, covers.RoundedBox)
	--: is(top, Number); is(right, Number); is(bottom, Number); is(left, Number)
	--: returns(Optional(covers.RoundedBox))
	local x0, y0, x1, y1 = b.x0 + left, b.y0 + top, b.x1 - right, b.y1 - bottom
	if x0 >= x1 or y0 >= y1 then return nil end
	local r = covers.calculate_corner_radii(b)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1, corners = { r.top_left_x - left, r.top_left_y - top, r.top_right_x - right, r.top_right_y - top, r.bottom_right_x - right,
		r.bottom_right_y - bottom, r.bottom_left_x - left, r.bottom_left_y - bottom } }
end

local function widths(border)
	--: is(border, OneOf(Number, List(Number)))
	--: returns(Number, Number, Number, Number)
	if type(border) == "number" then return border, border, border, border end
	return border[1] or 0, border[2] or 0, border[3] or 0, border[4] or 0
end

-- The width of an edge in whole pixels, at least one unless it's 0: CSS Values 4, "snap
-- a length as a border width".
local function edge(v)
	if v <= 0 then return 0 end
	return max(1, floor(v + 1e-6))
end

-- x0, y0, x1, y1 of the visible part of a shape, before it's placed.
function M.calculate_bounds(shape)
	--: is(shape, FilledShape)
	--: returns(Number, Number, Number, Number)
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
	local b, reach = box_of(shape), max(0, shape.blur or 0) / 2 * covers.BLUR_CUTOFF_DEVIATIONS
	return b.x0 - reach, b.y0 - reach, b.x1 + reach, b.y1 + reach
end

-- A box that is smaller by `by` on every side, or larger if negative, with corners as CSS defines
-- them for paddings and the spread of shadows (Backgrounds 3, 4.2 and 6.1.1): sharp corners stay sharp.
function M.inset_box(shape, by)
	--: is(shape, FilledShape)
	--: is(by, Number)
	--: returns(FilledShape)
	local b = box_of(shape)
	local r = covers.calculate_corner_radii(b)
	local corners = { r.top_left_x, r.top_left_y, r.top_right_x, r.top_right_y, r.bottom_right_x, r.bottom_right_y, r.bottom_left_x, r.bottom_left_y }
	for i, v in ipairs(corners) do
		local grown = -by
		if by < 0 and v < grown then grown = grown * (1 + (v / grown - 1) ^ 3) end
		corners[i] = max(0, v + grown)
	end
	return { x = b.x0 + by, y = b.y0 + by, width = b.x1 - b.x0 - 2 * by, height = b.y1 - b.y0 - 2 * by, corners = corners, blur = shape.blur }
end

-- A quarter of an ellipse as a cubic curve.
local K = 0.5522847498

local function outline_of(b)
	--: is(b, covers.RoundedBox)
	--: returns(Contour)
	local r, x0, y0, x1, y1 = covers.calculate_corner_radii(b), b.x0, b.y0, b.x1, b.y1
	local c = {}
	--: is(c, Contour)
	local function to(x, y, kind) c[#c + 1] = { x, y, kind } end
	to(x0 + r.top_left_x, y0, 1)
	to(x1 - r.top_right_x, y0, 1)
	if r.top_right_x > 0 then
		to(x1 - r.top_right_x * (1 - K), y0, 2) to(x1, y0 + r.top_right_y * (1 - K), 2) to(x1, y0 + r.top_right_y, 1)
	end
	to(x1, y1 - r.bottom_right_y, 1)
	if r.bottom_right_x > 0 then
		to(x1, y1 - r.bottom_right_y * (1 - K), 2) to(x1 - r.bottom_right_x * (1 - K), y1, 2) to(x1 - r.bottom_right_x, y1, 1)
	end
	to(x0 + r.bottom_left_x, y1, 1)
	if r.bottom_left_x > 0 then
		to(x0 + r.bottom_left_x * (1 - K), y1, 2) to(x0, y1 - r.bottom_left_y * (1 - K), 2) to(x0, y1 - r.bottom_left_y, 1)
	end
	to(x0, y0 + r.top_left_y, 1)
	if r.top_left_x > 0 then
		to(x0, y0 + r.top_left_y * (1 - K), 2) to(x0 + r.top_left_x * (1 - K), y0, 2) to(x0 + r.top_left_x, y0, 1)
	end
	return c
end

-- Coverage ------------------------------------------------------------------------------------

-- The coverage of an outline, limited to its visible part. Horizontally it's cut by
-- the surface and not by the clip, so that the result doesn't depend on the clip.
function M.create_outline_coverage(on, contours, by, x0, y0, x1, y1)
	--: is(on, Painter)
	--: is(contours, List(Contour))
	--: is(by, Affine)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(covers.Coverage)
	local a, b, c, d = affines.transform_bounds(by, x0, y0, x1, y1)
	return on.cover:create_outline(contours, by, max(0, floor(a)), max(on.y0, floor(b)), min(on.width, ceil(c)), min(on.y1, ceil(d)))
end

local function straight(by)
	--: is(by, Affine)
	--: returns(Boolean)
	return by.b == 0 and by.c == 0 and by.a > 0 and by.d > 0
end

-- The box in device pixels, if its sides are still parallel to the device's axes.
local function placed(b, place)
	--: is(b, covers.RoundedBox)
	--: is(place, Place)
	--: returns(covers.RoundedBox)
	local by, snap, corners = place.to_device, place.pixel_alignment, b.corners
	local scaled = nil
	if corners then
		scaled = {}
		--: is(scaled, List(Number))
		for i, r in ipairs(corners) do scaled[i] = r * (i % 2 == 1 and by.a or by.d) end
	end
	if snap then
		local ox, oy, k = snap.origin_x, snap.origin_y, snap.scale
		return { x0 = round((ox + b.x0) * k), y0 = round((oy + b.y0) * k), x1 = round((ox + b.x1) * k), y1 = round((oy + b.y1) * k),
			corners = scaled }
	end
	return { x0 = by.a * b.x0 + by.e, y0 = by.d * b.y0 + by.f, x1 = by.a * b.x1 + by.e, y1 = by.d * b.y1 + by.f, corners = scaled }
end

local function within(a, b)
	--: is(a, covers.RoundedBox)
	--: is(b, covers.RoundedBox)
	--: returns(Boolean)
	return a.x0 >= b.x0 and a.y0 >= b.y0 and a.x1 <= b.x1 and a.y1 <= b.y1
end

-- The coverage of a shape without its hole, and also its box, if it's a sharp one parallel to
-- the device's axes.
local function simple(on, shape, place)
	--: is(on, Painter)
	--: is(shape, FilledShape)
	--: is(place, Place)
	--: returns(Optional(covers.Coverage), Optional(covers.RoundedBox))
	local by, path = place.to_device, shape.path
	if path then
		local x0, y0, x1, y1 = M.calculate_bounds(shape)
		return M.create_outline_coverage(on, path, by, x0, y0, x1, y1), nil
	end
	local b, sigma = box_of(shape), max(0, shape.blur or 0) / 2
	if b.x0 >= b.x1 or b.y0 >= b.y1 then return nil, nil end
	if straight(by) and (sigma == 0 or by.a == by.d) then
		local p = placed(b, place)
		if p.x0 >= p.x1 or p.y0 >= p.y1 then return nil, nil end
		if sigma > 0 then return on.cover:create_blurred_box(p, sigma * by.a), nil end
		return on.cover:create_box(p), p
	end
	if sigma == 0 then return M.create_outline_coverage(on, { outline_of(b) }, by, b.x0, b.y0, b.x1, b.y1), nil end
	-- Blurred and turned: draws it upright in pixels of the same size, and transforms that.
	local back = affines.invert(by)
	if not back then return nil, nil end
	local k = sqrt(abs(by.a * by.d - by.b * by.c))
	local reach = sigma * covers.BLUR_CUTOFF_DEVIATIONS + 1 / k
	local gx, gy = b.x0 - reach, b.y0 - reach
	local corners = nil
	if b.corners then
		corners = {}
		--: is(corners, List(Number))
		for i, r in ipairs(b.corners) do corners[i] = r * k end
	end
	local soft = on.cover:create_blurred_box({ x0 = reach * k, y0 = reach * k, x1 = (reach + b.x1 - b.x0) * k, y1 = (reach + b.y1 - b.y0) * k,
		corners = corners }, sigma * k)
	local x0, y0, x1, y1 = affines.transform_bounds(by, gx, gy, b.x1 + reach, b.y1 + reach)
	return on.cover:create_transformed(soft, floor(x0), floor(y0), ceil(x1), ceil(y1), { a = back.a * k, b = back.b * k, c = back.c * k, d = back.d * k,
		e = (back.e - gx) * k, f = (back.f - gy) * k }, ceil((b.x1 - b.x0 + 2 * reach) * k), ceil((b.y1 - b.y0 + 2 * reach) * k)), nil
end

-- The coverage of a shape drawn at place; nil if it's empty.
function M.create_shape_coverage(on, shape, place)
	--: is(on, Painter)
	--: is(shape, Shape)
	--: is(place, Place)
	--: returns(Optional(covers.Coverage))
	local source, box = simple(on, shape, place)
	if not source then return nil end
	local border, hole = shape.border, shape.hole
	if border and not shape.path then
		if (shape.blur or 0) > 0 then error("a border can't be blurred", 0) end
		local top, right, bottom, left = widths(border)
		if box then
			local across, down = place.to_device.a, place.to_device.d
			top, right, bottom, left = top * down, right * across, bottom * down, left * across
			if place.pixel_alignment then top, right, bottom, left = edge(top), edge(right), edge(bottom), edge(left) end
			local inner = inner_of(box, top, right, bottom, left)
			if inner then source = on.cover:create_with_hole(source, on.cover:create_box(inner), true) end
		else
			local inner = inner_of(box_of(shape), top, right, bottom, left)
			if inner then
				source = on.cover:create_with_hole(source, M.create_outline_coverage(on, { outline_of(inner) }, place.to_device, inner.x0, inner.y0, inner.x1, inner.y1), true)
			end
		end
		box = nil
	end
	if hole then
		if border then error("a shape has a border or a hole", 0) end
		local out, inner = simple(on, hole, place)
		if out then source = on.cover:create_with_hole(source, out, box and inner and within(inner, box) or false) end
	end
	return source
end

-- The paint as drawn at place, and the map from device pixels to its coordinates; nil if nothing of it is visible.
local function put(paint, place)
	--: is(paint, paints.Paint)
	--: is(place, Place)
	--: returns(Optional(paints.Paint), Optional(Affine))
	local snap = place.pixel_alignment
	if paint.discriminator == "steps" and snap then
		local k, x, y = snap.scale, round((snap.origin_x + paint.x) * snap.scale), round((snap.origin_y + paint.y) * snap.scale)
		local there = { discriminator = "steps", image_pyramid = paint.image_pyramid, number = paint.number, x = x, y = y, width = round((snap.origin_x + paint.x + paint.width) * k) - x,
			height = round((snap.origin_y + paint.y + paint.height) * k) - y, visible_source_box = paint.visible_source_box, scaling = paint.scaling }
		--: is(there, paints.Paint)
		return there, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	elseif paint.discriminator == "planes" and snap then
		local k, x, y = snap.scale, round((snap.origin_x + paint.x) * snap.scale), round((snap.origin_y + paint.y) * snap.scale)
		local there = { discriminator = "planes", planes = paint.planes, next_planes = paint.next_planes, x = x, y = y, width = round((snap.origin_x + paint.x + paint.width) * k) - x, height = round((snap.origin_y + paint.y + paint.height) * k) - y,
			scaling = paint.scaling }
		--: is(there, paints.Paint)
		return there, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	elseif paint.discriminator == "picture" and snap then
		-- Whole pixels, so that a picture in its original size isn't resampled.
		local k, x, y, w, h = snap.scale, round((snap.origin_x + paint.x) * snap.scale), round((snap.origin_y + paint.y) * snap.scale), 0, 0
		if paint.is_tiled and not paint.nine_slice_insets then
			w, h = paint.width * k, paint.height * k
		else
			w, h = round((snap.origin_x + paint.x + paint.width) * k) - x, round((snap.origin_y + paint.y + paint.height) * k) - y
		end
		local sides, wide = paint.nine_slice_border_widths, nil
		if sides then
			wide = {}
			--: is(wide, List(Number))
			for i, v in ipairs(sides) do wide[i] = edge(v * k) end
		end
		local there = { discriminator = "picture", image = paint.image, x = x, y = y, width = w, height = h, is_tiled = paint.is_tiled, nine_slice_insets = paint.nine_slice_insets, nine_slice_border_widths = wide, scaling = paint.scaling }
		--: is(there, paints.Paint)
		return there, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	end
	local back = affines.invert(place.to_device)
	if not back then return nil, nil end
	return paint, back
end

function M.draw_shape(on, shape, paint, place)
	--: is(on, Painter)
	--: is(shape, Shape)
	--: is(paint, OneOf(Number, paints.Paint))
	--: is(place, Place)
	--: returns()
	if type(paint) == "number" then
		if rshift(paint, 24) == 0 then return end
		local source = M.create_shape_coverage(on, shape, place)
		if source then on:fill_coverage_with_color(source, paint) end
	else
		local source, there, by = M.create_shape_coverage(on, shape, place), put(paint, place)
		if source and there and by then on:fill_coverage_with_paint(source, there, by) end
	end
end

return M
