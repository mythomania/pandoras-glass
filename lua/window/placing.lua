-- Where a popup goes, for systems where the program says it itself; a Wayland compositor does it by the same rules (xdg_positioner).
--
--   placing.place(place, rect, room) -> x, y, w, h: of the popup without its margin. rect: what it belongs to; room: where it may lie. All of them, and place's own
--     numbers, are pixels of the screen
local popups = require("window.popup")

--: local Rect = popups.Rect
--: local Place = popups.Place
-- One direction. at: which point of what it belongs to, and to: to which side of that it lies: -1, 0 or 1
--: Line = { from = Number, size = Number, at = Number, to = Number, off = Number, own = Number, low = Number, high = Number }

local M = {}

local function side(name, low, high)
	--: is(name, String); is(low, String); is(high, String)
	return name:find(low, 1, true) and -1 or name:find(high, 1, true) and 1 or 0
end

local function begins(line, at, to, off)
	--: is(line, Line)
	--: is(at, Number); is(to, Number); is(off, Number)
	return line.from + line.size * (at + 1) / 2 + line.own * (to - 1) / 2 + off
end

local function along(line, may)
	--: is(line, Line)
	--: is(may, Map(String, Boolean))
	local low, high, size = line.low, line.high, line.own
	local function fits(start)
		--: is(start, Number)
		return start >= low and start + size <= high
	end
	local start = begins(line, line.at, line.to, line.off)
	if may.flip and not fits(start) then
		local other = begins(line, -line.at, -line.to, -line.off)
		if fits(other) then start = other end
	end
	-- The beginning counts if there isn't room for all of it.
	if may.slide then start = math.max(low, math.min(start, high - size)) end
	if may.resize and not fits(start) then
		local finish = math.min(start + size, high)
		start = math.max(start, low)
		size = math.max(1, finish - start)
	end
	return math.floor(start + 0.5), math.floor(size + 0.5)
end
--: is_function(along, { Line, Map(String, Boolean) }, { Number, Number })

function M.place(place, rect, room)
	--: is(place, Place)
	--: is(rect, Rect); is(room, Rect)
	local across, down = {}, {}
	--: is(across, Map(String, Boolean)); is(down, Map(String, Boolean))
	for _, name in ipairs(place.adjust or {}) do
		local what, axis = name:match("^(%a+)_([xy])$")
		if what then (axis == "x" and across or down)[what] = true end
	end
	local x, w = along({ from = rect.x, size = rect.w, at = side(place.anchor, "left", "right"), to = side(place.gravity, "left", "right"), off = place.dx or 0, own = place.w,
		low = room.x, high = room.x + room.w }, across)
	local y, h = along({ from = rect.y, size = rect.h, at = side(place.anchor, "top", "bottom"), to = side(place.gravity, "top", "bottom"), off = place.dy or 0, own = place.h,
		low = room.y, high = room.y + room.h }, down)
	return x, y, w, h
end
--: is_function(M.place, { Place, Rect, Rect }, { Number, Number, Number, Number })

return M
