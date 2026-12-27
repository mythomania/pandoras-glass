-- The tools for drawing over something that is shown on a plane (ui.plane), such as a picture. They don't know what is drawn on, nor where the shapes are kept.
--
--   tools.new(options) -> Drawing. Options:
--     plane; origin(): the point of the drawing that is at the plane's top left corner now
--     shapes(), edit(edit, text): the shapes now, and how a change is made: it has to be in shapes() afterwards. text: what it does, such as "add arrow"
--     style: of letters, as in drawings.drawn. size: the width of lines at first. palette: the colors that are offered
--     ask(label, text, area, got): asks for a text. area: where it's going to be, in units of the plane, or nil
--     say(text): tells the user something. saved: a previous out(), or nil
--   Drawing: tools: Tools as in everything.way. over(w, h): what is seen over a plane of this size, for ui.things' Plane
--     resize(by): the lines are so many of the offered sizes wider, or with less than 0 thinner.
--     choosers(): the settings of the tool in use (ui.chooser). out(): the settings, to be kept. is_drawing(): whether one of the tools is in use. boxes(): where the shapes are, in units of the plane
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local drawn = require("drawings.drawn")
local elements = require("ui.elements")
local json = require("web.json")
local looks = require("ui.looks")
local planes = require("ui.plane")
local values = require("web.values")

local M = {}

local abs, max, min, sqrt = math.abs, math.max, math.min, math.sqrt

--: local Json = json.Json
--: local Shape = drawings.Shape
--: local Drawing = drawings.Drawing
--: local Tool = drawings.Tool
--: Named = { label = String, color = Number }
local TEXTS = { pen = "add line", rectangle = "add rectangle", ellipse = "add ellipse", arrow = "add arrow", text = "add text" } --: is(TEXTS, Map(String, String))

--: Options = { plane = planes.Plane, origin = Function({}, { Number, Number }), shapes = Function({}, { List(Shape) }), edit = Function({ drawings.Edit, String }, {}), style = drawn.Style, size = Number, say = Function({ String }, {}), palette = List(Named), ask = drawings.Ask, pick_color = Optional(Function({ Function({ Number }, {}) }, {})), saved = Optional(Json) }

-- Logical pixels: how far from a shape a press still hits it; what is smaller was a click; and how far the pointer moves until a line gets another point.
local NEAR, TINY, APART = 6, 3, 1.5
local SIZES = drawings.SIZES
-- The action of each tool, and the shape that it draws, if any.
local IDS = { "draw_select", "draw_pen", "draw_rectangle", "draw_ellipse", "draw_arrow", "draw_text", "draw_erase" } --: is(IDS, List(String))
local DRAWS = { draw_pen = "pen", draw_rectangle = "rectangle", draw_ellipse = "ellipse", draw_arrow = "arrow", draw_text = "text" } --: is(DRAWS, Map(String, String))
local SAYS = { draw_select = "Click a shape to select it, drag to move it", draw_erase = "Click or drag over shapes to erase them", draw_pen = "Drag to draw", draw_rectangle = "Drag to draw. Hold Shift for a square",
	draw_ellipse = "Drag to draw. Hold Shift for a circle", draw_arrow = "Drag from the start to the tip. Hold Shift for steps of 45°", draw_text = "Click where the text begins" } --: is(SAYS, Map(String, String))

-- How far a key moves the selected shape.
local MOVES = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 }, ["shift+left"] = { x = -10, y = 0 }, ["shift+right"] = { x = 10, y = 0 }, ["shift+up"] = { x = 0, y = -10 }, ["shift+down"] = { x = 0, y = 10 } }
--: is(MOVES, Map(String, drawings.Point))

-- The point that Shift makes of the second one.
local function straight(is, from, to)
	--: is(is, String); is(from, drawings.Point); is(to, drawings.Point)
	local dx, dy = to.x - from.x, to.y - from.y
	if is == "arrow" then
		local long, step = sqrt(dx * dx + dy * dy), math.pi / 4
		local angle = math.floor(math.atan2(dy, dx) / step + 0.5) * step
		return { x = from.x + math.cos(angle) * long, y = from.y + math.sin(angle) * long }
	end
	local side = max(abs(dx), abs(dy))
	return { x = from.x + (dx < 0 and -side or side), y = from.y + (dy < 0 and -side or side) }
end
--: is_function(straight, { String, drawings.Point, drawings.Point }, { drawings.Point })

function M.new(o)
	--: is(o, Options)
	local plane, noted, measure = o.plane, changes.new(), drawn.measure(o.style)
	local first_color = o.palette[1]
	local stroke, fill, size = first_color and first_color.color or 0xff000000, 0, o.size
	attempt(function()
		local f = values.fields(o.saved)
		stroke, fill, size = values.number(f.stroke), values.number(f.fill), values.number(f.size)
	end)
	-- using: the action of the tool in use. draft: what is being drawn. chosen: the id of the selected shape. from: where a move began; by_x, by_y: how far it went. erased: what the eraser met since it was pressed, and erased_to: where it was last.
	local using, draft, chosen, from, by_x, by_y, erased, erased_to, version = nil, nil, nil, nil, 0, 0, nil, nil, 0
	--: is(using, Optional(String)); is(draft, Optional(Shape)); is(chosen, Optional(Number)); is(from, Optional(drawings.Point)); is(erased, Optional(Map(Number, Boolean))); is(erased_to, Optional(drawings.Point)); is(by_x, Number); is(by_y, Number)
	local function changed()
		version = version + 1
		noted:wrote("")
	end
	local function new_id()
		local most = 0
		for _, one in ipairs(o.shapes()) do most = max(most, one.id) end
		return most + 1
	end
	--: is_function(new_id, {}, { Number })
	local function place_of(id)
		--: is(id, Optional(Number))
		for i, one in ipairs(o.shapes()) do if one.id == id then return { index = i, shape = one } end end
		return nil
	end
	--: is_function(place_of, { Optional(Number) }, { Optional(drawings.Place) })
	local function add(shape)
		--: is(shape, Shape)
		o.edit({ from = {}, to = { { index = #o.shapes() + 1, shape = shape } } }, TEXTS[shape.is] or "")
	end
	local function replace(place, shape, text)
		--: is(place, drawings.Place); is(shape, Shape); is(text, String)
		o.edit({ from = { place }, to = { { index = place.index, shape = shape } } }, text)
	end
	local function erase(is_gone, text)
		--: is(is_gone, Function({ Shape }, { Boolean })); is(text, String)
		local gone = {} --: is(gone, List(drawings.Place))
		for i, one in ipairs(o.shapes()) do if is_gone(one) then gone[#gone + 1] = { index = i, shape = one } end end
		if #gone > 0 then o.edit({ from = gone, to = {} }, text) end
	end
	--: is_function(erase, { Function({ Shape }, { Boolean }), String }, {})
	-- The selected shape with other colors or another width.
	local function restyle(text)
		--: is(text, String)
		local place = place_of(chosen)
		if not place or using ~= "draw_select" then return end
		local one = place.shape
		if one.stroke == stroke and one.fill == fill and one.size == size then return end
		replace(place, { id = one.id, is = one.is, points = one.points, stroke = stroke, fill = fill, size = size, text = one.text }, text)
	end

	local function point_of(at)
		--: is(at, planes.At)
		local x, y = o.origin()
		return { x = at.x + x, y = at.y + y }
	end
	--: is_function(point_of, { planes.At }, { drawings.Point })
	local function hit(at)
		--: is(at, planes.At)
		local p = point_of(at)
		return drawings.top(o.shapes(), p.x, p.y, NEAR * at.unit, measure)
	end
	--: is_function(hit, { planes.At }, { Optional(Shape) })
	-- All that is on the way from the last point, as a fast pointer is only reported far apart.
	local function meet(at)
		--: is(at, planes.At)
		local p, all = point_of(at), erased
		local last = erased_to or p
		erased_to = p
		if not all then return end
		local dx, dy, shapes = p.x - last.x, p.y - last.y, o.shapes()
		local steps = math.ceil(sqrt(dx * dx + dy * dy) / (NEAR * at.unit)) + 1
		for i = 0, steps do
			local one = drawings.top(shapes, last.x + dx * i / steps, last.y + dy * i / steps, NEAR * at.unit, measure)
			if one then all[one.id] = true end
		end
	end
	local function choose(one)
		--: is(one, Optional(Shape))
		chosen = one and one.id or nil
		if one then stroke, fill, size = one.stroke, one.fill, one.size end
	end

	-- Asks for the text of a shape, at its place.
	local function write(shape, text, got)
		--: is(shape, Shape); is(text, String); is(got, Function({ String }, {}))
		local x, y = o.origin()
		local left, top, w, h = drawings.box(shape, measure)
		local high = shape.size * drawings.LETTERS
		o.ask("Text", text, { x = left - x, y = top - y, w = max(w, high * 8), h = max(h, high) }, got)
	end
	--: is_function(write, { Shape, String, Function({ String }, {}) }, {})

	local hand = { begin = function(at)
		local p, is = point_of(at), using and DRAWS[using]
		if using == "draw_select" then
			choose(hit(at))
			from, by_x, by_y = chosen and p or nil, 0, 0
			local place = at.count == 2 and place_of(chosen) or nil
			local one = place and place.shape
			if place and one and one.is == "text" then
				from = nil
				write(one, one.text, function(text)
					if text == "" or text == one.text then return end
					replace(place, { id = one.id, is = one.is, points = one.points, stroke = one.stroke, fill = one.fill, size = one.size, text = text }, "change text")
				end)
			end
		elseif using == "draw_erase" then
			local none = {} --: is(none, Map(Number, Boolean))
			erased, erased_to = none, nil
			meet(at)
		elseif is then
			draft = { id = new_id(), is = is, points = is == "pen" and { p } or { p, p }, stroke = stroke, fill = is ~= "pen" and is ~= "arrow" and is ~= "text" and fill or 0, size = size, text = "" }
		end
		changed()
	end, move = function(at)
		local p, now, start = point_of(at), draft, from
		if start then by_x, by_y = p.x - start.x, p.y - start.y
		elseif erased then meet(at)
		elseif now and now.is ~= "text" then
			local points, last = now.points, now.points[#now.points]
			local first = points[1]
			if now.is == "pen" then
				if last and abs(p.x - last.x) < APART * at.unit and abs(p.y - last.y) < APART * at.unit then return end
				points[#points + 1] = p
			elseif first then now.points = { first, at.shift and straight(now.is, first, p) or p } end
		else return end
		changed()
	end, done = function(at)
		local now, start, all = draft, from, erased
		draft, from, erased = nil, nil, nil
		if start then
			local place = place_of(chosen)
			if place and max(abs(by_x), abs(by_y)) >= TINY * at.unit then replace(place, drawings.moved(place.shape, by_x, by_y), "move shape") end
		elseif all then erase(function(one) return all[one.id] == true end, "erase shapes")
		elseif now then
			local a, b = now.points[1], now.points[2]
			if now.is == "text" and a then
				write(now, "", function(text)
					if text == "" then return end
					add({ id = new_id(), is = "text", points = { a }, stroke = now.stroke, fill = 0, size = now.size, text = text })
				end)
			elseif now.is == "pen" or a and b and max(abs(a.x - b.x), abs(a.y - b.y)) >= TINY * at.unit then add(now) end
		end
		by_x, by_y = 0, 0
		changed()
	end, cancel = function()
		local was = draft ~= nil or from ~= nil or erased ~= nil
		draft, from, erased, by_x, by_y = nil, nil, nil, 0, 0
		if was then changed() end
		return was
	end, cursor = function(at)
		if using ~= "draw_select" then return using == "draw_text" and "text" or "crosshair" end
		return from and "grabbing" or at and hit(at) and "move" or nil
	end } --: is(hand, planes.Hand)
	local function press(name)
		--: is(name, String)
		local place, removes = using == "draw_select" and place_of(chosen) or nil, name == "delete" or name == "backspace" or name == "shift+delete"
		-- Outside of a drawing it would remove what is drawn on.
		if not place then return removes end
		if removes then
			erase(function(one) return one.id == place.shape.id end, "erase shape")
			choose(nil)
			changed()
			return true
		elseif name == "escape" then
			choose(nil)
			changed()
			return true
		end
		local way = MOVES[name]
		if not way then return false end
		replace(place, drawings.moved(place.shape, way.x, way.y), "move shape")
		changed()
		return true
	end
	--: is_function(press, { String }, { Boolean })

	local tools = {} --: is(tools, List(Tool))
	for i, id in ipairs(IDS) do
		tools[i] = { id = id, stays = true, press = press, says = SAYS[id] or "", begin = function()
			using = id
			plane:use(hand)
			changed()
		end, finish = function()
			hand.cancel()
			using = nil
			choose(nil)
			plane:use(nil)
			changed()
		end, give_up = hand.cancel }
	end

	-- What the list shows: what is being moved, erased or drawn is seen as it's going to be.
	local units, latest = 1, nil --: is(latest, Optional(List(Shape)))
	local function draw(list, w)
		--: is(list, display.DisplayList); is(w, Number)
		local x, y = o.origin()
		local scale, all, box, gone = w / units, {}, nil, erased --: is(all, List(Shape)); is(box, Optional(Shape))
		for _, one in ipairs(o.shapes()) do
			local now = one.id == chosen and drawings.moved(one, by_x, by_y) or one
			if one.id == chosen then box = now end
			if not gone or not gone[one.id] then all[#all + 1] = now end
		end
		local new = draft
		if new then all[#all + 1] = new end
		drawn.onto(list, all, x, y, scale, o.style)
		if box and using == "draw_select" then
			local left, top, wide, high = drawings.box(box, measure)
			left, top, wide, high = (left - x) * scale - 4, (top - y) * scale - 4, wide * scale + 8, high * scale + 8
			list:round_rect(left - 1, top - 1, wide + 2, high + 2, 3, nil, 3, 0xffffffff)
			list:round_rect(left, top, wide, high, 2, nil, 1, 0xff000000)
		end
	end
	--: is_function(draw, { display.DisplayList, Number }, {})
	local function draws(list, w) draw(list, w) end
	--: is(draws, elements.Draw)

	local function color_chooser(id, label, get, set, can_be_none)
		--: is(id, String); is(label, String); is(get, Function({}, { Number })); is(set, Function({ Number }, {})); is(can_be_none, Boolean)
		return { id = id, label = label, color = get, says = function() return nil end, is_kept = function() return true end, groups = function()
			noted:read("")
			local all, now, is_known = {}, get(), false --: is(all, List(choosers.Choice))
			if can_be_none then all[1], is_known = { id = "none", label = "None", color = 0, is_on = now == 0 }, now == 0 end
			for _, one in ipairs(o.palette) do
				all[#all + 1] = { id = looks.hex(one.color), label = one.label, color = one.color, is_on = one.color == now }
				is_known = is_known or one.color == now
			end
			if not is_known then all[#all + 1] = { id = looks.hex(now), label = looks.hex(now), color = now, is_on = true } end
			local more = { { id = "other", label = "Other…", is_on = false } } --: is(more, List(choosers.Choice))
			if o.pick_color then more[2] = { id = "pick", label = "Pick from screen", is_on = false } end
			return { { label = "", is = "one", choices = all }, { label = "", is = "do", choices = more } }
		end, pick = function(picked)
			if picked == "none" then return set(0) end
			for _, one in ipairs(o.palette) do if looks.hex(one.color) == picked then return set(one.color) end end
			local pick_color = o.pick_color
			if picked == "pick" and pick_color then return pick_color(set) end
			if picked ~= "other" then return end
			o.ask(label .. ", such as #e5484d or #e5484d80", looks.hex(get()), nil, function(text)
				local color = looks.any_hex(text)
				if color then set(color) else o.say("“" .. text .. "” isn't a color.") end
			end)
		end }
	end
	--: is_function(color_chooser, { String, String, Function({}, { Number }), Function({ Number }, {}), Boolean }, { choosers.Chooser })
	local of_stroke = color_chooser("stroke_color", "Color", function() return stroke end, function(color)
		stroke = color
		restyle("change color")
		changed()
	end, false)
	local of_fill = color_chooser("fill_color", "Fill", function() return fill end, function(color)
		fill = color
		restyle("change fill")
		changed()
	end, true)
	local of_size = { id = "stroke_size", label = "Size", says = function()
		noted:read("")
		return tostring(size) .. " px"
	end, is_kept = function() return true end, groups = function()
		noted:read("")
		local all, is_known = {}, false --: is(all, List(choosers.Choice))
		for i, one in ipairs(SIZES) do
			all[i] = { id = tostring(one), label = tostring(one) .. " px", is_on = one == size }
			is_known = is_known or one == size
		end
		if not is_known then all[#all + 1] = { id = tostring(size), label = tostring(size) .. " px", is_on = true } end
		return { { label = "", is = "one", choices = all } }
	end, pick = function(picked)
		for _, one in ipairs(SIZES) do if tostring(one) == picked then size = one end end
		restyle("change size")
		changed()
	end } --: is(of_size, choosers.Chooser)

	return { tools = tools, resize = function(by)
		local at = 1
		for i, one in ipairs(SIZES) do if one <= size then at = i end end
		local new = SIZES[math.max(1, math.min(#SIZES, at + by))] or size
		if new == size then return end
		size = new
		restyle("change size")
		changed()
	end, over = function(w)
		noted:read("")
		units = w
		-- They also change without the tools, such as by undoing.
		local now = o.shapes()
		if now ~= latest then latest, version = now, version + 1 end
		return { draw = draws, version = version }
	end, choosers = function()
		noted:read("")
		-- All of them with each tool, so that no other button comes to lie under the pointer when the tool or the selection changes.
		return using and { of_stroke, of_fill, of_size } or {}
	end, out = function() return { is = "object", fields = { stroke = stroke, fill = fill, size = size } } end, is_drawing = function()
		noted:read("")
		return using ~= nil
	end, boxes = function()
		local x, y = o.origin()
		local out = {} --: is(out, List(planes.Area))
		for i, one in ipairs(o.shapes()) do
			local left, top, w, h = drawings.box(one, measure)
			out[i] = { x = left - x, y = top - y, w = w, h = h }
		end
		return out
	end }
end
--: is_function(M.new, { Options }, { Drawing })


return M
