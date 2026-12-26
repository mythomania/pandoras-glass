-- Layouts, as ordinary functions. Programs can write their own; nothing has to be registered.
local controls = require("ui.control")
local bars = require("ui.bar")
local elements = require("ui.elements")
local planes = require("ui.plane")

local steps = require("ui.steps")

local M = {}

local ceil, floor, max, min, huge = math.ceil, math.floor, math.max, math.min, math.huge

-- shares: by child number, its fraction of the remaining space; children without one get the size they need.

-- Children below each other.
function M.column(gap, shares)
	--: is(gap, Number)
	--: is(shares, Optional(List(Number)))
	return {
		widths = function(children)
			local narrow, wide = 0, 0
			for i = 1, children.count do
				local child = children.at(i)
				local n, w = child:widths()
				narrow, wide = max(narrow, n), max(wide, w)
			end
			return narrow, wide
		end,
		place = function(children, room)
			local taken, all = max(0, children.count - 1) * gap, 0
			for i = 1, children.count do
				local child = children.at(i)
				local share = shares and shares[i] or 0
				all = all + share
				if share == 0 or not room.h then
					local _, h = child:measure(room.w, nil)
					taken = taken + h
				end
			end
			local y, left = 0, max(0, (room.h or 0) - taken)
			for i = 1, children.count do
				local child = children.at(i)
				local share, h = shares and shares[i] or 0, nil
				if share > 0 and room.h then h = left * share / all end
				local w, ch = child:measure(room.w, h)
				child:put(room.rtl and room.w - w or 0, y)
				y = y + (h or ch) + gap
			end
			return room.w, max(0, y - gap)
		end,
	}
end
--: is_function(M.column, { Number, Optional(List(Number)) }, { elements.Arrange })

-- Three children: one that is always visible; one that fills the rest; and one beside that, with width `wide`, or below it if there is less space than `least`. All of them have a fixed height then.
function M.beside_main(wide, least)
	--: is(wide, Number)
	--: is(least, Number)
	return {
		widths = function(children)
			local least_w, most_w = children.at(1):widths()
			return least_w, most_w
		end,
		place = function(children, room)
			local top, main, side = children.at(1), children.at(2), children.at(3)
			local w, y = top:measure(room.w, nil)
			top:put(room.rtl and room.w - w or 0, 0)
			local left = max(0, (room.h or 0) - y)
			if room.w < least then
				main:measure(room.w, left * 3 / 5)
				main:put(0, y)
				side:measure(room.w, left * 2 / 5)
				side:put(0, y + left * 3 / 5)
			else
				main:measure(room.w - wide, left)
				main:put(room.rtl and wide or 0, y)
				side:measure(wide, left)
				side:put(room.rtl and 0 or room.w - wide, y)
			end
			return room.w, y + left
		end,
	}
end
--: is_function(M.beside_main, { Number, Number }, { elements.Arrange })

-- Children side by side in reading direction, vertically centered. If there isn't enough space, they get narrower,
-- each in proportion to how much it can shrink.
function M.row(gap, shares)
	--: is(gap, Number)
	--: is(shares, Optional(List(Number)))
	return {
		widths = function(children)
			local narrow, wide = max(0, children.count - 1) * gap, max(0, children.count - 1) * gap
			for i = 1, children.count do
				local child = children.at(i)
				local n, w = child:widths()
				narrow, wide = narrow + n, wide + w
			end
			return narrow, wide
		end,
		place = function(children, room)
			local least, most, all = max(0, children.count - 1) * gap, max(0, children.count - 1) * gap, 0
			for i = 1, children.count do
				local child = children.at(i)
				local n, w = child:widths()
				least, most, all = least + n, most + w, all + (shares and shares[i] or 0)
			end
			local give = most > least and min(1, max(0, most - room.w) / (most - least)) or 0
			local spare = max(0, room.w - most)
			local height, widths, owns, heights = 0, {}, {}, {}
			--: is(widths, List(Number))
			--: is(owns, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local child = children.at(i)
				local n, w = child:widths()
				local given = w - (w - n) * give + (all > 0 and spare * (shares and shares[i] or 0) / all or 0)
				local own, h = child:measure(given, room.h)
				widths[i], owns[i], heights[i], height = given, own, h, max(height, h)
			end
			local x = 0
			for i = 1, children.count do
				local child = children.at(i)
				local w, h = widths[i] or 0, heights[i] or 0
				child:put(room.rtl and room.w - x - (owns[i] or 0) or x, (height - h) / 2)
				x = x + w + gap
			end
			return all > 0 and room.w or min(room.w, x - gap), height
		end,
	}
end
--: is_function(M.row, { Number, Optional(List(Number)) }, { elements.Arrange })

-- The last child determines the size, with a margin around it; the others are behind it and fill that size.
function M.behind(across, down)
	--: is(across, Number)
	--: is(down, Number)
	return {
		widths = function(children)
			if children.count == 0 then return 0, 0 end
			local child = children.at(children.count)
			local n, w = child:widths()
			return n + 2 * across, w + 2 * across
		end,
		place = function(children, room)
			if children.count == 0 then return 0, 0 end
			local child = children.at(children.count)
			local w, h = child:measure(max(0, room.w - 2 * across), room.h and max(0, room.h - 2 * down) or nil)
			child:put(across, down)
			w, h = w + 2 * across, max(room.h or 0, h + 2 * down)
			for i = 1, children.count - 1 do
				local other = children.at(i)
				other:measure(w, h)
				other:put(0, 0)
			end
			return w, h
		end,
	}
end
--: is_function(M.behind, { Number, Number }, { elements.Arrange })

-- For a view: items below each other. Starts at an item whose position is known and continues in both directions until the view is
-- full. So it doesn't need the heights of invisible items, and visible items don't move when such a height turns out to be
-- different. While scrolling, it measures at most one view height of the skipped items. The rest is assumed to have their average
-- height, because nothing that was visible before remains visible anyway.
-- lead, tail: space before the first and after the last item, which scrolls with them.
local function lines(items, room, index, offset, lead, tail)
	--: is(items, elements.Items)
	--: is(room, elements.Room)
	--: is(index, Number)
	--: is(offset, Number)
	--: is(lead, Number)
	--: is(tail, Number)
	local height, count, over = room.h or 0, items.count, room.over or 0
	if count == 0 then return 1, 0 end
	index = max(1, min(index, count))
	local function height_of(i)
		--: is(i, Number)
		local _, h = items.at(i):measure(room.w, nil)
		return h
	end
	while true do
		local passed, past = 0, 0
		while offset > 0 and index > 1 do
			index = index - 1
			local h = height_of(index)
			offset, past, passed = offset - h, past + h, passed + 1
			if past >= height and offset > 0 then
				local skip = min(index - 1, floor(offset * passed / past))
				index, offset, past = index - skip, offset - skip * past / passed, -huge
			end
		end
		offset = min(offset, index == 1 and lead + over or 0)
		local first, first_offset, y = index, offset, offset
		passed, past = 0, 0
		while index <= count and y < height do
			local child = items.at(index)
			local w, h = child:measure(room.w, nil)
			-- Narrower items are aligned to the side where reading starts.
			child:put(room.rtl and room.w - w or 0, y)
			y, index, past, passed = y + h, index + 1, past + h, passed + 1
			if past >= height and y < 0 then
				local skip = min(count - index, floor(-y * passed / past))
				index, y, past = index + skip, y + skip * past / passed, -huge
			end
			if y <= 0 and index <= count then first, first_offset = index, y end
		end
		if index > count then y = y + tail + (room.under or 0) end
		if y >= height or first == 1 and first_offset >= lead then return first, first_offset end
		-- The content ends above the bottom of the view although there is more above.
		index, offset = first, first_offset + height - y
	end
end
--: is_function(lines, { elements.Items, elements.Room, Number, Number, Number, Number }, { Number, Number })

-- columns(room) -> the number of columns.
local function by_columns(columns)
	--: is(columns, Function({ elements.Room }, { Number }))
	return function(key, room, seen, index, count)
		return steps(key, columns(room), room.rtl, seen, index, count)
	end
end
--: is_function(by_columns, { Function({ elements.Room }, { Number }) }, { Function({ String, elements.Room, Number, Number, Number }, { Optional(Number) }) })

-- Several items side by side, as an item for lines(). below: the space below it.
local Line = {}
Line.__index = Line

function Line:widths() return 0, self.w end
function Line:least() return nil, 0 end
--: is_function(Line.least, { Line }, { Optional(Number), Number })

function Line:measure(w, _)
	--: is(w, Number)
	--: is(_, Optional(Number))
	local high, same, items = 0, true, self.items
	--: is(items, elements.Items)
	for i = self.first, self.last do
		local _, h = items.at(i):measure(self.w, nil)
		same = same and (i == self.first or h == high)
		high = max(high, h)
	end
	self.high = not same and high or nil
	return w, high + self.below
end
--: is_function(Line.measure, { Line, Number, Optional(Number) }, { Number, Number })

function Line:put(_, y)
	--: is(_, Number)
	--: is(y, Number)
	for i = self.first, self.last do
		local column = i - self.first
		-- Items narrower than the column are aligned to the side where reading starts.
		local child = self.items.at(i)
		local w = child:measure(self.w, self.high)
		child:put((self.rtl and self.n - 1 - column or column) * (self.w + self.gap) + (self.rtl and self.w - w or 0), y)
	end
end
function Line:content() return nil end
--: is_function(Line.content, { Line }, { Optional(Number) })
--: extends(Line, elements.Child)
local function as_child(line) return line end
--: is_function(as_child, { Line }, { elements.Child })

-- For a view: items in as many equal columns of at least `least` as fit, each row as high as
-- its highest item; without `least`, a single column. ui.lays.tiles and ui.lays.down do the same for few items.
-- lead, tail: space above and below all of them.
function M.grid(least, gap, lead, tail)
	--: is(least, Optional(Number))
	--: is(gap, Number)
	--: is(lead, Optional(Number))
	--: is(tail, Optional(Number))
	local before, after = lead or 0, tail or 0
	local function columns(room)
		--: is(room, elements.Room)
		return least and max(1, floor((room.w + gap) / (least + gap) + 1e-6)) or 1
	end
	return { by = by_columns(columns), lead = before, tail = after, fill = function(items, room, index, offset)
		local n, count = columns(room), items.count
		if n == 1 and gap == 0 then return lines(items, room, index, offset, before, after) end
		local w, rows, made = (room.w - (n - 1) * gap) / n, ceil(count / n), {}
		--: is(made, Map(Number, elements.Child))
		local function line(row)
			local known = made[row]
			if known then return known end
			local child = as_child(setmetatable({ items = items, first = (row - 1) * n + 1, last = min(count, row * n), w = w,
				gap = gap, below = row < rows and gap or 0, rtl = room.rtl, n = n, high = nil }, Line))
			made[row] = child
			return child
		end
		--: is_function(line, { Number }, { elements.Child })
		local row, at = lines({ count = rows, at = line }, room, floor((index - 1) / n) + 1, offset, before, after)
		return (row - 1) * n + 1, at
	end }
end
--: is_function(M.grid, { Optional(Number), Number, Optional(Number), Optional(Number) }, { elements.Fill })

-- For a view with a single item that can be larger than the view, such as a text: at least as high as the view.
M.whole = { fill = function(items, room, _, offset)
	if items.count == 0 then return 1, 0 end
	local child, height = items.at(1), room.h or 0
	local _, h = child:measure(room.w, room.h)
	-- Never beyond its beginning, as a text with a gap above it looks wrong.
	offset = max(min(offset, 0), min(0, height - h) - (room.under or 0))
	child:put(0, offset)
	return 1, offset
end, by = function() return nil end }
--: is(M.whole, elements.Fill)

-- For the view of a plane, whose only item is as large as the scaled plane. w, h: in the plane's units; across: the horizontal
-- scroll bar; path: of the view; on(): the marks on the plane.
function M.plane(plane, w, h, across, path, on)
	--: is(plane, planes.Plane)
	--: is(w, Number)
	--: is(h, Number)
	--: is(across, bars.Bar)
	--: is(path, String)
	--: is(on, Function({}, { planes.On }))
	return { fill = function(items, room, _, offset)
		plane.changes:read("wanted")
		plane:follow(on())
		across.changes:read("wanted")
		local all, x, from = { w = room.w, h = room.h or 0 }, room.x or 0, across.wanted
		--: is(all, planes.Room)
		local wide, high = plane:size(w, h, all)
		if from then x, across.wanted = room.rtl and room.w - wide + from * wide or -from * wide, nil end
		local left, top
		left, top, room.x = plane:put(w, h, all, room.rtl, x, offset)
		-- put() may have changed the scale.
		wide, high = plane:size(w, h, all)
		local child = items.at(1)
		child:measure(wide, high)
		child:put(left, top)
		across:set(path, max(0, -left) / wide, min(wide, room.w - left) / wide)
		return 1, top
	end, by = function() return nil end }
end
--: is_function(M.plane, { planes.Plane, Number, Number, bars.Bar, String, Function({}, { planes.On }) }, { elements.Fill })

-- The content of a plane: its picture below all others, which are placed at these positions. w, h: of the plane.
function M.places_on(places, w, h)
	--: is(places, List(planes.Area))
	--: is(w, Number)
	--: is(h, Number)
	return {
		widths = function() return 0, 0 end,
		place = function(children, room)
			local wide, high = room.w, room.h or 0
			for i = 1, children.count do
				local child, at = children.at(i), places[i - 1]
				if at then
					child:measure(at.w * wide / w, at.h * high / h)
					child:put(at.x * wide / w, at.y * high / h)
				else
					child:measure(wide, high)
					child:put(0, 0)
				end
			end
			return wide, high
		end,
	}
end
--: is_function(M.places_on, { List(planes.Area), Number, Number }, { elements.Arrange })

local LINES = { up = -1, down = 1 }
--: is(LINES, Map(String, Number))

M.lines = { fill = function(items, room, index, offset) return lines(items, room, index, offset, 0, 0) end, by = function(key, _, seen)
	return LINES[key] or key == "page_down" and max(1, seen - 1) or key == "page_up" and -max(1, seen - 1) or nil
end }
--: is(M.lines, elements.Fill)

-- Positions a group above the others, limited to the bounds of the UI.

local function put_at(child, w, h, x, y, room)
	--: is(child, elements.Child)
	--: is(w, Number)
	--: is(h, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(room, elements.Room)
	child:put(max(0, min(x, room.w - w)), max(0, min(y, (room.h or 0) - h)))
end

local function size(child, least, room)
	--: is(child, elements.Child)
	--: is(least, Number)
	--: is(room, elements.Room)
	local _, wide = child:widths()
	local w = min(room.w, max(least, wide))
	local cw, ch = child:measure(w, nil)
	if room.h and ch > room.h then cw, ch = child:measure(w, room.h) end
	return cw, ch
end
--: is_function(size, { elements.Child, Number, elements.Room }, { Number, Number })

-- Below the element it belongs to, or above if there's only space there; at least as wide as that element.
function M.below(child, around, room)
	--: is(child, elements.Child)
	--: is(around, controls.Box)
	--: is(room, elements.Room)
	local w, h = size(child, around.w, room)
	local y, high = around.y + around.h, room.h or 0
	if y + h > high and around.y - h >= 0 then y = around.y - h end
	put_at(child, w, h, room.rtl and around.x + around.w - w or around.x, y, room)
end

-- After the element in reading direction, or before it if there's only space there: for submenus.
function M.beside(child, around, room)
	--: is(child, elements.Child)
	--: is(around, controls.Box)
	--: is(room, elements.Room)
	local w, h = size(child, 0, room)
	local left, right = around.x - w, around.x + around.w
	local x = right
	if room.rtl and left >= 0 or right + w > room.w and left >= 0 then x = left end
	put_at(child, w, h, x, around.y, room)
end

-- With its corner at a point in the element: for context menus.
function M.at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	return function(child, around, room)
		local w, h = size(child, 0, room)
		put_at(child, w, h, around.x + x - (room.rtl and w or 0), around.y + y, room)
	end
end
--: is_function(M.at, { Number, Number }, { Function({ elements.Child, controls.Box, elements.Room }, {}) })

function M.middle(child, _, room)
	--: is(child, elements.Child)
	--: is(room, elements.Room)
	local w, h = size(child, 0, room)
	put_at(child, w, h, (room.w - w) / 2, ((room.h or 0) - h) / 2, room)
end

return M
