-- Drawings of Excalidraw (https://docs.excalidraw.com/docs/codebase/json-schema), files called .excalidraw.
-- An arrow holds on to what it leads to, but says itself where it ends, so it's moved with that. A text in a shape is an element of its own there; here it's the text of the shape, or of the arrow.
-- How wide a text is depends on the font, which isn't looked at here: it's estimated, until Excalidraw measures it when somebody edits it.
-- Not known: how something is hatched, how thick or see-through it is, what is grouped without a frame, and links on things. All of it stays. Not read: drawings within Markdown, as the plugin for Obsidian keeps them.
--
--   excalidraw.reader(tools) -> a boards.board Reader
local boards = require("boards.board")
local readers = require("boards.reader")
local hash = require("web.hash")
local json = require("web.json")
local json_places = require("boards.json_places")
local results = require("results")
local schema = require("net.schema")

local M = {}

--: local Json = json.Json
--: local JsonPlace = json_places.Place
--: local Board = boards.Board
--: local Thing = boards.Thing
--: local Line = boards.Line
--: local Place = boards.Place
--: local Point = boards.Point
--: Bound = { id = String, kind = String }
--: Element = { id = String, json = JsonPlace, number = Number }

M.FORMAT = "excalidraw"

local FONT_PIXELS, LINE, WIDE = 20, 1.25, 0.55
local SHAPES = { rectangle = "rectangle", ellipse = "ellipse", diamond = "diamond" } --: is(SHAPES, Map(String, boards.ShapeKind))

local function text_in(place, name)
	--: is(place, JsonPlace); is(name, String)
	local own = place.fields[name]
	return own and schema.text(own.value)
end
--: is_function(text_in, { JsonPlace, String }, { Optional(String) })
local function number_in(place, name)
	--: is(place, JsonPlace); is(name, String)
	local own = place.fields[name]
	return own and schema.number(own.value) or 0
end
--: is_function(number_in, { JsonPlace, String }, { Number })
local function place_of(place)
	--: is(place, JsonPlace)
	return { x = number_in(place, "x"), y = number_in(place, "y"), width = number_in(place, "width"), height = number_in(place, "height"), turned_radians = number_in(place, "angle") }
end
--: is_function(place_of, { JsonPlace }, { Place })
local function points_of(place)
	--: is(place, JsonPlace)
	local all, x, y = {}, number_in(place, "x"), number_in(place, "y")
	--: is(all, List(Point))
	local points = place.fields.points
	for _, one in ipairs(points and points.items or {}) do
		local first, second = one.items[1], one.items[2]
		all[#all + 1] = { x = x + (first and schema.number(first.value) or 0), y = y + (second and schema.number(second.value) or 0) }
	end
	return all
end
--: is_function(points_of, { JsonPlace }, { List(Point) })
local function held_by(place, name)
	--: is(place, JsonPlace); is(name, String)
	local own = place.fields[name]
	return own and text_in(own, "elementId")
end
--: is_function(held_by, { JsonPlace, String }, { Optional(String) })
local function object(fields)
	--: is(fields, schema.Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { schema.Fields }, { Json })
local function list(items)
	--: is(items, List(Json))
	return { is = "list", items = items }
end
--: is_function(list, { List(Json) }, { Json })
local NOTHING = { is = "null" } --: is(NOTHING, Json)

-- How much room a text takes.
local function measured(text, font_pixels)
	--: is(text, String); is(font_pixels, Number)
	local longest, count = 0, 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local _, letters = line:gsub("[^\128-\191]", "")
		longest, count = math.max(longest, letters), count + 1
	end
	return longest * font_pixels * WIDE, count * font_pixels * LINE
end
--: is_function(measured, { String, Number }, { Number, Number })

-- Points as an element has them, with what else depends on them.
local function line_fields(points)
	--: is(points, List(Point))
	local first, items = points[1] or { x = 0, y = 0 }, {}
	--: is(items, List(Json))
	local left, right, top, bottom = first.x, first.x, first.y, first.y
	for i, one in ipairs(points) do
		items[i] = list({ one.x - first.x, one.y - first.y })
		left, right, top, bottom = math.min(left, one.x), math.max(right, one.x), math.min(top, one.y), math.max(bottom, one.y)
	end
	return { x = first.x, y = first.y, width = right - left, height = bottom - top, points = list(items) }
end
--: is_function(line_fields, { List(Point) }, { schema.Fields })

function M.reader(tools)
	--: is(tools, readers.Tools)
	local function random_number()
		local a, b, c, d = tools.random(4):byte(1, 4)
		return ((a or 0) % 128) * 16777216 + (b or 0) * 65536 + (c or 0) * 256 + (d or 0)
	end
	--: is_function(random_number, {}, { Number })
	local function now_ms() return math.floor(tools.unix_time() * 1000) end
	--: is_function(now_ms, {}, { Number })

	local function element(kind, fields)
		--: is(kind, String); is(fields, schema.Fields)
		local all = { id = hash.hex(tools.random(10)), type = kind, angle = 0, strokeColor = "#1e1e1e", backgroundColor = "transparent", fillStyle = "solid", strokeWidth = 2, strokeStyle = "solid", roughness = 1, opacity = 100,
			groupIds = list({}), frameId = NOTHING, roundness = NOTHING, seed = random_number(), version = 1, versionNonce = random_number(), isDeleted = false, boundElements = list({}), updated = now_ms(), link = NOTHING, locked = false }
		--: is(all, schema.Fields)
		for name, value in pairs(fields) do all[name] = value end
		return all
	end
	--: is_function(element, { String, schema.Fields }, { schema.Fields })
	-- container: what the text is in, with the middle of that.
	local function text_element(text, x, y, container, color)
		--: is(text, String); is(x, Number); is(y, Number); is(container, Optional(String)); is(color, Optional(String))
		local width, height = measured(text, FONT_PIXELS)
		if container then x, y = x - width / 2, y - height / 2 end
		local own = element("text", { x = x, y = y, width = width, height = height, text = text, originalText = text, fontSize = FONT_PIXELS, fontFamily = 1, textAlign = container and "center" or "left", verticalAlign = container and "middle" or "top", containerId = container or NOTHING, lineHeight = LINE, autoResize = true })
		if color then own.strokeColor = color end
		return own
	end
	--: is_function(text_element, { String, Number, Number, Optional(String), Optional(String) }, { schema.Fields })

	-- What an element is by now: nil if it goes.
	local function changed(root, things, items, lines, line_items, edits)
		--: is(root, JsonPlace); is(things, List(Thing)); is(items, List(Element)); is(lines, List(Line)); is(line_items, List(Element)); is(edits, List(boards.Edit))
		local elements = root.fields.elements
		if not elements then return nil, "there are no elements" end
		--: One = { json = Optional(JsonPlace), number = Number, set = schema.Fields, is_gone = Boolean, place = Place, id = String }
		local all, new_things = {}, {}
		--: is(all, Map(String, One)); is(new_things, List({ thing = Thing, id = String }))
		local order = {}
		--: is(order, List(One))
		for number, place in ipairs(elements.items) do
			local own = { json = place, number = number, set = {}, is_gone = false, place = place_of(place), id = text_in(place, "id") or "" } --: is(own, One)
			order[#order + 1], all[own.id] = own, own
		end
		local function add(fields)
			--: is(fields, schema.Fields)
			local id = schema.text(fields.id) or ""
			local own = { json = nil, number = 0, set = fields, is_gone = false, place = { x = schema.number(fields.x) or 0, y = schema.number(fields.y) or 0, width = schema.number(fields.width) or 0, height = schema.number(fields.height) or 0, turned_radians = 0 }, id = id } --: is(own, One)
			order[#order + 1], all[id] = own, own
			return id
		end
		--: is_function(add, { schema.Fields }, { String })
		local function id_of(thing)
			--: is(thing, Thing)
			for i, one in ipairs(things) do if one == thing then return (items[i] or { id = nil }).id end end
			for _, one in ipairs(new_things) do if one.thing == thing then return one.id end end
			return nil
		end
		--: is_function(id_of, { Thing }, { Optional(String) })
		local function field(one, name)
			--: is(one, One); is(name, String)
			local own = one.set[name]
			if own ~= nil then return own end
			local there = one.json and one.json.fields[name]
			return there and there.value
		end
		--: is_function(field, { One, String }, { Optional(Json) })
		local function bound(one)
			--: is(one, One)
			local ids = {}
			--: is(ids, List(Bound))
			for _, each in ipairs(schema.items(field(one, "boundElements")) or {}) do
				local own = schema.fields(each)
				if own then ids[#ids + 1] = { id = schema.text(own.id) or "", kind = schema.text(own.type) or "" } end
			end
			return ids
		end
		--: is_function(bound, { One }, { List(Bound) })
		local function bind(one, id, kind)
			--: is(one, One); is(id, String); is(kind, Optional(String))
			local kept = {}
			--: is(kept, List(Json))
			for _, each in ipairs(bound(one)) do if each.id ~= id then kept[#kept + 1] = object({ id = each.id, type = each.kind }) end end
			if kind then kept[#kept + 1] = object({ id = id, type = kind }) end
			one.set.boundElements = list(kept)
		end
		--: is_function(bind, { One, String, Optional(String) }, {})
		local function leads_to(one, name)
			--: is(one, One); is(name, String)
			local own = schema.fields(field(one, name))
			return own and schema.text(own.elementId)
		end
		--: is_function(leads_to, { One, String }, { Optional(String) })
		local function points(one)
			--: is(one, One)
			local out, x, y = {}, schema.number(field(one, "x")) or 0, schema.number(field(one, "y")) or 0
			--: is(out, List(Point))
			for _, each in ipairs(schema.items(field(one, "points")) or {}) do
				local own = schema.items(each) or {}
				out[#out + 1] = { x = x + (schema.number(own[1]) or 0), y = y + (schema.number(own[2]) or 0) }
			end
			return out
		end
		--: is_function(points, { One }, { List(Point) })
		local function text_of(one)
			--: is(one, One)
			for _, each in ipairs(bound(one)) do
				local own = each.kind == "text" and all[each.id]
				if own and not own.is_gone then return own end
			end
			return nil
		end
		--: is_function(text_of, { One }, { Optional(One) })
		local function middle_of(one)
			--: is(one, One)
			local own = points(one)
			local first, last = own[1], own[#own]
			if first and last then
				local middle = own[math.floor(#own / 2) + 1] or first
				if #own % 2 == 1 then return middle.x, middle.y end
				local before = own[#own / 2] or first
				return (before.x + middle.x) / 2, (before.y + middle.y) / 2
			end
			return one.place.x + one.place.width / 2, one.place.y + one.place.height / 2
		end
		--: is_function(middle_of, { One }, { Number, Number })
		local function put_text(one, text)
			--: is(one, One); is(text, String)
			local own = text_of(one)
			local x, y = middle_of(one)
			if text == "" then
				if own then own.is_gone = true bind(one, own.id, nil) end
				return
			end
			if not own then return bind(one, add(text_element(text, x, y, one.id, nil)), "text") end
			local width, height = measured(text, schema.number(field(own, "fontSize")) or FONT_PIXELS)
			for name, value in pairs({ text = text, originalText = text, x = x - width / 2, y = y - height / 2, width = width, height = height }) do own.set[name] = value end
		end
		--: is_function(put_text, { One, String }, {})
		-- All arrows that hold on to it: name is where.
		local function each_arrow(id, hear)
			--: is(id, String); is(hear, Function({ One, String }, {}))
			for i = 1, #order do
				local one = order[i]
				if not one or one.is_gone then continue end
				for _, name in ipairs({ "startBinding", "endBinding" }) do if leads_to(one, name) == id then hear(one, name) end end
			end
		end
		--: is_function(each_arrow, { String, Function({ One, String }, {}) }, {})
		local function set_points(one, new)
			--: is(one, One); is(new, List(Point))
			for name, value in pairs(line_fields(new)) do one.set[name] = value end
			local own = text_of(one)
			if not own then return end
			local x, y = middle_of(one)
			own.set.x, own.set.y = x - (schema.number(field(own, "width")) or 0) / 2, y - (schema.number(field(own, "height")) or 0) / 2
		end
		--: is_function(set_points, { One, List(Point) }, {})
		local function drop(one)
			--: is(one, One)
			one.is_gone = true
			local text = text_of(one)
			if text then text.is_gone = true end
			for _, name in ipairs({ "startBinding", "endBinding" }) do
				local other = all[leads_to(one, name) or ""]
				if other and not other.is_gone then bind(other, one.id, nil) end
			end
		end
		--: is_function(drop, { One }, {})

		for _, edit in ipairs(edits) do
			if edit.is == "new thing" then
				local thing = edit.thing
				local at = thing.place
				local fields = { x = at.x, y = at.y, width = at.width, height = at.height, angle = at.turned_radians }
				--: is(fields, schema.Fields)
				if thing.color then fields.strokeColor = thing.color end
				local id = ""
				if thing.is == "text" then
					if thing.is_markdown then return nil, "a text has no Markdown there" end
					local own = text_element(thing.text, at.x, at.y, nil, thing.color)
					own.angle = at.turned_radians
					id = add(own)
				elseif thing.is == "shape" then
					id = add(element(thing.shape, fields))
					local own = all[id]
					if own and thing.text then put_text(own, thing.text) end
				elseif thing.is == "group" then
					fields.name = thing.text ~= "" and thing.text or NOTHING
					id = add(element("frame", fields))
				elseif thing.is == "stroke" then
					if #thing.points < 2 then return nil, "a stroke needs two points" end
					for name, value in pairs(line_fields(thing.points)) do fields[name] = value end
					for _, name in ipairs({ "startBinding", "endBinding", "startArrowhead", "endArrowhead", "lastCommittedPoint" }) do fields[name] = NOTHING end
					id = add(element("line", fields))
				elseif thing.is == "address" then
					fields.link = thing.address
					id = add(element("embeddable", fields))
				else return nil, ("no %s can be put on this kind of board here"):format(thing.is) end
				new_things[#new_things + 1] = { thing = thing, id = id }
			elseif edit.is == "new line" then
				local from, to = all[id_of(edit.from) or ""], all[id_of(edit.to) or ""]
				if not from or not to or from.is_gone or to.is_gone or from == to then return nil, "a line needs two things of this board" end
				local start, stop = boards.ends(from.place, to.place)
				local fields = line_fields({ start, stop })
				fields.startBinding, fields.endBinding = object({ elementId = from.id, focus = 0, gap = 1 }), object({ elementId = to.id, focus = 0, gap = 1 })
				fields.startArrowhead, fields.endArrowhead, fields.lastCommittedPoint = NOTHING, "arrow", NOTHING
				local id = add(element("arrow", fields))
				bind(from, id, "arrow")
				bind(to, id, "arrow")
				local own = all[id]
				if own and edit.text then put_text(own, edit.text) end
			elseif edit.is == "new place" then
				local thing, now = edit.thing, edit.place
				local one = all[id_of(thing) or ""]
				if not one or one.is_gone then return nil, "this isn't on this board" end
				local was = one.place
				local is_sized = now.width ~= was.width or now.height ~= was.height
				if is_sized and (thing.is == "text" or thing.is == "stroke" or thing.is == "unknown") then return nil, ("the size of a %s can't be changed here"):format(thing.is) end
				local x, y = schema.number(field(one, "x")) or 0, schema.number(field(one, "y")) or 0
				for name, value in pairs({ x = x + now.x - was.x, y = y + now.y - was.y, width = now.width, height = now.height, angle = now.turned_radians }) do
					--: is(value, Number)
					if schema.number(field(one, name)) ~= value then one.set[name] = value end
				end
				one.place = now
				local dx, dy = now.x + now.width / 2 - was.x - was.width / 2, now.y + now.height / 2 - was.y - was.height / 2
				local text = text_of(one)
				if text then text.set.x, text.set.y = (schema.number(field(text, "x")) or 0) + dx, (schema.number(field(text, "y")) or 0) + dy end
				each_arrow(one.id, function(arrow, name)
					local own = points(arrow)
					local last = own[name == "startBinding" and 1 or #own]
					if last then last.x, last.y = last.x + dx, last.y + dy end
					set_points(arrow, own)
				end)
			else
				local thing, line = edit.thing, edit.line
				local one = thing and all[id_of(thing) or ""]
				if line then for i, each in ipairs(lines) do if each == line then one = all[(line_items[i] or { id = "" }).id] end end end
				if not one or one.is_gone then return nil, "this isn't on this board" end
				if edit.is == "new text" then
					if line or thing and thing.is == "shape" then put_text(one, edit.text)
					elseif thing and thing.is == "group" then one.set.name = edit.text
					elseif thing and thing.is == "text" then
						local width, height = measured(edit.text, schema.number(field(one, "fontSize")) or FONT_PIXELS)
						one.set.text, one.set.originalText, one.set.width, one.set.height = edit.text, edit.text, width, height
					else return nil, "it has no text there" end
				else
					drop(one)
					if thing then
						each_arrow(one.id, function(arrow) drop(arrow) end)
						-- What was in a frame stays, in none.
						for _, own in ipairs(order) do if not own.is_gone and schema.text(field(own, "frameId")) == one.id then own.set.frameId = NOTHING end end
					end
				end
			end
		end
		return order, nil
	end
	--: is_function(changed, { JsonPlace, List(Thing), List(Element), List(Line), List(Element), List(boards.Edit) }, { Optional(List(One)), Optional(String) })

	local function written(content, root, order)
		--: is(content, String); is(root, JsonPlace); is(order, List(One))
		local changes, elements = json_places.changes(content), root.fields.elements
		if not elements then return content end
		for _, one in ipairs(order) do
			local there = one.json
			if one.is_gone then
				if there then changes.remove(elements, one.number) end
			elseif not there then changes.add(elements, object(one.set))
			elseif next(one.set) ~= nil then
				for name, value in pairs(one.set) do changes.set(there, name, value) end
				-- By these Excalidraw knows which of two is the newer one.
				changes.set(there, "version", number_in(there, "version") + 1)
				changes.set(there, "versionNonce", random_number())
				changes.set(there, "updated", now_ms())
			end
		end
		return changes.text()
	end
	--: is_function(written, { String, JsonPlace, List(One) }, { String })

	local function read(content)
		--: is(content, String)
		local root, why = json_places.read(content)
		if not root then return nil, why end
		local elements = root.fields.elements
		if text_in(root, "type") ~= "excalidraw" or not elements then return nil, "this isn't a drawing of Excalidraw" end
		local things, items, lines, line_items = {}, {}, {}, {}
		--: is(things, List(Thing)); is(items, List(Element)); is(lines, List(Line)); is(line_items, List(Element))
		local there, texts, by_id = {}, {}, {}
		--: is(there, Map(String, JsonPlace)); is(texts, Map(String, String)); is(by_id, Map(String, Thing))
		for _, place in ipairs(elements.items) do
			local deleted = place.fields.isDeleted
			if not schema.fields(place.value) or deleted and deleted.value == true then continue end
			there[text_in(place, "id") or ""] = place
		end
		for _, place in ipairs(elements.items) do
			local container = text_in(place, "containerId")
			if container and there[container] and there[text_in(place, "id") or ""] == place then texts[container] = text_in(place, "originalText") or text_in(place, "text") or "" end
		end
		for number, place in ipairs(elements.items) do
			local id, kind = text_in(place, "id") or "", text_in(place, "type") or ""
			local container = text_in(place, "containerId")
			if there[id] ~= place or kind == "arrow" or kind == "text" and container and there[container] then continue end
			local at, color, shape, thing = place_of(place), text_in(place, "strokeColor"), SHAPES[kind], nil
			--: is(thing, Optional(Thing))
			if shape then thing = { is = "shape", place = at, color = color, shape = shape, text = texts[id] }
			elseif kind == "text" then thing = { is = "text", place = at, color = color, text = text_in(place, "originalText") or text_in(place, "text") or "", is_markdown = false }
			elseif kind == "frame" then thing = { is = "group", place = at, color = color, text = text_in(place, "name") or "" }
			elseif kind == "line" or kind == "freedraw" then
				local points = points_of(place)
				for _, one in ipairs(points) do at.x, at.y = math.min(at.x, one.x), math.min(at.y, one.y) end
				thing = { is = "stroke", place = at, color = color, points = points }
			elseif kind == "image" then
				local files, file = root.fields.files, text_in(place, "fileId")
				local own = files and file and files.fields[file]
				thing = { is = "picture", place = at, color = nil, address = own and text_in(own, "dataURL") }
			elseif kind == "embeddable" or kind == "iframe" then thing = { is = "address", place = at, color = color, address = text_in(place, "link") or "" }
			else thing = { is = "unknown", place = at, color = color, what = kind } end
			things[#things + 1], items[#items + 1], by_id[id] = thing, { id = id, json = place, number = number }, thing
		end
		for number, place in ipairs(elements.items) do
			local id = text_in(place, "id") or ""
			if text_in(place, "type") ~= "arrow" or there[id] ~= place then continue end
			local points = points_of(place)
			local first, last = points[1], points[#points]
			if not first or not last then continue end
			lines[#lines + 1] = { from = { thing = by_id[held_by(place, "startBinding") or ""], x = first.x, y = first.y, has_arrow = text_in(place, "startArrowhead") ~= nil }, to = { thing = by_id[held_by(place, "endBinding") or ""], x = last.x, y = last.y, has_arrow = text_in(place, "endArrowhead") ~= nil }, text = texts[id], color = text_in(place, "strokeColor") }
			line_items[#line_items + 1] = { id = id, json = place, number = number }
		end
		local own = { format = M.FORMAT, content = content, things = things, lines = lines, change = function(edits, told)
			--: is(edits, List(boards.Edit)); is(told, results.Told(Board))
			local order, problem = changed(root, things, items, lines, line_items, edits)
			if order then
				local new, reason = read(written(content, root, order))
				if new then return results.later(tools, told, results.done(new)) end
				problem = reason
			end
			return results.later(tools, told, results.failed(problem or "it can't be read any more"))
		end } --: is(own, Board)
		return own, nil
	end
	--: is_function(read, { String }, { Optional(Board), Optional(String) })
	return { format = M.FORMAT, read = read, new = function() return read('{\n  "type": "excalidraw",\n  "version": 2,\n  "source": "https://excalidraw.com",\n  "elements": [],\n  "appState": {},\n  "files": {}\n}\n') or error("it can be read") end }
end
--: is_function(M.reader, { readers.Tools }, { readers.Reader })

return M
