-- Shapes of display lists, and how they and their paints are converted to device pixels.
local bit = require("bit")
local affines = require("draw.affine")
local shape_coverages = require("draw.shape_coverage")
local harfbuzz = require("text.harfbuzz")
local painters = require("draw.painter")
local paints = require("draw.paint")

local rshift = bit.rshift
local floor, ceil, min, max, sqrt, abs, huge = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs, math.huge

--: local Affine = harfbuzz.AffineTransform
--: local Contour = harfbuzz.GlyphContour
--: local Painter = painters.Painter

-- A box, or an outline with `path`. Shapes are immutable. Their coordinates are those of the display list.
-- corners: eight radii, horizontal and vertical, for top left, top right, bottom right and bottom left. nil: all of them are corner_radius.
-- blur: as in CSS shadows, twice the standard deviation of the Gaussian. Only for boxes.
-- path: y points down. Contours may contain each other with opposite direction, but not intersect.
--: FilledShape = {
--:   x = Optional(Number), y = Optional(Number), width = Optional(Number), height = Optional(Number),
--:   corner_radius = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)),
--: }
-- border: draws only the edge of a box, with this width inward: one number, or top, right, bottom and left. hole: is cut out. A shape can't
-- have both.
--: Shape = {
--:   x = Optional(Number), y = Optional(Number), width = Optional(Number), height = Optional(Number),
--:   corner_radius = Optional(Number), corners = Optional(List(Number)), blur = Optional(Number), path = Optional(List(Contour)),
--:   border = Optional(OneOf(Number, List(Number))), hole = Optional(FilledShape),
--: }
--: extends(Shape, FilledShape)
--: local ContentPlacement = painters.ContentPlacement

local M = {}

local function round_to_whole(value) return floor(value + 0.5) end

function M.create_aligned_placement(origin_x, origin_y, scale)
	--: is(origin_x, Number); is(origin_y, Number); is(scale, Number)
	--: returns(ContentPlacement)
	local placement = { to_device = { a = scale, b = 0, c = 0, d = scale, e = origin_x * scale, f = origin_y * scale }, pixel_alignment = { origin_x = origin_x, origin_y = origin_y, scale = scale } }
	--: is(placement, ContentPlacement)
	return placement
end

-- Boxes -----------------------------------------------------------------------------------

local function create_rounded_box(shape)
	--: is(shape, FilledShape)
	--: returns(shape_coverages.RoundedBox)
	local x, y, width, height = shape.x, shape.y, shape.width, shape.height
	if not (x and y and width and height) then error("a shape needs x, y, width and height, or a path", 0) end
	local corner_radius, corners = shape.corner_radius or 0, shape.corners
	return { x0 = x, y0 = y, x1 = x + width, y1 = y + height, corners = corners or corner_radius > 0 and { corner_radius, corner_radius, corner_radius, corner_radius, corner_radius, corner_radius, corner_radius, corner_radius } or nil }
end

-- Returns nil if a border with these widths leaves nothing inside.
local function create_inner_box(box, top, right, bottom, left)
	--: is(box, shape_coverages.RoundedBox)
	--: is(top, Number); is(right, Number); is(bottom, Number); is(left, Number)
	--: returns(Optional(shape_coverages.RoundedBox))
	local x0, y0, x1, y1 = box.x0 + left, box.y0 + top, box.x1 - right, box.y1 - bottom
	if x0 >= x1 or y0 >= y1 then return nil end
	local radii = shape_coverages.calculate_corner_radii(box)
	return { x0 = x0, y0 = y0, x1 = x1, y1 = y1, corners = { radii.top_left_x - left, radii.top_left_y - top, radii.top_right_x - right, radii.top_right_y - top, radii.bottom_right_x - right,
		radii.bottom_right_y - bottom, radii.bottom_left_x - left, radii.bottom_left_y - bottom } }
end

local function get_border_widths(border)
	--: is(border, OneOf(Number, List(Number)))
	--: returns(Number, Number, Number, Number)
	if type(border) == "number" then return border, border, border, border end
	return border[1] or 0, border[2] or 0, border[3] or 0, border[4] or 0
end

-- CSS Values 4, "snap a length as a border width": a whole number of pixels, at least one unless the width is 0.
local function snap_border_width(width)
	if width <= 0 then return 0 end
	return max(1, floor(width + 1e-6))
end

-- Returns x0, y0, x1, y1 of the visible part, in the coordinates of the shape.
function M.calculate_bounds(shape)
	--: is(shape, FilledShape)
	--: returns(Number, Number, Number, Number)
	local path = shape.path
	if path then
		local x0, y0, x1, y1 = huge, huge, -huge, -huge
		for _, contour in ipairs(path) do
			for _, point in ipairs(contour) do
				x0, y0, x1, y1 = min(x0, point[1]), min(y0, point[2]), max(x1, point[1]), max(y1, point[2])
			end
		end
		return x0, y0, x1, y1
	end
	local box, reach = create_rounded_box(shape), max(0, shape.blur or 0) / 2 * shape_coverages.BLUR_CUTOFF_DEVIATIONS
	return box.x0 - reach, box.y0 - reach, box.x1 + reach, box.y1 + reach
end

-- A box that is smaller by `distance` on every side, or larger if it's negative. Its corners are those that CSS defines for paddings and
-- the spread of shadows (Backgrounds 3, 4.2 and 6.1.1): sharp corners stay sharp.
function M.inset_box(shape, distance)
	--: is(shape, FilledShape)
	--: is(distance, Number)
	--: returns(FilledShape)
	local box = create_rounded_box(shape)
	local radii = shape_coverages.calculate_corner_radii(box)
	local corners = { radii.top_left_x, radii.top_left_y, radii.top_right_x, radii.top_right_y, radii.bottom_right_x, radii.bottom_right_y, radii.bottom_left_x, radii.bottom_left_y }
	for index, radius in ipairs(corners) do
		local change = -distance
		if distance < 0 and radius < change then change = change * (1 + (radius / change - 1) ^ 3) end
		corners[index] = max(0, radius + change)
	end
	return { x = box.x0 + distance, y = box.y0 + distance, width = box.x1 - box.x0 - 2 * distance, height = box.y1 - box.y0 - 2 * distance, corners = corners, blur = shape.blur }
end

-- For a cubic curve that approximates a quarter of an ellipse: the distance of its control points from its ends, relative to the radius.
local QUARTER_ELLIPSE_HANDLE = 0.5522847498

local function create_box_contour(box)
	--: is(box, shape_coverages.RoundedBox)
	--: returns(Contour)
	local radii, x0, y0, x1, y1 = shape_coverages.calculate_corner_radii(box), box.x0, box.y0, box.x1, box.y1
	local contour = {}
	--: is(contour, Contour)
	local function add_point(x, y, kind) contour[#contour + 1] = { x, y, kind } end
	add_point(x0 + radii.top_left_x, y0, 1)
	add_point(x1 - radii.top_right_x, y0, 1)
	if radii.top_right_x > 0 then
		add_point(x1 - radii.top_right_x * (1 - QUARTER_ELLIPSE_HANDLE), y0, 2) add_point(x1, y0 + radii.top_right_y * (1 - QUARTER_ELLIPSE_HANDLE), 2) add_point(x1, y0 + radii.top_right_y, 1)
	end
	add_point(x1, y1 - radii.bottom_right_y, 1)
	if radii.bottom_right_x > 0 then
		add_point(x1, y1 - radii.bottom_right_y * (1 - QUARTER_ELLIPSE_HANDLE), 2) add_point(x1 - radii.bottom_right_x * (1 - QUARTER_ELLIPSE_HANDLE), y1, 2) add_point(x1 - radii.bottom_right_x, y1, 1)
	end
	add_point(x0 + radii.bottom_left_x, y1, 1)
	if radii.bottom_left_x > 0 then
		add_point(x0 + radii.bottom_left_x * (1 - QUARTER_ELLIPSE_HANDLE), y1, 2) add_point(x0, y1 - radii.bottom_left_y * (1 - QUARTER_ELLIPSE_HANDLE), 2) add_point(x0, y1 - radii.bottom_left_y, 1)
	end
	add_point(x0, y0 + radii.top_left_y, 1)
	if radii.top_left_x > 0 then
		add_point(x0, y0 + radii.top_left_y * (1 - QUARTER_ELLIPSE_HANDLE), 2) add_point(x0 + radii.top_left_x * (1 - QUARTER_ELLIPSE_HANDLE), y0, 2) add_point(x0 + radii.top_left_x, y0, 1)
	end
	return contour
end

-- Coverage ------------------------------------------------------------------------------------

-- x0, y0, x1, y1: the bounds of the contours. On the left and right, the coverage is limited by the surface and not by the painter's clip,
-- so that the result doesn't depend on the clip.
function M.create_outline_coverage(painter, contours, to_device, x0, y0, x1, y1)
	--: is(painter, Painter)
	--: is(contours, List(Contour))
	--: is(to_device, Affine)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(shape_coverages.Coverage)
	local device_x0, device_y0, device_x1, device_y1 = affines.transform_bounds(to_device, x0, y0, x1, y1)
	return painter.coverage_factory:create_outline(contours, to_device, max(0, floor(device_x0)), max(painter.y0, floor(device_y0)), min(painter.width, ceil(device_x1)), min(painter.y1, ceil(device_y1)))
end

local function is_axis_aligned(affine)
	--: is(affine, Affine)
	--: returns(Boolean)
	return affine.b == 0 and affine.c == 0 and affine.a > 0 and affine.d > 0
end

-- Returns the box in device pixels. The placement must be axis-aligned.
local function place_box(box, placement)
	--: is(box, shape_coverages.RoundedBox)
	--: is(placement, ContentPlacement)
	--: returns(shape_coverages.RoundedBox)
	local to_device, pixel_alignment, corners = placement.to_device, placement.pixel_alignment, box.corners
	local scaled_corners = nil
	if corners then
		scaled_corners = {}
		--: is(scaled_corners, List(Number))
		for index, radius in ipairs(corners) do scaled_corners[index] = radius * (index % 2 == 1 and to_device.a or to_device.d) end
	end
	if pixel_alignment then
		local origin_x, origin_y, scale = pixel_alignment.origin_x, pixel_alignment.origin_y, pixel_alignment.scale
		return { x0 = round_to_whole((origin_x + box.x0) * scale), y0 = round_to_whole((origin_y + box.y0) * scale), x1 = round_to_whole((origin_x + box.x1) * scale), y1 = round_to_whole((origin_y + box.y1) * scale),
			corners = scaled_corners }
	end
	return { x0 = to_device.a * box.x0 + to_device.e, y0 = to_device.d * box.y0 + to_device.f, x1 = to_device.a * box.x1 + to_device.e, y1 = to_device.d * box.y1 + to_device.f, corners = scaled_corners }
end

local function is_box_inside(inner, outer)
	--: is(inner, shape_coverages.RoundedBox)
	--: is(outer, shape_coverages.RoundedBox)
	--: returns(Boolean)
	return inner.x0 >= outer.x0 and inner.y0 >= outer.y0 and inner.x1 <= outer.x1 and inner.y1 <= outer.y1
end

-- Ignores the border and the hole. Also returns the box in device pixels if it's a sharp one that is parallel to the device's axes. Returns
-- nil if the shape is empty.
local function create_filled_coverage(painter, shape, placement)
	--: is(painter, Painter)
	--: is(shape, FilledShape)
	--: is(placement, ContentPlacement)
	--: returns(Optional(shape_coverages.Coverage), Optional(shape_coverages.RoundedBox))
	local to_device, path = placement.to_device, shape.path
	if path then
		local x0, y0, x1, y1 = M.calculate_bounds(shape)
		return M.create_outline_coverage(painter, path, to_device, x0, y0, x1, y1), nil
	end
	local box, standard_deviation = create_rounded_box(shape), max(0, shape.blur or 0) / 2
	if box.x0 >= box.x1 or box.y0 >= box.y1 then return nil, nil end
	if is_axis_aligned(to_device) and (standard_deviation == 0 or to_device.a == to_device.d) then
		local device_box = place_box(box, placement)
		if device_box.x0 >= device_box.x1 or device_box.y0 >= device_box.y1 then return nil, nil end
		if standard_deviation > 0 then return painter.coverage_factory:create_blurred_box(device_box, standard_deviation * to_device.a), nil end
		return painter.coverage_factory:create_box(device_box), device_box
	end
	if standard_deviation == 0 then return M.create_outline_coverage(painter, { create_box_contour(box) }, to_device, box.x0, box.y0, box.x1, box.y1), nil end
	-- Blurred and rotated: draws it upright in pixels of the same size, and transforms that.
	local from_device = affines.invert(to_device)
	if not from_device then return nil, nil end
	local scale = sqrt(abs(to_device.a * to_device.d - to_device.b * to_device.c))
	local reach = standard_deviation * shape_coverages.BLUR_CUTOFF_DEVIATIONS + 1 / scale
	local blurred_x0, blurred_y0 = box.x0 - reach, box.y0 - reach
	local corners = nil
	if box.corners then
		corners = {}
		--: is(corners, List(Number))
		for index, radius in ipairs(box.corners) do corners[index] = radius * scale end
	end
	local blurred_box = painter.coverage_factory:create_blurred_box({ x0 = reach * scale, y0 = reach * scale, x1 = (reach + box.x1 - box.x0) * scale, y1 = (reach + box.y1 - box.y0) * scale,
		corners = corners }, standard_deviation * scale)
	local x0, y0, x1, y1 = affines.transform_bounds(to_device, blurred_x0, blurred_y0, box.x1 + reach, box.y1 + reach)
	return painter.coverage_factory:create_transformed(blurred_box, floor(x0), floor(y0), ceil(x1), ceil(y1), { a = from_device.a * scale, b = from_device.b * scale, c = from_device.c * scale, d = from_device.d * scale,
		e = (from_device.e - blurred_x0) * scale, f = (from_device.f - blurred_y0) * scale }, ceil((box.x1 - box.x0 + 2 * reach) * scale), ceil((box.y1 - box.y0 + 2 * reach) * scale)), nil
end

-- Returns nil if the shape is empty.
function M.create_shape_coverage(painter, shape, placement)
	--: is(painter, Painter)
	--: is(shape, Shape)
	--: is(placement, ContentPlacement)
	--: returns(Optional(shape_coverages.Coverage))
	local coverage, box = create_filled_coverage(painter, shape, placement)
	if not coverage then return nil end
	local border, hole = shape.border, shape.hole
	if border and not shape.path then
		if (shape.blur or 0) > 0 then error("a border can't be blurred", 0) end
		local top, right, bottom, left = get_border_widths(border)
		if box then
			local scale_x, scale_y = placement.to_device.a, placement.to_device.d
			top, right, bottom, left = top * scale_y, right * scale_x, bottom * scale_y, left * scale_x
			if placement.pixel_alignment then top, right, bottom, left = snap_border_width(top), snap_border_width(right), snap_border_width(bottom), snap_border_width(left) end
			local inner_box = create_inner_box(box, top, right, bottom, left)
			if inner_box then coverage = painter.coverage_factory:create_with_hole(coverage, painter.coverage_factory:create_box(inner_box), true) end
		else
			local inner_box = create_inner_box(create_rounded_box(shape), top, right, bottom, left)
			if inner_box then
				coverage = painter.coverage_factory:create_with_hole(coverage, M.create_outline_coverage(painter, { create_box_contour(inner_box) }, placement.to_device, inner_box.x0, inner_box.y0, inner_box.x1, inner_box.y1), true)
			end
		end
		box = nil
	end
	if hole then
		if border then error("a shape has a border or a hole", 0) end
		local hole_coverage, hole_box = create_filled_coverage(painter, hole, placement)
		if hole_coverage then coverage = painter.coverage_factory:create_with_hole(coverage, hole_coverage, box and hole_box and is_box_inside(hole_box, box) or false) end
	end
	return coverage
end

-- Returns the paint, and the map from device pixels to its coordinates. Returns nil if nothing of it is visible.
local function place_paint(paint, placement)
	--: is(paint, paints.Paint)
	--: is(placement, ContentPlacement)
	--: returns(Optional(paints.Paint), Optional(Affine))
	local pixel_alignment = placement.pixel_alignment
	if paint.discriminator == "image_pyramid" and pixel_alignment then
		local scale, x, y = pixel_alignment.scale, round_to_whole((pixel_alignment.origin_x + paint.x) * pixel_alignment.scale), round_to_whole((pixel_alignment.origin_y + paint.y) * pixel_alignment.scale)
		local placed_paint = { discriminator = "image_pyramid", image_pyramid = paint.image_pyramid, displayed_frame_number = paint.displayed_frame_number, x = x, y = y, width = round_to_whole((pixel_alignment.origin_x + paint.x + paint.width) * scale) - x,
			height = round_to_whole((pixel_alignment.origin_y + paint.y + paint.height) * scale) - y, visible_source_box = paint.visible_source_box, scaling = paint.scaling }
		--: is(placed_paint, paints.Paint)
		return placed_paint, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	elseif paint.discriminator == "video_frame" and pixel_alignment then
		local scale, x, y = pixel_alignment.scale, round_to_whole((pixel_alignment.origin_x + paint.x) * pixel_alignment.scale), round_to_whole((pixel_alignment.origin_y + paint.y) * pixel_alignment.scale)
		local placed_paint = { discriminator = "video_frame", planes = paint.planes, next_planes = paint.next_planes, x = x, y = y, width = round_to_whole((pixel_alignment.origin_x + paint.x + paint.width) * scale) - x, height = round_to_whole((pixel_alignment.origin_y + paint.y + paint.height) * scale) - y,
			scaling = paint.scaling }
		--: is(placed_paint, paints.Paint)
		return placed_paint, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	elseif paint.discriminator == "externally_rendered_image" and pixel_alignment then
		-- Whole pixels, so that a frame in the size at which it's shown isn't resampled.
		local scale, left, top = pixel_alignment.scale, pixel_alignment.origin_x + paint.destination_x, pixel_alignment.origin_y + paint.destination_y
		local x, y = round_to_whole(left * scale), round_to_whole(top * scale)
		local placed_paint = { discriminator = "externally_rendered_image", externally_rendered_image = paint.externally_rendered_image, destination_x = x, destination_y = y,
			destination_width = round_to_whole((left + paint.destination_width) * scale) - x, destination_height = round_to_whole((top + paint.destination_height) * scale) - y }
		--: is(placed_paint, paints.Paint)
		return placed_paint, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	elseif paint.discriminator == "image" and pixel_alignment then
		-- Whole pixels, so that an image in its original size isn't resampled.
		local scale, x, y, width, height = pixel_alignment.scale, round_to_whole((pixel_alignment.origin_x + paint.x) * pixel_alignment.scale), round_to_whole((pixel_alignment.origin_y + paint.y) * pixel_alignment.scale), 0, 0
		if paint.is_tiled and not paint.nine_slice_insets then
			width, height = paint.width * scale, paint.height * scale
		else
			width, height = round_to_whole((pixel_alignment.origin_x + paint.x + paint.width) * scale) - x, round_to_whole((pixel_alignment.origin_y + paint.y + paint.height) * scale) - y
		end
		local border_widths, device_border_widths = paint.nine_slice_border_widths, nil
		if border_widths then
			device_border_widths = {}
			--: is(device_border_widths, List(Number))
			for index, border_width in ipairs(border_widths) do device_border_widths[index] = snap_border_width(border_width * scale) end
		end
		local placed_paint = { discriminator = "image", image = paint.image, x = x, y = y, width = width, height = height, is_tiled = paint.is_tiled, nine_slice_insets = paint.nine_slice_insets, nine_slice_border_widths = device_border_widths, scaling = paint.scaling }
		--: is(placed_paint, paints.Paint)
		return placed_paint, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	end
	local from_device = affines.invert(placement.to_device)
	if not from_device then return nil, nil end
	return paint, from_device
end

function M.draw_shape(painter, shape, paint, placement)
	--: is(painter, Painter)
	--: is(shape, Shape)
	--: is(paint, OneOf(Number, paints.Paint))
	--: is(placement, ContentPlacement)
	--: returns()
	if type(paint) == "number" then
		if rshift(paint, 24) == 0 then return end
		local coverage = M.create_shape_coverage(painter, shape, placement)
		if coverage then painter:fill_coverage_with_color(coverage, paint) end
	else
		local coverage, placed_paint, from_device = M.create_shape_coverage(painter, shape, placement), place_paint(paint, placement)
		if coverage and placed_paint and from_device then painter:fill_coverage_with_paint(coverage, placed_paint, from_device) end
	end
end

return M
