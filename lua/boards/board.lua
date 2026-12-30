-- Things on a plane, and lines between them: a board, a canvas, a drawing. A value, as is each change of it, and all of both is plain data. docs/boards.md has the reasons.
--
--   Board: items: what is behind first. All lengths are pixels at the usual size; x goes to the right, y goes down, and both can be negative
--     holds: what this kind of board can have: the names of What; "turned"; "free ends": lines that don't hold on to something; "shape text", "frames", "groups", "links", "locked", "order"
--     background: the color behind everything, as the board says it; nil: nothing is said about it. No edit changes it yet
--       And of a Look: "color", "fill", "line_width", "opacity", "text_size", "dash", "align", "is_rounded"
--   Item: id: unique on its board. place: turned_radians: around its middle, clockwise. For a "line" and a "stroke" it's the box around the points
--   Look: nil: nothing is said about it. color: of lines and letters; fill: "red" or "#rrggbb", as it's said there. opacity: 0 to 1. text_size: height of the letters
--   Belongs: groups: the innermost first; what has the same one is moved together. frame: the "group" that it's in; where "frames" isn't in holds, what lies in the place of a group belongs to it
--     link: where a click on it leads
--   What, by `discriminator`:
--     "text": is_markdown: whether signs in it mean something. is_wrapped: its width stays, and lines are broken to fit. "shape": text: nil if there is none in it
--     "file": address: as the board has it; part: a heading or a paragraph in it, as those who keep the file call it. "address": a page of the web
--     "group": text: its name, or "". "picture": address: a data: URL, or nil if the board doesn't have it. crop: the part of it that is seen, of a picture with of_width and of_height pixels
--     "stroke": points: from the left upper corner of its place on. is_free: drawn by hand, so that it's smoothed
--     "line": points: the same; at least two. from, to: End: thing: the id of what it holds on to, so that it goes along with that; nil: nothing
--       is_aimed: it ends where the line to the middle of the thing crosses its edge. is_square: all its parts are level or upright
--     "unknown": something that is there, name: as those who made the board call it
--   File: a board as it's kept: content: what it was read from, or is to be written
--
--   Edit, by `discriminator`. Each only says what is the case afterwards; what else has to change with it, such as lines that go along, is up to boards.dependent_edits
--     "add": above: the id of the item right below it, "" for behind all, nil for in front of all. "remove"
--     "place", "what", "look", "belongs": another one for the item with this id. "order": puts it above another one, as for "add"
--   board.change(board, edits) -> Changed: board: after them. back: the edits that undo them. unfit: those that were left out, as what they are about isn't there (any more) or is there already
--   board.merged(edits) -> fewer edits that come to the same: only the last place, look and so on of each item
--   board.can_have(board, name) -> whether it's in holds
--   board.numbers(board) -> where each item is in `items`, by id
--   board.ends(from, to) -> two points: where a straight line between the middles of two places crosses their edges
local results = require("results")
local weak = require("web.weak_map")

local M = {}

--: RotatedRectangle = { x = Number, y = Number, width = Number, height = Number, turned_radians = Number }
--: Point = { x = Number, y = Number }
--: Dash = OneOf("dashed", "dotted")
--: Align = OneOf("left", "center", "right")
--: ItemStyle = { color = Optional(String), fill = Optional(String), line_width = Optional(Number), opacity = Optional(Number), text_size = Optional(Number), dash = Optional(Dash), align = Optional(Align), is_rounded = Boolean }
--: ItemMetadata = { groups = List(String), frame = Optional(String), link = Optional(results.Content(String)), is_locked = Boolean }
--: ShapeKind = OneOf("rectangle", "ellipse", "diamond")
--: Text = { discriminator = "text", text = results.Content(String), is_markdown = Boolean, is_wrapped = Boolean }
--: Shape = { discriminator = "shape", shape = ShapeKind, text = Optional(results.Content(String)) }
--: FileThere = { discriminator = "file", address = results.Content(String), subpath = Optional(results.Content(String)) }
--: Address = { discriminator = "address", address = results.Content(String) }
--: Group = { discriminator = "group", text = results.Content(String) }
--: Crop = { x = Number, y = Number, width = Number, height = Number, of_width = Number, of_height = Number }
--: Picture = { discriminator = "picture", address = Optional(results.Content(String)), crop = Optional(Crop), is_mirrored_across = Boolean, is_mirrored_down = Boolean }
--: Stroke = { discriminator = "stroke", relative_points = List(Point), is_free = Boolean }
--: LineEnd = { connected_item_id = Optional(String), has_arrow = Boolean, is_aimed = Boolean }
--: Line = { discriminator = "line", relative_points = List(Point), source_end = LineEnd, target_end = LineEnd, text = Optional(results.Content(String)), is_square = Boolean }
--: Unknown = { discriminator = "unknown", name = String }
--: ItemContent = OneOf(Text, Shape, FileThere, Address, Group, Picture, Stroke, Line, Unknown)
--: Item = { id = String, rectangle = RotatedRectangle, style = ItemStyle, metadata = ItemMetadata, content = ItemContent }
--: Add = { discriminator = "add", item = Item, above_item_id = Optional(String) }
--: Remove = { discriminator = "remove", id = String }
--: RectangleEdit = { discriminator = "place", id = String, rectangle = RotatedRectangle }
--: ContentEdit = { discriminator = "what", id = String, content = ItemContent }
--: StyleEdit = { discriminator = "look", id = String, style = ItemStyle }
--: MetadataEdit = { discriminator = "belongs", id = String, metadata = ItemMetadata }
--: OrderEdit = { discriminator = "order", id = String, above_item_id = Optional(String) }
--: Edit = OneOf(Add, Remove, RectangleEdit, ContentEdit, StyleEdit, MetadataEdit, OrderEdit)
--: Board = { items = List(Item), supported_features = List(String), background = Optional(String) }
--: Changed = { board = Board, inverse_edits = List(Edit), unfit = List(Edit) }
--: File = { format = String, content = results.Content(String), board = Board }

function M.get_line_endpoints(from, to)
	--: is(from, RotatedRectangle); is(to, RotatedRectangle)
	--: returns(Point, Point)
	local x, y, far_x, far_y = from.x + from.width / 2, from.y + from.height / 2, to.x + to.width / 2, to.y + to.height / 2
	local dx, dy = far_x - x, far_y - y
	local function out_of(place, sign)
		--: is(place, RotatedRectangle); is(sign, Number)
		--: returns(Point)
		local scale = 1
		if dx ~= 0 then scale = math.min(scale, place.width / 2 / math.abs(dx)) end
		if dy ~= 0 then scale = math.min(scale, place.height / 2 / math.abs(dy)) end
		return { x = place.x + place.width / 2 + sign * dx * scale, y = place.y + place.height / 2 + sign * dy * scale }
	end
	return out_of(from, 1), out_of(to, -1)
end

function M.supports_feature(board, name)
	--: is(board, Board); is(name, String)
	--: returns(Boolean)
	for _, one in ipairs(board.supported_features) do if one == name then return true end end
	return false
end

local known = weak.create() --: is(known, weak.WeakTable(Board, Map(String, Number)))
function M.numbers(board)
	--: is(board, Board)
	--: returns(Map(String, Number))
	local all = known.get(board)
	if not all then
		all = {}
		for i, one in ipairs(board.items) do all[one.id] = i end
		known.set(board, all)
	end
	return all
end

-- Only one part of an item is another one after any of these edits.
local function with(item, edit)
	--: is(item, Item); is(edit, OneOf(RectangleEdit, ContentEdit, StyleEdit, MetadataEdit))
	--: returns(Item, Edit)
	local new = { id = item.id, rectangle = item.rectangle, style = item.style, metadata = item.metadata, content = item.content } --: is(new, Item)
	if edit.discriminator == "place" then
		new.rectangle = edit.rectangle
		return new, { discriminator = "place", id = item.id, rectangle = item.rectangle }
	elseif edit.discriminator == "what" then
		new.content = edit.content
		return new, { discriminator = "what", id = item.id, content = item.content }
	elseif edit.discriminator == "look" then
		new.style = edit.style
		return new, { discriminator = "look", id = item.id, style = item.style }
	end
	new.metadata = edit.metadata
	return new, { discriminator = "belongs", id = item.id, metadata = item.metadata }
end

function M.change(board, edits)
	--: is(board, Board); is(edits, List(Edit))
	--: returns(Changed)
	-- What is above and below each, by id, where "" is behind and in front of all.
	local all, above, below, last = {}, {}, {}, ""
	--: is(all, Map(String, Item)); is(above, Map(String, String)); is(below, Map(String, String))
	for _, one in ipairs(board.items) do
		all[one.id], above[last], below[one.id], last = one, one.id, last, one.id
	end
	above[last], below[""] = "", last
	local function take_out(id)
		--: is(id, String)
		--: returns(String)
		local up, down = above[id] or "", below[id] or ""
		above[down], below[up] = up, down
		return down
	end
	local function put_in(id, down)
		--: is(id, String); is(down, Optional(String))
		--: returns()
		if not down or down ~= "" and not all[down] or down == id then down = below[""] or "" end
		local up = above[down] or ""
		above[down], below[id], above[id], below[up] = id, down, up, id
	end
	local undone, unfit = {}, {} --: is(undone, List(Edit)); is(unfit, List(Edit))
	for _, edit in ipairs(edits) do
		if edit.discriminator == "add" then
			local id = edit.item.id
			if id == "" or all[id] then unfit[#unfit + 1] = edit continue end
			put_in(id, edit.above_item_id)
			all[id] = edit.item
			undone[#undone + 1] = { discriminator = "remove", id = id }
			continue
		end
		local id = edit.id
		local item = all[id]
		if not item then unfit[#unfit + 1] = edit
		elseif edit.discriminator == "remove" then
			undone[#undone + 1] = { discriminator = "add", item = item, above_item_id = take_out(id) }
			all[id] = nil
		elseif edit.discriminator == "order" then
			undone[#undone + 1] = { discriminator = "order", id = id, above_item_id = take_out(id) }
			put_in(id, edit.above_item_id)
		else all[id], undone[#undone + 1] = with(item, edit) end
	end
	local items, back, id = {}, {}, above[""] or "" --: is(items, List(Item)); is(back, List(Edit))
	while id ~= "" do
		local one = all[id]
		if one then items[#items + 1] = one end
		id = above[id] or ""
	end
	for i = #undone, 1, -1 do
		local one = undone[i]
		if one then back[#back + 1] = one end
	end
	return { board = { items = items, supported_features = board.supported_features, background = board.background }, inverse_edits = back, unfit = unfit }
end

function M.merged(edits)
	--: is(edits, List(Edit))
	--: returns(List(Edit))
	local later, back, out = {}, {}, {} --: is(later, Set(String)); is(back, List(Edit)); is(out, List(Edit))
	for i = #edits, 1, -1 do
		local one = edits[i]
		if not one then break end
		if one.discriminator == "place" or one.discriminator == "what" or one.discriminator == "look" or one.discriminator == "belongs" then
			local key = one.discriminator .. " " .. one.id
			if later[key] then continue end
			later[key] = true
		else end
		back[#back + 1] = one
	end
	for i = #back, 1, -1 do
		local one = back[i]
		if one then out[#out + 1] = one end
	end
	return out
end

return M
