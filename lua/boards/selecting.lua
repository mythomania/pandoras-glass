-- Selecting on a board, and what is done with what is selected: moving, resizing, turning, the ends of lines, deleting, duplicating. It's the Hand of a plane (ui.plane) while no other tool is in use. docs/boards.md has what each drag does.
--
--   selecting.new(options) -> Selecting. Options:
--     plane; origin(): the point of the board at the plane's top left corner
--     board(): the one that there is now, or nil. edit(edits, text): makes a change, which has to be in board() afterwards. text: what it does, such as "move 2 items"
--     changed(): what is shown is something else now
--     drag_of(input): "select area" or "pan view", or nil: what a drag that begins on empty space does, as everything.way has it. With a key held for it (hold), from anywhere
--     can_change(): whether the board can be changed now. If not, things are only selected, and refused() is called for what would change it
--     open(item): a double click on it, or Enter. open_empty(x, y): a double click where nothing is
--   selecting.top(board, x, y, near) -> the item that a click there means, or nil. near: how far beside it still counts
--   selecting.holder(board, x, y, near) -> the id of what the end of a line holds on to if it's put there, or nil. That is also a shape without a fill around it, the smallest
--     new_id: boards.ids
--   Selecting: hand: for plane:use. key(name) -> whether it used it; name: "left", "shift+left", …, "escape" or "enter"
--     hold(id, is_down, input): as everything.way's View has it: while the key of a drag such as "content:space+drag" is down, a drag is what that is bound to, also one that begins on an item
--     is_keyed() -> whether such a key is down: then the drag is the hand's in every tool
--     shown() -> the board as it's seen, and a painting.Moved or nil. What a drag only shifts is still at its old place in that board, and is in the Moved: so a movement of very many items makes no new item.
--       What a drag changes otherwise is as it's going to be: what is resized or turned, and lines of which one end stays
--     chosen() -> the ids, those that still exist. Not to be changed: it's the same list until the selection or the board changes
--     choose(ids), choose_all(), duplicate(). remove(verb): verb: how the step is called, "delete" if nil
--     lift() -> a Board of what is selected and what is in it, for boards.copying; nil: nothing is selected
--     paste(source, x, y, letters) -> how many of its items are on the board now, selected; the others it can't have. x, y, letters: as boards.copying's fit has them. Pasted there again, they lie beside the last ones
--     draw(list, scale, accent, paper): the frame around what is selected, its handles, and the area
local boards = require("boards.board")
local changing = require("boards.changing")
local copying = require("boards.copying")
local display = require("draw.list")
local painting = require("boards.painting")
local planes = require("ui.plane")

local M = {}

--: local Board = boards.Board
--: local Item = boards.Item
--: local Place = boards.Place
--: local Point = boards.Point
--: local Edit = boards.Edit
--: Options = { can_change = Function({}, { Boolean }), refused = Function({}, {}), plane = planes.Plane, origin = Function({}, { Number, Number }), board = Function({}, { Optional(Board) }), edit = Function({ List(Edit), String }, {}), changed = Function({}, {}), drag_of = Function({ String }, { Optional(String) }), open = Function({ Item }, {}), open_empty = Function({ Number, Number }, {}), new_id = Function({}, { String }) }
--: Selecting = {
--:   hand = planes.Hand,
--:   key = Function({ String }, { Boolean }),
--:   hold = Function({ String, Boolean, Optional(String) }, { Boolean }),
--:   is_keyed = Function({}, { Boolean }),
--:   shown = Function({}, { Optional(Board), Optional(painting.Moved) }),
--:   chosen = Function({}, { List(String) }),
--:   choose = Function({ List(String) }, {}),
--:   choose_all = Function({}, {}),
--:   remove = Function({ Optional(String) }, {}),
--:   lift = Function({}, { Optional(Board) }),
--:   paste = Function({ Board, Number, Number, Number }, { Number }),
--:   duplicate = Function({}, {}),
--:   draw = Function({ display.DisplayList, Number, Number, Number }, {}),
--: }
-- For a drag that moves, of one board. rigid: the ids of what it only shifts. soft: of what it changes otherwise. went: of what goes along with what is selected. small: a board of the soft ones and what their lines hold on to, or nil if there are none
--: Plan = { board = Board, rigid = Set(String), soft = Set(String), went = Set(String), small = Optional(Board) }
-- across, down: which side it moves: -1 the left or upper one, 1 the other, 0 none. x, y: on the board. number: of the point of a line, 0 for a side
--: Handle = { is = OneOf("side", "turn", "point"), across = Number, down = Number, x = Number, y = Number, number = Number }
-- What the pointer does since it was pressed. from, now: on the board. taken: with Shift, what a click here takes out of the selection. opens: the second press of a double click was on this
--: Drag = { is = OneOf("move", "handle", "area", "pan"), from = Point, now = Point, handle = Optional(Handle), before = List(String), taken = Optional(String), opens = Optional(Item), opens_empty = Boolean, again = Optional(Function({}, {})), is_moved = Boolean, shift = Boolean, unit = Number }

-- Logical pixels: how far from a line or a handle a press still hits it, for a finger too; the size of a handle; how far above the frame the one for turning is; what is less is a click; the frame around what is selected.
local NEAR, NEAR_FINGER, HANDLE, ABOVE, TINY, BESIDE = 6, 16, 8, 22, 3, 4
-- A handle in the middle of a side needs a side that is as long.
local LEAST_SIDE = 36
-- With Shift, in radians.
local TURNS = math.pi / 12
-- On the board: how far a copy is from the original.
local BY = 20
-- On the board: what differs by less was moved by the same.
local SAME = 0.000001

local abs, atan2, cos, floor, max, min, pi, sin, sqrt = math.abs, math.atan2, math.cos, math.floor, math.max, math.min, math.pi, math.sin, math.sqrt

local MOVES = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 }, ["shift+left"] = { x = -10, y = 0 }, ["shift+right"] = { x = 10, y = 0 }, ["shift+up"] = { x = 0, y = -10 }, ["shift+down"] = { x = 0, y = 10 } }
--: is(MOVES, Map(String, Point))

local function around(x, y, middle_x, middle_y, radians)
	--: is(x, Number); is(y, Number); is(middle_x, Number); is(middle_y, Number); is(radians, Number)
	if radians == 0 then return x, y end
	local c, s, dx, dy = cos(radians), sin(radians), x - middle_x, y - middle_y
	return middle_x + dx * c - dy * s, middle_y + dx * s + dy * c
end
--: is_function(around, { Number, Number, Number, Number, Number }, { Number, Number })

local function is_near(points, x, y, near)
	--: is(points, List(Point)); is(x, Number); is(y, Number); is(near, Number)
	for i, a in ipairs(points) do
		local b = points[i + 1]
		if not b then break end
		local dx, dy = b.x - a.x, b.y - a.y
		local long = dx * dx + dy * dy
		local u = long > 0 and max(0, min(1, ((x - a.x) * dx + (y - a.y) * dy) / long)) or 0
		local ex, ey = a.x + u * dx - x, a.y + u * dy - y
		if ex * ex + ey * ey <= near * near then return true end
	end
	return false
end
--: is_function(is_near, { List(Point), Number, Number, Number }, { Boolean })

-- Whether the point is on it. What has no fill is only there at its edge, so that what is behind or in it can be reached.
local function is_on(item, point_x, point_y, near)
	--: is(item, Item); is(point_x, Number); is(point_y, Number); is(near, Number)
	local place, what = item.place, item.what
	local x, y = around(point_x, point_y, place.x + place.width / 2, place.y + place.height / 2, -place.turned_radians)
	if x < place.x - near or y < place.y - near or x > place.x + place.width + near or y > place.y + place.height + near then
		-- The name of a group is above it.
		return what.is == "group" and what.text ~= "" and x >= place.x and x <= place.x + place.width and y < place.y and y >= place.y - 24
	end
	if what.is == "line" or what.is == "stroke" then return is_near(changing.points(item), x, y, near + (item.look.line_width or 2) / 2) end
	local is_filled = what.is ~= "group" and (item.look.fill ~= nil or what.is ~= "shape")
	local u, v, wide, high = x - place.x - place.width / 2, y - place.y - place.height / 2, place.width / 2, place.height / 2
	local kind = what.is == "shape" and what.shape or "rectangle"
	local function is_in(by)
		--: is(by, Number)
		local a, b = wide + by, high + by
		if a <= 0 or b <= 0 then return false end
		if kind == "ellipse" then return (u / a) ^ 2 + (v / b) ^ 2 <= 1 end
		if kind == "diamond" then return abs(u) / a + abs(v) / b <= 1 end
		return abs(u) <= a and abs(v) <= b
	end
	--: is_function(is_in, { Number }, { Boolean })
	return is_in(near) and (is_filled or not is_in(-near))
end
--: is_function(is_on, { Item, Number, Number, Number }, { Boolean })

-- What a click means: the item, or all in the outermost group that it's in.
local function together(board, item)
	--: is(board, Board); is(item, Item)
	local outer = nil --: is(outer, Optional(String))
	for _, one in ipairs(item.belongs.groups) do outer = one end
	if not outer then return { item.id } end
	local out = {} --: is(out, List(String))
	for _, one in ipairs(board.items) do
		for _, group in ipairs(one.belongs.groups) do if group == outer then out[#out + 1] = one.id break end end
	end
	return out
end
--: is_function(together, { Board, Item }, { List(String) })

-- The box around all of these.
local function box_of(items)
	--: is(items, List(Item))
	local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
	for _, one in ipairs(items) do
		local at = one.place
		local c, s = abs(cos(at.turned_radians)), abs(sin(at.turned_radians))
		local w, h, x, y = at.width * c + at.height * s, at.width * s + at.height * c, at.x + at.width / 2, at.y + at.height / 2
		left, top, right, bottom = min(left, x - w / 2), min(top, y - h / 2), max(right, x + w / 2), max(bottom, y + h / 2)
	end
	return { x = left, y = top, width = right - left, height = bottom - top, turned_radians = 0 }
end
--: is_function(box_of, { List(Item) }, { Place })

local function moved_by(place, dx, dy)
	--: is(place, Place); is(dx, Number); is(dy, Number)
	return { x = place.x + dx, y = place.y + dy, width = place.width, height = place.height, turned_radians = place.turned_radians }
end
--: is_function(moved_by, { Place, Number, Number }, { Place })

function M.top(board, x, y, near)
	--: is(board, Board); is(x, Number); is(y, Number); is(near, Number)
	for is_group = 0, 1 do
		for i = #board.items, 1, -1 do
			local one = board.items[i]
			-- Groups are drawn behind all others.
			if one and (one.what.is == "group") == (is_group == 1) and not one.belongs.is_locked and is_on(one, x, y, near) then return one end
		end
	end
	return nil
end
--: is_function(M.top, { Board, Number, Number, Number }, { Optional(Item) })
local top_at = M.top

function M.holder(board, x, y, near)
	--: is(board, Board); is(x, Number); is(y, Number); is(near, Number)
	local top = top_at(board, x, y, near)
	local kind = top and top.what.is or "line"
	if top and kind ~= "line" and kind ~= "stroke" and kind ~= "group" and kind ~= "unknown" then return top.id end
	local best, least = nil, math.huge --: is(best, Optional(String))
	for _, one in ipairs(board.items) do
		local place, is_shape = one.place, one.what.is == "shape"
		if not is_shape or one.belongs.is_locked or place.width * place.height >= least then continue end
		local own_x, own_y = around(x, y, place.x + place.width / 2, place.y + place.height / 2, -place.turned_radians)
		if own_x >= place.x and own_y >= place.y and own_x <= place.x + place.width and own_y <= place.y + place.height then best, least = one.id, place.width * place.height end
	end
	return best
end
--: is_function(M.holder, { Board, Number, Number, Number }, { Optional(String) })

function M.new(o)
	--: is(o, Options)
	local plane = o.plane
	local selected, drag, hovered = {}, nil, nil --: is(selected, Set(String)); is(drag, Optional(Drag)); is(hovered, Optional(String))
	-- What the last double click opened. Another press right after it takes the focus from that, and what is under the pointer may have moved, so it opens the same again.
	local open_again = nil --: is(open_again, Optional(Function({}, {})))
	-- shown, shown_moved: what shown() gave last. from_board: what that was made of. is_stale: the drag went on since. plan: of the drag, from its first movement on.
	local shown, shown_moved, from_board, is_stale, plan = nil, nil, nil, true, nil
	--: is(shown, Optional(Board)); is(shown_moved, Optional(painting.Moved)); is(from_board, Optional(Board)); is(is_stale, Boolean); is(plan, Optional(Plan))
	-- selection: counts the changes of `selected`. of_items: what is selected on of_board, as of change of_selection: asked for at each drawing, and going through 20,000 items takes longer than drawing them.
	-- ids_known, box_known: the ids of of_items and the box around them, once they were asked for.
	local selection, of_board, of_selection, of_items = 0, nil, -1, {} --: is(of_board, Optional(Board)); is(of_items, List(Item))
	local ids_known, box_known = nil, nil --: is(ids_known, Optional(List(String))); is(box_known, Optional(Place))
	-- Where the last paste was asked for, and how many there were in a row.
	local pasted_at, pasted = nil, 0 --: is(pasted_at, Optional(Point)); is(pasted, Number)

	local function chosen_in(board)
		--: is(board, Board)
		if of_board == board and of_selection == selection then return of_items end
		local out = {} --: is(out, List(Item))
		-- Usually none or few of very many.
		if next(selected) ~= nil then for _, one in ipairs(board.items) do if selected[one.id] then out[#out + 1] = one end end end
		of_board, of_selection, of_items, ids_known, box_known = board, selection, out, nil, nil
		return out
	end
	--: is_function(chosen_in, { Board }, { List(Item) })
	local function ids_of(items)
		--: is(items, List(Item))
		if items == of_items and ids_known then return ids_known end
		local out = {} --: is(out, List(String))
		for i, one in ipairs(items) do out[i] = one.id end
		if items == of_items then ids_known = out end
		return out
	end
	--: is_function(ids_of, { List(Item) }, { List(String) })
	local function choose(ids)
		--: is(ids, List(String))
		selected, selection = {}, selection + 1
		for _, id in ipairs(ids) do selected[id] = true end
		o.changed()
	end
	--: is_function(choose, { List(String) }, {})

	-- Of what is selected. unit: of the board per logical pixel.
	local function frame_of(items, unit)
		--: is(items, List(Item)); is(unit, Number)
		local only = items[1]
		if not only then return nil end
		local place = only.place
		if items[2] then
			place = items == of_items and box_known or box_of(items)
			if items == of_items then box_known = place end
		end
		local beside = BESIDE * unit
		return { x = place.x - beside, y = place.y - beside, width = place.width + 2 * beside, height = place.height + 2 * beside, turned_radians = place.turned_radians }
	end
	--: is_function(frame_of, { List(Item), Number }, { Optional(Place) })
	local function handles_of(board, items, unit)
		--: is(board, Board); is(items, List(Item)); is(unit, Number)
		local out, only, frame = {}, items[1], frame_of(items, unit) --: is(out, List(Handle))
		if not only or not frame or not o.can_change() then return out end
		local is_one = items[2] == nil
		if is_one and only.what.is == "line" then
			for i, one in ipairs(changing.points(only)) do out[#out + 1] = { is = "point", across = 0, down = 0, x = one.x, y = one.y, number = i } end
			return out
		end
		local x, y = frame.x + frame.width / 2, frame.y + frame.height / 2
		local function add(is, across, down, at_x, at_y)
			--: is(is, OneOf("side", "turn")); is(across, Number); is(down, Number); is(at_x, Number); is(at_y, Number)
			local new_x, new_y = around(at_x, at_y, x, y, frame.turned_radians)
			out[#out + 1] = { is = is, across = across, down = down, x = new_x, y = new_y, number = 0 }
		end
		--: is_function(add, { OneOf("side", "turn"), Number, Number, Number, Number }, {})
		-- One text has letters of one size, so it's only resized as a whole.
		local what = only.what
		local is_whole = not is_one or what.is == "text" and not what.is_wrapped
		for down = -1, 1 do
			for across = -1, 1 do
				local is_corner = across ~= 0 and down ~= 0
				local is_long = (across == 0 and frame.width or frame.height) >= LEAST_SIDE * unit
				if is_corner or (across ~= 0 or down ~= 0) and is_long and not is_whole then add("side", across, down, x + across * frame.width / 2, y + down * frame.height / 2) end
			end
		end
		if is_one and only.what.is ~= "group" and boards.can_have(board, "turned") then add("turn", 0, -1, x, frame.y - ABOVE * unit) end
		return out
	end
	--: is_function(handles_of, { Board, List(Item), Number }, { List(Handle) })
	local function handle_at(board, items, x, y, unit, near)
		--: is(board, Board); is(items, List(Item)); is(x, Number); is(y, Number); is(unit, Number); is(near, Number)
		local best, least = nil, near * unit --: is(best, Optional(Handle))
		for _, one in ipairs(handles_of(board, items, unit)) do
			local far = max(abs(one.x - x), abs(one.y - y))
			if far <= least then best, least = one, far end
		end
		return best
	end
	--: is_function(handle_at, { Board, List(Item), Number, Number, Number, Number }, { Optional(Handle) })

	-- The places of all that goes along, moved.
	local function places_moved(board, items, dx, dy)
		--: is(board, Board); is(items, List(Item)); is(dx, Number); is(dy, Number)
		local places, numbers = {}, boards.numbers(board) --: is(places, Map(String, Place))
		for _, id in ipairs(changing.with_inside(board, ids_of(items))) do
			local one = board.items[numbers[id] or 0]
			if one then places[id] = moved_by(one.place, dx, dy) end
		end
		return places
	end
	--: is_function(places_moved, { Board, List(Item), Number, Number }, { Map(String, Place) })
	-- What lies in another frame after it was moved belongs to that one.
	local function reframed(board, items, places)
		--: is(board, Board); is(items, List(Item)); is(places, Map(String, Place))
		local out = {} --: is(out, List(Edit))
		if not boards.can_have(board, "frames") then return out end
		local frames = {} --: is(frames, List(Item))
		for _, one in ipairs(board.items) do
			local is_frame = one.what.is == "group"
			if is_frame then frames[#frames + 1] = one end
		end
		for _, item in ipairs(items) do
			local place, own = places[item.id], item.belongs
			if not place or item.what.is == "group" or item.what.is == "line" then continue end
			local x, y, frame = place.x + place.width / 2, place.y + place.height / 2, nil --: is(frame, Optional(String))
			for _, one in ipairs(frames) do
				local at = places[one.id] or one.place
				if x >= at.x and y >= at.y and x <= at.x + at.width and y <= at.y + at.height then frame = one.id end
			end
			if frame ~= own.frame then out[#out + 1] = { is = "belongs", id = item.id, belongs = { groups = own.groups, frame = frame, link = own.link, is_locked = own.is_locked } } end
		end
		return out
	end
	--: is_function(reframed, { Board, List(Item), Map(String, Place) }, { List(Edit) })

	-- The side or corner opposite the handle stays where it is, however it's turned.
	local function resized(place, handle, x, y, is_even)
		--: is(place, Place); is(handle, Handle); is(x, Number); is(y, Number); is(is_even, Boolean)
		local middle_x, middle_y, radians = place.x + place.width / 2, place.y + place.height / 2, place.turned_radians
		local own_x, own_y = around(x, y, middle_x, middle_y, -radians)
		local w, h = place.width, place.height
		if handle.across ~= 0 then w = max(1, handle.across * (own_x - (middle_x - handle.across * place.width / 2))) end
		if handle.down ~= 0 then h = max(1, handle.down * (own_y - (middle_y - handle.down * place.height / 2))) end
		if is_even and place.width > 0 and place.height > 0 then
			local across, down = w / place.width, h / place.height
			local by = handle.across == 0 and down or handle.down == 0 and across or max(across, down)
			w, h = place.width * by, place.height * by
		end
		local new_x, new_y = middle_x + handle.across * (w - place.width) / 2, middle_y + handle.down * (h - place.height) / 2
		new_x, new_y = around(new_x, new_y, middle_x, middle_y, radians)
		return { x = new_x - w / 2, y = new_y - h / 2, width = w, height = h, turned_radians = radians }
	end
	--: is_function(resized, { Place, Handle, Number, Number, Boolean }, { Place })

	-- How far a drag moves what is selected: with Shift along one axis.
	local function shift_of(now)
		--: is(now, Drag)
		local dx, dy = now.now.x - now.from.x, now.now.y - now.from.y
		if now.shift then if abs(dx) > abs(dy) then dy = 0 else dx = 0 end end
		return dx, dy
	end
	--: is_function(shift_of, { Drag }, { Number, Number })

	local function planned(board, now)
		--: is(board, Board); is(now, Drag)
		local dx, dy = shift_of(now)
		local places, numbers = places_moved(board, chosen_in(board), dx, dy), boards.numbers(board)
		local edits, times, rigid, soft, went, items, has = changing.moved(board, places), {}, {}, {}, {}, {}, {}
		--: is(times, Map(String, Number)); is(rigid, Set(String)); is(soft, Set(String)); is(went, Set(String)); is(items, List(Item)); is(has, Set(String))
		local function take(id)
			--: is(id, Optional(String))
			local item = id and board.items[numbers[id] or 0]
			if item and not has[item.id] then has[item.id], items[#items + 1] = true, item end
		end
		--: is_function(take, { Optional(String) }, {})
		for _, one in ipairs(edits) do
			if one.is == "add" then continue end
			times[one.id] = (times[one.id] or 0) + 1
		end
		for _, one in ipairs(edits) do
			if one.is == "add" then continue end
			local id = one.id
			local item, to = board.items[numbers[id] or 0], nil --: is(to, Optional(Place))
			if not item then continue end
			if one.is == "place" then to = one.place else end
			local was, what = item.place, item.what
			if to and times[id] == 1 and abs(to.x - was.x - dx) < SAME and abs(to.y - was.y - dy) < SAME and to.width == was.width and to.height == was.height and to.turned_radians == was.turned_radians then rigid[id] = true
			elseif not soft[id] then
				soft[id] = true
				take(id)
				local line = what.is == "line" and what or nil
				if line then
					take(line.from.thing)
					take(line.to.thing)
				end
			end
		end
		for id in pairs(places) do went[id] = true end
		local small = items[1] and { items = items, holds = board.holds, background = board.background } or nil --: is(small, Optional(Board))
		return { board = board, rigid = rigid, soft = soft, went = went, small = small }
	end
	--: is_function(planned, { Board, Drag }, { Plan })
	-- What the drag does to those that it doesn't only shift.
	local function soft_edits(known, dx, dy)
		--: is(known, Plan); is(dx, Number); is(dy, Number)
		local small, out, places = known.small, {}, {} --: is(out, List(Edit)); is(places, Map(String, Place))
		if not small then return out end
		for _, one in ipairs(small.items) do if known.went[one.id] then places[one.id] = moved_by(one.place, dx, dy) end end
		for _, one in ipairs(changing.moved(small, places)) do
			if one.is == "add" then continue end
			if known.soft[one.id] then out[#out + 1] = one end
		end
		return out
	end
	--: is_function(soft_edits, { Plan, Number, Number }, { List(Edit) })

	-- What this drag does to the board, and how that is called.
	local function edits_of(board, now)
		--: is(board, Board); is(now, Drag)
		local items, handle, none = chosen_in(board), now.handle, {} --: is(none, List(Edit))
		local only, dx, dy = items[1], now.now.x - now.from.x, now.now.y - now.from.y
		if not only or not now.is_moved then return none, "" end
		local name = items[2] and ("%d items"):format(#items) or "item"
		if now.is == "move" then
			dx, dy = shift_of(now)
			local places = places_moved(board, items, dx, dy)
			local out = changing.moved(board, places)
			for _, one in ipairs(reframed(board, items, places)) do out[#out + 1] = one end
			return out, "move " .. name
		elseif not handle or now.is ~= "handle" then return none, "" end
		if handle.is == "point" then
			local points, what = changing.points(only), only.what
			if what.is ~= "line" then return none, "" end
			local count, from, to = #points, what.from, what.to
			for i in ipairs(points) do if i == handle.number then points[i] = now.now end end
			if handle.number == 1 or handle.number == count then
				-- An end holds on to what it's dropped on.
				local thing, other = M.holder(board, now.now.x, now.now.y, NEAR * now.unit), handle.number == 1 and to or from
				-- Not both to the same one.
				if thing == other.thing then thing = nil end
				if not thing and not boards.can_have(board, "free ends") then return none, "" end
				local old = handle.number == 1 and from or to
				local new = { thing = thing, has_arrow = old.has_arrow, is_aimed = thing ~= nil } --: is(new, boards.End)
				if handle.number == 1 then from = new else to = new end
				if count == 2 then
					local numbers = boards.numbers(board)
					local first, last = board.items[numbers[from.thing or ""] or 0], board.items[numbers[to.thing or ""] or 0]
					local a, b = points[1] or now.now, points[2] or now.now
					local start, stop = boards.ends(first and first.place or { x = a.x, y = a.y, width = 0, height = 0, turned_radians = 0 }, last and last.place or { x = b.x, y = b.y, width = 0, height = 0, turned_radians = 0 })
					points = { first and from.is_aimed and start or a, last and to.is_aimed and stop or b }
				end
			end
			return changing.reshaped(only, points, from, to), "change line"
		end
		local places = {} --: is(places, Map(String, Place))
		if handle.is == "turn" then
			local place = only.place
			local radians = atan2(now.now.y - place.y - place.height / 2, now.now.x - place.x - place.width / 2) + pi / 2
			if now.shift then radians = floor(radians / TURNS + 0.5) * TURNS end
			radians = radians % (2 * pi)
			places[only.id] = { x = place.x, y = place.y, width = place.width, height = place.height, turned_radians = radians }
			return changing.moved(board, places), "turn item"
		end
		if not items[2] then
			local what = only.what
			places[only.id] = resized(moved_by(only.place, 0, 0), handle, handle.x + dx - handle.across * BESIDE * now.unit, handle.y + dy - handle.down * BESIDE * now.unit, now.shift or what.is == "picture" or what.is == "text" and not what.is_wrapped)
			return changing.moved(board, places), "resize item"
		end
		-- All of them by the same, so that nothing gets out of place.
		local box = box_of(items)
		local new = resized(box, handle, handle.x + dx - handle.across * BESIDE * now.unit, handle.y + dy - handle.down * BESIDE * now.unit, true)
		local by = box.width > 0 and new.width / box.width or box.height > 0 and new.height / box.height or 1
		for _, one in ipairs(items) do
			local at = one.place
			places[one.id] = { x = new.x + (at.x - box.x) * by, y = new.y + (at.y - box.y) * by, width = at.width * by, height = at.height * by, turned_radians = at.turned_radians }
		end
		return changing.moved(board, places), "resize " .. name
	end
	--: is_function(edits_of, { Board, Drag }, { List(Edit), String })

	local function update()
		is_stale = true
		if not drag then plan = nil end
		o.changed()
	end
	--: is_function(update, {}, {})
	local function show()
		local board, now = o.board(), drag
		-- Also when the board was changed meanwhile, such as by undoing.
		if board == from_board and not is_stale then return shown, shown_moved end
		from_board, shown, shown_moved, is_stale = board, board, nil, false
		if not board or not now or not now.is_moved or not o.can_change() then return board, nil end
		local edits = {} --: is(edits, List(Edit))
		if now.is == "move" then
			local known = plan
			if not known or known.board ~= board then
				known = planned(board, now)
				plan = known
			end
			local dx, dy = shift_of(now)
			edits, shown_moved = soft_edits(known, dx, dy), { ids = known.rigid, dx = dx, dy = dy }
		elseif now.is == "handle" then edits = edits_of(board, now) end
		if edits[1] then shown = boards.change(board, edits).board end
		return shown, shown_moved
	end
	--: is_function(show, {}, { Optional(Board), Optional(painting.Moved) })

	-- Selects what is completely in the area, besides what was selected before.
	local function sweep(board, now)
		--: is(board, Board); is(now, Drag)
		local left, top, right, bottom = min(now.from.x, now.now.x), min(now.from.y, now.now.y), max(now.from.x, now.now.x), max(now.from.y, now.now.y)
		selected, selection = {}, selection + 1
		for _, id in ipairs(now.before) do selected[id] = true end
		local known = {} --: is(known, Set(String))
		for _, one in ipairs(board.items) do
			if one.belongs.is_locked then continue end
			local at = one.place
			-- Cheaper than its corners, for very many.
			if at.x + at.width < left or at.x > right or at.y + at.height < top or at.y > bottom then continue end
			local box = at.turned_radians == 0 and at or box_of({ one })
			if box.x >= left and box.y >= top and box.x + box.width <= right and box.y + box.height <= bottom then
				local outer = nil --: is(outer, Optional(String))
				for _, group in ipairs(one.belongs.groups) do outer = group end
				if not outer then selected[one.id] = true elseif not known[outer] then
					known[outer] = true
					for _, id in ipairs(together(board, one)) do selected[id] = true end
				end
			end
		end
	end
	--: is_function(sweep, { Board, Drag }, {})

	local function point_of(at)
		--: is(at, planes.At)
		local x, y = o.origin()
		return { x = at.x + x, y = at.y + y }
	end
	--: is_function(point_of, { planes.At }, { Point })
	-- In the window: the plane moves with it while it's panned.
	local function seen_at(at)
		--: is(at, planes.At)
		return { x = plane.left + at.x / at.unit, y = plane.top + at.y / at.unit }
	end
	--: is_function(seen_at, { planes.At }, { Point })
	local function input_of(at)
		--: is(at, planes.At)
		return "content:" .. (at.button == "middle" and "middle+" or at.shift and "shift+" or at.ctrl and "ctrl+" or "") .. "drag"
	end
	--: is_function(input_of, { planes.At }, { String })
	local function is_in_frame(frame, x, y)
		--: is(frame, Optional(Place)); is(x, Number); is(y, Number)
		if not frame then return false end
		local own_x, own_y = around(x, y, frame.x + frame.width / 2, frame.y + frame.height / 2, -frame.turned_radians)
		return own_x >= frame.x and own_y >= frame.y and own_x <= frame.x + frame.width and own_y <= frame.y + frame.height
	end
	--: is_function(is_in_frame, { Optional(Place), Number, Number }, { Boolean })

	-- The key that is down for a drag: what the drag is called with it, what it does, and whether a drag has begun since.
	local keyed = nil --: is(keyed, Optional({ id = String, input = String, is_used = Boolean }))

	local hand = { takes_middle = true, begin = function(at)
		local board, p = o.board(), point_of(at)
		if not board then return end
		local near = at.device == "touch" and NEAR_FINGER or NEAR
		local function start(is, handle, taken)
			--: is(is, OneOf("move", "handle", "area", "pan")); is(handle, Optional(Handle)); is(taken, Optional(String))
			local from = is == "pan" and seen_at(at) or p
			drag = { is = is, from = from, now = from, handle = handle, before = {}, taken = taken, opens = nil, opens_empty = false, again = nil, is_moved = false, shift = at.shift, unit = at.unit }
			update()
		end
		--: is_function(start, { OneOf("move", "handle", "area", "pan"), Optional(Handle), Optional(String) }, {})
		local with_key = at.button ~= "middle" and keyed or nil
		local does = o.drag_of(with_key and with_key.input or input_of(at))
		if at.button == "middle" then
			if does == "pan view" then start("pan", nil, nil) end
			return
		end
		if with_key then
			with_key.is_used = true
			open_again = nil
			if does == "pan view" then return start("pan", nil, nil) end
			if does ~= "select area" then return end
			if not at.shift then selected, selection = {}, selection + 1 end
			start("area", nil, nil)
			local now = drag
			if now and at.shift then now.before = ids_of(chosen_in(board)) end
			return
		end
		local again = at.count > 2 and open_again or nil
		open_again = nil
		if again then
			start("area", nil, nil)
			local now = drag
			if now then now.again, now.before = again, ids_of(chosen_in(board)) end
			return
		end
		local items = chosen_in(board)
		local handle = handle_at(board, items, p.x, p.y, at.unit, near)
		if handle then return start("handle", handle, nil) end
		local item = top_at(board, p.x, p.y, near * at.unit)
		if item then
			if at.count == 2 and not at.shift then
				if not selected[item.id] then choose({ item.id }) end
				start("move", nil, nil)
				local now = drag
				if now then now.opens = item end
				return
			end
			if at.shift then
				local is_there = selected[item.id] == true
				if not is_there then
					selection = selection + 1
					for _, id in ipairs(together(board, item)) do selected[id] = true end
				end
				return start("move", nil, is_there and item.id or nil)
			end
			if not selected[item.id] then choose(together(board, item)) end
			return start("move", nil, nil)
		end
		-- Inside of what is selected, also where it's empty.
		if not at.shift and at.count == 1 and is_in_frame(frame_of(items, at.unit), p.x, p.y) then return start("move", nil, nil) end
		local before = at.shift and ids_of(items) or {} --: is(before, List(String))
		if not at.shift then selected, selection = {}, selection + 1 end
		-- A finger has no wheel and no other button to move the board with.
		start(does == "pan view" and not at.shift and "pan" or at.device == "touch" and "pan" or "area", nil, nil)
		local now = drag
		if now then now.before, now.opens_empty = before, at.count == 2 and not at.shift end
	end, move = function(at)
		local board, now = o.board(), drag
		if not board or not now then return end
		if now.is == "pan" then
			local p = seen_at(at)
			plane:move(now.now.x - p.x, now.now.y - p.y)
			now.now = p
			return
		end
		now.now, now.shift = point_of(at), at.shift
		if max(abs(now.now.x - now.from.x), abs(now.now.y - now.from.y)) >= TINY * at.unit then now.is_moved = true end
		if not now.is_moved then return end
		if now.is == "area" then sweep(board, now) end
		update()
	end, done = function()
		local board, now = o.board(), drag
		local taken, opens = now and now.taken, now and now.opens
		drag = nil
		local again, from = now and now.again, now and now.from
		if now and from and now.opens_empty then again = function() o.open_empty(from.x, from.y) end end
		if opens then again = function() o.open(opens) end end
		if again and now and not now.is_moved then
			open_again = again
			if opens then choose({ opens.id }) end
			again()
			return update()
		end
		if board and now and (now.is == "move" or now.is == "handle") then
			if now.is_moved and not o.can_change() then o.refused() elseif now.is_moved then
				local edits, text = edits_of(board, now)
				if edits[1] then o.edit(edits, text) end
			elseif taken then
				local gone = {} --: is(gone, Set(String))
				local numbers = boards.numbers(board)
				local item = board.items[numbers[taken] or 0]
				for _, id in ipairs(item and together(board, item) or {}) do gone[id] = true end
				local left = {} --: is(left, List(String))
				for _, one in ipairs(chosen_in(board)) do if not gone[one.id] then left[#left + 1] = one.id end end
				choose(left)
			end
		end
		update()
	end, cancel = function()
		local was = drag ~= nil
		drag = nil
		if was then update() end
		return was
	end, cursor = function(at)
		local board, now = o.board(), drag
		if now and now.is == "pan" then return "grabbing" end
		if not now and keyed and keyed.id == "pan view" then return "grab" end
		if not at or not board then return nil end
		if now and now.is ~= "handle" then return nil end
		local p, items = point_of(at), chosen_in(board)
		local handle = now and now.handle or handle_at(board, items, p.x, p.y, at.unit, NEAR)
		if handle then
			if handle.is == "turn" then return now and "grabbing" or "grab" elseif handle.is == "point" then return "crosshair" end
			-- The side that it's at as it's seen.
			local only = items[1]
			local radians = only and not items[2] and only.place.turned_radians or 0
			local eighth = floor((atan2(handle.down, handle.across) + radians) / (pi / 4) + 0.5) % 8
			return eighth == 0 and "right_resize" or eighth == 1 and "bottom_right_resize" or eighth == 2 and "bottom_resize" or eighth == 3 and "bottom_left_resize" or eighth == 4 and "left_resize" or eighth == 5 and "top_left_resize" or eighth == 6 and "top_resize" or "top_right_resize"
		end
		return o.can_change() and (top_at(board, p.x, p.y, NEAR * at.unit) or is_in_frame(frame_of(items, at.unit), p.x, p.y)) and "move" or nil
	end } --: is(hand, planes.Hand)

	local function move_by(dx, dy)
		--: is(dx, Number); is(dy, Number)
		local board = o.board()
		local items = board and chosen_in(board) or {}
		if not board or not items[1] then return false end
		if not o.can_change() then
			o.refused()
			return true
		end
		local places = places_moved(board, items, dx, dy)
		local edits = changing.moved(board, places)
		for _, one in ipairs(reframed(board, items, places)) do edits[#edits + 1] = one end
		o.edit(edits, items[2] and ("move %d items"):format(#items) or "move item")
		update()
		return true
	end
	--: is_function(move_by, { Number, Number }, { Boolean })

	return { hand = hand, hold = function(id, is_down, input)
		local now = keyed
		if is_down then
			if not input or o.drag_of(input) ~= id then return false end
			keyed = { id = id, input = input, is_used = false }
			return true
		end
		if not now or now.id ~= id then return false end
		keyed = nil
		return now.is_used
	end, is_keyed = function() return keyed ~= nil end, key = function(name)
		local way, board = MOVES[name], o.board()
		if way then return move_by(way.x, way.y) end
		local items = board and chosen_in(board) or {}
		local only = items[1]
		if not only then return false end
		if name == "escape" then
			if not hand.cancel() then choose({}) end
			return true
		elseif name == "enter" and not items[2] then
			o.open(only)
			return true
		end
		return false
	end, shown = show, chosen = function()
		local board = o.board()
		return board and ids_of(chosen_in(board)) or {}
	end, choose = choose, choose_all = function()
		local board, out = o.board(), {} --: is(out, List(String))
		for _, one in ipairs(board and board.items or {}) do if not one.belongs.is_locked then out[#out + 1] = one.id end end
		choose(out)
	end, remove = function(verb)
		local board = o.board()
		local items = board and chosen_in(board) or {}
		if not board or not items[1] then return end
		o.edit(changing.removed(board, ids_of(items)), (verb or "delete") .. (items[2] and (" %d items"):format(#items) or " item"))
		choose({})
	end, lift = function()
		local board = o.board()
		local items = board and chosen_in(board) or {}
		if not board or not items[1] then return nil end
		local has, out = {}, {} --: is(has, Set(String)); is(out, List(Item))
		for _, id in ipairs(changing.with_inside(board, ids_of(items))) do has[id] = true end
		for _, one in ipairs(board.items) do if has[one.id] then out[#out + 1] = one end end
		return { items = out, holds = board.holds, background = nil }
	end, paste = function(source, x, y, letters)
		local board, last = o.board(), pasted_at
		if not board then return 0 end
		pasted = last and last.x == x and last.y == y and pasted + 1 or 0
		pasted_at = { x = x, y = y }
		local edits, ids = copying.fit(source, board, o.new_id, x + pasted * BY, y + pasted * BY, letters)
		if not edits[1] then return 0 end
		o.edit(edits, ids[2] and ("paste %d items"):format(#ids) or "paste item")
		choose(ids)
		return #ids
	end, duplicate = function()
		local board = o.board()
		local items = board and chosen_in(board) or {}
		if not board or not items[1] then return end
		local edits, ids = changing.copies(board, changing.with_inside(board, ids_of(items)), o.new_id, BY, BY)
		if not edits[1] then return end
		o.edit(edits, items[2] and ("duplicate %d items"):format(#items) or "duplicate item")
		choose(ids)
	end, draw = function(list, scale, accent, paper)
		local board, moved = show()
		local now = drag
		-- What is only shifted is selected where the board has it.
		if moved then board = o.board() end
		if not board then return end
		local left, top = o.origin()
		local function outline(points)
			--: is(points, List(Point))
			local flat = {} --: is(flat, List(Number))
			for _, one in ipairs(points) do
				flat[#flat + 1] = (one.x - left) * scale
				flat[#flat + 1] = (one.y - top) * scale
			end
			list:stroke(flat, 1.5, accent)
		end
		--: is_function(outline, { List(Point) }, {})
		local function frame(place)
			--: is(place, Place)
			local x, y, points = place.x + place.width / 2, place.y + place.height / 2, {} --: is(points, List(Point))
			for i = 0, 4 do
				local across, down = (i == 1 or i == 2) and 1 or -1, (i == 2 or i == 3) and 1 or -1
				local at_x, at_y = around(x + across * place.width / 2, y + down * place.height / 2, x, y, place.turned_radians)
				points[#points + 1] = { x = at_x, y = at_y }
			end
			outline(points)
		end
		--: is_function(frame, { Place }, {})
		local items, unit = chosen_in(board), 1 / scale
		local only, whole = items[1], frame_of(items, unit)
		if whole and moved then whole = moved_by(whole, moved.dx, moved.dy) end
		local is_line = only ~= nil and items[2] == nil and only.what.is == "line"
		if whole and not is_line then frame(whole) end
		if not now or now.is == "area" or now.is == "pan" then
			for _, one in ipairs(handles_of(board, items, unit)) do
				local x, y, size = (one.x - left) * scale, (one.y - top) * scale, HANDLE
				list:round_rect(x - size / 2, y - size / 2, size, size, one.is == "side" and 2 or size / 2, paper, 1.5, accent)
			end
		end
		if now and now.is == "area" and now.is_moved then
			local x, y = min(now.from.x, now.now.x), min(now.from.y, now.now.y)
			frame({ x = x, y = y, width = abs(now.from.x - now.now.x), height = abs(now.from.y - now.now.y), turned_radians = 0 })
		end
	end }
end
--: is_function(M.new, { Options }, { Selecting })

return M
