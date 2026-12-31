-- Where a window about another thing goes, such as the metadata of a picture: next to that thing's window, so that both can be seen.
--
--   next_to(room, other, w, h) -> box, is_over. room: the free area of the screen; other: the window it's about; w, h: its preferred size. All in logical pixels, with the same origin
--     box: right of the other window, else left, below or above it. It gets narrower or lower if there is no room otherwise. is_over: there is no room on any side, so it's over the other window
local display_lists = require("draw.display_list")

local max, min = math.max, math.min

-- What is left free for the controls beside both windows: beside them, and below or above them.
local BESIDE, BELOW = 40, 44
-- It doesn't get smaller than this.
local LEAST_W, LEAST_H = 320, 160

--: local Rect = display_lists.LogicalRect

local function next_to(room, other, w, h)
	--: is(room, Rect); is(other, Rect); is(w, Number); is(h, Number)
	--: returns(Rect, Boolean)
	local right, bottom = other.x + other.width, other.y + other.height
	local free = { right = room.x + room.width - right - BESIDE, left = other.x - room.x - BESIDE, below = room.y + room.height - bottom - BELOW, above = other.y - room.y - BELOW } --: is(free, Map(String, Number))
	local function within(at, size, from, length)
		--: is(at, Number); is(size, Number); is(from, Number); is(length, Number)
		--: returns(Number)
		return max(from, min(at, from + length - size))
	end
	local function box_on(side, own_w, own_h)
		--: is(side, String); is(own_w, Number); is(own_h, Number)
		--: returns(Rect)
		local x, y = within(other.x, own_w, room.x, room.width), within(other.y, own_h, room.y, room.height)
		if side == "right" then x = right + BESIDE elseif side == "left" then x = other.x - BESIDE - own_w
		elseif side == "below" then y = bottom + BELOW else y = other.y - BELOW - own_h end
		local box = { x = x, y = y, width = own_w, height = own_h } --: is(box, Rect)
		return box
	end
	local best, most = nil, 0 --: is(best, Optional(Rect))
	for _, side in ipairs({ "right", "left", "below", "above" }) do
		local is_beside, there = side == "right" or side == "left", free[side] or 0
		local own_w, own_h = min(w, is_beside and there or room.width), min(h, is_beside and room.height or there)
		if own_w == w and own_h == h then return box_on(side, w, h), false end
		if own_w >= min(w, LEAST_W) and own_h >= min(h, LEAST_H) and own_w * own_h > most then best, most = box_on(side, own_w, own_h), own_w * own_h end
	end
	if best then return best, false end
	local over = { x = within(right - w, w, room.x, room.width), y = within(other.y, h, room.y, room.height), width = w, height = h } --: is(over, Rect)
	return over, true
end

return next_to
