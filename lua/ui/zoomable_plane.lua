-- The view of a plane (ui.page_description): its scale, and the visible part. Get one from ui.persistent_state.
--
--   planes.new(saved) -> plane; saved: a previous out(), or nil
--   plane:shows() -> the scale: logical pixels per unit of the plane
--   plane:fit("whole"): shows all of it, but not enlarged. plane:fit("all"): as large as possible with all of it visible. plane:fit("wide"): fills the width
--     plane:fit("cover"): as small as possible without empty space. plane:fit("original"): at its original size. In both, its middle is seen until somebody scrolls
--   plane:frames(area): what is fitted in and centered is this part of the plane instead of all of it, as on a board, which has space around what is on it. nil: all of it
--   plane:rests(how): what be_original() goes back to if the window isn't resized, "whole" to begin with. With another one, its scroll bars lie over it, as they do if the window is resized
--   plane:by(factor, x, y): multiplies the scale. The point x, y of the view stays in place, by default the center
--   plane:move(x, y): scrolls to the right and down by this many logical pixels
--   plane:bring(area): scrolls it into view. area: in units of the plane
--   plane:tell(told): told(x, y) whenever the pointer moves over it: where, in units of the plane, not rounded; told(nil, nil): it has left. nil: nobody is told
--   plane:ask(): requests the focus. plane:yield(): doesn't any more, for when something held on it is to get the focus
--   plane:grows_with(frame): by() also resizes the window, until it fills the screen; nil: it doesn't. frame: reshape(within, cannot): as in window.window
--     after(ms, fn): calls fn after this time
-- Selecting an area, in whole units of the plane:
--   plane:give(done, area, grid, each): asks the user for one. area: an existing one to adjust, or nil. grid: nil, or the lines where its edges are while Ctrl is held, besides those of the plane. done(area) is
--     called once, with nil if it was canceled.
--     A new area is finished when it's drawn: by dragging, or by pressing on two opposite corners. By keyboard, an arrow key or Enter starts one in the center of the view; arrow keys move it, with Shift its right and bottom
--     edges; Enter finishes and Escape cancels. An existing area can also be moved and resized by dragging, and is only finished by Enter or keep()
--     each(area): nil, or called after every single change, and then it's asked for until leave(). Dragging draws another area, except at the edges of the existing one, and pressing without dragging does nothing.
--   plane:put_area(area): shows another one while an area is asked for, such as after undoing. Doesn't call each
--   planes.on_grid(area, grid, w, h) -> the area with its edges on the nearest lines of the grid, at least one step large. w, h: the size of the plane
--   plane:gives() -> whether an area is being selected
--   plane:keep(), plane:leave(): the same as Enter and Escape
-- For the code that displays it:
--   plane:is(on) -> controls.Is
--   plane:use(hand): gives what the left button, a finger or a pen does on the plane to a tool; nil: back to the plane
--     Hand: begin(at), move(at), done(at): one press until it's released. cancel(): it was taken away, or canceled -> whether there was one. cursor(at): the shape of the pointer there; nil: the usual one
--     At: x, y: in units of the plane, not rounded, and maybe outside it. unit: how many of them a logical pixel is. count: 2 for the second press of a double click. button: "left" or "middle", for begin
--     takes_middle: it gets the middle button too. key(name): a key without Ctrl, such as "shift+left" -> whether it used it; nil: none
--   plane:follow(on): call it before put(). Scrolls the active mark into view if it has changed
--   plane:stands(left, top): the current position, if put() didn't set it, because browsers scroll by themselves
--   plane:let_go(): the pointer was taken away during a drag
--   plane:area() -> the visible area selection, in units of the plane, or nil
--   plane:size(w, h, room) -> the scaled size of the whole plane. w, h: in its units
--   plane:put(w, h, room, rtl, x, y) -> left, top, x: the new position, based on the previous one. x: the same as left, measured from the side where
--     reading starts
local changes = require("object_store.change_tracking")
local choices = require("ui.choice")
local controls = require("ui.control")
local display = require("draw.display_list")
local elements = require("ui.elements")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local popups = require("window.popup")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local LEAST, MOST = 1 / 64, 32
-- The zoom factor per key press.
local STEP = 1.25
-- Logical pixels: how far an arrow key moves an area; how close to an edge a press grabs it, by mouse and by finger; the size below which a drawn area
-- counts as accidental; the size of the marker for the first of two corners.
local WAY, NEAR, NEAR_FINGER, TINY, CORNER = 8, 6, 16, 4, 9
-- The minimum width of a window, and how close to the edge of the available area it counts as touching it. Logical pixels.
local NARROW, AT_EDGE = 24, 1.5
-- How long to wait for the window to get the requested size (ms).
local PATIENCE_MS = 200

--: ViewSize = { w = Number, h = Number }
-- fits: nil if the user has chosen a scale.
--: Saved = { fits = Optional(String), scale = Number }
--: Point = { x = Number, y = Number }
--: Area = { x = Number, y = Number, w = Number, h = Number }
-- left, right, top, bottom: the edges that move with the pointer; all of them if it was grabbed in the middle.
--: Grip = { left = Boolean, right = Boolean, top = Boolean, bottom = Boolean }
-- corner: the first of two pressed corners. from: where the drag started. was: the area at that time; nil if the plane is being scrolled instead.
-- The lines are at first, first + every and so on.
--: Step = { block_size_px = Number, start_offset_px = Number }
--: Grid = { x = Step, y = Step }
--: Giving = {
--:   each = Optional(Function({ Area }, {})), grid = Optional(Grid), done = Function({ Optional(Area) }, {}), is_new = Boolean,
--:   area = Optional(Area), corner = Optional(Point), from = Optional(Point), was = Optional(Area), grip = Optional(Grip),
--: }
-- The marks on the plane. x, y, w, h: in whole units of the plane. look: a rule applied over the one for marks. states: as for ui.page_description.
-- text: written in it on one line, from its start, as far as it has room; nil: nothing is.
--: PlaneMark = {
--:   key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), x = Number, y = Number, w = Number, h = Number,
--:   text = Optional(String),
--: }
-- marks: later ones are above earlier ones. list: their selection, by key, and the behavior of a press.
-- press: where there is no mark that does something.
--: On = {
--:   label = String, marks = Optional(List(PlaneMark)), list = Optional(lists.ListBox),
--:   press = Optional(Function({ controls.PressEvent }, {})),
--: }

--: PlanePointerEvent = {
--:   x = Number, y = Number, unit = Number, count = Number, shift = Boolean, ctrl = Boolean, button = String, device = String,
--: }
--: PlaneTool = {
--:   takes_middle = Optional(Boolean), key = Optional(Function({ String }, { Boolean })),
--:   on_pointer_down = Function({ PlanePointerEvent }, {}), move = Function({ PlanePointerEvent }, {}),
--:   on_pointer_up = Function({ PlanePointerEvent }, {}), cancel = Function({}, { Boolean }),
--:   cursor = Function({ Optional(PlanePointerEvent) }, { Optional(String) }),
--: }
-- Something that is drawn over the picture of the plane, below its marks. draw(list, w, h, args, status): w, h: of the whole plane in logical pixels. It's always the same function, and called again when the version has changed.
-- parted: it's told in status.visible_box which part of that is visible, and called again when that changes.
--: PlaneOverlay = { draw = elements.DrawFunction, version = Number, parted = Optional(Boolean) }
-- An element at a place on the plane, above what is drawn over it and below the marks. x, y, w, h: in units of the plane; the element gets that room at the current scale, and what doesn't fit is cut off.
-- takes_pointer: false: the pointer and the wheel mean the plane there, as if the element weren't there. Only windows show them (ui.window_renderer).
--: PlacedElement = { key = String, x = Number, y = Number, w = Number, h = Number, element = elements.Element, takes_pointer = Boolean }

--: WindowRectCallback = Function({ popups.Rect }, { Optional(popups.Rect) })
--: Frame = {
--:   move_and_resize = Function({ WindowRectCallback, Function({}, {}) }, {}), schedule_after = Function({ Number, Function({}, {}) }, {}),
--: }
-- The view after the window has the size w, h: all of it, or this scale and position.
--: Next = { scale = Number, left = Number, top = Number, w = Number, h = Number, is_whole = Boolean }
-- A zoom that waits for the window to be resized.
-- fits: not enlarged if there's space for that, regardless of factor.
--: Zooming = { factor = Number, x = Optional(Number), y = Optional(Number), fits = Boolean }

local NO_ROOM = { w = 0, h = 0 }
--: is(NO_ROOM, ViewSize)

local Plane = {}
Plane.__index = Plane

-- shown: the scale at the last put(), nil before the first. at: the point that stays in place while zooming. moved: scrolling that hasn't been applied yet. held: where the pointer holds the plane. left, top: the position.
-- sight: what has to be scrolled into view. choice, followed: the active mark at the last check. pressed: the mark that was pressed here, which isn't scrolled into view.
-- w, h, room: from the last put().
-- inner: see frames. frame: see grows_with. next: the size that was requested from the window. zooming: the request after that one. is_asked: it's about to be sent. pans: whether some of the plane isn't visible.
-- changes: "pans" when that changes, "" for a new scale, "wanted" for the code that displays it, "asks" for a focus request, "area" for the selected area.
function M.new(saved)
	--: is(saved, Optional(Saved))
	--: returns(Plane)
	local plane = setmetatable({ fits = saved and saved.fits, scale = saved and saved.scale or 1, displayed_scale = nil, at = nil, moved = nil, held = nil, left = 0, top = 0, sight = nil, choice = nil, followed = 0, pressed_mark_key = nil, is_focus_requested = false,
		giving = nil, hand = nil, is_held = false, pointer = nil, w = 0, h = 0, room = NO_ROOM, frame = nil, next = nil, zooming = nil, is_asked = false, pans = false, told = nil,
		rest = "whole", centers = false, fitted_area = nil, is_new = saved == nil, put_at = nil, changes = changes.new() }, Plane)
	--: is(plane.displayed_scale, Optional(Number))
	--: is(plane.at, Optional(Point))
	--: is(plane.moved, Optional(Point))
	--: is(plane.held, Optional(Point))
	--: is(plane.sight, Optional(Area))
	--: is(plane.choice, Optional(choices.ListSelection))
	--: is(plane.pressed_mark_key, Optional(String))
	--: is(plane.giving, Optional(Giving)); is(plane.hand, Optional(PlaneTool)); is(plane.pointer, Optional(String))
	--: is(plane.told, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: is(plane.room, ViewSize); is(plane.fitted_area, Optional(Area)); is(plane.is_new, Boolean)
	--: is(plane.frame, Optional(Frame)); is(plane.next, Optional(Next)); is(plane.zooming, Optional(Zooming))
	if not saved then plane.fits = "whole" end
	return plane
end

function Plane:out()
	local out = { fits = self.fits, scale = self.scale }
	--: is(out, Saved)
	return out
end

function Plane:get_scale()
	self.changes:read("")
	return self.displayed_scale or self.scale
end

function Plane:fit(how)
	--: is(how, String)
	--: returns()
	self.fits, self.at = how, nil
	self.centers, self.put_at = how == "cover" or how == "original" or self.fitted_area ~= nil, nil
	self.changes:record_change("wanted")
end

function Plane:frames(area)
	--: is(area, Optional(Area))
	--: returns()
	-- One that was open before stays where it was.
	if area and not self.fitted_area and self.is_new then self.centers = true end
	self.fitted_area, self.is_new = area, false
end

function Plane:rests(how)
	--: is(how, String)
	--: returns()
	self.rest = how
end

function Plane:grows_with(frame)
	--: is(frame, Optional(Frame))
	--: returns()
	self.frame = frame
end

-- One axis of within_room. at: the pointer. from: where the image begins. image: its new size. own: the window. room_from and room_to: from within_room's room.
-- Returns the start and size of the window, and where the image begins in it.
local function along(at, from, by, image, own, was, room_from, room_to, keeps)
	--: is(at, Number); is(from, Number); is(by, Number); is(image, Number); is(own, Number); is(was, Number); is(room_from, Number)
	--: is(room_to, Number); is(keeps, Boolean)
	--: returns(Number, Number, Number)
	local start = at + (from - at) * by
	-- If the user made the window smaller than the image although there was space, it stays that way until the whole image fits.
	if keeps and was > own + 1 and own < room_to - room_from - AT_EDGE then room_from, room_to = 0, own end
	local size = min(image, room_to - room_from)
	local first = floor(max(room_from, min(start, room_to - size)) + 0.5)
	size = max(NARROW, floor(size + 0.5))
	return first, size, min(0, max(start - first, size - image))
end

-- The window for a zoom: as large as the image if that fits the available area. So its size only depends on the scale, and zooming out reverses zooming in. The point under the pointer
-- stays in place unless the area's edge prevents it. room: the area, relative to the window's top left corner.
local function within_room(self, zooming, room)
	--: is(self, Plane); is(zooming, Zooming); is(room, popups.Rect)
	--: returns(Next, popups.Rect)
	local scale, view_size = self.displayed_scale or 1, self.room
	-- What is shown fits a window of whole pixels. Without the scale that was asked for, zooming in and out again would make it a little smaller each time.
	if abs(self.scale - scale) * min(self.w, self.h) <= 1 then scale = self.scale end
	local new = zooming.fits and min(1, room.w / self.w, room.h / self.h) or max(LEAST, min(MOST, scale * zooming.factor))
	local by, width, height = new / scale, self.w * new, self.h * new
	local x, w, left = along(zooming.x or view_size.w / 2, self.left, by, width, view_size.w, self.w * scale, room.x, room.x + room.w, not zooming.fits)
	local y, h, top = along(zooming.y or view_size.h / 2, self.top, by, height, view_size.h, self.h * scale, room.y, room.y + room.h, not zooming.fits)
	local wanted = { scale = new, left = left, top = top, w = w, h = h, is_whole = width <= w + 1 and height <= h + 1 } --: is(wanted, Next)
	local box = { x = x, y = y, w = w, h = h } --: is(box, popups.Rect)
	return wanted, box
end

function Plane:zoom_window(frame)
	--: is(frame, Frame)
	--: returns()
	self.is_asked = true
	local function taken()
		--: returns(Optional(Zooming))
		local zooming = self.zooming
		self.is_asked, self.zooming = false, nil
		return zooming
	end
	frame.move_and_resize(function(room)
		--: is(room, popups.Rect)
		local zooming = taken()
		if not zooming then return nil end
		local wanted, box = within_room(self, zooming, room)
		if box.x == 0 and box.y == 0 and box.w == self.room.w and box.h == self.room.h then
			self:in_place(zooming)
			return nil
		end
		self.next = wanted
		frame.schedule_after(PATIENCE_MS, function()
			if self.next ~= wanted then return end
			-- It didn't get the requested size, or it hasn't changed.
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

function Plane:zoom_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local frame, zooming = self.frame, self.zooming
	if not frame or self.giving or not self.displayed_scale then return self:scale_by(factor, x, y) end
	local new = { factor = (zooming and zooming.factor or 1) * factor, x = x, y = y, fits = false } --: is(new, Zooming)
	self:zoom(new)
end

function Plane:zoom(zooming)
	--: is(zooming, Zooming)
	--: returns()
	local frame = self.frame
	if not frame then return end
	self.zooming = zooming
	if not self.next and not self.is_asked then self:zoom_window(frame) end
end

-- At its original size, or if there isn't enough space, as large as possible with all of it visible.
function Plane:be_original()
	if not self.frame or self.giving or not self.displayed_scale then return self:fit(self.rest) end
	local new = { factor = 1, x = nil, y = nil, fits = true } --: is(new, Zooming)
	self:zoom(new)
end

-- The view after a zoom that doesn't resize the window.
function Plane:in_place(zooming)
	--: is(zooming, Zooming)
	--: returns()
	if zooming.fits then self:fit("whole") else self:scale_by(zooming.factor, zooming.x, zooming.y) end
end

-- Zooms without resizing the window.
function Plane:scale_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local scale = self.fits and self.displayed_scale or self.scale
	self.fits, self.scale = nil, max(LEAST, min(MOST, scale * factor))
	local at = x and y and { x = x, y = y } or nil
	--: is(at, Optional(Point))
	self.at = at
	self.changes:record_change("wanted")
end

function Plane:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local before = self.moved
	local moved = { x = x + (before and before.x or 0), y = y + (before and before.y or 0) }
	--: is(moved, Point)
	self.moved = moved
	self.changes:record_change("wanted")
end

function Plane:bring(area)
	--: is(area, Area)
	--: returns()
	self.sight = area
	self.changes:record_change("wanted")
end

function Plane:ask()
	self.is_focus_requested = true
	self.changes:record_change("wanted")
	self.changes:record_change("asks")
end

-- Takes back a request for the focus that wasn't answered, as the plane had it already: it would take the focus from what gets it next.
function Plane:yield()
	if not self.is_focus_requested then return end
	self.is_focus_requested = false
	self.changes:record_change("asks")
end

-- Areas ------------------------------------------------------------------------------------------------

-- One direction: from and to on lines.
local function on_lines(from, to, step, size)
	--: is(from, Number); is(to, Number); is(step, Step); is(size, Number)
	--: returns(Number, Number)
	local function nearest(v)
		--: is(v, Number)
		--: returns(Number)
		local line = floor((v - step.start_offset_px) / step.block_size_px + 0.5) * step.block_size_px + step.start_offset_px
		local best = max(0, min(size, line))
		if v < abs(best - v) then best = 0 end
		if size - v < abs(best - v) then best = size end
		return best
	end
	from, to = nearest(from), nearest(to)
	if to > from then return from, to end
	-- The line after it, or before it at the end of the plane.
	if from >= size then return max(0, floor((size - 1 - step.start_offset_px) / step.block_size_px) * step.block_size_px + step.start_offset_px), size end
	return from, min(size, floor((from - step.start_offset_px) / step.block_size_px + 1) * step.block_size_px + step.start_offset_px)
end

local function on_grid(area, grid, w, h)
	--: is(area, Area); is(grid, Grid); is(w, Number); is(h, Number)
	--: returns(Area)
	local left, right = on_lines(area.x, area.x + area.w, grid.x, w)
	local top, bottom = on_lines(area.y, area.y + area.h, grid.y, h)
	return { x = left, y = top, w = right - left, h = bottom - top }
end

function Plane:give(done, area, grid, each)
	--: is(grid, Optional(Grid)); is(each, Optional(Function({ Area }, {})))
	--: is(done, Function({ Optional(Area) }, {}))
	--: is(area, Optional(Area))
	--: returns()
	self:cancel_area_selection()
	local giving = { each = each, grid = grid, done = done, is_new = area == nil, area = area, corner = nil, from = nil, was = nil, grip = nil }
	--: is(giving, Giving)
	self.giving = giving
	if area then self.sight = area end
	self.changes:record_change("area")
	self.changes:record_change("asks")
	self:ask()
end

function Plane:put_area(area)
	--: is(area, Area)
	--: returns()
	local giving = self.giving
	if not giving then return end
	giving.area, giving.from = area, nil
	self.changes:record_change("area")
end

local function finish(self, area)
	--: is(self, Plane)
	--: is(area, Optional(Area))
	--: returns()
	local giving = self.giving
	self.giving = nil
	self.changes:record_change("area")
	self.changes:record_change("asks")
	if giving then giving.done(area) end
end

function Plane:keep()
	local giving = self.giving
	if giving and giving.area then finish(self, giving.area) end
end

function Plane:cancel_area_selection()
	if self.giving then finish(self, nil) end
end

function Plane:set_pointer_move_callback(callback)
	--: is(callback, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: returns()
	self.told = callback
	self.changes:record_change("asks")
end

function Plane:set_tool(hand)
	--: is(hand, Optional(PlaneTool))
	--: returns()
	self.hand, self.is_held, self.pointer = hand, false, nil
	if hand then self:ask() else self.changes:record_change("asks") end
end

-- The pointer was taken away during a drag.
function Plane:cancel_drag()
	local hand = self.hand
	if hand and self.is_held then
		self.is_held = false
		hand.cancel()
	end
	local giving = self.giving
	if not giving or not giving.from then return end
	giving.area, giving.from = giving.was, nil
	self.changes:record_change("area")
end

function Plane:is_selecting_area()
	self.changes:read("area")
	return self.giving ~= nil
end

function Plane:area()
	--: returns(Optional(Area))
	self.changes:read("area")
	local giving = self.giving
	if not giving then return nil end
	local corner = giving.corner
	if not corner then return giving.area end
	self.changes:read("")
	local size = max(1, floor(CORNER / (self.displayed_scale or 1) + 0.5))
	local out = { x = corner.x - floor(size / 2), y = corner.y - floor(size / 2), w = size, h = size }
	--: is(out, Area)
	return out
end

-- Converts a point of the view to whole units of the plane, limited to its bounds.
local function place_on(self, x, y)
	--: is(self, Plane)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Point)
	local scale = self.displayed_scale or 1
	local at = { x = max(0, min(self.w, floor((x - self.left) / scale + 0.5))), y = max(0, min(self.h, floor((y - self.top) / scale + 0.5))) }
	--: is(at, Point)
	return at
end

-- The area with these corners; nil if it's almost empty.
local function between(self, a, b)
	--: is(self, Plane)
	--: is(a, Point)
	--: is(b, Point)
	--: returns(Optional(Area))
	local tiny = TINY / (self.displayed_scale or 1)
	local w, h = max(a.x, b.x) - min(a.x, b.x), max(a.y, b.y) - min(a.y, b.y)
	if w < tiny and h < tiny then return nil end
	local out = { x = min(a.x, b.x, self.w - 1), y = min(a.y, b.y, self.h - 1), w = max(1, w), h = max(1, h) }
	--: is(out, Area)
	return out
end

-- What a press at this point grabs of an area, or nil.
local function grip_at(self, area, at, near)
	--: is(self, Plane)
	--: is(area, Area)
	--: is(at, Point)
	--: is(near, Number)
	--: returns(Optional(Grip))
	near = near / (self.displayed_scale or 1)
	local right, bottom = area.x + area.w, area.y + area.h
	if at.x < area.x - near or at.y < area.y - near or at.x > right + near or at.y > bottom + near then return nil end
	-- Leave some space in the middle, however small the area is.
	local near_x, near_y = min(near, area.w / 4), min(near, area.h / 4)
	local grip = { left = at.x < area.x + near_x, right = at.x > right - near_x, top = at.y < area.y + near_y, bottom = at.y > bottom - near_y }
	--: is(grip, Grip)
	if not (grip.left or grip.right or grip.top or grip.bottom) then
		grip.left, grip.right, grip.top, grip.bottom = true, true, true, true
	end
	return grip
end

-- The area with the grabbed edges moved.
local function pulled(self, area, grip, by_x, by_y)
	--: is(self, Plane)
	--: is(area, Area)
	--: is(grip, Grip)
	--: is(by_x, Number)
	--: is(by_y, Number)
	--: returns(Area)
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

-- What a press there grabs while there is `each`: only edges, and none of an area that is everything, as they would be in the way of drawing one that begins there.
local function edge_at(self, giving, at, near)
	--: is(self, Plane); is(giving, Giving); is(at, Point); is(near, Number)
	--: returns(Optional(Grip))
	local area = giving.area
	if not area or area.w >= self.w and area.h >= self.h then return nil end
	local grip = grip_at(self, area, at, near)
	return grip and not (grip.left and grip.right and grip.top and grip.bottom) and grip or nil
end

-- Whether dragging changes an area instead of scrolling.
local function drag_area(self, giving, d)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(d, controls.DragEvent)
	--: returns(Boolean)
	local at = place_on(self, d.x, d.y)
	if d.is_start then
		-- An area that only has its first corner can't be grabbed.
		local area = not giving.corner and giving.area or nil
		local near, each = d.device == "touch" and NEAR_FINGER or NEAR, giving.each
		giving.from, giving.was = at, area
		if each then giving.grip = edge_at(self, giving, at, near) else giving.grip = area and grip_at(self, area, at, near) end
		-- Next to an existing area.
		if not giving.grip and not giving.is_new and not each then giving.from = nil else giving.corner = nil end
	end
	local from, was, grip = giving.from, giving.was, giving.grip
	if not from then return false end
	if was and grip then giving.area = pulled(self, was, grip, at.x - from.x, at.y - from.y)
	else giving.area = between(self, from, at) or giving.each and was or nil end
	local area, grid = giving.area, giving.grid
	if area and area ~= was and grid and d.is_ctrl_pressed then giving.area = on_grid(area, grid, self.w, self.h) end
	self.changes:record_change("area")
	if d.is_end then
		giving.from = nil
		local each, new = giving.each, giving.area
		if each then
			if new and was and (new.x ~= was.x or new.y ~= was.y or new.w ~= was.w or new.h ~= was.h) then each(new) end
		elseif giving.is_new and not grip then self:keep() end
	end
	return true
end

local function press_area(self, giving, x, y)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	if giving.each then return end
	local at, corner = place_on(self, x, y), giving.corner
	local area = corner and between(self, corner, at)
	if area then
		giving.area, giving.corner = area, nil
		if giving.is_new then return self:keep() end
	else giving.corner = at end
	self.changes:record_change("area")
end

local ARROWS = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 } }
--: is(ARROWS, Map(String, Point))
local ALL, CORNER_GRIP = { left = true, right = true, top = true, bottom = true }, { left = false, right = true, top = false, bottom = true }
--: is(ALL, Grip)
--: is(CORNER_GRIP, Grip)

-- Returns whether it handled the key.
local function key_area(self, giving, e)
	--: is(self, Plane)
	--: is(giving, Giving)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local arrow, area, scale, room = ARROWS[e.key_name or ""], giving.area, self.displayed_scale or 1, self.room
	local each = giving.each
	if e.key_name == "escape" then
		if each then return false end
		self:cancel_area_selection()
		return true
	end
	if not arrow and e.key_name ~= "enter" then return false end
	if area and not arrow then
		if each then return false end
		if not e.is_repeat then self:keep() end
		return true
	end
	if area and arrow then
		local way, grid = max(1, floor(WAY / scale + 0.5)), e.is_ctrl_pressed and giving.grid or nil
		-- At least one step, or it would stay where it is.
		area = pulled(self, area, e.is_shift_pressed and CORNER_GRIP or ALL, arrow.x * max(way, grid and grid.x.block_size_px or 0), arrow.y * max(way, grid and grid.y.block_size_px or 0))
		if grid then area = on_grid(area, grid, self.w, self.h) end
	else
		-- Start with a third of the visible part.
		local left, top = max(0, self.left), max(0, self.top)
		local width, height = min(room.w, self.left + self.w * scale) - left, min(room.h, self.top + self.h * scale) - top
		local a, b = place_on(self, left + width / 3, top + height / 3), place_on(self, left + width * 2 / 3, top + height * 2 / 3)
		local smallest = { x = min(a.x, self.w - 1), y = min(a.y, self.h - 1), w = 1, h = 1 }
		--: is(smallest, Area)
		area = between(self, a, b) or smallest
	end
	giving.area, giving.corner, self.sight = area, nil, area
	self.changes:record_change("area")
	self.changes:record_change("wanted")
	if each then each(area) end
	return true
end

-- What the tool gets of raw pointer input; whether it used it.
local function hand_points(self, hand, p)
	--: is(self, Plane); is(hand, PlaneTool); is(p, controls.PointerInput)
	--: returns(Boolean)
	local scale = self.displayed_scale or 1
	local at = { x = (p.x - self.left) / scale, y = (p.y - self.top) / scale, unit = 1 / scale, count = p.press_count, shift = p.is_shift_pressed, ctrl = p.is_ctrl_pressed, button = p.button or "", device = p.device } --: is(at, PlanePointerEvent)
	local was_held, is_used = self.is_held, false
	if p.discriminator == "press" and (p.button == "left" or p.button == "middle" and hand.takes_middle) then
		self.is_held, is_used = true, true
		self:ask()
		hand.on_pointer_down(at)
	elseif was_held and p.discriminator == "release" then
		self.is_held, is_used = false, true
		hand.on_pointer_up(at)
	elseif was_held and p.discriminator == "move" then
		is_used = true
		hand.move(at)
	end
	local pointer = hand.cursor(at)
	if pointer ~= self.pointer then
		self.pointer = pointer
		self.changes:record_change("asks")
	end
	return is_used
end

-- Display ----------------------------------------------------------------------------------------------

local function scale_in(self, w, h, room)
	--: is(self, Plane)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: returns(Number)
	local inner = self.fitted_area
	if inner then w, h = max(1, inner.w), max(1, inner.h) end
	if self.fits == "whole" then return min(1, room.w / w, room.h / h) end
	if self.fits == "all" then return min(room.w / w, room.h / h) end
	if self.fits == "cover" then return max(room.w / w, room.h / h) end
	if self.fits == "original" then return 1 end
	return self.fits == "wide" and room.w / w or self.scale
end

function Plane:size(w, h, room)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: returns(Number, Number)
	local scale = scale_in(self, w, h, room)
	return w * scale, h * scale
end

-- The start of content with this length: centered, or 0 if it doesn't fit.
local function within(at, long, room)
	--: is(at, Number)
	--: is(long, Number)
	--: is(room, Number)
	--: returns(Number)
	if long <= room then return (room - long) / 2 end
	return max(room - long, min(0, floor(at + 0.5)))
end

-- The scroll position closest to `at` that makes the range from `from` visible, or fills the view with it if it's longer.
local function into(at, from, long, room)
	--: is(at, Number)
	--: is(from, Number)
	--: is(long, Number)
	--: is(room, Number)
	--: returns(Number)
	local a, b = -from, room - from - long
	return max(min(a, b), min(max(a, b), at))
end

function Plane:follow(on)
	--: is(on, On)
	--: returns()
	local list = on.list
	if not list then return end
	local choice, pressed = list.list_options.choice, self.pressed_mark_key
	local active, asked = choice:get_active_key()
	if self.choice == choice and self.followed == asked then return end
	local is_new = self.choice ~= choice
	self.choice, self.followed, self.pressed_mark_key = choice, asked, nil
	-- A restored view keeps its saved position instead of scrolling to the active mark.
	if is_new or not active or active == pressed then return end
	for _, mark in ipairs(on.marks or {}) do
		if mark.key == active then
			local sight = { x = mark.x, y = mark.y, w = mark.w, h = mark.h }
			--: is(sight, Area)
			self.sight = sight
		end
	end
end

function Plane:update_layout(w, h, room, rtl, x, y)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: is(rtl, Boolean)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number, Number)
	local wanted, frame = self.next, self.frame
	local has_come = wanted ~= nil and (room.w ~= self.room.w or room.h ~= self.room.h)
	if wanted and has_come then
		self.next, self.fits, self.scale, self.at = nil, wanted.is_whole and "all" or nil, wanted.scale, nil
		x, y = rtl and room.w - wanted.left - w * wanted.scale or wanted.left, wanted.top
	end
	local put_at = self.put_at
	-- Scrolling by a browser is in whole pixels.
	if self.moved or self.sight or not self.fits or put_at and abs(x - put_at.x) + abs(y - put_at.y) > 3 then self.centers = false end
	local scale, was, at, moved = scale_in(self, w, h, room), self.displayed_scale, self.at, self.moved
	local width, height = w * scale, h * scale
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
		self.displayed_scale = scale
		self.changes:record_change("")
	end
	if self.centers then
		local inner = self.fitted_area
		local middle_x, middle_y = inner and inner.x + inner.w / 2 or w / 2, inner and inner.y + inner.h / 2 or h / 2
		x, y = room.w / 2 - (rtl and w - middle_x or middle_x) * scale, room.h / 2 - middle_y * scale
	end
	x, y = within(x, width, room.w), within(y, height, room.h)
	local now_at = { x = x, y = y } --: is(now_at, Point)
	self.put_at = now_at
	self.left, self.top = rtl and room.w - x - width or x, y
	local pans = width > room.w + 0.5 or height > room.h + 0.5
	if pans ~= self.pans then
		self.pans = pans
		self.changes:record_change("pans")
	end
	if has_come and frame and self.zooming then frame.schedule_after(0, function() self:zoom_again() end) end
	return self.left, self.top, x
end

-- Whether some of the plane isn't visible, or won't be after the requested resize.
function Plane:is_part()
	--: returns(Boolean)
	self.changes:read("pans")
	local wanted = self.next
	if wanted then return not wanted.is_whole end
	return self.pans
end

function Plane:set_position(left, top)
	--: is(left, Number)
	--: is(top, Number)
	--: returns()
	self.left, self.top = left, top
end

function Plane:is(on)
	--: is(on, On)
	--: returns(controls.ControlProperties)
	self.changes:read("asks")
	self.changes:read("pans")
	return {
		role = "group", name = on.label, is_focusable = true, is_focus_requested = self.is_focus_requested, get_pixels_per_unit = function() return self.w > 1 and self.displayed_scale or nil end,
		on_focus_change = function(got) if got then self.is_focus_requested = false end end,
		on_key = function(e)
			local giving = self.giving
			if e.is_alt_pressed or e.is_super_pressed then return false end
			if giving and (not e.is_ctrl_pressed or giving.grid) and key_area(self, giving, e) then return true end
			if e.is_ctrl_pressed then return false end
			local hand = self.hand
			local of_hand, name = hand and hand.key, e.key_name
			if of_hand and name and of_hand((e.is_shift_pressed and "shift+" or "") .. name) then return true end
			if e.text == "+" then self:zoom_by(STEP) elseif e.text == "-" then self:zoom_by(1 / STEP) elseif e.text == "0" then self:be_original() else return false end
			return true
		end,
		-- One step of a mouse wheel is similar to a key press. Touchpads send many small steps.
		zoom_at = function(dy, x, y) self:zoom_by(1.01 ^ -max(-20, min(20, dy)), x, y) end,
		press = function(p)
			local giving = self.giving
			if giving then return press_area(self, giving, p.x, p.y) end
			local list, marks, scale = on.list, on.marks or {}, self.displayed_scale or 1
			local x, y = (p.x - self.left) / scale, (p.y - self.top) / scale
			for i = #marks, 1, -1 do
				local mark = marks[i]
				if list and mark and x >= mark.x and y >= mark.y and x < mark.x + mark.w and y < mark.y + mark.h then
					self.pressed_mark_key = mark.key
					local press = list:option(mark.key).press
					if press then return press(p) end
				end
			end
			if on.press then on.press(p) end
		end,
		on_pointer_leave = self.told and function()
			local told = self.told
			if told then told(nil, nil) end
		end or nil,
		on_pointer_input = function(p)
			local giving, hand, told = self.giving, self.hand, self.told
			if told and p.discriminator == "move" then
				local scale = self.displayed_scale or 1
				told((p.x - self.left) / scale, (p.y - self.top) / scale)
			end
			if hand then return hand_points(self, hand, p) end
			if p.discriminator ~= "move" or p.button then return false end
			local grip = giving and giving.each and edge_at(self, giving, place_on(self, p.x, p.y), NEAR) or nil
			local edge = grip and (grip.top and "top" or grip.bottom and "bottom" or "") .. ((grip.top or grip.bottom) and (grip.left or grip.right) and "_" or "") .. (grip.left and "left" or grip.right and "right" or "") .. "_resize" or nil
			if edge ~= self.edge then
				self.edge = edge
				self.changes:record_change("asks")
			end
			return false
		end,
		cursor_shape = self.hand and (self.pointer or self.hand.cursor(nil)) or self.giving and self.edge or self.giving and "crosshair" or self.pans and "grab" or nil,
		can_drag = function()
			local scale, room = self.displayed_scale or 1, self.room
			-- Everything is visible, so there's nothing to scroll.
			return self.giving ~= nil or self.w * scale > room.w + 0.5 or self.h * scale > room.h + 0.5
		end,
		pan_by = function(dx, dy) self:move(-dx, -dy) end,
		can_pan = function()
			local scale, room = self.displayed_scale or 1, self.room
			return self.w * scale > room.w + 0.5 or self.h * scale > room.h + 0.5
		end,
		on_drag = function(d)
			local point, giving = self.held, self.giving
			if giving and drag_area(self, giving, d) then return end
			if point and not d.is_start then self:move(point.x - d.x, point.y - d.y) end
			local at = { x = d.x, y = d.y }
			--: is(at, Point)
			self.held = at
		end,
	}
end

M.Plane, M.on_grid = Plane, on_grid

return M
