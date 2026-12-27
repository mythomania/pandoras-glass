-- Drawings of Excalidraw (https://docs.excalidraw.com/docs/codebase/json-schema and packages/element/src/types.ts in its sources), files called .excalidraw.
-- A text in a shape is an element of its own there; here it's the text of the shape, or of the line, and goes along with it.
-- How wide a text is depends on the font, which isn't looked at here: it's estimated, until Excalidraw measures it when somebody edits it.
-- Not known, and kept: how something is hatched, how rough it looks, the pressure of a pen, customData. Not read: drawings within Markdown, as the plugin for Obsidian keeps them.
--
--   excalidraw.reader(tools) -> a boards.board Reader
local boards = require("boards.board")
local changing = require("boards.changing")
local readers = require("boards.reader")
local hash = require("web.hash")
local json = require("web.json")
local json_items = require("boards.json_items")
local json_places = require("boards.json_places")
local schema = require("net.schema")

local M = {}

--: local Json = json.Json
--: local JsonPlace = json_places.Place
--: local Item = boards.Item
--: local Place = boards.Place
--: local Point = boards.Point
--: local Fields = schema.Fields
-- An element of the file. text: the one with the text in it.
--: Element = { number = Number, json = JsonPlace, item = Optional(Item), text = Optional(Element) }
--: Read = { root = JsonPlace, file = boards.File, elements = Map(String, Element) }

M.FORMAT = "excalidraw"

local FONT_PIXELS, LINE, WIDE = 20, 1.25, 0.55
local SHAPES = { rectangle = "rectangle", ellipse = "ellipse", diamond = "diamond", stickynote = "rectangle" } --: is(SHAPES, Map(String, boards.ShapeKind))
local DASHES = { dashed = "dashed", dotted = "dotted" } --: is(DASHES, Map(String, boards.Dash))
local ALIGNS = { left = "left", center = "center", right = "right" } --: is(ALIGNS, Map(String, boards.Align))
local HOLDS = { "text", "shape", "address", "group", "picture", "stroke", "line", "turned", "free ends", "shape text", "frames", "groups", "links", "locked", "order", "color", "fill", "line_width", "opacity", "text_size", "dash", "align", "is_rounded" } --: is(HOLDS, List(String))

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
local function is_true(place, name)
	--: is(place, JsonPlace); is(name, String)
	local own = place.fields[name]
	return own ~= nil and own.value == true
end
--: is_function(is_true, { JsonPlace, String }, { Boolean })
local function place_of(place)
	--: is(place, JsonPlace)
	return { x = number_in(place, "x"), y = number_in(place, "y"), width = number_in(place, "width"), height = number_in(place, "height"), turned_radians = number_in(place, "angle") }
end
--: is_function(place_of, { JsonPlace }, { Place })
local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })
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

-- The points of a line on the board, turned as the element is, since no line is turned here.
local function points_of(place)
	--: is(place, JsonPlace)
	local all, x, y, points = {}, number_in(place, "x"), number_in(place, "y"), place.fields.points --: is(all, List(Point))
	for _, one in ipairs(points and points.items or {}) do
		local first, second = one.items[1], one.items[2]
		all[#all + 1] = { x = x + (first and schema.number(first.value) or 0), y = y + (second and schema.number(second.value) or 0) }
	end
	return all
end
--: is_function(points_of, { JsonPlace }, { List(Point) })
local function turned(points, radians)
	--: is(points, List(Point)); is(radians, Number)
	if radians == 0 then return points end
	local around, all, c, s = changing.boxed(points), {}, math.cos(radians), math.sin(radians) --: is(all, List(Point))
	local middle_x, middle_y = around.x + around.width / 2, around.y + around.height / 2
	for i, one in ipairs(points) do
		local dx, dy = one.x - middle_x, one.y - middle_y
		all[i] = { x = middle_x + dx * c - dy * s, y = middle_y + dx * s + dy * c }
	end
	return all
end
--: is_function(turned, { List(Point), Number }, { List(Point) })

-- Reading ----------------------------------------------------------------------------------------------

local function look_of(place, text)
	--: is(place, JsonPlace); is(text, Optional(JsonPlace))
	local fill, lettered, opacity, round = text_in(place, "backgroundColor"), text or place, place.fields.opacity, place.fields.roundness
	return { color = text_in(place, "strokeColor"), fill = fill ~= "transparent" and fill or nil, line_width = place.fields.strokeWidth and number_in(place, "strokeWidth") or nil, opacity = opacity and number_in(place, "opacity") / 100 or nil,
		text_size = lettered.fields.fontSize and number_in(lettered, "fontSize") or nil, dash = DASHES[text_in(place, "strokeStyle") or ""], align = ALIGNS[text_in(lettered, "textAlign") or ""], is_rounded = round ~= nil and schema.fields(round.value) ~= nil }
end
--: is_function(look_of, { JsonPlace, Optional(JsonPlace) }, { boards.Look })

local function end_of(place, binding, arrow, there)
	--: is(place, JsonPlace); is(binding, String); is(arrow, String); is(there, Map(String, Element))
	local own = place.fields[binding]
	local id = own and text_in(own, "elementId")
	local thing = id and there[id] and id or nil
	local is_aimed = false
	if own and thing then
		local fixed = own.fields.fixedPoint
		local x, y = fixed and fixed.items[1], fixed and fixed.items[2]
		-- Excalidraw avoids exactly the middle, so as not to switch between two sides.
		if x and y then is_aimed = text_in(own, "mode") ~= "inside" and math.abs((schema.number(x.value) or 0) - 0.5) < 0.01 and math.abs((schema.number(y.value) or 0) - 0.5) < 0.01
		else is_aimed = own.fields.focus ~= nil and number_in(own, "focus") == 0 end
	end
	return { thing = thing, has_arrow = text_in(place, arrow) ~= nil, is_aimed = is_aimed }
end
--: is_function(end_of, { JsonPlace, String, String, Map(String, Element) }, { boards.End })

local function sign_in(place, number)
	--: is(place, JsonPlace); is(number, Number)
	local scale = place.fields.scale
	local own = scale and scale.items[number]
	return own ~= nil and (schema.number(own.value) or 1) < 0
end
--: is_function(sign_in, { JsonPlace, Number }, { Boolean })

local function item_of(id, own, there, files)
	--: is(id, String); is(own, Element); is(there, Map(String, Element)); is(files, Optional(JsonPlace))
	local place, kind = own.json, text_in(own.json, "type") or ""
	local text, at, shape = own.text, place_of(place), SHAPES[kind]
	local words, what = text and (text_in(text.json, "originalText") or text_in(text.json, "text")) or nil, nil --: is(what, Optional(boards.What))
	if shape then what = { is = "shape", shape = shape, text = words }
	elseif kind == "text" then what = { is = "text", text = text_in(place, "originalText") or text_in(place, "text") or "", is_markdown = false, is_wrapped = place.fields.autoResize ~= nil and not is_true(place, "autoResize") }
	elseif kind == "frame" or kind == "magicframe" then what = { is = "group", text = text_in(place, "name") or "" }
	elseif kind == "arrow" then
		local around, points = changing.boxed(turned(points_of(place), at.turned_radians))
		if #points == 0 then return nil end
		at = around
		what = { is = "line", points = points, from = end_of(place, "startBinding", "startArrowhead", there), to = end_of(place, "endBinding", "endArrowhead", there), text = words, is_square = is_true(place, "elbowed") }
	elseif kind == "line" or kind == "freedraw" then
		local radians, around, points = at.turned_radians, changing.boxed(points_of(place))
		around.turned_radians, at = radians, around
		what = { is = "stroke", points = points, is_free = kind == "freedraw" }
	elseif kind == "image" then
		local file, crop = text_in(place, "fileId"), place.fields.crop
		local content = files and file and files.fields[file]
		local cut = crop and schema.fields(crop.value) and { x = number_in(crop, "x"), y = number_in(crop, "y"), width = number_in(crop, "width"), height = number_in(crop, "height"), of_width = number_in(crop, "naturalWidth"), of_height = number_in(crop, "naturalHeight") } or nil --: is(cut, Optional(boards.Crop))
		what = { is = "picture", address = content and text_in(content, "dataURL"), crop = cut, is_mirrored_across = sign_in(place, 1), is_mirrored_down = sign_in(place, 2) }
	elseif kind == "embeddable" or kind == "iframe" then what = { is = "address", address = text_in(place, "link") or "" }
	else what = { is = "unknown", name = kind } end
	if not what then return nil end
	local groups, ids = {}, place.fields.groupIds --: is(groups, List(String))
	for _, one in ipairs(ids and ids.items or {}) do groups[#groups + 1] = schema.text(one.value) end
	local frame, is_address = text_in(place, "frameId"), what.is == "address"
	return { id = id, place = at, look = look_of(place, text and text.json), what = what, belongs = { groups = groups, frame = frame and there[frame] and frame or nil, link = not is_address and text_in(place, "link") or nil, is_locked = is_true(place, "locked") } }
end
--: is_function(item_of, { String, Element, Map(String, Element), Optional(JsonPlace) }, { Optional(Item) })

local function read_all(content)
	--: is(content, String)
	local root, why = json_places.read(content)
	if not root then return nil, why end
	local all = root.fields.elements
	if text_in(root, "type") ~= "excalidraw" or not all then return nil, "this isn't a drawing of Excalidraw" end
	local there, order, items = {}, {}, {} --: is(there, Map(String, Element)); is(order, List(String)); is(items, List(Item))
	for number, place in ipairs(all.items) do
		local id = text_in(place, "id") or ""
		if not schema.fields(place.value) or is_true(place, "isDeleted") or id == "" or there[id] then continue end
		there[id] = { number = number, json = place, item = nil, text = nil }
		order[#order + 1] = id
	end
	local inside = {} --: is(inside, Set(String))
	for _, id in ipairs(order) do
		local own = there[id]
		local around = own and text_in(own.json, "type") == "text" and there[text_in(own.json, "containerId") or ""]
		if own and around and not around.text then around.text, inside[id] = own, true end
	end
	for _, id in ipairs(order) do
		local own = there[id]
		if not own or inside[id] then continue end
		own.item = item_of(id, own, there, root.fields.files)
		if own.item then items[#items + 1] = own.item end
	end
	local board = { items = items, holds = HOLDS } --: is(board, boards.Board)
	return { root = root, file = { format = M.FORMAT, content = content, board = board }, elements = there }, nil
end
--: is_function(read_all, { String }, { Optional(Read), Optional(String) })

local function read(content)
	--: is(content, String)
	local all, why = read_all(content)
	return all and all.file, why
end
--: is_function(read, { String }, { Optional(boards.File), Optional(String) })

-- Writing ----------------------------------------------------------------------------------------------

-- Points as an element has them, with where it begins.
local function put_points(fields, points)
	--: is(fields, Fields); is(points, List(Point))
	local first, items = points[1] or { x = 0, y = 0 }, {} --: is(items, List(Json))
	for i, one in ipairs(points) do items[i] = list({ one.x - first.x, one.y - first.y }) end
	fields.x, fields.y, fields.points = first.x, first.y, list(items)
end
--: is_function(put_points, { Fields, List(Point) }, {})

-- What is there of an item in the fields of its element. Of `was` and of what it's now, only the difference is written, so nothing here has to be as Excalidraw would say it.
local function fields_of(item)
	--: is(item, Item)
	local place, look, belongs, what, groups = item.place, item.look, item.belongs, item.what, {} --: is(groups, List(Json))
	for i, one in ipairs(belongs.groups) do groups[i] = one end
	local fields = { x = place.x, y = place.y, width = place.width, height = place.height, angle = place.turned_radians, backgroundColor = look.fill or "transparent", strokeStyle = look.dash or "solid", groupIds = list(groups), frameId = belongs.frame or NOTHING,
		link = belongs.link or NOTHING, locked = belongs.is_locked, roundness = look.is_rounded and object({ type = what.is == "shape" and what.shape == "rectangle" and 3 or 2 }) or NOTHING } --: is(fields, Fields)
	if look.color then fields.strokeColor = look.color end
	if look.line_width then fields.strokeWidth = look.line_width end
	if look.opacity then fields.opacity = math.floor(look.opacity * 100 + 0.5) end
	if what.is == "text" then
		fields.text, fields.originalText, fields.autoResize, fields.fontSize, fields.textAlign = what.text, what.text, not what.is_wrapped, look.text_size or FONT_PIXELS, look.align or "left"
	elseif what.is == "group" then fields.name = what.text ~= "" and what.text or NOTHING
	elseif what.is == "address" then fields.link = what.address
	elseif what.is == "stroke" then put_points(fields, changing.points(item))
	elseif what.is == "line" then
		put_points(fields, changing.points(item))
		local function put_end(own, binding, arrow)
			--: is(own, boards.End); is(binding, String); is(arrow, String)
			-- The way that Excalidraw converts when it reads it, as it knows the font and so how large everything is.
			fields[binding] = own.thing and object({ elementId = own.thing, focus = 0, gap = 1 }) or NOTHING
			fields[arrow] = own.has_arrow and "arrow" or NOTHING
		end
		--: is_function(put_end, { boards.End, String, String }, {})
		put_end(what.from, "startBinding", "startArrowhead")
		put_end(what.to, "endBinding", "endArrowhead")
	elseif what.is == "picture" then
		local crop = what.crop
		fields.scale = list({ what.is_mirrored_across and -1 or 1, what.is_mirrored_down and -1 or 1 })
		fields.crop = crop and object({ x = crop.x, y = crop.y, width = crop.width, height = crop.height, naturalWidth = crop.of_width, naturalHeight = crop.of_height }) or NOTHING
	else return fields end
	return fields
end
--: is_function(fields_of, { Item }, { Fields })

local function words_of(item)
	--: is(item, Item)
	local what = item.what
	if what.is == "shape" or what.is == "line" then return what.text ~= "" and what.text or nil else return nil end
end
--: is_function(words_of, { Item }, { Optional(String) })

-- Where the text in it is, around what: the middle of a shape, or of a line along its points.
local function middle_of(item)
	--: is(item, Item)
	local points, place = item.what.is == "line" and changing.points(item) or {}, item.place
	local middle, before = points[math.floor(#points / 2) + 1], points[#points / 2]
	if not middle then return place.x + place.width / 2, place.y + place.height / 2 end
	if before then return (before.x + middle.x) / 2, (before.y + middle.y) / 2 end
	return middle.x, middle.y
end
--: is_function(middle_of, { Item }, { Number, Number })

local function type_of(item)
	--: is(item, Item)
	local what = item.what
	if what.is == "text" then return not what.is_markdown and "text" or nil elseif what.is == "shape" then return what.shape elseif what.is == "address" then return "embeddable" elseif what.is == "group" then return "frame"
	elseif what.is == "picture" then return "image" elseif what.is == "stroke" then return what.is_free and "freedraw" or "line" elseif what.is == "line" then return "arrow" else return nil end
end
--: is_function(type_of, { Item }, { Optional(String) })

function M.reader(tools)
	--: is(tools, readers.Tools)
	local function random_number()
		local a, b, c, d = tools.random(4):byte(1, 4)
		return ((a or 0) % 128) * 16777216 + (b or 0) * 65536 + (c or 0) * 256 + (d or 0)
	end
	--: is_function(random_number, {}, { Number })
	local function now_ms() return math.floor(tools.unix_time() * 1000) end
	--: is_function(now_ms, {}, { Number })

	local function element(id, kind, fields)
		--: is(id, String); is(kind, String); is(fields, Fields)
		local all = { id = id, type = kind, angle = 0, strokeColor = "#1e1e1e", backgroundColor = "transparent", fillStyle = "solid", strokeWidth = 2, strokeStyle = "solid", roughness = 1, opacity = 100,
			groupIds = list({}), frameId = NOTHING, roundness = NOTHING, seed = random_number(), version = 1, versionNonce = random_number(), isDeleted = false, boundElements = list({}), updated = now_ms(), link = NOTHING, locked = false } --: is(all, Fields)
		if kind == "text" then
			all.fontSize, all.fontFamily, all.textAlign, all.verticalAlign, all.containerId, all.lineHeight, all.autoResize = FONT_PIXELS, 5, "left", "top", NOTHING, LINE, true
		elseif kind == "arrow" or kind == "line" then
			all.lastCommittedPoint, all.startBinding, all.endBinding, all.startArrowhead, all.endArrowhead = NOTHING, NOTHING, NOTHING, NOTHING, NOTHING
		elseif kind == "freedraw" then all.pressures, all.simulatePressure = list({}), true
		elseif kind == "image" then all.status, all.scale = "saved", list({ 1, 1 }) end
		for name, value in pairs(fields) do all[name] = value end
		return all
	end
	--: is_function(element, { String, String, Fields }, { Fields })

	local function write(content, board)
		--: is(content, String); is(board, boards.Board)
		local was, why = read_all(content)
		if not was then return nil, why end
		local there, now, wanted, dropped, pictures, needs = was.elements, {}, {}, {}, {}, {}
		--: is(now, Set(String)); is(wanted, List(json_items.Wanted)); is(dropped, List(Number)); is(pictures, List({ id = String, address = String })); is(needs, Map(String, Map(String, String)))
		-- What each thing says that refers to it: lines and texts, by id. "": not any more.
		local function refer(thing, id, kind)
			--: is(thing, Optional(String)); is(id, String); is(kind, String)
			if not thing then return end
			local own = needs[thing] or {}
			needs[thing], own[id] = own, kind
		end
		--: is_function(refer, { Optional(String), String, String }, {})
		for _, item in ipairs(board.items) do now[item.id] = true end
		for id, own in pairs(there) do
			local item = own.item
			if not item or now[id] then continue end
			dropped[#dropped + 1] = own.number
			if own.text then dropped[#dropped + 1] = own.text.number end
			local line = item.what.is == "line" and item.what or nil
			if line then
				refer(line.from.thing, id, "")
				refer(line.to.thing, id, "")
			end
		end
		local function changed(fields)
			--: is(fields, Fields)
			-- By these Excalidraw knows which of two is the newer one.
			fields.versionNonce, fields.updated = random_number(), now_ms()
		end
		--: is_function(changed, { Fields }, {})
		local by_id = {} --: is(by_id, Map(String, json_items.Wanted))
		for _, item in ipairs(board.items) do
			local id, what, look = item.id, item.what, item.look
			local own, words = there[id], words_of(item)
			local before = own and own.item
			local fields = fields_of(item)
			local one = { number = own and own.number, set = fields, gone = {} } --: is(one, json_items.Wanted)
			local line, line_before = what.is == "line" and what or nil, before and before.what.is == "line" and before.what or nil
			if line_before and line then
				if line_before.from.thing ~= line.from.thing then refer(line_before.from.thing, id, "") end
				if line_before.to.thing ~= line.to.thing then refer(line_before.to.thing, id, "") end
			end
			if line then
				if line_before == nil or line_before.from.thing ~= line.from.thing then refer(line.from.thing, id, "arrow") end
				if line_before == nil or line_before.to.thing ~= line.to.thing then refer(line.to.thing, id, "arrow") end
			end
			local picture, picture_before = what.is == "picture" and what or nil, before and before.what.is == "picture" and before.what or nil
			local address = picture and picture.address
			if address and (not picture_before or picture_before.address ~= address) then
				local file = hash.hex(hash.sha256(address)):sub(1, 40)
				fields.fileId = file
				pictures[#pictures + 1] = { id = file, address = address }
			end
			if before and own then
				one.set, one.gone = json_items.different(fields_of(before), fields)
				if line and (one.set.points or one.set.x or one.set.y) and number_in(own.json, "angle") ~= 0 then one.set.angle = 0 end
				if one.set.height and text_in(own.json, "type") == "stickynote" then one.set.baseHeight = item.place.height end
			else
				local kind = type_of(item)
				if not kind then return nil, what.is == "text" and "a text has no Markdown there" or ("there is no %s on this kind of board"):format(what.is) end
				if #changing.points(item) == 1 then return nil, "a line needs two points" end
				one.set = element(id, kind, fields)
			end
			wanted[#wanted + 1], by_id[id] = one, one
			-- The text in it.
			local text = own and own.text
			local text_before = before and words_of(before)
			if text and not words then
				dropped[#dropped + 1] = text.number
				refer(id, text_in(text.json, "id") or "", "")
			elseif words then
				local size, x, y = look.text_size or FONT_PIXELS, middle_of(item)
				local set, width, height = {}, measured(words, size) --: is(set, Fields)
				if text and before and text_before then
					local has_grown = words ~= text_before or size ~= (before.look.text_size or FONT_PIXELS)
					if words ~= text_before then set.text, set.originalText = words, words end
					if size ~= (before.look.text_size or FONT_PIXELS) then set.fontSize = size end
					if look.align and look.align ~= before.look.align then set.textAlign = look.align end
					if before.place.turned_radians ~= item.place.turned_radians then set.angle = item.place.turned_radians end
					if look.color and look.color ~= before.look.color then set.strokeColor = look.color end
					local at, was_x, was_y = place_of(text.json), middle_of(before)
					local text_x, text_y = at.x + x - was_x, at.y + y - was_y
					if has_grown then
						if look.align ~= "left" then text_x = text_x + (at.width - width) * (look.align == "right" and 1 or 0.5) end
						text_y = text_y + (at.height - height) / 2
						set.width, set.height = width, height
					end
					if text_x ~= at.x then set.x = text_x end
					if text_y ~= at.y then set.y = text_y end
					wanted[#wanted + 1] = { number = text.number, set = set, gone = {} }
				else
					local text_id = hash.hex(tools.random(10))
					set = { x = x - width / 2, y = y - height / 2, width = width, height = height, text = words, originalText = words, fontSize = size, textAlign = look.align or "center", verticalAlign = "middle", containerId = id, angle = item.place.turned_radians,
						frameId = fields.frameId, groupIds = fields.groupIds }
					if look.color then set.strokeColor = look.color end
					wanted[#wanted + 1] = { number = nil, set = element(text_id, "text", set), gone = {} }
					refer(id, text_id, "text")
				end
			end
		end
		for thing, all in pairs(needs) do
			local one, own, kept, has = by_id[thing], there[thing], {}, {} --: is(kept, List(Json)); is(has, Set(String))
			if not one then continue end
			local bound = own and own.json.fields.boundElements
			for _, each in ipairs(bound and bound.items or {}) do
				local id = text_in(each, "id") or ""
				if all[id] ~= "" and not has[id] then kept[#kept + 1], has[id] = each.value, true end
			end
			local ids = {} --: is(ids, List(String))
			for id, kind in pairs(all) do if kind ~= "" and not has[id] then ids[#ids + 1] = id end end
			table.sort(ids)
			for _, id in ipairs(ids) do kept[#kept + 1] = object({ id = id, type = all[id] or "" }) end
			one.set.boundElements = list(kept)
		end
		for _, one in ipairs(wanted) do
			local own = one.number and was.root.fields.elements and was.root.fields.elements.items[one.number]
			if own and (next(one.set) or next(one.gone)) then
				one.set.version = number_in(own, "version") + 1
				changed(one.set)
			end
		end
		local text, root = content, was.root
		if #pictures > 0 then
			local changes, files = json_places.changes(text), was.root.fields.files
			local all = {} --: is(all, Fields)
			for _, one in ipairs(pictures) do
				local file = object({ mimeType = one.address:match("^data:([^;,]+)") or "image/png", id = one.id, dataURL = one.address, created = now_ms(), lastRetrieved = now_ms() })
				all[one.id] = file
				if files and not files.fields[one.id] then changes.set(files, one.id, file) end
			end
			if not files then changes.set(was.root, "files", object(all)) end
			text = changes.text()
			local again, problem = json_places.read(text)
			if not again then return nil, problem end
			root = again
		end
		local new, problem = json_items.write(text, root, "elements", wanted, dropped)
		if not new then return nil, problem end
		return { format = M.FORMAT, content = new, board = board }, nil
	end
	--: is_function(write, { String, boards.Board }, { Optional(boards.File), Optional(String) })
	return { format = M.FORMAT, read = read, write = write, new = function() return read('{\n  "type": "excalidraw",\n  "version": 2,\n  "source": "https://excalidraw.com",\n  "elements": [],\n  "appState": {},\n  "files": {}\n}\n') or error("it can be read") end }
end
--: is_function(M.reader, { readers.Tools }, { readers.Reader })

return M
