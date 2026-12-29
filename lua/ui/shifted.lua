-- Draws the contents of a display list into another one at an offset. Unlike in a group with a map, boxes are still aligned
-- to whole pixels.
--
--   shifted(into, list, x, y)
local display = require("draw.list")
local harfbuzz = require("text.harfbuzz")
local paints = require("draw.paint")
local shapes = require("draw.shape")

local function solid(s, x, y)
	--: is(s, shapes.Solid)
	--: is(x, Number)
	--: is(y, Number)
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
	return { x = s.x and s.x + x, y = s.y and s.y + y, w = s.w, h = s.h, round = s.round, corners = s.corners, blur = s.blur, path = contours }
end
--: is_function(solid, { shapes.Solid, Number, Number }, { shapes.Solid })

local function shape(s, x, y)
	--: is(s, shapes.Shape)
	--: is(x, Number)
	--: is(y, Number)
	local at, hole = solid(s, x, y), s.hole
	return { x = at.x, y = at.y, w = at.w, h = at.h, round = at.round, corners = at.corners, blur = at.blur, path = at.path, border = s.border,
		hole = hole and solid(hole, x, y) }
end
--: is_function(shape, { shapes.Shape, Number, Number }, { shapes.Shape })

local function paint(p, x, y)
	--: is(p, display.Paint)
	--: is(x, Number)
	--: is(y, Number)
	if type(p) == "number" then return p end
	if p.kind == "linear" then
		return { kind = "linear", x0 = p.x0 + x, y0 = p.y0 + y, x1 = p.x1 + x, y1 = p.y1 + y, stops = p.stops, repeats = p.repeats }
	elseif p.kind == "radial" then
		return { kind = "radial", x = p.x + x, y = p.y + y, rx = p.rx, ry = p.ry, stops = p.stops, repeats = p.repeats }
	elseif p.kind == "conic" then
		return { kind = "conic", x = p.x + x, y = p.y + y, angle = p.angle, stops = p.stops }
	elseif p.kind == "steps" then
		return { kind = "steps", of = p.of, number = p.number, x = p.x + x, y = p.y + y, w = p.w, h = p.h, seen = p.seen, scaling = p.scaling }
	elseif p.kind == "planes" then
		return { kind = "planes", of = p.of, next_planes = p.next_planes, x = p.x + x, y = p.y + y, w = p.w, h = p.h, scaling = p.scaling }
	else
		return { kind = "picture", image = p.image, x = p.x + x, y = p.y + y, w = p.w, h = p.h, tiled = p.tiled, cut = p.cut, sides = p.sides }
	end
end
--: is_function(paint, { display.Paint, Number, Number }, { display.Paint })

local function shift(into, ops, x, y)
	--: is(into, display.DisplayList)
	--: is(ops, List(display.Op))
	--: is(x, Number)
	--: is(y, Number)
	for _, op in ipairs(ops) do
		if op.kind == "fill" then into:fill(op.x + x, op.y + y, op.w, op.h, op.color)
		elseif op.kind == "round_rect" then into:round_rect(op.x + x, op.y + y, op.w, op.h, op.r, op.fill, op.bw, op.border)
		elseif op.kind == "stroke" then
			local points = {}
			--: is(points, List(Number))
			for i, v in ipairs(op.points) do points[i] = v + (i % 2 == 1 and x or y) end
			into:stroke(points, op.t, op.color)
		elseif op.kind == "text" then into:text(op.layout, op.x + x, op.y + y, op.color, op.over)
		elseif op.kind == "line" then
			into:text_line({ size = op.size }, op.line, op.x + x, op.y + y, op.color, op.over, op.colors)
		elseif op.kind == "image" then into:image(op.image, op.x + x, op.y + y, op.x1 - op.x0, op.y1 - op.y0, op.is_opaque)
		elseif op.kind == "shape" then into:shape(shape(op.shape, x, y), paint(op.paint, x, y))
		elseif op.kind == "bent" then
			local list, at = display.new(), op.at
			shift(list, op.own.ops, x, y)
			into:bend(list, { x = op.x0 + x, y = op.y0 + y, w = op.x1 - op.x0, h = op.y1 - op.y0 }, function(px, py)
				local u, v = at(px - x, py - y)
				return u + x, v + y
			end, op.is_moving)
		elseif op.kind == "filtered" then
			local list, edge = display.new(), op.edge
			shift(list, op.own.ops, x, y)
			into:filter(list, { x = op.x0 + x, y = op.y0 + y, w = op.x1 - op.x0, h = op.y1 - op.y0 }, op.how, { x = edge.x + x, y = edge.y + y, w = edge.w, h = edge.h })
		else
			local map, cut, list = op.map, op.cut, display.new()
			-- If the group has a map, only the map is changed.
			shift(list, op.own.ops, map and 0 or x, map and 0 or y)
			into:group(list, { map = map and { map.a, map.b, map.c, map.d, map.e + x, map.f + y }, cut = cut and shape(cut, map and 0 or x, map and 0 or y),
				solid = op.solid, blend = op.blend })
		end
	end
end
--: is_function(shift, { display.DisplayList, List(display.Op), Number, Number }, {})

return function(into, list, x, y)
	--: is(into, display.DisplayList)
	--: is(list, display.DisplayList)
	--: is(x, Number)
	--: is(y, Number)
	shift(into, list.ops, x, y)
end
