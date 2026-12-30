-- Computes the position of a popup, for systems where the program does that. A Wayland compositor uses the same rules (xdg_positioner).
--
--   placing.place(place, rect, room) -> x, y, w, h: of the popup without its margin. rect: the anchor rectangle; room: the allowed area. These, and the numbers in place, are screen pixels
local popups = require("window.popup")

--: local Rect = popups.Rect
--: local Place = popups.PopupPlacement
-- One axis. at: the anchor point on the rectangle; to: on which side of that point the popup lies: each -1, 0 or 1
--: Line = { from = Number, size = Number, at = Number, to = Number, off = Number, own = Number, low = Number, high = Number }

local M = {}

local function side(name, low, high)
	--: is(name, String); is(low, String); is(high, String)
	--: returns(Number)
	return name:find(low, 1, true) and -1 or name:find(high, 1, true) and 1 or 0
end

local function begins(line, at, to, off)
	--: is(line, Line)
	--: is(at, Number); is(to, Number); is(off, Number)
	--: returns(Number)
	return line.from + line.size * (at + 1) / 2 + line.own * (to - 1) / 2 + off
end

local function along(line, may)
	--: is(line, Line)
	--: is(may, Map(String, Boolean))
	--: returns(Number, Number)
	local low, high, size = line.low, line.high, line.own
	local function fits(start)
		--: is(start, Number)
		--: returns(Boolean)
		return start >= low and start + size <= high
	end
	local start = begins(line, line.at, line.to, line.off)
	if may.flip and not fits(start) then
		local other = begins(line, -line.at, -line.to, -line.off)
		if fits(other) then start = other end
	end
	-- If it doesn't fit, its start stays visible.
	if may.slide then start = math.max(low, math.min(start, high - size)) end
	if may.resize and not fits(start) then
		local finish = math.min(start + size, high)
		start = math.max(start, low)
		size = math.max(1, finish - start)
	end
	return math.floor(start + 0.5), math.floor(size + 0.5)
end

function M.compute_popup_rect(place, rect, room)
	--: is(place, Place)
	--: is(rect, Rect); is(room, Rect)
	--: returns(Number, Number, Number, Number)
	local across, down = {}, {}
	--: is(across, Map(String, Boolean)); is(down, Map(String, Boolean))
	for _, name in ipairs(place.constraint_adjustments or {}) do
		local what, axis = name:match("^(%a+)_([xy])$")
		if what then (axis == "x" and across or down)[what] = true end
	end
	local x, w = along({ from = rect.x, size = rect.w, at = side(place.anchor, "left", "right"), to = side(place.gravity, "left", "right"), off = place.dx or 0, own = place.w,
		low = room.x, high = room.x + room.w }, across)
	local y, h = along({ from = rect.y, size = rect.h, at = side(place.anchor, "top", "bottom"), to = side(place.gravity, "top", "bottom"), off = place.dy or 0, own = place.h,
		low = room.y, high = room.y + room.h }, down)
	return x, y, w, h
end

return M
