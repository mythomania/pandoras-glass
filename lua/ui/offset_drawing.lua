-- Draws the contents of a display list into another one at an offset. Unlike in a group with a map, boxes are still aligned
-- to whole pixels.
--
--   shifted(into, list, x, y)
local display = require("draw.list")
local harfbuzz = require("text.harfbuzz")
local paints = require("draw.gradients_and_images")
local shapes = require("draw.shape")

local function solid(s, x, y)
	--: is(s, shapes.FilledShape)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(shapes.FilledShape)
	local path, contours = s.path, nil
	if path then
		contours = {}
		for i, contour in ipairs(path) do
			local points = {}
			for j, p in ipairs(contour) do
				local point = { p[1] + x, p[2] + y, p[3] }
				--: is(point, harfbuzz.Point)
				points[j] = point
			end
			contours[i] = points
		end
	end
	return { x = s.x and s.x + x, y = s.y and s.y + y, width = s.width, height = s.height, corner_radius = s.corner_radius, corners = s.corners, blur = s.blur, path = contours }
end

local function shape(s, x, y)
	--: is(s, shapes.Shape)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(shapes.Shape)
	local at, hole = solid(s, x, y), s.hole
	return { x = at.x, y = at.y, width = at.width, height = at.height, corner_radius = at.corner_radius, corners = at.corners, blur = at.blur, path = at.path, border = s.border,
		hole = hole and solid(hole, x, y) }
end

local function paint(p, x, y)
	--: is(p, display.Paint)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(display.Paint)
	if type(p) == "number" then return p end
	if p.discriminator == "linear" then
		return { discriminator = "linear", x0 = p.x0 + x, y0 = p.y0 + y, x1 = p.x1 + x, y1 = p.y1 + y, color_stops = p.color_stops, is_repeating = p.is_repeating }
	elseif p.discriminator == "radial" then
		return { discriminator = "radial", x = p.x + x, y = p.y + y, rx = p.rx, ry = p.ry, color_stops = p.color_stops, is_repeating = p.is_repeating }
	elseif p.discriminator == "conic" then
		return { discriminator = "conic", x = p.x + x, y = p.y + y, angle = p.angle, color_stops = p.color_stops }
	elseif p.discriminator == "steps" then
		return { discriminator = "steps", image_pyramid = p.image_pyramid, number = p.number, x = p.x + x, y = p.y + y, width = p.width, height = p.height, visible_source_box = p.visible_source_box, scaling = p.scaling }
	elseif p.discriminator == "planes" then
		return { discriminator = "planes", planes = p.planes, next_planes = p.next_planes, x = p.x + x, y = p.y + y, width = p.width, height = p.height, scaling = p.scaling }
	else
		return { discriminator = "picture", image = p.image, x = p.x + x, y = p.y + y, width = p.width, height = p.height, is_tiled = p.is_tiled, nine_slice_insets = p.nine_slice_insets, nine_slice_border_widths = p.nine_slice_border_widths }
	end
end

local function shift(into, ops, x, y)
	--: is(into, display.DisplayList)
	--: is(ops, List(display.DrawingOperation))
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	for _, op in ipairs(ops) do
		if op.discriminator == "fill" then into:fill(op.x + x, op.y + y, op.width, op.height, op.color)
		elseif op.discriminator == "round_rect" then into:round_rect(op.x + x, op.y + y, op.width, op.height, op.r, op.fill, op.bw, op.border)
		elseif op.discriminator == "stroke" then
			local points = {}
			--: is(points, List(Number))
			for i, v in ipairs(op.points) do points[i] = v + (i % 2 == 1 and x or y) end
			into:stroke(points, op.t, op.color)
		elseif op.discriminator == "text" then into:text(op.layout, op.x + x, op.y + y, op.color, op.color_override)
		elseif op.discriminator == "line" then
			into:text_line({ size = op.size }, op.line, op.x + x, op.y + y, op.color, op.color_override, op.colors)
		elseif op.discriminator == "image" then into:image(op.image, op.x + x, op.y + y, op.x1 - op.x0, op.y1 - op.y0, op.is_opaque)
		elseif op.discriminator == "shape" then into:shape(shape(op.shape, x, y), paint(op.paint, x, y))
		elseif op.discriminator == "bent" then
			local list, at = display.new(), op.map_to_source
			shift(list, op.contents.ops, x, y)
			into:distorted_group(list, { x = op.x0 + x, y = op.y0 + y, width = op.x1 - op.x0, height = op.y1 - op.y0 }, function(px, py)
				local u, v = at(px - x, py - y)
				return u + x, v + y
			end, op.is_moving)
		elseif op.discriminator == "filtered" then
			local list, edge = display.new(), op.content_rect
			shift(list, op.contents.ops, x, y)
			into:filtered_group(list, { x = op.x0 + x, y = op.y0 + y, width = op.x1 - op.x0, height = op.y1 - op.y0 }, op.filter, { x = edge.x + x, y = edge.y + y, width = edge.width, height = edge.height })
		else
			local map, cut, list = op.map, op.clip_shape, display.new()
			-- If the group has a map, only the map is changed.
			shift(list, op.contents.ops, map and 0 or x, map and 0 or y)
			into:group(list, { map = map and { map.a, map.b, map.c, map.d, map.e + x, map.f + y }, clip_shape = cut and shape(cut, map and 0 or x, map and 0 or y),
				opacity = op.solid, blend_mode = op.blend })
		end
	end
end

return function(into, list, x, y)
	--: is(into, display.DisplayList)
	--: is(list, display.DisplayList)
	--: is(x, Number)
	--: is(y, Number)
	shift(into, list.ops, x, y)
end
