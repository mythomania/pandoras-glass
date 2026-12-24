-- Arrangements: ordinary functions. Whoever needs another one writes it; nothing else has to know.
local elements = require("ui.elements")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge

-- shares: how much of the room that is left over each child gets, by number; those without one get what they need.

-- Children one below the other.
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

-- Children side by side, from where the person starts to read, centered on each other. What doesn't fit gets narrower,
-- each in proportion to how much it can.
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

-- The last child decides the size, with a margin around it; the others lie behind it and fill that.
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

-- For a view: items one below the other. It starts at an item whose place is known and goes both ways until the view is
-- full, so it never needs the height of an item that isn't seen, and nothing seen moves when such a height turns out
-- different. Only what is scrolled past counts, and of that no more than one view: whoever goes further than that sees
-- nothing that was there before, so the rest is taken to be as high as those were on average.
local function lines(items, room, index, offset)
	--: is(items, elements.Items)
	--: is(room, elements.Room)
	--: is(index, Number)
	--: is(offset, Number)
	local height, count = room.h or 0, items.count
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
		offset = min(offset, 0)
		local first, first_offset, y = index, offset, offset
		passed, past = 0, 0
		while index <= count and y < height do
			local child = items.at(index)
			local _, h = child:measure(room.w, nil)
			child:put(0, y)
			y, index, past, passed = y + h, index + 1, past + h, passed + 1
			if past >= height and y < 0 then
				local skip = min(count - index, floor(-y * passed / past))
				index, y, past = index + skip, y + skip * past / passed, -huge
			end
			if y <= 0 and index <= count then first, first_offset = index, y end
		end
		if y >= height or first == 1 and first_offset == 0 then return first, first_offset end
		-- The end is above the bottom of the view, and there is more above.
		index, offset = first, first_offset + height - y
	end
end
--: is_function(lines, { elements.Items, elements.Room, Number, Number }, { Number, Number })

local LINES = { up = -1, down = 1 }
--: is(LINES, Map(String, Number))

M.lines = { fill = lines, by = function(key, _, seen)
	return LINES[key] or key == "page_down" and max(1, seen - 1) or key == "page_up" and -max(1, seen - 1) or nil
end }
--: is(M.lines, elements.Fill)

return M
