-- What is drawn over something with a width and a height, such as a picture: shapes that stay objects until they become part of it. Shapes and lists of them are values: a change makes new ones.
--
--   Shape: id: a number that is unique in its drawing. points: in units of what is drawn on, which can lie outside it:
--     "pen": the way of the pointer. "rectangle", "ellipse": two opposite corners. "arrow": its start, and its tip. "text": the top left corner
--   stroke, fill: 0xAARRGGBB, not premultiplied; fill 0: none. size: the width of the lines; the letters of a text are drawing.LETTERS times as large
--   Measure: measure(text, size) -> width, height of a text whose letters have this size
--
--   drawing.box(shape, measure) -> x, y, w, h: all that it covers
--   drawing.hits(shape, x, y, near, measure) -> whether it's there, or not farther away than near. Shapes without a fill are only hit at their lines
--   drawing.top(shapes, x, y, near, measure) -> the last one that is hit, or nil
--   drawing.moved(shape, dx, dy) -> shape
--   drawing.flat(shape) -> { x1, y1, x2, y2, ... }: the line of a "pen" or an "arrow", in one stroke
--   drawing.corners(shape) -> x, y, w, h of a "rectangle" or an "ellipse"
--   Edit: from, to: Places: shapes, with their index in the list. edited(shapes, edit) -> the list with those in `to` instead of those in `from`. reversed(edit) -> the edit that undoes it
--   to_json(shape), of_json(json); list_json(shapes), list_of(json); edit_json(edit), edit_of(json). An error if it isn't one
local choosers = require("ui.chooser")
local json = require("web.json")
local planes = require("ui.plane")
local values = require("web.values")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Json = json.Json
--: Point = { x = Number, y = Number }
--: Shape = { id = Number, is = String, points = List(Point), stroke = Number, fill = Number, size = Number, text = String }
--: Place = { index = Number, shape = Shape }
--: Edit = { from = List(Place), to = List(Place) }
-- What the tools for drawing are for whoever has something to draw on (drawings.tools).
--: Tool = { press = Optional(Function({ String }, { Boolean })), stays = Optional(Boolean), id = String, says = String, begin = Function({}, {}), finish = Function({}, {}), give_up = Function({}, { Boolean }) }
--: Ask = Function({ String, String, Optional(planes.Area), Function({ String }, {}) }, {})
--: Drawing = { resize = Function({ Number }, {}), tools = List(Tool), over = Function({ Number, Number }, { planes.Over }), choosers = Function({}, { List(choosers.Chooser) }), out = Function({}, { Json }), is_drawing = Function({}, { Boolean }), boxes = Function({}, { List(planes.Area) }) }
--: Measure = Function({ String, Number }, { Number, Number })

local LETTERS = 6
-- The widths that are offered, in units of what is drawn on.
local SIZES = { 1, 2, 4, 8, 16, 32, 64 } --: is(SIZES, List(Number))

local function corners(shape)
	--: is(shape, Shape)
	local a, b = shape.points[1], shape.points[2]
	if not a or not b then return 0, 0, 0, 0 end
	return min(a.x, b.x), min(a.y, b.y), abs(a.x - b.x), abs(a.y - b.y)
end
--: is_function(corners, { Shape }, { Number, Number, Number, Number })

local function flat(shape)
	--: is(shape, Shape)
	local out, points = {}, shape.points --: is(out, List(Number))
	local a, b = points[1], points[2]
	if shape.is ~= "arrow" then
		for _, one in ipairs(points) do
			out[#out + 1] = one.x
			out[#out + 1] = one.y
		end
		-- A dot.
		if a and not b then
			out[#out + 1] = a.x
			out[#out + 1] = a.y
		end
		return out
	end
	if not a or not b then return out end
	local dx, dy = b.x - a.x, b.y - a.y
	local long = sqrt(dx * dx + dy * dy)
	if long == 0 then return { a.x, a.y, a.x, a.y } end
	-- The sides of the head are 36 degrees from the shaft.
	local head = min(long / 2, 5 * shape.size)
	local along_x, along_y, off_x, off_y = -dx / long * head * 0.809, -dy / long * head * 0.809, -dy / long * head * 0.588, dx / long * head * 0.588
	return { a.x, a.y, b.x, b.y, b.x + along_x + off_x, b.y + along_y + off_y, b.x, b.y, b.x + along_x - off_x, b.y + along_y - off_y }
end
--: is_function(flat, { Shape }, { List(Number) })

local function box(shape, measure)
	--: is(shape, Shape); is(measure, Measure)
	if shape.is == "rectangle" or shape.is == "ellipse" then return corners(shape) end
	local first = shape.points[1]
	if not first then return 0, 0, 0, 0 end
	if shape.is == "text" then
		local w, h = measure(shape.text, shape.size * LETTERS)
		return first.x, first.y, w, h
	end
	local line, half = flat(shape), shape.size / 2
	local x0, y0, x1, y1 = first.x, first.y, first.x, first.y
	for i = 1, #line - 1, 2 do
		local x, y = line[i] or 0, line[i + 1] or 0
		x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
	end
	return x0 - half, y0 - half, x1 - x0 + shape.size, y1 - y0 + shape.size
end
--: is_function(box, { Shape, Measure }, { Number, Number, Number, Number })

local function is_near_line(line, x, y, near)
	--: is(line, List(Number)); is(x, Number); is(y, Number); is(near, Number)
	for i = 1, #line - 3, 2 do
		local ax, ay, bx, by = line[i] or 0, line[i + 1] or 0, line[i + 2] or 0, line[i + 3] or 0
		local dx, dy = bx - ax, by - ay
		local long = dx * dx + dy * dy
		local u = long > 0 and max(0, min(1, ((x - ax) * dx + (y - ay) * dy) / long)) or 0
		local ex, ey = ax + u * dx - x, ay + u * dy - y
		if ex * ex + ey * ey <= near * near then return true end
	end
	return false
end
--: is_function(is_near_line, { List(Number), Number, Number, Number }, { Boolean })

-- Whether a point is in the ellipse or rectangle that lies in this box.
local function is_in(is, x, y, left, top, w, h)
	--: is(is, String); is(x, Number); is(y, Number); is(left, Number); is(top, Number); is(w, Number); is(h, Number)
	if w <= 0 or h <= 0 or x < left or y < top or x > left + w or y > top + h then return false end
	if is == "rectangle" then return true end
	local u, v = (x - left) / w * 2 - 1, (y - top) / h * 2 - 1
	return u * u + v * v <= 1
end
--: is_function(is_in, { String, Number, Number, Number, Number, Number, Number }, { Boolean })

local function hits(shape, x, y, near, measure)
	--: is(shape, Shape); is(x, Number); is(y, Number); is(near, Number); is(measure, Measure)
	if shape.is == "pen" or shape.is == "arrow" then return is_near_line(flat(shape), x, y, shape.size / 2 + near) end
	local left, top, w, h = box(shape, measure)
	local is = shape.is == "ellipse" and "ellipse" or "rectangle"
	if not is_in(is, x, y, left - near, top - near, w + 2 * near, h + 2 * near) then return false end
	if shape.is == "text" or shape.fill >= 2 ^ 24 then return true end
	local edge = shape.size + near
	return not is_in(is, x, y, left + edge, top + edge, w - 2 * edge, h - 2 * edge)
end
--: is_function(hits, { Shape, Number, Number, Number, Measure }, { Boolean })

function M.top(shapes, x, y, near, measure)
	--: is(shapes, List(Shape)); is(x, Number); is(y, Number); is(near, Number); is(measure, Measure)
	for i = #shapes, 1, -1 do
		local one = shapes[i]
		if one and hits(one, x, y, near, measure) then return one end
	end
	return nil
end
--: is_function(M.top, { List(Shape), Number, Number, Number, Measure }, { Optional(Shape) })

function M.moved(shape, dx, dy)
	--: is(shape, Shape); is(dx, Number); is(dy, Number)
	local points = {} --: is(points, List(Point))
	for i, one in ipairs(shape.points) do points[i] = { x = one.x + dx, y = one.y + dy } end
	return { id = shape.id, is = shape.is, points = points, stroke = shape.stroke, fill = shape.fill, size = shape.size, text = shape.text }
end
--: is_function(M.moved, { Shape, Number, Number }, { Shape })

function M.edited(shapes, edit)
	--: is(shapes, List(Shape)); is(edit, Edit)
	local gone, out = {}, {} --: is(gone, Map(Number, Boolean)); is(out, List(Shape))
	for _, one in ipairs(edit.from) do gone[one.shape.id] = true end
	for _, one in ipairs(shapes) do if not gone[one.id] then out[#out + 1] = one end end
	-- Those that come first in the list go in first, so that the index of each is right by then.
	local to = {} --: is(to, List(Place))
	for i, one in ipairs(edit.to) do to[i] = one end
	table.sort(to, function(a, b) return a.index < b.index end)
	for _, one in ipairs(to) do table.insert(out, max(1, min(one.index, #out + 1)), one.shape) end
	return out
end
--: is_function(M.edited, { List(Shape), Edit }, { List(Shape) })
function M.reversed(edit)
	--: is(edit, Edit)
	return { from = edit.to, to = edit.from }
end
--: is_function(M.reversed, { Edit }, { Edit })

local function to_json(shape)
	--: is(shape, Shape)
	local points = {} --: is(points, List(Json))
	for _, one in ipairs(shape.points) do
		points[#points + 1] = one.x
		points[#points + 1] = one.y
	end
	return { is = "object", fields = { id = shape.id, is = shape.is, points = { is = "list", items = points }, stroke = shape.stroke, fill = shape.fill, size = shape.size, text = shape.text } }
end
--: is_function(to_json, { Shape }, { Json })
local KINDS = { pen = true, rectangle = true, ellipse = true, arrow = true, text = true } --: is(KINDS, Set(String))
local function of_json(value)
	--: is(value, Optional(Json))
	local f, points = values.fields(value), {} --: is(points, List(Point))
	local items, is = values.items(f.points), values.text(f.is)
	if not KINDS[is] or #items < 2 then values.wrong("a shape") end
	for i = 1, #items - 1, 2 do points[#points + 1] = { x = values.number(items[i]), y = values.number(items[i + 1]) } end
	return { id = values.number(f.id), is = is, points = points, stroke = values.number(f.stroke), fill = values.number(f.fill), size = values.number(f.size), text = values.text(f.text) }
end
--: is_function(of_json, { Optional(Json) }, { Shape })

function M.list_json(shapes)
	--: is(shapes, List(Shape))
	local out = {} --: is(out, List(Json))
	for i, one in ipairs(shapes) do out[i] = to_json(one) end
	return { is = "list", items = out }
end
--: is_function(M.list_json, { List(Shape) }, { Json })
function M.list_of(value)
	--: is(value, Optional(Json))
	local out = {} --: is(out, List(Shape))
	for i, one in ipairs(values.items(value)) do out[i] = of_json(one) end
	return out
end
--: is_function(M.list_of, { Optional(Json) }, { List(Shape) })

local function places_json(places)
	--: is(places, List(Place))
	local out = {} --: is(out, List(Json))
	for i, one in ipairs(places) do out[i] = { is = "object", fields = { index = one.index, shape = to_json(one.shape) } } end
	return { is = "list", items = out }
end
--: is_function(places_json, { List(Place) }, { Json })
local function places_of(value)
	--: is(value, Optional(Json))
	local out = {} --: is(out, List(Place))
	for i, one in ipairs(values.items(value)) do
		local f = values.fields(one)
		out[i] = { index = values.number(f.index), shape = of_json(f.shape) }
	end
	return out
end
--: is_function(places_of, { Optional(Json) }, { List(Place) })
function M.edit_json(edit)
	--: is(edit, Edit)
	return { is = "object", fields = { from = places_json(edit.from), to = places_json(edit.to) } }
end
--: is_function(M.edit_json, { Edit }, { Json })
function M.edit_of(value)
	--: is(value, Optional(Json))
	local f = values.fields(value)
	return { from = places_of(f.from), to = places_of(f.to) }
end
--: is_function(M.edit_of, { Optional(Json) }, { Edit })

-- The width of lines that suits something of this size: one of those that are offered.
function M.size_for(w, h)
	--: is(w, Number); is(h, Number)
	local best = 1
	for _, one in ipairs(SIZES) do if one <= max(2, max(w, h) / 250) then best = one end end
	return best
end
--: is_function(M.size_for, { Number, Number }, { Number })

M.LETTERS, M.SIZES, M.corners, M.flat, M.box, M.hits, M.to_json, M.of_json = LETTERS, SIZES, corners, flat, box, hits, to_json, of_json

return M
