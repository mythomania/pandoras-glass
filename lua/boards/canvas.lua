-- JSON Canvas (https://jsoncanvas.org/spec/1.0), as Obsidian has it in files called .canvas. All lines are straight or bent by whoever shows them, so an end is only the middle of a side.
-- Not known: how the picture behind a group is laid. It stays.
--
--   canvas.reader(tools) -> a boards.board Reader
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
-- id: "": it has none, so nothing can hold on to it. There is one for each thing and each line.
--: Item = { id = String, json = Optional(JsonPlace), number = Number }

M.FORMAT = "canvas"

local COLORS = { "red", "orange", "yellow", "green", "cyan", "purple" }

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
local function color_in(place)
	--: is(place, JsonPlace)
	local own = text_in(place, "color")
	return own and (COLORS[tonumber(own) or 0] or own)
end
--: is_function(color_in, { JsonPlace }, { Optional(String) })
local function color_sent(color)
	--: is(color, String)
	for i, one in ipairs(COLORS) do if one == color then return tostring(i) end end
	return color
end
--: is_function(color_sent, { String }, { String })
local function whole(number) return math.floor(number + 0.5) end
--: is_function(whole, { Number }, { Number })

local function thing_of(place)
	--: is(place, JsonPlace)
	local own = { x = number_in(place, "x"), y = number_in(place, "y"), width = number_in(place, "width"), height = number_in(place, "height"), turned_radians = 0 } --: is(own, Place)
	local kind, color = text_in(place, "type") or "", color_in(place)
	if kind == "text" then return { is = "text", place = own, color = color, text = text_in(place, "text") or "", is_markdown = true }
	elseif kind == "file" then
		local part = text_in(place, "subpath")
		return { is = "file", place = own, color = color, address = text_in(place, "file") or "", part = part and part:gsub("^#", "") }
	elseif kind == "link" then return { is = "address", place = own, color = color, address = text_in(place, "url") or "" }
	elseif kind == "group" then return { is = "group", place = own, color = color, text = text_in(place, "label") or "" }
	else return { is = "unknown", place = own, color = color, what = kind } end
end
--: is_function(thing_of, { JsonPlace }, { Thing })

local function side_of(place, side, other)
	--: is(place, Place); is(side, Optional(String)); is(other, Place)
	if side == "top" then return { x = place.x + place.width / 2, y = place.y } elseif side == "bottom" then return { x = place.x + place.width / 2, y = place.y + place.height }
	elseif side == "left" then return { x = place.x, y = place.y + place.height / 2 } elseif side == "right" then return { x = place.x + place.width, y = place.y + place.height / 2 } end
	return (boards.ends(place, other))
end
--: is_function(side_of, { Place, Optional(String), Place }, { boards.Point })

function M.reader(tools)
	--: is(tools, readers.Tools)
	local function new_id() return hash.hex(tools.random(8)) end
	--: is_function(new_id, {}, { String })

	local function sent(thing, id)
		--: is(thing, Thing); is(id, String)
		local place = thing.place
		local fields = { id = id, x = whole(place.x), y = whole(place.y), width = whole(place.width), height = whole(place.height) }
		--: is(fields, schema.Fields)
		if place.turned_radians ~= 0 then return nil, "nothing is turned on this kind of board" end
		if thing.color then fields.color = color_sent(thing.color) end
		if thing.is == "text" then fields.type, fields.text = "text", thing.text
		elseif thing.is == "file" then
			fields.type, fields.file = "file", thing.address
			if thing.part then fields.subpath = "#" .. thing.part end
		elseif thing.is == "address" then fields.type, fields.url = "link", thing.address
		elseif thing.is == "group" then
			fields.type = "group"
			if thing.text ~= "" then fields.label = thing.text end
		else return nil, ("there is no %s on this kind of board"):format(thing.is) end
		local own = { is = "object", fields = fields } --: is(own, json.Table)
		return own, nil
	end
	--: is_function(sent, { Thing, String }, { Optional(Json), Optional(String) })

	-- The content after them.
	local function changed(content, root, things, lines, items, line_items, edits)
		--: is(content, String); is(root, JsonPlace); is(things, List(Thing)); is(lines, List(Line)); is(items, List(Item)); is(line_items, List(Item)); is(edits, List(boards.Edit))
		local changes, new_things, new_items = json_places.changes(content), {}, {}
		--: is(new_things, List(Thing)); is(new_items, List(Item))
		local more_nodes, more_edges, gone = {}, {}, {}
		--: is(more_nodes, List(Json)); is(more_edges, List(Json)); is(gone, Set(String))
		local nodes, edges = root.fields.nodes, root.fields.edges
		local function item_of(thing)
			--: is(thing, Thing)
			for i, one in ipairs(things) do if one == thing then return items[i] end end
			for i, one in ipairs(new_things) do if one == thing then return new_items[i] end end
			return nil
		end
		--: is_function(item_of, { Thing }, { Optional(Item) })
		local function line_item(line)
			--: is(line, Line)
			for i, one in ipairs(lines) do if one == line then return line_items[i] end end
			return nil
		end
		--: is_function(line_item, { Line }, { Optional(Item) })
		for _, edit in ipairs(edits) do
			if edit.is == "new thing" then
				local id = new_id()
				local own, why = sent(edit.thing, id)
				if not own then return nil, why end
				more_nodes[#more_nodes + 1], new_things[#new_things + 1], new_items[#new_items + 1] = own, edit.thing, { id = id, json = nil, number = 0 }
			elseif edit.is == "new line" then
				local from, to = item_of(edit.from), item_of(edit.to)
				if not from or not to or from.id == "" or to.id == "" or gone[from.id] or gone[to.id] then return nil, "a line needs two things of this board" end
				local fields = { id = new_id(), fromNode = from.id, toNode = to.id }
				--: is(fields, schema.Fields)
				if edit.text then fields.label = edit.text end
				local own = { is = "object", fields = fields } --: is(own, json.Table)
				more_edges[#more_edges + 1] = own
			elseif edit.is == "new text" then
				local thing, line = edit.thing, edit.line
				local item, name = thing and item_of(thing) or line and line_item(line), "label"
				local place = item and item.json
				if thing then
					if thing.is == "text" then name = "text" elseif thing.is == "group" then name = "label" else return nil, ("a %s has no text there"):format(thing.is) end
				end
				if not place then return nil, "this isn't on this board" end
				changes.set(place, name, edit.text)
			elseif edit.is == "new place" then
				local item = item_of(edit.thing)
				local place, now = item and item.json, edit.place
				if not place then return nil, "this isn't on this board" end
				if now.turned_radians ~= 0 then return nil, "nothing is turned on this kind of board" end
				for name, value in pairs({ x = now.x, y = now.y, width = now.width, height = now.height }) do
					--: is(value, Number)
					if number_in(place, name) ~= whole(value) then changes.set(place, name, whole(value)) end
				end
			else
				local thing, line = edit.thing, edit.line
				local item = thing and item_of(thing) or line and line_item(line)
				local list = nil
				--: is(list, Optional(JsonPlace))
				if thing then list = nodes else list = edges end
				if not item or not item.json or not list then return nil, "this isn't on this board" end
				changes.remove(list, item.number)
				if thing and edges then
					gone[item.id] = true
					for i, one in ipairs(lines) do
						local own = line_items[i]
						if own and (one.from.thing == thing or one.to.thing == thing) then changes.remove(edges, own.number) end
					end
				end
			end
		end
		for _, own in ipairs({ { list = nodes, name = "nodes", more = more_nodes }, { list = edges, name = "edges", more = more_edges } }) do
			local list = own.list
			if #own.more == 0 then continue end
			if list then for _, one in ipairs(own.more) do changes.add(list, one) end
			else
				local all = { is = "list", items = own.more } --: is(all, json.Table)
				changes.set(root, own.name, all)
			end
		end
		return changes.text(), nil
	end
	--: is_function(changed, { String, JsonPlace, List(Thing), List(Line), List(Item), List(Item), List(boards.Edit) }, { Optional(String), Optional(String) })

	local function read(content)
		--: is(content, String)
		local root, why = json_places.read(content)
		if not root then return nil, why end
		if not schema.fields(root.value) then return nil, "this isn't a canvas" end
		local things, lines, items, line_items, by_id = {}, {}, {}, {}, {}
		--: is(things, List(Thing)); is(lines, List(Line)); is(items, List(Item)); is(line_items, List(Item)); is(by_id, Map(String, Thing))
		for number, place in ipairs(root.fields.nodes and root.fields.nodes.items or {}) do
			if not schema.fields(place.value) then return nil, "a node isn't an object" end
			local thing, id = thing_of(place), text_in(place, "id") or ""
			things[#things + 1], items[#items + 1] = thing, { id = id, json = place, number = number }
			if id ~= "" then by_id[id] = thing end
		end
		for number, place in ipairs(root.fields.edges and root.fields.edges.items or {}) do
			local from, to = by_id[text_in(place, "fromNode") or ""], by_id[text_in(place, "toNode") or ""]
			-- One that leads nowhere is seen by nobody.
			if not from or not to then continue end
			local start, stop = side_of(from.place, text_in(place, "fromSide"), to.place), side_of(to.place, text_in(place, "toSide"), from.place)
			lines[#lines + 1], line_items[#line_items + 1] = { from = { thing = from, x = start.x, y = start.y, has_arrow = text_in(place, "fromEnd") == "arrow" }, to = { thing = to, x = stop.x, y = stop.y, has_arrow = text_in(place, "toEnd") ~= "none" }, text = text_in(place, "label"), color = color_in(place) }, { id = text_in(place, "id") or "", json = place, number = number }
		end
		local own = { format = M.FORMAT, content = content, things = things, lines = lines, change = function(edits, told)
			--: is(edits, List(boards.Edit)); is(told, results.Told(Board))
			local text, problem = changed(content, root, things, lines, items, line_items, edits)
			if text then
				local new, reason = read(text)
				if new then return results.later(tools, told, results.done(new)) end
				problem = reason
			end
			return results.later(tools, told, results.failed(problem or "it can't be read any more"))
		end } --: is(own, Board)
		return own, nil
	end
	--: is_function(read, { String }, { Optional(Board), Optional(String) })
	return { format = M.FORMAT, read = read, new = function() return read('{\n\t"nodes":[],\n\t"edges":[]\n}') or error("it can be read") end }
end
--: is_function(M.reader, { readers.Tools }, { readers.Reader })

return M
