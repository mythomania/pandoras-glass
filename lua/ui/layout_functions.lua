-- Layouts, as ordinary functions. Programs can write their own; nothing has to be registered.
local controls = require("ui.control")
local bars = require("ui.bar")
local elements = require("ui.elements")
local planes = require("ui.zoomable_plane")

local steps = require("ui.key_navigation_steps")

local M = {}

local ceil, floor, max, min, huge = math.ceil, math.floor, math.max, math.min, math.huge

-- shares: by child number, its fraction of the remaining space; children without one get the size they need.

-- Children below each other.
function M.column(gap, shares)
	--: is(gap, Number)
	--: is(shares, Optional(List(Number)))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local narrow, width = 0, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				narrow, width = max(narrow, n), max(width, w)
			end
			return narrow, width
		end,
		place_children = function(children, room)
			local taken, all = max(0, children.count - 1) * gap, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local share = shares and shares[i] or 0
				all = all + share
				if share == 0 or not room.height then
					local _, h = child:measure(room.width, nil)
					taken = taken + h
				end
			end
			local y, left = 0, max(0, (room.height or 0) - taken)
			for i = 1, children.count do
				local child = children.get_child(i)
				local share, h = shares and shares[i] or 0, nil
				if share > 0 and room.height then h = left * share / all end
				local w, ch = child:measure(room.width, h)
				child:set_position(room.is_right_to_left and room.width - w or 0, y)
				y = y + (h or ch) + gap
			end
			return room.width, max(0, y - gap)
		end,
	}
end

-- Three children: one that is always visible; one that fills the rest; and one beside that, with width `wide`, or below it if there is less space than `least`. All of them have a fixed height then.
function M.beside_main(width, least)
	--: is(width, Number)
	--: is(least, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local least_w, most_w = children.get_child(1):measure_intrinsic_widths()
			return least_w, most_w
		end,
		place_children = function(children, room)
			local top, main, side = children.get_child(1), children.get_child(2), children.get_child(3)
			local w, y = top:measure(room.width, nil)
			top:set_position(room.is_right_to_left and room.width - w or 0, 0)
			local left = max(0, (room.height or 0) - y)
			if room.width < least then
				main:measure(room.width, left * 3 / 5)
				main:set_position(0, y)
				side:measure(room.width, left * 2 / 5)
				side:set_position(0, y + left * 3 / 5)
			else
				main:measure(room.width - width, left)
				main:set_position(room.is_right_to_left and width or 0, y)
				side:measure(width, left)
				side:set_position(room.is_right_to_left and 0 or room.width - width, y)
			end
			return room.width, y + left
		end,
	}
end

-- Children side by side in reading direction, vertically centered. If there isn't enough space, they get narrower,
-- each in proportion to how much it can shrink.
function M.row(gap, shares)
	--: is(gap, Number)
	--: is(shares, Optional(List(Number)))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			local narrow, width = max(0, children.count - 1) * gap, max(0, children.count - 1) * gap
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				narrow, width = narrow + n, width + w
			end
			return narrow, width
		end,
		place_children = function(children, room)
			local least, most, all = max(0, children.count - 1) * gap, max(0, children.count - 1) * gap, 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				least, most, all = least + n, most + w, all + (shares and shares[i] or 0)
			end
			local give = most > least and min(1, max(0, most - room.width) / (most - least)) or 0
			local spare = max(0, room.width - most)
			local height, widths, owns, heights = 0, {}, {}, {}
			--: is(widths, List(Number))
			--: is(owns, List(Number))
			--: is(heights, List(Number))
			for i = 1, children.count do
				local child = children.get_child(i)
				local n, w = child:measure_intrinsic_widths()
				local given = w - (w - n) * give + (all > 0 and spare * (shares and shares[i] or 0) / all or 0)
				local own, h = child:measure(given, room.height)
				widths[i], owns[i], heights[i], height = given, own, h, max(height, h)
			end
			local x = 0
			for i = 1, children.count do
				local child = children.get_child(i)
				local w, h = widths[i] or 0, heights[i] or 0
				child:set_position(room.is_right_to_left and room.width - x - (owns[i] or 0) or x, (height - h) / 2)
				x = x + w + gap
			end
			return all > 0 and room.width or min(room.width, x - gap), height
		end,
	}
end

-- The last child determines the size, with a margin around it; the others are behind it and fill that size.
function M.padded_with_background(across, down)
	--: is(across, Number)
	--: is(down, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function(children)
			if children.count == 0 then return 0, 0 end
			local child = children.get_child(children.count)
			local n, w = child:measure_intrinsic_widths()
			return n + 2 * across, w + 2 * across
		end,
		place_children = function(children, room)
			if children.count == 0 then return 0, 0 end
			local child = children.get_child(children.count)
			local w, h = child:measure(max(0, room.width - 2 * across), room.height and max(0, room.height - 2 * down) or nil)
			child:set_position(across, down)
			w, h = w + 2 * across, max(room.height or 0, h + 2 * down)
			for i = 1, children.count - 1 do
				local other_child = children.get_child(i)
				other_child:measure(w, h)
				other_child:set_position(0, 0)
			end
			return w, h
		end,
	}
end

-- For a view: items below each other. Starts at an item whose position is known and continues in both directions until the view is
-- full. So it doesn't need the heights of invisible items, and visible items don't move when such a height turns out to be
-- different. While scrolling, it measures at most one view height of the skipped items. The rest is assumed to have their average
-- height, because nothing that was visible before remains visible anyway.
-- lead, tail: space before the first and after the last item, which scrolls with them.
local function lines(items, room, index, offset, lead, tail)
	--: is(items, elements.LayoutChildren)
	--: is(room, elements.AvailableSpace)
	--: is(index, Number)
	--: is(offset, Number)
	--: is(lead, Number)
	--: is(tail, Number)
	--: returns(Number, Number)
	local height, count, over = room.height or 0, items.count, room.max_overscroll_before or 0
	if count == 0 then return 1, 0 end
	index = max(1, min(index, count))
	local function height_of(i)
		--: is(i, Number)
		--: returns(Number)
		local _, h = items.get_child(i):measure(room.width, nil)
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
			local child = items.get_child(index)
			local w, h = child:measure(room.width, nil)
			-- Narrower items are aligned to the side where reading starts.
			child:set_position(room.is_right_to_left and room.width - w or 0, y)
			y, index, past, passed = y + h, index + 1, past + h, passed + 1
			if past >= height and y < 0 then
				local skip = min(count - index, floor(-y * passed / past))
				index, y, past = index + skip, y + skip * past / passed, -huge
			end
			if y <= 0 and index <= count then first, first_offset = index, y end
		end
		if index > count then y = y + tail + (room.max_overscroll_after or 0) end
		if y >= height or first == 1 and first_offset >= lead then return first, first_offset end
		-- The content ends above the bottom of the view although there is more above.
		index, offset = first, first_offset + height - y
	end
end

-- columns(room) -> the number of columns.
local function by_columns(columns)
	--: is(columns, Function({ elements.AvailableSpace }, { Number }))
	--: returns(Function({ String, elements.AvailableSpace, Number, Number, Number }, { Optional(Number) }))
	return function(key, room, seen, index, count)
		return steps(key, columns(room), room.is_right_to_left, seen, index, count)
	end
end

-- Several items side by side, as an item for lines(). below: the space below it.
local Line = {}
Line.__index = Line

function Line:measure_intrinsic_widths() return 0, self.w end
function Line:get_min_and_empty_width()
	--: returns(Optional(Number), Number)
	return nil, 0
end

function Line:measure(w, _)
	--: is(w, Number)
	--: is(_, Optional(Number))
	--: returns(Number, Number)
	local height, same, items = 0, true, self.items
	--: is(items, elements.LayoutChildren)
	for i = self.first, self.last do
		local _, h = items.get_child(i):measure(self.w, nil)
		same = same and (i == self.first or h == height)
		height = max(height, h)
	end
	self.high = not same and height or nil
	return w, height + self.below
end

function Line:set_position(_, y)
	--: is(_, Number)
	--: is(y, Number)
	--: returns()
	for i = self.first, self.last do
		local column = i - self.first
		-- Items narrower than the column are aligned to the side where reading starts.
		local child = self.items.get_child(i)
		local w = child:measure(self.w, self.high)
		child:set_position((self.rtl and self.n - 1 - column or column) * (self.w + self.gap) + (self.rtl and self.w - w or 0), y)
	end
end
function Line:get_content_height()
	--: returns(Optional(Number))
	return nil
end
--: extends(Line, elements.LayoutChild)
local function as_child(line)
	--: is(line, Line)
	--: returns(elements.LayoutChild)
	return line
end

-- For a view: items in as many equal columns of at least `least` as fit, each row as high as
-- its highest item; without `least`, a single column. ui.layouts.tile_grid and ui.layouts.column do the same for few items.
-- lead, tail: space above and below all of them.
function M.grid(least, gap, lead, tail)
	--: is(least, Optional(Number))
	--: is(gap, Number)
	--: is(lead, Optional(Number))
	--: is(tail, Optional(Number))
	--: returns(elements.ScrollingLayout)
	local before, after = lead or 0, tail or 0
	local function columns(room)
		--: is(room, elements.AvailableSpace)
		--: returns(Number)
		return least and max(1, floor((room.width + gap) / (least + gap) + 1e-6)) or 1
	end
	return { find_item_delta_for_key = by_columns(columns), leading_space_px = before, trailing_space_px = after, place_visible_items = function(items, room, index, offset)
		local n, count = columns(room), items.count
		if n == 1 and gap == 0 then return lines(items, room, index, offset, before, after) end
		local w, rows, made = (room.width - (n - 1) * gap) / n, ceil(count / n), {}
		--: is(made, Map(Number, elements.LayoutChild))
		local function line(row)
			--: is(row, Number)
			--: returns(elements.LayoutChild)
			local known = made[row]
			if known then return known end
			local child = as_child(setmetatable({ items = items, first = (row - 1) * n + 1, last = min(count, row * n), w = w,
				gap = gap, below = row < rows and gap or 0, rtl = room.is_right_to_left, n = n, high = nil }, Line))
			made[row] = child
			return child
		end
		local row, at = lines({ count = rows, get_child = line }, room, floor((index - 1) / n) + 1, offset, before, after)
		return (row - 1) * n + 1, at
	end }
end

-- For a view with a single item that can be larger than the view, such as a text: at least as high as the view.
M.single_item_layout = { place_visible_items = function(items, room, _, offset)
	if items.count == 0 then return 1, 0 end
	local child, height = items.get_child(1), room.height or 0
	local _, h = child:measure(room.width, room.height)
	-- Never beyond its beginning, as a text with a gap above it looks wrong.
	offset = max(min(offset, 0), min(0, height - h) - (room.max_overscroll_after or 0))
	child:set_position(0, offset)
	return 1, offset
end, find_item_delta_for_key = function() return nil end }
--: is(M.single_item_layout, elements.ScrollingLayout)

-- For the view of a plane, whose only item is as large as the scaled plane. w, h: in the plane's units; across: the horizontal
-- scroll bar; path: of the view; on(): the marks on the plane.
function M.plane(plane, w, h, across, path, on)
	--: is(plane, planes.Plane)
	--: is(w, Number)
	--: is(h, Number)
	--: is(across, bars.ScrollBarState)
	--: is(path, String)
	--: is(on, Function({}, { planes.On }))
	--: returns(elements.ScrollingLayout)
	return { place_visible_items = function(items, room, _, offset)
		plane.changes:read("wanted")
		plane:follow(on())
		across.changes:read("wanted")
		local all, x, from = { w = room.width, h = room.height or 0 }, room.horizontal_scroll_position or 0, across.requested_visible_start
		--: is(all, planes.ViewSize)
		local width, height = plane:size(w, h, all)
		if from then x, across.requested_visible_start = room.is_right_to_left and room.width - width + from * width or -from * width, nil end
		local left, top
		left, top, room.horizontal_scroll_position = plane:update_layout(w, h, all, room.is_right_to_left, x, offset)
		-- put() may have changed the scale.
		width, height = plane:size(w, h, all)
		local child = items.get_child(1)
		child:measure(width, height)
		child:set_position(left, top)
		across:set_visible_range(path, max(0, -left) / width, min(width, room.width - left) / width)
		return 1, top
	end, find_item_delta_for_key = function() return nil end }
end

-- The content of a plane: its picture below all others, which are placed at these positions. w, h: of the plane.
function M.places_on(places, w, h)
	--: is(places, List(planes.Area))
	--: is(w, Number)
	--: is(h, Number)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return 0, 0 end,
		place_children = function(children, room)
			local width, height = room.width, room.height or 0
			for i = 1, children.count do
				local child, at = children.get_child(i), places[i - 1]
				if at then
					child:measure(at.w * width / w, at.h * height / h)
					child:set_position(at.x * width / w, at.y * height / h)
				else
					child:measure(width, height)
					child:set_position(0, 0)
				end
			end
			return width, height
		end,
	}
end

local LINES = { up = -1, down = 1 }
--: is(LINES, Map(String, Number))

M.lines = { place_visible_items = function(items, room, index, offset) return lines(items, room, index, offset, 0, 0) end, find_item_delta_for_key = function(key, _, seen)
	return LINES[key] or key == "page_down" and max(1, seen - 1) or key == "page_up" and -max(1, seen - 1) or nil
end }
--: is(M.lines, elements.ScrollingLayout)

-- Positions a group above the others, limited to the bounds of the UI.

local function put_at(child, w, h, x, y, room)
	--: is(child, elements.LayoutChild)
	--: is(w, Number)
	--: is(h, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: is(room, elements.AvailableSpace)
	--: returns()
	child:set_position(max(0, min(x, room.width - w)), max(0, min(y, (room.height or 0) - h)))
end

local function size(child, least, room)
	--: is(child, elements.LayoutChild)
	--: is(least, Number)
	--: is(room, elements.AvailableSpace)
	--: returns(Number, Number)
	local _, width = child:measure_intrinsic_widths()
	local w = min(room.width, max(least, width))
	local cw, ch = child:measure(w, nil)
	if room.height and ch > room.height then cw, ch = child:measure(w, room.height) end
	return cw, ch
end

-- Below the element it belongs to, or above if there's only space there; at least as wide as that element.
function M.place_below(child, around, room)
	--: is(child, elements.LayoutChild)
	--: is(around, controls.Box)
	--: is(room, elements.AvailableSpace)
	--: returns()
	local w, h = size(child, around.width, room)
	local y, height = around.y + around.height, room.height or 0
	if y + h > height and around.y - h >= 0 then y = around.y - h end
	put_at(child, w, h, room.is_right_to_left and around.x + around.width - w or around.x, y, room)
end

-- After the element in reading direction, or before it if there's only space there: for submenus.
function M.place_beside(child, around, room)
	--: is(child, elements.LayoutChild)
	--: is(around, controls.Box)
	--: is(room, elements.AvailableSpace)
	--: returns()
	local w, h = size(child, 0, room)
	local left, right = around.x - w, around.x + around.width
	local x = right
	if room.is_right_to_left and left >= 0 or right + w > room.width and left >= 0 then x = left end
	put_at(child, w, h, x, around.y, room)
end

-- With its corner at a point in the element: for context menus.
function M.create_placement_at_point(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Function({ elements.LayoutChild, controls.Box, elements.AvailableSpace }, {}))
	return function(child, around, room)
		local w, h = size(child, 0, room)
		put_at(child, w, h, around.x + x - (room.is_right_to_left and w or 0), around.y + y, room)
	end
end

function M.middle(child, _, room)
	--: is(child, elements.LayoutChild)
	--: is(room, elements.AvailableSpace)
	--: returns()
	local w, h = size(child, 0, room)
	put_at(child, w, h, (room.width - w) / 2, ((room.height or 0) - h) / 2, room)
end

return M
