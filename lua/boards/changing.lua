-- What else changes on a board (boards.board) when something does, as edits: lines go along with what they hold on to, and what is in a frame with that. The same for every kind of board.
--
--   changing.moved(board, places) -> edits. places: the new ones of some items, by id. A stroke, a line and the letters of a text grow with their place. A line that is moved without what it holds on to lets go of that
--   changing.removed(board, ids) -> edits: also the lines that hold on to them, unless the board can have lines without. What is in a frame stays
--   changing.with_inside(board, ids) -> ids: also what is in those that are a "group", and in the ones in these
--   changing.copies(board, ids, new_id, dx, dy) -> edits that add copies of these, so far away, and the ids of those. Lines hold on to the copies, if what they hold on to is copied too. Not of what is "unknown", as nobody here could write it
--   changing.frame_at(board, place, places) -> the id of the frame that the middle of this place is in, or nil. places: where some are now, by id; nil: all are where the board says
--   changing.reshaped(item, points, from, to) -> edits: a line with these points and ends, or a stroke. points: on the board, not from its place on
--   changing.line(id, from, to, look, text) -> an Item: a line with an arrow from one item to another
--   changing.boxed(points) -> the Place around them, and the points from its left upper corner on. changing.points(item) -> those of a line or a stroke, on the board
--   changing.middle(item) -> where the text in it is, around what: the middle of a shape, or of a line along its points
local boards = require("boards.board")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
--: local Place = boards.Place
--: local Point = boards.Point
--: local Edit = boards.Edit
--: local Line = boards.Line

local abs, cos, max, min, sin = math.abs, math.cos, math.max, math.min, math.sin

function M.boxed(points)
	--: is(points, List(Point))
	local first, out = points[1] or { x = 0, y = 0 }, {} --: is(out, List(Point))
	local left, right, top, bottom = first.x, first.x, first.y, first.y
	for _, one in ipairs(points) do left, right, top, bottom = min(left, one.x), max(right, one.x), min(top, one.y), max(bottom, one.y) end
	for i, one in ipairs(points) do out[i] = { x = one.x - left, y = one.y - top } end
	return { x = left, y = top, width = right - left, height = bottom - top, turned_radians = 0 }, out
end
--: is_function(M.boxed, { List(Point) }, { Place, List(Point) })

function M.points(item)
	--: is(item, Item)
	local what, place, out = item.what, item.place, {} --: is(out, List(Point))
	for i, one in ipairs((what.is == "line" or what.is == "stroke") and what.points or {}) do out[i] = { x = place.x + one.x, y = place.y + one.y } end
	return out
end
--: is_function(M.points, { Item }, { List(Point) })

function M.middle(item)
	--: is(item, Item)
	local points, place = item.what.is == "line" and M.points(item) or {}, item.place
	local half = math.floor(#points / 2)
	local middle, before = points[half + 1], #points % 2 == 0 and points[half] or nil
	if not middle then return place.x + place.width / 2, place.y + place.height / 2 end
	if before then return (before.x + middle.x) / 2, (before.y + middle.y) / 2 end
	return middle.x, middle.y
end
--: is_function(M.middle, { Item }, { Number, Number })

local function turned(x, y, place, radians)
	--: is(x, Number); is(y, Number); is(place, Place); is(radians, Number)
	if radians == 0 then return x, y end
	local middle_x, middle_y, c, s = place.x + place.width / 2, place.y + place.height / 2, cos(radians), sin(radians)
	local dx, dy = x - middle_x, y - middle_y
	return middle_x + dx * c - dy * s, middle_y + dx * s + dy * c
end
--: is_function(turned, { Number, Number, Place, Number }, { Number, Number })

-- Where a point goes that belongs to something that gets another place.
local function carried(point, from, to)
	--: is(point, Point); is(from, Place); is(to, Place)
	local x, y = turned(point.x, point.y, from, -from.turned_radians)
	local across, down = from.width > 0 and to.width / from.width or 1, from.height > 0 and to.height / from.height or 1
	x, y = turned(to.x + (x - from.x) * across, to.y + (y - from.y) * down, to, to.turned_radians)
	return { x = x, y = y }
end
--: is_function(carried, { Point, Place, Place }, { Point })

-- The points of a line after its ends have moved, so that what was level or upright still is. before: as they were.
local function square(points, before)
	--: is(points, List(Point)); is(before, List(Point))
	local count = #points
	local function follow(at, by)
		--: is(at, Number); is(by, Number)
		local one, was, other, other_was = points[at], before[at], points[at + by], before[at + by]
		if not one or not was or not other or not other_was then return end
		if abs(was.y - other_was.y) <= abs(was.x - other_was.x) then other.y = one.y else other.x = one.x end
	end
	--: is_function(follow, { Number, Number }, {})
	if count > 2 then
		follow(1, 1)
		follow(count, -1)
	end
end
--: is_function(square, { List(Point), List(Point) }, {})

local function end_of(one, thing)
	--: is(one, boards.End); is(thing, Optional(String))
	return { thing = thing, has_arrow = one.has_arrow, is_aimed = thing ~= nil and one.is_aimed }
end
--: is_function(end_of, { boards.End, Optional(String) }, { boards.End })

function M.reshaped(item, points, from, to)
	--: is(item, Item); is(points, List(Point)); is(from, Optional(boards.End)); is(to, Optional(boards.End))
	local what, place, own = item.what, M.boxed(points)
	local new = nil --: is(new, Optional(boards.What))
	if what.is == "line" then new = { is = "line", points = own, from = from or what.from, to = to or what.to, text = what.text, is_square = what.is_square }
	elseif what.is == "stroke" then
		place.turned_radians = item.place.turned_radians
		new = { is = "stroke", points = own, is_free = what.is_free }
	else return {} end
	if not new then return {} end
	return { { is = "place", id = item.id, place = place }, { is = "what", id = item.id, what = new } }
end
--: is_function(M.reshaped, { Item, List(Point), Optional(boards.End), Optional(boards.End) }, { List(Edit) })

local function set_last(points, new)
	--: is(points, List(Point)); is(new, Point)
	local count = #points
	for i in ipairs(points) do if i == count then points[i] = new end end
end
--: is_function(set_last, { List(Point), Point }, {})

function M.moved(board, places)
	--: is(board, Board); is(places, Map(String, Place))
	local out, numbers = {}, boards.numbers(board) --: is(out, List(Edit))
	local function item_at(id)
		--: is(id, Optional(String))
		return id and board.items[numbers[id] or 0] or nil
	end
	--: is_function(item_at, { Optional(String) }, { Optional(Item) })
	for _, item in ipairs(board.items) do
		local what, was, now = item.what, item.place, places[item.id]
		if what.is == "line" then
			local before, points = M.points(item), {} --: is(points, List(Point))
			for i, one in ipairs(before) do points[i] = now and carried(one, was, now) or { x = one.x, y = one.y } end
			local from_item, to_item = item_at(what.from.thing), item_at(what.to.thing)
			local from_now, to_now = from_item and places[from_item.id], to_item and places[to_item.id]
			local from, to, count = what.from, what.to, #points
			local first, last = before[1], before[count]
			if now then
				if from.thing and not from_now then from = end_of(from, nil) end
				if to.thing and not to_now then to = end_of(to, nil) end
			end
			if not first or not last or not now and not from_now and not to_now then continue end
			-- All of it moves by the same: it stays the same line, which is less to write, to undo and to draw.
			local dx, dy, is_same = nil, nil, now ~= nil or from_now ~= nil and to_now ~= nil --: is(dx, Optional(Number)); is(dy, Optional(Number)); is(is_same, Boolean)
			local function goes_along(old, new)
				--: is(old, Place); is(new, Optional(Place))
				if not new then return end
				local x, y = new.x - old.x, new.y - old.y
				if abs(new.width - old.width) + abs(new.height - old.height) + abs(new.turned_radians - old.turned_radians) > 0.001 or dx and abs(x - dx) > 0.001 or dy and abs(y - dy) > 0.001 then is_same = false end
				dx, dy = dx or x, dy or y
			end
			--: is_function(goes_along, { Place, Optional(Place) }, {})
			goes_along(was, now)
			if from_item then goes_along(from_item.place, from_now) end
			if to_item then goes_along(to_item.place, to_now) end
			if is_same and dx and dy and from == what.from and to == what.to then
				out[#out + 1] = { is = "place", id = item.id, place = { x = was.x + dx, y = was.y + dy, width = was.width, height = was.height, turned_radians = was.turned_radians } }
				continue
			end
			-- With both ends its bends go along, as far as they moved together.
			if not now and from_item and to_item and from_now and to_now then
				local dx, dy = from_now.x - from_item.place.x, from_now.y - from_item.place.y
				if abs(to_now.x - to_item.place.x - dx) < 0.01 and abs(to_now.y - to_item.place.y - dy) < 0.01 then for i, one in ipairs(before) do points[i] = { x = one.x + dx, y = one.y + dy } end end
			end
			if from_item and from_now and from.thing then points[1] = carried(first, from_item.place, from_now) end
			if to_item and to_now and to.thing then set_last(points, carried(last, to_item.place, to_now)) end
			if count == 2 and from_item and to_item and (from.is_aimed or to.is_aimed) then
				local start, stop = boards.ends(from_now or from_item.place, to_now or to_item.place)
				if from.is_aimed then points[1] = start end
				if to.is_aimed then set_last(points, stop) end
			end
			if what.is_square then square(points, before) end
			for _, one in ipairs(M.reshaped(item, points, from, to)) do out[#out + 1] = one end
			continue
		end
		if not now then continue end
		out[#out + 1] = { is = "place", id = item.id, place = now }
		if now.width == was.width and now.height == was.height then continue end
		local across, down = was.width > 0 and now.width / was.width or 1, was.height > 0 and now.height / was.height or 1
		if what.is == "stroke" then
			local points = {} --: is(points, List(Point))
			for i, one in ipairs(what.points) do points[i] = { x = one.x * across, y = one.y * down } end
			out[#out + 1] = { is = "what", id = item.id, what = { is = "stroke", points = points, is_free = what.is_free } }
		elseif what.is == "text" then
			local look, size = item.look, item.look.text_size
			if size and not what.is_wrapped and boards.can_have(board, "text_size") then
				out[#out + 1] = { is = "look", id = item.id, look = { color = look.color, fill = look.fill, line_width = look.line_width, opacity = look.opacity, text_size = size * down, dash = look.dash, align = look.align, is_rounded = look.is_rounded } }
			end
		else continue end
	end
	return out
end
--: is_function(M.moved, { Board, Map(String, Place) }, { List(Edit) })

function M.removed(board, ids)
	--: is(board, Board); is(ids, List(String))
	local gone, out = {}, {} --: is(gone, Set(String)); is(out, List(Edit))
	for _, id in ipairs(ids) do gone[id] = true end
	for _, item in ipairs(board.items) do
		local what, frame = item.what, item.belongs.frame
		if gone[item.id] then out[#out + 1] = { is = "remove", id = item.id } continue end
		local line = what.is == "line" and what or nil
		if line then
			local from, to = line.from, line.to
			local lets_from, lets_to = from.thing ~= nil and gone[from.thing] == true, to.thing ~= nil and gone[to.thing] == true
			if lets_from or lets_to then
				if not boards.can_have(board, "free ends") then out[#out + 1] = { is = "remove", id = item.id } continue end
				local new = { is = "line", points = line.points, from = lets_from and end_of(from, nil) or from, to = lets_to and end_of(to, nil) or to, text = line.text, is_square = line.is_square } --: is(new, Line)
				out[#out + 1] = { is = "what", id = item.id, what = new }
			end
		end
		if frame and gone[frame] then
			local own = item.belongs
			out[#out + 1] = { is = "belongs", id = item.id, belongs = { groups = own.groups, frame = nil, link = own.link, is_locked = own.is_locked } }
		end
	end
	return out
end
--: is_function(M.removed, { Board, List(String) }, { List(Edit) })

function M.with_inside(board, ids)
	--: is(board, Board); is(ids, List(String))
	local has, out, frames = {}, {}, {} --: is(has, Set(String)); is(out, List(String)); is(frames, List(Item))
	local function add(item)
		--: is(item, Item)
		if has[item.id] then return end
		has[item.id], out[#out + 1] = true, item.id
		local is_group = item.what.is == "group"
		if is_group then frames[#frames + 1] = item end
	end
	--: is_function(add, { Item }, {})
	local numbers, has_frames = boards.numbers(board), boards.can_have(board, "frames")
	for _, id in ipairs(ids) do
		local item = board.items[numbers[id] or 0]
		if item then add(item) end
	end
	local at = 1
	while at <= #frames do
		local frame = frames[at]
		at = at + 1
		if not frame then continue end
		local around = frame.place
		for _, item in ipairs(board.items) do
			local own = item.place
			-- A line goes along with what it holds on to.
			local is_inside = item.belongs.frame == frame.id or not has_frames and item.what.is ~= "line" and own.x >= around.x and own.y >= around.y and own.x + own.width <= around.x + around.width and own.y + own.height <= around.y + around.height
			if is_inside then add(item) end
		end
	end
	return out
end
--: is_function(M.with_inside, { Board, List(String) }, { List(String) })

function M.frame_at(board, place, places)
	--: is(board, Board); is(place, Place); is(places, Optional(Map(String, Place)))
	if not boards.can_have(board, "frames") then return nil end
	local x, y, frame = place.x + place.width / 2, place.y + place.height / 2, nil --: is(frame, Optional(String))
	for _, one in ipairs(board.items) do
		local is_frame = one.what.is == "group"
		if not is_frame then continue end
		local at = places and places[one.id] or one.place
		if x >= at.x and y >= at.y and x <= at.x + at.width and y <= at.y + at.height then frame = one.id end
	end
	return frame
end
--: is_function(M.frame_at, { Board, Place, Optional(Map(String, Place)) }, { Optional(String) })

function M.copies(board, ids, new_id, dx, dy)
	--: is(board, Board); is(ids, List(String)); is(new_id, Function({}, { String })); is(dx, Number); is(dy, Number)
	local copied, groups, out, new = {}, {}, {}, {} --: is(copied, Map(String, String)); is(groups, Map(String, String)); is(out, List(Edit)); is(new, List(String))
	for _, id in ipairs(ids) do copied[id] = new_id() end
	for _, item in ipairs(board.items) do
		local id, place, what, own, own_groups = copied[item.id], item.place, item.what, item.belongs, {} --: is(own_groups, List(String))
		local is_unknown = what.is == "unknown"
		if not id or is_unknown then continue end
		local line, new_what = what.is == "line" and what or nil, what --: is(new_what, boards.What)
		if line then
			local from, to = line.from.thing, line.to.thing
			local new_from, new_to = from and copied[from], to and copied[to]
			if (not new_from or not new_to) and not boards.can_have(board, "free ends") then continue end
			local copy = { is = "line", points = line.points, from = end_of(line.from, new_from), to = end_of(line.to, new_to), text = line.text, is_square = line.is_square } --: is(copy, Line)
			new_what = copy
		end
		for _, group in ipairs(own.groups) do
			local known = groups[group] or new_id()
			groups[group] = known
			own_groups[#own_groups + 1] = known
		end
		out[#out + 1] = { is = "add", above = nil, item = { id = id, place = { x = place.x + dx, y = place.y + dy, width = place.width, height = place.height, turned_radians = place.turned_radians }, look = item.look, what = new_what,
			belongs = { groups = own_groups, frame = own.frame and (copied[own.frame] or own.frame), link = own.link, is_locked = own.is_locked } } }
		new[#new + 1] = id
	end
	return out, new
end
--: is_function(M.copies, { Board, List(String), Function({}, { String }), Number, Number }, { List(Edit), List(String) })

function M.line(id, from, to, look, text)
	--: is(id, String); is(from, Item); is(to, Item); is(look, boards.Look); is(text, Optional(String))
	local start, stop = boards.ends(from.place, to.place)
	local place, points = M.boxed({ start, stop })
	return { id = id, place = place, look = look, belongs = { groups = {}, frame = nil, link = nil, is_locked = false },
		what = { is = "line", points = points, from = { thing = from.id, has_arrow = false, is_aimed = true }, to = { thing = to.id, has_arrow = true, is_aimed = true }, text = text, is_square = false } }
end
--: is_function(M.line, { String, Item, Item, boards.Look, Optional(String) }, { Item })

return M
