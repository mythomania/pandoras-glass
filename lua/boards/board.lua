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
--   What, by `is`:
--     "text": is_markdown: whether signs in it mean something. is_wrapped: its width stays, and lines are broken to fit. "shape": text: nil if there is none in it
--     "file": address: as the board has it; part: a heading or a paragraph in it, as those who keep the file call it. "address": a page of the web
--     "group": text: its name, or "". "picture": address: a data: URL, or nil if the board doesn't have it. crop: the part of it that is seen, of a picture with of_width and of_height pixels
--     "stroke": points: from the left upper corner of its place on. is_free: drawn by hand, so that it's smoothed
--     "line": points: the same; at least two. from, to: End: thing: the id of what it holds on to, so that it goes along with that; nil: nothing
--       is_aimed: it ends where the line to the middle of the thing crosses its edge. is_square: all its parts are level or upright
--     "unknown": something that is there, name: as those who made the board call it
--   File: a board as it's kept: content: what it was read from, or is to be written
--
--   Edit, by `is`. Each only says what is the case afterwards; what else has to change with it, such as lines that go along, is up to boards.changing
--     "add": above: the id of the item right below it, "" for behind all, nil for in front of all. "remove"
--     "place", "what", "look", "belongs": another one for the item with this id. "order": puts it above another one, as for "add"
--   board.change(board, edits) -> Changed: board: after them. back: the edits that undo them. unfit: those that were left out, as what they are about isn't there (any more) or is there already
--   board.merged(edits) -> fewer edits that come to the same: only the last place, look and so on of each item
--   board.can_have(board, name) -> whether it's in holds
--   board.numbers(board) -> where each item is in `items`, by id
--   board.ends(from, to) -> two points: where a straight line between the middles of two places crosses their edges
local results = require("results")
local weak = require("web.weak")

local M = {}

--: Place = { x = Number, y = Number, width = Number, height = Number, turned_radians = Number }
--: Point = { x = Number, y = Number }
--: Dash = OneOf("dashed", "dotted")
--: Align = OneOf("left", "center", "right")
--: Look = { color = Optional(String), fill = Optional(String), line_width = Optional(Number), opacity = Optional(Number), text_size = Optional(Number), dash = Optional(Dash), align = Optional(Align), is_rounded = Boolean }
--: Belongs = { groups = List(String), frame = Optional(String), link = Optional(results.Content(String)), is_locked = Boolean }
--: ShapeKind = OneOf("rectangle", "ellipse", "diamond")
--: Text = { is = "text", text = results.Content(String), is_markdown = Boolean, is_wrapped = Boolean }
--: Shape = { is = "shape", shape = ShapeKind, text = Optional(results.Content(String)) }
--: FileThere = { is = "file", address = results.Content(String), part = Optional(results.Content(String)) }
--: Address = { is = "address", address = results.Content(String) }
--: Group = { is = "group", text = results.Content(String) }
--: Crop = { x = Number, y = Number, width = Number, height = Number, of_width = Number, of_height = Number }
--: Picture = { is = "picture", address = Optional(results.Content(String)), crop = Optional(Crop), is_mirrored_across = Boolean, is_mirrored_down = Boolean }
--: Stroke = { is = "stroke", points = List(Point), is_free = Boolean }
--: End = { thing = Optional(String), has_arrow = Boolean, is_aimed = Boolean }
--: Line = { is = "line", points = List(Point), from = End, to = End, text = Optional(results.Content(String)), is_square = Boolean }
--: Unknown = { is = "unknown", name = String }
--: What = OneOf(Text, Shape, FileThere, Address, Group, Picture, Stroke, Line, Unknown)
--: Item = { id = String, place = Place, look = Look, belongs = Belongs, what = What }
--: Add = { is = "add", item = Item, above = Optional(String) }
--: Remove = { is = "remove", id = String }
--: NewPlace = { is = "place", id = String, place = Place }
--: NewWhat = { is = "what", id = String, what = What }
--: NewLook = { is = "look", id = String, look = Look }
--: NewBelongs = { is = "belongs", id = String, belongs = Belongs }
--: NewOrder = { is = "order", id = String, above = Optional(String) }
--: Edit = OneOf(Add, Remove, NewPlace, NewWhat, NewLook, NewBelongs, NewOrder)
--: Board = { items = List(Item), holds = List(String), background = Optional(String) }
--: Changed = { board = Board, back = List(Edit), unfit = List(Edit) }
--: File = { format = String, content = results.Content(String), board = Board }

function M.ends(from, to)
	--: is(from, Place); is(to, Place)
	local x, y, far_x, far_y = from.x + from.width / 2, from.y + from.height / 2, to.x + to.width / 2, to.y + to.height / 2
	local dx, dy = far_x - x, far_y - y
	local function out_of(place, sign)
		--: is(place, Place); is(sign, Number)
		local scale = 1
		if dx ~= 0 then scale = math.min(scale, place.width / 2 / math.abs(dx)) end
		if dy ~= 0 then scale = math.min(scale, place.height / 2 / math.abs(dy)) end
		return { x = place.x + place.width / 2 + sign * dx * scale, y = place.y + place.height / 2 + sign * dy * scale }
	end
	--: is_function(out_of, { Place, Number }, { Point })
	return out_of(from, 1), out_of(to, -1)
end
--: is_function(M.ends, { Place, Place }, { Point, Point })

function M.can_have(board, name)
	--: is(board, Board); is(name, String)
	for _, one in ipairs(board.holds) do if one == name then return true end end
	return false
end
--: is_function(M.can_have, { Board, String }, { Boolean })

local known = weak.create() --: is(known, weak.Weak(Board, Map(String, Number)))
function M.numbers(board)
	--: is(board, Board)
	local all = known.get(board)
	if not all then
		all = {}
		for i, one in ipairs(board.items) do all[one.id] = i end
		known.set(board, all)
	end
	return all
end
--: is_function(M.numbers, { Board }, { Map(String, Number) })

-- Only one part of an item is another one after any of these edits.
local function with(item, edit)
	--: is(item, Item); is(edit, OneOf(NewPlace, NewWhat, NewLook, NewBelongs))
	local new = { id = item.id, place = item.place, look = item.look, belongs = item.belongs, what = item.what } --: is(new, Item)
	if edit.is == "place" then
		new.place = edit.place
		return new, { is = "place", id = item.id, place = item.place }
	elseif edit.is == "what" then
		new.what = edit.what
		return new, { is = "what", id = item.id, what = item.what }
	elseif edit.is == "look" then
		new.look = edit.look
		return new, { is = "look", id = item.id, look = item.look }
	end
	new.belongs = edit.belongs
	return new, { is = "belongs", id = item.id, belongs = item.belongs }
end
--: is_function(with, { Item, OneOf(NewPlace, NewWhat, NewLook, NewBelongs) }, { Item, Edit })

function M.change(board, edits)
	--: is(board, Board); is(edits, List(Edit))
	-- What is above and below each, by id, where "" is behind and in front of all.
	local all, above, below, last = {}, {}, {}, ""
	--: is(all, Map(String, Item)); is(above, Map(String, String)); is(below, Map(String, String))
	for _, one in ipairs(board.items) do
		all[one.id], above[last], below[one.id], last = one, one.id, last, one.id
	end
	above[last], below[""] = "", last
	local function take_out(id)
		--: is(id, String)
		local up, down = above[id] or "", below[id] or ""
		above[down], below[up] = up, down
		return down
	end
	--: is_function(take_out, { String }, { String })
	local function put_in(id, down)
		--: is(id, String); is(down, Optional(String))
		if not down or down ~= "" and not all[down] or down == id then down = below[""] or "" end
		local up = above[down] or ""
		above[down], below[id], above[id], below[up] = id, down, up, id
	end
	--: is_function(put_in, { String, Optional(String) }, {})
	local undone, unfit = {}, {} --: is(undone, List(Edit)); is(unfit, List(Edit))
	for _, edit in ipairs(edits) do
		if edit.is == "add" then
			local id = edit.item.id
			if id == "" or all[id] then unfit[#unfit + 1] = edit continue end
			put_in(id, edit.above)
			all[id] = edit.item
			undone[#undone + 1] = { is = "remove", id = id }
			continue
		end
		local id = edit.id
		local item = all[id]
		if not item then unfit[#unfit + 1] = edit
		elseif edit.is == "remove" then
			undone[#undone + 1] = { is = "add", item = item, above = take_out(id) }
			all[id] = nil
		elseif edit.is == "order" then
			undone[#undone + 1] = { is = "order", id = id, above = take_out(id) }
			put_in(id, edit.above)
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
	return { board = { items = items, holds = board.holds, background = board.background }, back = back, unfit = unfit }
end
--: is_function(M.change, { Board, List(Edit) }, { Changed })

function M.merged(edits)
	--: is(edits, List(Edit))
	local later, back, out = {}, {}, {} --: is(later, Set(String)); is(back, List(Edit)); is(out, List(Edit))
	for i = #edits, 1, -1 do
		local one = edits[i]
		if not one then break end
		if one.is == "place" or one.is == "what" or one.is == "look" or one.is == "belongs" then
			local key = one.is .. " " .. one.id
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
--: is_function(M.merged, { List(Edit) }, { List(Edit) })

return M
