-- What is seen of a plane (ui.things): how large it is shown, and which part of it. Get one from ui.kept.
--
--   planes.new(saved) -> plane; saved: what out() gave some time, or nil
--   plane:shows() -> how many logical pixels a unit of the plane takes up
--   plane:fit("whole"): all of it is seen, but it isn't larger than it is; plane:fit("wide"): it is as wide as there is room
--   plane:by(factor, x, y): so many times as large. x, y: the place in what is seen that stays where it is; else its middle
--   plane:move(x, y): shows what is so many logical pixels further right and down
--   plane:ask(): it wants the focus
-- For who shows it:
--   plane:is(on) -> controls.Is
--   plane:follow(on): before put(): if another mark is the active one of its list, it is brought into sight
--   plane:stands(left, top): where it is by now, if that wasn't said by put() last, as browsers scroll by themselves
--   plane:size(w, h, room) -> how large all of it is there. w, h: in its units
--   plane:put(w, h, room, rtl, x, y) -> left, top, x: where it is by now, from where it was. x: the same as left from the side where
--     the person begins to read
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local lists = require("ui.list")
local looks = require("ui.looks")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local LEAST, MOST = 1 / 64, 32
-- For each press of a key.
local STEP = 1.25

--: Room = { w = Number, h = Number }
-- fits: nil if somebody has chosen a scale.
--: Saved = { fits = Optional(String), scale = Number }
--: Point = { x = Number, y = Number }
-- What stands on it. x, y, w, h: in the units of the plane, whole numbers. look: a rule that lies over that of marks; states: as for ui.things.
--: Mark = { key = String, look = Optional(looks.Rule), states = Optional(List(String)), x = Number, y = Number, w = Number, h = Number }
-- marks: a later one lies over those before it. list: which of them are chosen, by key, and what a press does.
--: On = { label = String, marks = Optional(List(Mark)), list = Optional(lists.ListBox) }

local Plane = {}
Plane.__index = Plane

-- shown: the scale at which it was put last, nil if it wasn't yet. at: what stays where it is; moved: what is still to be
-- moved; held: where the pointer holds it. left, top: where it is. sight: what is still to be brought into sight.
-- choice, followed: which of its marks was the active one was looked at last. pressed: the mark that was pressed here, which stays where it is.
-- changes: "" when it is shown at another scale, "wanted" for who shows it.
function M.new(saved)
	--: is(saved, Optional(Saved))
	local plane = setmetatable({ fits = saved and saved.fits, scale = saved and saved.scale or 1, shown = nil, at = nil, moved = nil, held = nil, left = 0, top = 0, sight = nil, choice = nil, followed = 0, pressed = nil, asks = false,
		changes = changes.new() }, Plane)
	--: is(plane.shown, Optional(Number))
	--: is(plane.at, Optional(Point))
	--: is(plane.moved, Optional(Point))
	--: is(plane.held, Optional(Point))
	--: is(plane.sight, Optional(Mark))
	--: is(plane.choice, Optional(choices.Choice))
	--: is(plane.pressed, Optional(String))
	if not saved then plane.fits = "whole" end
	return plane
end

function Plane:out()
	local out = { fits = self.fits, scale = self.scale }
	--: is(out, Saved)
	return out
end

function Plane:shows()
	self.changes:read("")
	return self.shown or self.scale
end

function Plane:fit(how)
	--: is(how, String)
	self.fits, self.at = how, nil
	self.changes:wrote("wanted")
end

function Plane:by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	local scale = self.fits and self.shown or self.scale
	self.fits, self.scale = nil, max(LEAST, min(MOST, scale * factor))
	local at = x and y and { x = x, y = y } or nil
	--: is(at, Optional(Point))
	self.at = at
	self.changes:wrote("wanted")
end

function Plane:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	local before = self.moved
	local moved = { x = x + (before and before.x or 0), y = y + (before and before.y or 0) }
	--: is(moved, Point)
	self.moved = moved
	self.changes:wrote("wanted")
end

function Plane:ask()
	self.asks = true
	self.changes:wrote("wanted")
end

local function scale_in(self, w, h, room)
	--: is(self, Plane)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, Room)
	if self.fits == "whole" then return min(1, room.w / w, room.h / h) end
	return self.fits == "wide" and room.w / w or self.scale
end
--: is_function(scale_in, { Plane, Number, Number, Room }, { Number })

function Plane:size(w, h, room)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, Room)
	local scale = scale_in(self, w, h, room)
	return w * scale, h * scale
end

-- Where something begins that is so long: in the middle, or so that there's no room beside it.
local function within(at, long, room)
	--: is(at, Number)
	--: is(long, Number)
	--: is(room, Number)
	if long <= room then return (room - long) / 2 end
	return max(room - long, min(0, floor(at + 0.5)))
end

-- The nearest place to at where what is there from `from` on is seen, or if it's longer than the room, nothing but it.
local function into(at, from, long, room)
	--: is(at, Number)
	--: is(from, Number)
	--: is(long, Number)
	--: is(room, Number)
	local a, b = -from, room - from - long
	return max(min(a, b), min(max(a, b), at))
end

function Plane:follow(on)
	--: is(on, On)
	local list = on.list
	if not list then return end
	local choice, pressed = list.o.choice, self.pressed
	local active, asked = choice:the_active()
	if self.choice == choice and self.followed == asked then return end
	local is_new = self.choice ~= choice
	self.choice, self.followed, self.pressed = choice, asked, nil
	-- What was active before is where it was then.
	if is_new or not active or active == pressed then return end
	for _, mark in ipairs(on.marks or {}) do
		if mark.key == active then self.sight = mark end
	end
end

function Plane:put(w, h, room, rtl, x, y)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, Room)
	--: is(rtl, Boolean)
	--: is(x, Number)
	--: is(y, Number)
	local scale, was, at, moved = scale_in(self, w, h, room), self.shown, self.at, self.moved
	local wide, high = w * scale, h * scale
	if was and was ~= scale then
		local stays_x, stays_y = at and at.x or room.w / 2, at and at.y or room.h / 2
		if rtl then stays_x = room.w - stays_x end
		x, y = stays_x - (stays_x - x) * scale / was, stays_y - (stays_y - y) * scale / was
	end
	if moved then x, y = x + (rtl and moved.x or -moved.x), y - moved.y end
	local sight = self.sight
	if sight then
		x = into(x, (rtl and w - sight.x - sight.w or sight.x) * scale, sight.w * scale, room.w)
		y = into(y, sight.y * scale, sight.h * scale, room.h)
	end
	self.at, self.moved, self.sight = nil, nil, nil
	if was ~= scale then
		self.shown = scale
		self.changes:wrote("")
	end
	x, y = within(x, wide, room.w), within(y, high, room.h)
	self.left, self.top = rtl and room.w - x - wide or x, y
	return self.left, self.top, x
end

function Plane:stands(left, top)
	--: is(left, Number)
	--: is(top, Number)
	self.left, self.top = left, top
end

function Plane:is(on)
	--: is(on, On)
	return {
		role = "group", name = on.label, focusable = true, asks = self.asks,
		focused = function(got) if got then self.asks = false end end,
		key = function(e)
			if e.ctrl or e.alt or e.super then return false end
			if e.text == "+" then self:by(STEP) elseif e.text == "-" then self:by(1 / STEP) elseif e.text == "0" then self:fit("whole") else return false end
			return true
		end,
		-- A wheel's step is about as much as a press of a key; two fingers on a touchpad come in many small ones.
		zoom = function(dy, x, y) self:by(1.01 ^ -max(-20, min(20, dy)), x, y) end,
		press = function(p)
			local list, marks, scale = on.list, on.marks or {}, self.shown or 1
			local x, y = (p.x - self.left) / scale, (p.y - self.top) / scale
			for i = #marks, 1, -1 do
				local mark = marks[i]
				if list and mark and x >= mark.x and y >= mark.y and x < mark.x + mark.w and y < mark.y + mark.h then
					self.pressed = mark.key
					local press = list:option(mark.key).press
					if press then press(p) end
					return
				end
			end
		end,
		drag = function(d)
			local held = self.held
			if held and not d.start then self:move(held.x - d.x, held.y - d.y) end
			local at = { x = d.x, y = d.y }
			--: is(at, Point)
			self.held = at
		end,
	}
end
--: is_function(Plane.is, { Plane, On }, { controls.Is })

M.Plane = Plane

return M
