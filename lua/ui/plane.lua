-- What is seen of a plane (ui.things): how large it is shown, and which part of it. Get one from ui.kept.
--
--   planes.new(saved) -> plane; saved: what out() gave some time, or nil
--   plane:shows() -> how many logical pixels a unit of the plane takes up
--   plane:fit("whole"): all of it is seen, but it isn't larger than it is; plane:fit("all"): as large as all of it can be seen; plane:fit("wide"): it is as wide as there is room
--   plane:by(factor, x, y): so many times as large. x, y: the place in what is seen that stays where it is; else its middle
--   plane:move(x, y): shows what is so many logical pixels further right and down
--   plane:ask(): it wants the focus
--   plane:grows_with(frame): by() changes the size of the window along with what is seen, until nothing more fits on the screen; nil: it doesn't. frame: reshape(within, cannot): as window.window's.
--     after(ms, fn): calls it that much later
-- An area of it that a person gives, all in the units of the plane and whole:
--   plane:give(done, area): asks for one. area: nil, or one that is changed; done(area): once, with what became of it, or nil if they left it.
--     A new one is done when it's drawn: by dragging, or by a press on each of two opposite corners. By keyboard, an arrow or Enter begins with one in the
--     middle of what is seen; arrows move it, with Shift its right and lower edges; Enter is done, Escape leaves it. One that is changed is moved and
--     resized by dragging, too, and is only done by Enter or keep().
--   plane:gives() -> whether it is asked for one
--   plane:keep(), plane:leave(): as Enter and Escape
-- For who shows it:
--   plane:is(on) -> controls.Is
--   plane:follow(on): before put(): if another mark is the active one of its list, it is brought into sight
--   plane:stands(left, top): where it is by now, if that wasn't said by put() last, as browsers scroll by themselves
--   plane:let_go(): the pointer was taken away while something was drawn
--   plane:area() -> what is to be seen of the area, in its units, or nil
--   plane:size(w, h, room) -> how large all of it is there. w, h: in its units
--   plane:put(w, h, room, rtl, x, y) -> left, top, x: where it is by now, from where it was. x: the same as left from the side where
--     the person begins to read
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local lists = require("ui.list")
local looks = require("ui.looks")
local popups = require("window.popup")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local LEAST, MOST = 1 / 64, 32
-- For each press of a key.
local STEP = 1.25
-- Logical pixels: how far an arrow moves an area; how near to an edge of it one has it, with a mouse and with a finger; what is so small wasn't
-- drawn on purpose; how large the first of two corners is shown.
local WAY, NEAR, NEAR_FINGER, TINY, CORNER = 8, 6, 16, 4, 9
-- How narrow a window becomes at most, logical pixels, and how near to an edge of the room for windows it counts as being at it.
local NARROW, AT_EDGE = 24, 1.5
-- How long to wait for the size that a window was asked to have (ms).
local PATIENCE_MS = 200

--: Room = { w = Number, h = Number }
-- fits: nil if somebody has chosen a scale.
--: Saved = { fits = Optional(String), scale = Number }
--: Point = { x = Number, y = Number }
--: Area = { x = Number, y = Number, w = Number, h = Number }
-- left, right, top, bottom: the edges that go along with the pointer; all of them if it was had in the middle.
--: Grip = { left = Boolean, right = Boolean, top = Boolean, bottom = Boolean }
-- corner: the first of two that were pressed. from: where the pointer was put down, and was: the area then; nil if the plane goes along instead.
--: Giving = { done = Function({ Optional(Area) }, {}), is_new = Boolean, area = Optional(Area), corner = Optional(Point), from = Optional(Point), was = Optional(Area), grip = Optional(Grip) }
-- What stands on it. x, y, w, h: in the units of the plane, whole numbers. look: a rule that lies over that of marks; states: as for ui.things.
--: Mark = { key = String, look = Optional(looks.Rule), states = Optional(List(String)), x = Number, y = Number, w = Number, h = Number }
-- marks: a later one lies over those before it. list: which of them are chosen, by key, and what a press does.
--: On = { label = String, marks = Optional(List(Mark)), list = Optional(lists.ListBox) }

--: Within = Function({ popups.Rect }, { Optional(popups.Rect) })
--: Frame = { reshape = Function({ Within, Function({}, {}) }, {}), after = Function({ Number, Function({}, {}) }, {}) }
-- What is seen once the window has the size w, h: all of it, or at that scale and place.
--: Next = { scale = Number, left = Number, top = Number, w = Number, h = Number, is_whole = Boolean }
-- Zooming that waits for the window.
-- fits: as large as it is if there's room for that, whatever factor says.
--: Zooming = { factor = Number, x = Optional(Number), y = Optional(Number), fits = Boolean }

local NO_ROOM = { w = 0, h = 0 }
--: is(NO_ROOM, Room)

local Plane = {}
Plane.__index = Plane

-- shown: the scale at which it was put last, nil if it wasn't yet. at: what stays where it is; moved: what is still to be
-- moved; held: where the pointer holds it. left, top: where it is. sight: what is still to be brought into sight.
-- choice, followed: which of its marks was the active one was looked at last. pressed: the mark that was pressed here, which stays where it is.
-- w, h, room: as put() was told them last.
-- frame: see grows_with. next: what the window was asked for. zooming: what is asked for after that; is_asked: it's about to be. pans: whether there is more of it than is seen.
-- changes: "pans" when that changes, "" when it is shown at another scale, "wanted" for who shows it, "asks" when it wants the focus, "area" when that is another.
function M.new(saved)
	--: is(saved, Optional(Saved))
	local plane = setmetatable({ fits = saved and saved.fits, scale = saved and saved.scale or 1, shown = nil, at = nil, moved = nil, held = nil, left = 0, top = 0, sight = nil, choice = nil, followed = 0, pressed = nil, asks = false,
		giving = nil, w = 0, h = 0, room = NO_ROOM, frame = nil, next = nil, zooming = nil, is_asked = false, pans = false,
		changes = changes.new() }, Plane)
	--: is(plane.shown, Optional(Number))
	--: is(plane.at, Optional(Point))
	--: is(plane.moved, Optional(Point))
	--: is(plane.held, Optional(Point))
	--: is(plane.sight, Optional(Area))
	--: is(plane.choice, Optional(choices.Choice))
	--: is(plane.pressed, Optional(String))
	--: is(plane.giving, Optional(Giving))
	--: is(plane.room, Room)
	--: is(plane.frame, Optional(Frame)); is(plane.next, Optional(Next)); is(plane.zooming, Optional(Zooming))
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

function Plane:grows_with(frame)
	--: is(frame, Optional(Frame))
	self.frame = frame
end

-- One axis of within_room. at: the pointer; from: where the image begins; image: how large it will be; own: the window. room_from and room_to: as within_room's room.
-- Gives where the window begins, how large it is, and where the image begins in it.
local function along(at, from, by, image, own, was, room_from, room_to, keeps)
	--: is(at, Number); is(from, Number); is(by, Number); is(image, Number); is(own, Number); is(was, Number); is(room_from, Number); is(room_to, Number); is(keeps, Boolean)
	local start = at + (from - at) * by
	-- Somebody made the window smaller than the image although there was room: it stays like that until all of the image fits.
	if keeps and was > own + 1 and own < room_to - room_from - AT_EDGE then room_from, room_to = 0, own end
	local size = min(image, room_to - room_from)
	local first = floor(max(room_from, min(start, room_to - size)) + 0.5)
	size = max(NARROW, floor(size + 0.5))
	return first, size, min(0, max(start - first, size - image))
end
--: is_function(along, { Number, Number, Number, Number, Number, Number, Number, Number, Boolean }, { Number, Number, Number })

-- What a zoom makes of the window: as large as the image as long as that fits the room, so that the size depends on nothing but the scale, and zooming out takes back what zooming in did. What is under the pointer
-- stays there unless the room ends. room: with the window's top left as 0, 0.
local function within_room(self, zooming, room)
	--: is(self, Plane); is(zooming, Zooming); is(room, popups.Rect)
	local scale, own = self.shown or 1, self.room
	-- What is shown fits a window of whole pixels. Without the scale that was asked for, zooming in and out again would make it a little smaller each time.
	if abs(self.scale - scale) * min(self.w, self.h) <= 1 then scale = self.scale end
	local new = zooming.fits and min(1, room.w / self.w, room.h / self.h) or max(LEAST, min(MOST, scale * zooming.factor))
	local by, wide, high = new / scale, self.w * new, self.h * new
	local x, w, left = along(zooming.x or own.w / 2, self.left, by, wide, own.w, self.w * scale, room.x, room.x + room.w, not zooming.fits)
	local y, h, top = along(zooming.y or own.h / 2, self.top, by, high, own.h, self.h * scale, room.y, room.y + room.h, not zooming.fits)
	local wanted = { scale = new, left = left, top = top, w = w, h = h, is_whole = wide <= w + 1 and high <= h + 1 } --: is(wanted, Next)
	local box = { x = x, y = y, w = w, h = h } --: is(box, popups.Rect)
	return wanted, box
end
--: is_function(within_room, { Plane, Zooming, popups.Rect }, { Next, popups.Rect })

function Plane:zoom_window(frame)
	--: is(frame, Frame)
	self.is_asked = true
	local function taken()
		local zooming = self.zooming
		self.is_asked, self.zooming = false, nil
		return zooming
	end
	--: is_function(taken, {}, { Optional(Zooming) })
	frame.reshape(function(room)
		--: is(room, popups.Rect)
		local zooming = taken()
		if not zooming then return nil end
		local wanted, box = within_room(self, zooming, room)
		if box.x == 0 and box.y == 0 and box.w == self.room.w and box.h == self.room.h then
			self:in_place(zooming)
			return nil
		end
		self.next = wanted
		frame.after(PATIENCE_MS, function()
			if self.next ~= wanted then return end
			-- It has another size than it was asked to have, or still the same.
			self.next = nil
			self:in_place(zooming)
			self:zoom_again()
		end)
		return box
	end, function()
		local zooming = taken()
		if zooming then self:in_place(zooming) end
	end)
end

-- For what was asked for while it waited for the window.
function Plane:zoom_again()
	local frame = self.frame
	if frame and self.zooming and not self.next and not self.is_asked then self:zoom_window(frame) end
end

function Plane:by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	local frame, zooming = self.frame, self.zooming
	if not frame or self.giving or not self.shown then return self:scale_by(factor, x, y) end
	local new = { factor = (zooming and zooming.factor or 1) * factor, x = x, y = y, fits = false } --: is(new, Zooming)
	self:zoom(new)
end

function Plane:zoom(zooming)
	--: is(zooming, Zooming)
	local frame = self.frame
	if not frame then return end
	self.zooming = zooming
	if not self.next and not self.is_asked then self:zoom_window(frame) end
end

-- As large as it is, or if there's no room for that, as large as all of it can be seen.
function Plane:be_original()
	if not self.frame or self.giving or not self.shown then return self:fit("whole") end
	local new = { factor = 1, x = nil, y = nil, fits = true } --: is(new, Zooming)
	self:zoom(new)
end

-- What zooming comes to where the window stays as it is.
function Plane:in_place(zooming)
	--: is(zooming, Zooming)
	if zooming.fits then self:fit("whole") else self:scale_by(zooming.factor, zooming.x, zooming.y) end
end

-- Without the window.
function Plane:scale_by(factor, x, y)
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
	self.changes:wrote("asks")
end

-- Areas ------------------------------------------------------------------------------------------------

function Plane:give(done, area)
	--: is(done, Function({ Optional(Area) }, {}))
	--: is(area, Optional(Area))
	self:leave()
	local giving = { done = done, is_new = area == nil, area = area, corner = nil, from = nil, was = nil, grip = nil }
	--: is(giving, Giving)
	self.giving = giving
	if area then self.sight = area end
	self.changes:wrote("area")
	self.changes:wrote("asks")
	self:ask()
end

local function finish(self, area)
	--: is(self, Plane)
	--: is(area, Optional(Area))
	local giving = self.giving
	self.giving = nil
	self.changes:wrote("area")
	self.changes:wrote("asks")
	if giving then giving.done(area) end
end

function Plane:keep()
	local giving = self.giving
	if giving and giving.area then finish(self, giving.area) end
end

function Plane:leave()
	if self.giving then finish(self, nil) end
end

-- The pointer that draws was taken away.
function Plane:let_go()
	local giving = self.giving
	if not giving or not giving.from then return end
	giving.area, giving.from = giving.was, nil
	self.changes:wrote("area")
end

function Plane:gives()
	self.changes:read("area")
	return self.giving ~= nil
end

function Plane:area()
	self.changes:read("area")
	local giving = self.giving
	if not giving then return nil end
	local corner = giving.corner
	if not corner then return giving.area end
	self.changes:read("")
	local size = max(1, floor(CORNER / (self.shown or 1) + 0.5))
	local out = { x = corner.x - floor(size / 2), y = corner.y - floor(size / 2), w = size, h = size }
	--: is(out, Area)
	return out
end
--: is_function(Plane.area, { Plane }, { Optional(Area) })

-- The place on it of one in what is seen, whole and not beside it.
local function place_on(self, x, y)
	--: is(self, Plane)
	--: is(x, Number)
	--: is(y, Number)
	local scale = self.shown or 1
	local at = { x = max(0, min(self.w, floor((x - self.left) / scale + 0.5))), y = max(0, min(self.h, floor((y - self.top) / scale + 0.5))) }
	--: is(at, Point)
	return at
end
--: is_function(place_on, { Plane, Number, Number }, { Point })

-- The area with these corners; nil if it is nearly nothing.
local function between(self, a, b)
	--: is(self, Plane)
	--: is(a, Point)
	--: is(b, Point)
	local tiny = TINY / (self.shown or 1)
	local w, h = max(a.x, b.x) - min(a.x, b.x), max(a.y, b.y) - min(a.y, b.y)
	if w < tiny and h < tiny then return nil end
	local out = { x = min(a.x, b.x, self.w - 1), y = min(a.y, b.y, self.h - 1), w = max(1, w), h = max(1, h) }
	--: is(out, Area)
	return out
end
--: is_function(between, { Plane, Point, Point }, { Optional(Area) })

-- What one has of an area at that place; nil if nothing.
local function grip_at(self, area, at, near)
	--: is(self, Plane)
	--: is(area, Area)
	--: is(at, Point)
	--: is(near, Number)
	near = near / (self.shown or 1)
	local right, bottom = area.x + area.w, area.y + area.h
	if at.x < area.x - near or at.y < area.y - near or at.x > right + near or at.y > bottom + near then return nil end
	-- However small it is, there is something left in the middle.
	local near_x, near_y = min(near, area.w / 4), min(near, area.h / 4)
	local grip = { left = at.x < area.x + near_x, right = at.x > right - near_x, top = at.y < area.y + near_y, bottom = at.y > bottom - near_y }
	--: is(grip, Grip)
	if not (grip.left or grip.right or grip.top or grip.bottom) then
		grip.left, grip.right, grip.top, grip.bottom = true, true, true, true
	end
	return grip
end
--: is_function(grip_at, { Plane, Area, Point, Number }, { Optional(Grip) })

-- area, with the edges that are had so much further.
local function pulled(self, area, grip, by_x, by_y)
	--: is(self, Plane)
	--: is(area, Area)
	--: is(grip, Grip)
	--: is(by_x, Number)
	--: is(by_y, Number)
	local x, y, right, bottom = area.x, area.y, area.x + area.w, area.y + area.h
	if grip.left and grip.right then
		x = max(0, min(self.w - area.w, x + by_x))
		right = x + area.w
	elseif grip.left then x = max(0, min(right - 1, x + by_x))
	elseif grip.right then right = max(x + 1, min(self.w, right + by_x)) end
	if grip.top and grip.bottom then
		y = max(0, min(self.h - area.h, y + by_y))
		bottom = y + area.h
	elseif grip.top then y = max(0, min(bottom - 1, y + by_y))
	elseif grip.bottom then bottom = max(y + 1, min(self.h, bottom + by_y)) end
	local out = { x = x, y = y, w = right - x, h = bottom - y }
	--: is(out, Area)
	return out
end
--: is_function(pulled, { Plane, Area, Grip, Number, Number }, { Area })

-- Whether the pointer that is held gives an area, and doesn't move the plane.
local function drag_area(self, giving, d)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(d, controls.Drag)
	local at = place_on(self, d.x, d.y)
	if d.start then
		-- As long as only a corner is seen, one can't have the area.
		local area = not giving.corner and giving.area or nil
		giving.from, giving.was, giving.grip = at, area, area and grip_at(self, area, at, d.device == "touch" and NEAR_FINGER or NEAR)
		-- Beside one that is changed.
		if not giving.grip and not giving.is_new then giving.from = nil else giving.corner = nil end
	end
	local from, was, grip = giving.from, giving.was, giving.grip
	if not from then return false end
	if was and grip then giving.area = pulled(self, was, grip, at.x - from.x, at.y - from.y)
	else giving.area = between(self, from, at) end
	self.changes:wrote("area")
	if d.ends then
		giving.from = nil
		if giving.is_new and not grip then self:keep() end
	end
	return true
end

local function press_area(self, giving, x, y)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(x, Number)
	--: is(y, Number)
	local at, corner = place_on(self, x, y), giving.corner
	local area = corner and between(self, corner, at)
	if area then
		giving.area, giving.corner = area, nil
		if giving.is_new then return self:keep() end
	else giving.corner = at end
	self.changes:wrote("area")
end
--: is_function(press_area, { Plane, Giving, Number, Number }, {})

local ARROWS = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 } }
--: is(ARROWS, Map(String, Point))
local ALL, CORNER_GRIP = { left = true, right = true, top = true, bottom = true }, { left = false, right = true, top = false, bottom = true }
--: is(ALL, Grip)
--: is(CORNER_GRIP, Grip)

-- Whether it took the key.
local function key_area(self, giving, e)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(e, controls.Key)
	local arrow, area, scale, room = ARROWS[e.key or ""], giving.area, self.shown or 1, self.room
	if e.key == "escape" then
		self:leave()
		return true
	end
	if not arrow and e.key ~= "enter" then return false end
	if area and not arrow then
		if not e.again then self:keep() end
		return true
	end
	if area and arrow then
		local way = max(1, floor(WAY / scale + 0.5))
		area = pulled(self, area, e.shift and CORNER_GRIP or ALL, arrow.x * way, arrow.y * way)
	else
		-- A third of what is seen of the plane.
		local left, top = max(0, self.left), max(0, self.top)
		local wide, high = min(room.w, self.left + self.w * scale) - left, min(room.h, self.top + self.h * scale) - top
		local a, b = place_on(self, left + wide / 3, top + high / 3), place_on(self, left + wide * 2 / 3, top + high * 2 / 3)
		local smallest = { x = min(a.x, self.w - 1), y = min(a.y, self.h - 1), w = 1, h = 1 }
		--: is(smallest, Area)
		area = between(self, a, b) or smallest
	end
	giving.area, giving.corner, self.sight = area, nil, area
	self.changes:wrote("area")
	self.changes:wrote("wanted")
	return true
end
--: is_function(key_area, { Plane, Giving, controls.Key }, { Boolean })

-- How it is shown --------------------------------------------------------------------------------------

local function scale_in(self, w, h, room)
	--: is(self, Plane)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, Room)
	if self.fits == "whole" then return min(1, room.w / w, room.h / h) end
	if self.fits == "all" then return min(room.w / w, room.h / h) end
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
		if mark.key == active then
			local sight = { x = mark.x, y = mark.y, w = mark.w, h = mark.h }
			--: is(sight, Area)
			self.sight = sight
		end
	end
end

function Plane:put(w, h, room, rtl, x, y)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, Room)
	--: is(rtl, Boolean)
	--: is(x, Number)
	--: is(y, Number)
	local wanted, frame = self.next, self.frame
	local has_come = wanted ~= nil and (room.w ~= self.room.w or room.h ~= self.room.h)
	if wanted and has_come then
		self.next, self.fits, self.scale, self.at = nil, wanted.is_whole and "all" or nil, wanted.scale, nil
		x, y = rtl and room.w - wanted.left - w * wanted.scale or wanted.left, wanted.top
	end
	local scale, was, at, moved = scale_in(self, w, h, room), self.shown, self.at, self.moved
	local wide, high = w * scale, h * scale
	if was and was ~= scale and not has_come then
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
	self.w, self.h, self.room = w, h, room
	if was ~= scale then
		self.shown = scale
		self.changes:wrote("")
	end
	x, y = within(x, wide, room.w), within(y, high, room.h)
	self.left, self.top = rtl and room.w - x - wide or x, y
	local pans = wide > room.w + 0.5 or high > room.h + 0.5
	if pans ~= self.pans then
		self.pans = pans
		self.changes:wrote("pans")
	end
	if has_come and frame and self.zooming then frame.after(0, function() self:zoom_again() end) end
	return self.left, self.top, x
end

-- Whether what is seen isn't all of it, or won't be once the window has the size that it was asked to have.
function Plane:is_part()
	self.changes:read("pans")
	local wanted = self.next
	if wanted then return not wanted.is_whole end
	return self.pans
end
--: is_function(Plane.is_part, { Plane }, { Boolean })

function Plane:stands(left, top)
	--: is(left, Number)
	--: is(top, Number)
	self.left, self.top = left, top
end

function Plane:is(on)
	--: is(on, On)
	self.changes:read("asks")
	self.changes:read("pans")
	return {
		role = "group", name = on.label, focusable = true, asks = self.asks,
		focused = function(got) if got then self.asks = false end end,
		key = function(e)
			local giving = self.giving
			if e.ctrl or e.alt or e.super then return false end
			if giving and key_area(self, giving, e) then return true end
			if e.text == "+" then self:by(STEP) elseif e.text == "-" then self:by(1 / STEP) elseif e.text == "0" then self:be_original() else return false end
			return true
		end,
		-- A wheel's step is about as much as a press of a key; two fingers on a touchpad come in many small ones.
		zoom = function(dy, x, y) self:by(1.01 ^ -max(-20, min(20, dy)), x, y) end,
		press = function(p)
			local giving = self.giving
			if giving then return press_area(self, giving, p.x, p.y) end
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
		cursor = self.giving and "crosshair" or self.pans and "grab" or nil,
		can_drag = function()
			local scale, room = self.shown or 1, self.room
			-- All of it is seen: there is nowhere to move it.
			return self.giving ~= nil or self.w * scale > room.w + 0.5 or self.h * scale > room.h + 0.5
		end,
		drag = function(d)
			local held, giving = self.held, self.giving
			if giving and drag_area(self, giving, d) then return end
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
