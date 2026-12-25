-- What a display list draws, drawn into another one at another place. Unlike a group with a map, boxes still come to lie on
-- whole pixels.
--
--   shifted(into, list, x, y)
local display = require("draw.list")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local layouts = require("text.layout")
local paints = require("draw.paint")
local shapes = require("draw.shape")

-- One line as a layout.
local Alone = {}
Alone.__index = Alone
function Alone:ink()
	--: is(self.lines, List(layouts.Line))
	return layouts.line_ink(self.lines[1] or error("no line", 0), self.size)
end
--: is_function(Alone.ink, { Alone }, { fonts.Box })
--: extends(Alone, display.Layout)
local function as_layout(line) return line end
--: is_function(as_layout, { Alone }, { display.Layout })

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
			into:text_line(as_layout(setmetatable({ size = op.size, lines = { op.line } }, Alone)), op.line, op.x + x, op.y + y, op.color, op.over)
		elseif op.kind == "image" then into:image(op.image, op.x + x, op.y + y, op.x1 - op.x0, op.y1 - op.y0)
		elseif op.kind == "shape" then into:shape(shape(op.shape, x, y), paint(op.paint, x, y))
		else
			local map, cut, list = op.map, op.cut, display.new()
			-- With a map, the place is a matter of that alone.
			shift(list, op.list, map and 0 or x, map and 0 or y)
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
