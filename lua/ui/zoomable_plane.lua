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
local change_tracking = require("object_store.change_tracking")
local list_selections = require("ui.choice")
local controls = require("ui.control")
local display_lists = require("draw.display_list")
local elements = require("ui.elements")
local list_boxes = require("ui.list")
local style_sheets = require("ui.style_sheets")
local popups = require("window.popup")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local MIN_SCALE, MAX_SCALE = 1 / 64, 32
-- The zoom factor per key press.
local ZOOM_FACTOR = 1.25
-- Logical pixels: how far an arrow key moves an area; how close to an edge a press grabs it, by mouse and by finger; the size below which a drawn area
-- counts as accidental; the size of the marker for the first of two corners.
local ARROW_KEY_DISTANCE_PX, GRIP_DISTANCE_PX, TOUCH_GRIP_DISTANCE_PX, MIN_AREA_SIZE_PX, CORNER_MARKER_SIZE_PX = 8, 6, 16, 4, 9
-- The minimum width of a window, and how close to the edge of the available area it counts as touching it. Logical pixels.
local MIN_WINDOW_SIZE_PX, EDGE_TOLERANCE_PX = 24, 1.5
-- How long to wait for the window to get the requested size (ms).
local RESIZE_TIMEOUT_MS = 200

--: ViewSize = { width = Number, height = Number }
-- fits: nil if the user has chosen a scale.
--: SavedPlaneView = { fit_mode = Optional(String), scale = Number }
--: Point = { x = Number, y = Number }
--: PlaneArea = { x = Number, y = Number, width = Number, height = Number }
-- left, right, top, bottom: the edges that move with the pointer; all of them if it was grabbed in the middle.
--: GrippedEdges = { left = Boolean, right = Boolean, top = Boolean, bottom = Boolean }
-- corner: the first of two pressed corners. from: where the drag started. was: the area at that time; nil if the plane is being scrolled instead.
-- The lines are at first, first + every and so on.
--: GridLines = { block_size_px = Number, start_offset_px = Number }
--: PlaneGrid = { x = GridLines, y = GridLines }
--: AreaSelection = {
--:   on_area_changed = Optional(Function({ PlaneArea }, {})), grid = Optional(PlaneGrid), on_finished = Function({ Optional(PlaneArea) }, {}), is_new = Boolean,
--:   area = Optional(PlaneArea), first_corner = Optional(Point), drag_start = Optional(Point), area_at_drag_start = Optional(PlaneArea), gripped_edges = Optional(GrippedEdges),
--: }
-- The marks on the plane. x, y, w, h: in whole units of the plane. look: a rule applied over the one for marks. states: as for ui.page_description.
-- text: written in it on one line, from its start, as far as it has room; nil: nothing is.
--: PlaneMark = {
--:   key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), x = Number, y = Number, width = Number, height = Number,
--:   text = Optional(String),
--: }
-- marks: later ones are above earlier ones. list: their selection, by key, and the behavior of a press.
-- press: where there is no mark that does something.
--: PlaneContent = {
--:   accessible_name = String, marks = Optional(List(PlaneMark)), list_box = Optional(list_boxes.ListBox),
--:   on_press = Optional(Function({ controls.PressEvent }, {})),
--: }

--: PlanePointerEvent = {
--:   x = Number, y = Number, units_per_pixel = Number, press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, button = String, device = String,
--: }
--: PlaneTool = {
--:   uses_middle_button = Optional(Boolean), on_key = Optional(Function({ String }, { Boolean })),
--:   on_pointer_down = Function({ PlanePointerEvent }, {}), on_pointer_move = Function({ PlanePointerEvent }, {}),
--:   on_pointer_up = Function({ PlanePointerEvent }, {}), cancel_stroke = Function({}, { Boolean }),
--:   get_cursor_shape = Function({ Optional(PlanePointerEvent) }, { Optional(String) }),
--: }
-- Something that is drawn over the picture of the plane, below its marks. draw(list, w, h, args, status): w, h: of the whole plane in logical pixels. It's always the same function, and called again when the version has changed.
-- parted: it's told in status.visible_box which part of that is visible, and called again when that changes.
--: PlaneOverlay = { draw = elements.DrawFunction, version = Number, needs_visible_box = Optional(Boolean) }
-- An element at a place on the plane, above what is drawn over it and below the marks. x, y, w, h: in units of the plane; the element gets that room at the current scale, and what doesn't fit is cut off.
-- takes_pointer: false: the pointer and the wheel mean the plane there, as if the element weren't there. Only windows show them (ui.window_renderer).
--: PlacedElement = { key = String, x = Number, y = Number, width = Number, height = Number, element = elements.Element, takes_pointer = Boolean }

--: WindowRectCallback = Function({ popups.Rect }, { Optional(popups.Rect) })
--: ResizableWindow = {
--:   move_and_resize = Function({ WindowRectCallback, Function({}, {}) }, {}), schedule_after = Function({ Number, Function({}, {}) }, {}),
--: }
-- The view after the window has the size w, h: all of it, or this scale and position.
--: RequestedView = { scale = Number, left = Number, top = Number, width = Number, height = Number, shows_whole_plane = Boolean }
-- A zoom that waits for the window to be resized.
-- fits: not enlarged if there's space for that, regardless of factor.
--: PendingZoom = { factor = Number, x = Optional(Number), y = Optional(Number), should_fit_whole_plane = Boolean }

local EMPTY_SIZE = { width = 0, height = 0 }
--: is(EMPTY_SIZE, ViewSize)

local PlaneView = {}
PlaneView.__index = PlaneView

-- shown: the scale at the last put(), nil before the first. at: the point that stays in place while zooming. moved: scrolling that hasn't been applied yet. held: where the pointer holds the plane. left, top: the position.
-- sight: what has to be scrolled into view. choice, followed: the active mark at the last check. pressed: the mark that was pressed here, which isn't scrolled into view.
-- w, h, room: from the last put().
-- inner: see frames. frame: see grows_with. next: the size that was requested from the window. zooming: the request after that one. is_asked: it's about to be sent. pans: whether some of the plane isn't visible.
-- changes: "pans" when that changes, "" for a new scale, "wanted" for the code that displays it, "asks" for a focus request, "area" for the selected area.
function M.new(saved)
	--: is(saved, Optional(SavedPlaneView))
	--: returns(PlaneView)
	local plane = setmetatable({ fit_mode = saved and saved.fit_mode, scale = saved and saved.scale or 1, displayed_scale = nil, zoom_center = nil, pending_scroll = nil, drag_position = nil, left = 0, top = 0, area_to_reveal = nil, list_selection = nil, last_scroll_request_id = 0, pressed_mark_key = nil, is_focus_requested = false,
		area_selection = nil, tool = nil, is_tool_active = false, tool_cursor_shape = nil, content_width = 0, content_height = 0, view_size = EMPTY_SIZE, resizable_window = nil, requested_view = nil, pending_zoom = nil, is_resize_pending = false, is_partly_hidden = false, on_pointer_move = nil,
		default_fit_mode = "whole", is_centered = false, fitted_area = nil, is_new = saved == nil, last_position = nil, changes = change_tracking.new() }, PlaneView)
	--: is(plane.displayed_scale, Optional(Number))
	--: is(plane.zoom_center, Optional(Point))
	--: is(plane.pending_scroll, Optional(Point))
	--: is(plane.drag_position, Optional(Point))
	--: is(plane.area_to_reveal, Optional(PlaneArea))
	--: is(plane.list_selection, Optional(list_selections.ListSelection))
	--: is(plane.pressed_mark_key, Optional(String))
	--: is(plane.area_selection, Optional(AreaSelection)); is(plane.tool, Optional(PlaneTool)); is(plane.tool_cursor_shape, Optional(String))
	--: is(plane.on_pointer_move, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: is(plane.view_size, ViewSize); is(plane.fitted_area, Optional(PlaneArea)); is(plane.is_new, Boolean)
	--: is(plane.resizable_window, Optional(ResizableWindow)); is(plane.requested_view, Optional(RequestedView)); is(plane.pending_zoom, Optional(PendingZoom))
	if not saved then plane.fit_mode = "whole" end
	return plane
end

function PlaneView:create_saved_state()
	local out = { fit_mode = self.fit_mode, scale = self.scale }
	--: is(out, SavedPlaneView)
	return out
end

function PlaneView:get_scale()
	self.changes:read("")
	return self.displayed_scale or self.scale
end

function PlaneView:set_fit_mode(how)
	--: is(how, String)
	--: returns()
	self.fit_mode, self.zoom_center = how, nil
	self.is_centered, self.last_position = how == "cover" or how == "original" or self.fitted_area ~= nil, nil
	self.changes:record_change("wanted")
end

function PlaneView:set_fitted_area(area)
	--: is(area, Optional(PlaneArea))
	--: returns()
	-- One that was open before stays where it was.
	if area and not self.fitted_area and self.is_new then self.is_centered = true end
	self.fitted_area, self.is_new = area, false
end

function PlaneView:set_default_fit_mode(how)
	--: is(how, String)
	--: returns()
	self.default_fit_mode = how
end

function PlaneView:set_resizable_window(frame)
	--: is(frame, Optional(ResizableWindow))
	--: returns()
	self.resizable_window = frame
end

-- One axis of within_room. at: the pointer. from: where the image begins. image: its new size. own: the window. room_from and room_to: from within_room's room.
-- Returns the start and size of the window, and where the image begins in it.
local function compute_window_axis(at, from, by, image, own, was, room_from, room_to, keeps)
	--: is(at, Number); is(from, Number); is(by, Number); is(image, Number); is(own, Number); is(was, Number); is(room_from, Number)
	--: is(room_to, Number); is(keeps, Boolean)
	--: returns(Number, Number, Number)
	local start = at + (from - at) * by
	-- If the user made the window smaller than the image although there was space, it stays that way until the whole image fits.
	if keeps and was > own + 1 and own < room_to - room_from - EDGE_TOLERANCE_PX then room_from, room_to = 0, own end
	local size = min(image, room_to - room_from)
	local first = floor(max(room_from, min(start, room_to - size)) + 0.5)
	size = max(MIN_WINDOW_SIZE_PX, floor(size + 0.5))
	return first, size, min(0, max(start - first, size - image))
end

-- The window for a zoom: as large as the image if that fits the available area. So its size only depends on the scale, and zooming out reverses zooming in. The point under the pointer
-- stays in place unless the area's edge prevents it. room: the area, relative to the window's top left corner.
local function compute_window_for_zoom(self, zooming, room)
	--: is(self, PlaneView); is(zooming, PendingZoom); is(room, popups.Rect)
	--: returns(RequestedView, popups.Rect)
	local scale, view_size = self.displayed_scale or 1, self.view_size
	-- What is shown fits a window of whole pixels. Without the scale that was asked for, zooming in and out again would make it a little smaller each time.
	if abs(self.scale - scale) * min(self.content_width, self.content_height) <= 1 then scale = self.scale end
	local new = zooming.should_fit_whole_plane and min(1, room.w / self.content_width, room.h / self.content_height) or max(MIN_SCALE, min(MAX_SCALE, scale * zooming.factor))
	local by, width, height = new / scale, self.content_width * new, self.content_height * new
	local x, w, left = compute_window_axis(zooming.x or view_size.width / 2, self.left, by, width, view_size.width, self.content_width * scale, room.x, room.x + room.w, not zooming.should_fit_whole_plane)
	local y, h, top = compute_window_axis(zooming.y or view_size.height / 2, self.top, by, height, view_size.height, self.content_height * scale, room.y, room.y + room.h, not zooming.should_fit_whole_plane)
	local wanted = { scale = new, left = left, top = top, width = w, height = h, shows_whole_plane = width <= w + 1 and height <= h + 1 } --: is(wanted, RequestedView)
	local box = { x = x, y = y, w = w, h = h } --: is(box, popups.Rect)
	return wanted, box
end

function PlaneView:zoom_window(frame)
	--: is(frame, ResizableWindow)
	--: returns()
	self.is_resize_pending = true
	local function taken()
		--: returns(Optional(PendingZoom))
		local zooming = self.pending_zoom
		self.is_resize_pending, self.pending_zoom = false, nil
		return zooming
	end
	frame.move_and_resize(function(room)
		--: is(room, popups.Rect)
		local zooming = taken()
		if not zooming then return nil end
		local wanted, box = compute_window_for_zoom(self, zooming, room)
		if box.x == 0 and box.y == 0 and box.w == self.view_size.width and box.h == self.view_size.height then
			self:zoom_without_resizing(zooming)
			return nil
		end
		self.requested_view = wanted
		frame.schedule_after(RESIZE_TIMEOUT_MS, function()
			if self.requested_view ~= wanted then return end
			-- It didn't get the requested size, or it hasn't changed.
			self.requested_view = nil
			self:zoom_without_resizing(zooming)
			self:process_pending_zoom()
		end)
		return box
	end, function()
		local zooming = taken()
		if zooming then self:zoom_without_resizing(zooming) end
	end)
end

-- For what was asked for while it waited for the window.
function PlaneView:process_pending_zoom()
	local frame = self.resizable_window
	if frame and self.pending_zoom and not self.requested_view and not self.is_resize_pending then self:zoom_window(frame) end
end

function PlaneView:zoom_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local frame, zooming = self.resizable_window, self.pending_zoom
	if not frame or self.area_selection or not self.displayed_scale then return self:scale_by(factor, x, y) end
	local new = { factor = (zooming and zooming.factor or 1) * factor, x = x, y = y, should_fit_whole_plane = false } --: is(new, PendingZoom)
	self:request_zoom(new)
end

function PlaneView:request_zoom(zooming)
	--: is(zooming, PendingZoom)
	--: returns()
	local frame = self.resizable_window
	if not frame then return end
	self.pending_zoom = zooming
	if not self.requested_view and not self.is_resize_pending then self:zoom_window(frame) end
end

-- At its original size, or if there isn't enough space, as large as possible with all of it visible.
function PlaneView:reset_zoom()
	if not self.resizable_window or self.area_selection or not self.displayed_scale then return self:set_fit_mode(self.default_fit_mode) end
	local new = { factor = 1, x = nil, y = nil, should_fit_whole_plane = true } --: is(new, PendingZoom)
	self:request_zoom(new)
end

-- The view after a zoom that doesn't resize the window.
function PlaneView:zoom_without_resizing(zooming)
	--: is(zooming, PendingZoom)
	--: returns()
	if zooming.should_fit_whole_plane then self:set_fit_mode("whole") else self:scale_by(zooming.factor, zooming.x, zooming.y) end
end

-- Zooms without resizing the window.
function PlaneView:scale_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local scale = self.fit_mode and self.displayed_scale or self.scale
	self.fit_mode, self.scale = nil, max(MIN_SCALE, min(MAX_SCALE, scale * factor))
	local at = x and y and { x = x, y = y } or nil
	--: is(at, Optional(Point))
	self.zoom_center = at
	self.changes:record_change("wanted")
end

function PlaneView:scroll_by(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local before = self.pending_scroll
	local moved = { x = x + (before and before.x or 0), y = y + (before and before.y or 0) }
	--: is(moved, Point)
	self.pending_scroll = moved
	self.changes:record_change("wanted")
end

function PlaneView:scroll_into_view(area)
	--: is(area, PlaneArea)
	--: returns()
	self.area_to_reveal = area
	self.changes:record_change("wanted")
end

function PlaneView:request_focus()
	self.is_focus_requested = true
	self.changes:record_change("wanted")
	self.changes:record_change("asks")
end

-- Takes back a request for the focus that wasn't answered, as the plane had it already: it would take the focus from what gets it next.
function PlaneView:cancel_focus_request()
	if not self.is_focus_requested then return end
	self.is_focus_requested = false
	self.changes:record_change("asks")
end

-- Areas ------------------------------------------------------------------------------------------------

-- One direction: from and to on lines.
local function snap_range_to_grid(from, to, step, size)
	--: is(from, Number); is(to, Number); is(step, GridLines); is(size, Number)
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

local function snap_area_to_grid(area, grid, w, h)
	--: is(area, PlaneArea); is(grid, PlaneGrid); is(w, Number); is(h, Number)
	--: returns(PlaneArea)
	local left, right = snap_range_to_grid(area.x, area.x + area.width, grid.x, w)
	local top, bottom = snap_range_to_grid(area.y, area.y + area.height, grid.y, h)
	return { x = left, y = top, width = right - left, height = bottom - top }
end

function PlaneView:select_area(done, area, grid, each)
	--: is(grid, Optional(PlaneGrid)); is(each, Optional(Function({ PlaneArea }, {})))
	--: is(done, Function({ Optional(PlaneArea) }, {}))
	--: is(area, Optional(PlaneArea))
	--: returns()
	self:cancel_area_selection()
	local giving = { on_area_changed = each, grid = grid, on_finished = done, is_new = area == nil, area = area, first_corner = nil, drag_start = nil, area_at_drag_start = nil, gripped_edges = nil }
	--: is(giving, AreaSelection)
	self.area_selection = giving
	if area then self.area_to_reveal = area end
	self.changes:record_change("area")
	self.changes:record_change("asks")
	self:request_focus()
end

function PlaneView:set_selected_area(area)
	--: is(area, PlaneArea)
	--: returns()
	local giving = self.area_selection
	if not giving then return end
	giving.area, giving.drag_start = area, nil
	self.changes:record_change("area")
end

local function finish_area_selection(self, area)
	--: is(self, PlaneView)
	--: is(area, Optional(PlaneArea))
	--: returns()
	local giving = self.area_selection
	self.area_selection = nil
	self.changes:record_change("area")
	self.changes:record_change("asks")
	if giving then giving.on_finished(area) end
end

function PlaneView:accept_area_selection()
	local giving = self.area_selection
	if giving and giving.area then finish_area_selection(self, giving.area) end
end

function PlaneView:cancel_area_selection()
	if self.area_selection then finish_area_selection(self, nil) end
end

function PlaneView:set_pointer_move_callback(callback)
	--: is(callback, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: returns()
	self.on_pointer_move = callback
	self.changes:record_change("asks")
end

function PlaneView:set_tool(hand)
	--: is(hand, Optional(PlaneTool))
	--: returns()
	self.tool, self.is_tool_active, self.tool_cursor_shape = hand, false, nil
	if hand then self:request_focus() else self.changes:record_change("asks") end
end

-- The pointer was taken away during a drag.
function PlaneView:cancel_drag()
	local hand = self.tool
	if hand and self.is_tool_active then
		self.is_tool_active = false
		hand.cancel_stroke()
	end
	local giving = self.area_selection
	if not giving or not giving.drag_start then return end
	giving.area, giving.drag_start = giving.area_at_drag_start, nil
	self.changes:record_change("area")
end

function PlaneView:is_selecting_area()
	self.changes:read("area")
	return self.area_selection ~= nil
end

function PlaneView:get_visible_selected_area()
	--: returns(Optional(PlaneArea))
	self.changes:read("area")
	local giving = self.area_selection
	if not giving then return nil end
	local corner = giving.first_corner
	if not corner then return giving.area end
	self.changes:read("")
	local size = max(1, floor(CORNER_MARKER_SIZE_PX / (self.displayed_scale or 1) + 0.5))
	local out = { x = corner.x - floor(size / 2), y = corner.y - floor(size / 2), width = size, height = size }
	--: is(out, PlaneArea)
	return out
end

-- Converts a point of the view to whole units of the plane, limited to its bounds.
local function point_from_view_position(self, x, y)
	--: is(self, PlaneView)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Point)
	local scale = self.displayed_scale or 1
	local at = { x = max(0, min(self.content_width, floor((x - self.left) / scale + 0.5))), y = max(0, min(self.content_height, floor((y - self.top) / scale + 0.5))) }
	--: is(at, Point)
	return at
end

-- The area with these corners; nil if it's almost empty.
local function area_from_corners(self, a, b)
	--: is(self, PlaneView)
	--: is(a, Point)
	--: is(b, Point)
	--: returns(Optional(PlaneArea))
	local tiny = MIN_AREA_SIZE_PX / (self.displayed_scale or 1)
	local w, h = max(a.x, b.x) - min(a.x, b.x), max(a.y, b.y) - min(a.y, b.y)
	if w < tiny and h < tiny then return nil end
	local out = { x = min(a.x, b.x, self.content_width - 1), y = min(a.y, b.y, self.content_height - 1), width = max(1, w), height = max(1, h) }
	--: is(out, PlaneArea)
	return out
end

-- What a press at this point grabs of an area, or nil.
local function find_grip(self, area, at, near)
	--: is(self, PlaneView)
	--: is(area, PlaneArea)
	--: is(at, Point)
	--: is(near, Number)
	--: returns(Optional(GrippedEdges))
	near = near / (self.displayed_scale or 1)
	local right, bottom = area.x + area.width, area.y + area.height
	if at.x < area.x - near or at.y < area.y - near or at.x > right + near or at.y > bottom + near then return nil end
	-- Leave some space in the middle, however small the area is.
	local near_x, near_y = min(near, area.width / 4), min(near, area.height / 4)
	local grip = { left = at.x < area.x + near_x, right = at.x > right - near_x, top = at.y < area.y + near_y, bottom = at.y > bottom - near_y }
	--: is(grip, GrippedEdges)
	if not (grip.left or grip.right or grip.top or grip.bottom) then
		grip.left, grip.right, grip.top, grip.bottom = true, true, true, true
	end
	return grip
end

-- The area with the grabbed edges moved.
local function move_area_edges(self, area, grip, by_x, by_y)
	--: is(self, PlaneView)
	--: is(area, PlaneArea)
	--: is(grip, GrippedEdges)
	--: is(by_x, Number)
	--: is(by_y, Number)
	--: returns(PlaneArea)
	local x, y, right, bottom = area.x, area.y, area.x + area.width, area.y + area.height
	if grip.left and grip.right then
		x = max(0, min(self.content_width - area.width, x + by_x))
		right = x + area.width
	elseif grip.left then x = max(0, min(right - 1, x + by_x))
	elseif grip.right then right = max(x + 1, min(self.content_width, right + by_x)) end
	if grip.top and grip.bottom then
		y = max(0, min(self.content_height - area.height, y + by_y))
		bottom = y + area.height
	elseif grip.top then y = max(0, min(bottom - 1, y + by_y))
	elseif grip.bottom then bottom = max(y + 1, min(self.content_height, bottom + by_y)) end
	local out = { x = x, y = y, width = right - x, height = bottom - y }
	--: is(out, PlaneArea)
	return out
end

-- What a press there grabs while there is `each`: only edges, and none of an area that is everything, as they would be in the way of drawing one that begins there.
local function find_edge_grip(self, giving, at, near)
	--: is(self, PlaneView); is(giving, AreaSelection); is(at, Point); is(near, Number)
	--: returns(Optional(GrippedEdges))
	local area = giving.area
	if not area or area.width >= self.content_width and area.height >= self.content_height then return nil end
	local grip = find_grip(self, area, at, near)
	return grip and not (grip.left and grip.right and grip.top and grip.bottom) and grip or nil
end

-- Whether dragging changes an area instead of scrolling.
local function handle_area_drag(self, giving, d)
	--: is(self, PlaneView)
	--: is(giving, AreaSelection)
	--: is(d, controls.DragEvent)
	--: returns(Boolean)
	local at = point_from_view_position(self, d.x, d.y)
	if d.is_start then
		-- An area that only has its first corner can't be grabbed.
		local area = not giving.first_corner and giving.area or nil
		local near, each = d.device == "touch" and TOUCH_GRIP_DISTANCE_PX or GRIP_DISTANCE_PX, giving.on_area_changed
		giving.drag_start, giving.area_at_drag_start = at, area
		if each then giving.gripped_edges = find_edge_grip(self, giving, at, near) else giving.gripped_edges = area and find_grip(self, area, at, near) end
		-- Next to an existing area.
		if not giving.gripped_edges and not giving.is_new and not each then giving.drag_start = nil else giving.first_corner = nil end
	end
	local from, was, grip = giving.drag_start, giving.area_at_drag_start, giving.gripped_edges
	if not from then return false end
	if was and grip then giving.area = move_area_edges(self, was, grip, at.x - from.x, at.y - from.y)
	else giving.area = area_from_corners(self, from, at) or giving.on_area_changed and was or nil end
	local area, grid = giving.area, giving.grid
	if area and area ~= was and grid and d.is_ctrl_pressed then giving.area = snap_area_to_grid(area, grid, self.content_width, self.content_height) end
	self.changes:record_change("area")
	if d.is_end then
		giving.drag_start = nil
		local each, new = giving.on_area_changed, giving.area
		if each then
			if new and was and (new.x ~= was.x or new.y ~= was.y or new.width ~= was.width or new.height ~= was.height) then each(new) end
		elseif giving.is_new and not grip then self:accept_area_selection() end
	end
	return true
end

local function handle_area_press(self, giving, x, y)
	--: is(self, PlaneView)
	--: is(giving, AreaSelection)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	if giving.on_area_changed then return end
	local at, corner = point_from_view_position(self, x, y), giving.first_corner
	local area = corner and area_from_corners(self, corner, at)
	if area then
		giving.area, giving.first_corner = area, nil
		if giving.is_new then return self:accept_area_selection() end
	else giving.first_corner = at end
	self.changes:record_change("area")
end

local DIRECTION_BY_KEY = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 } }
--: is(DIRECTION_BY_KEY, Map(String, Point))
local ALL_EDGES, BOTTOM_RIGHT_EDGES = { left = true, right = true, top = true, bottom = true }, { left = false, right = true, top = false, bottom = true }
--: is(ALL_EDGES, GrippedEdges)
--: is(BOTTOM_RIGHT_EDGES, GrippedEdges)

-- Returns whether it handled the key.
local function handle_area_key(self, giving, e)
	--: is(self, PlaneView)
	--: is(giving, AreaSelection)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local arrow, area, scale, room = DIRECTION_BY_KEY[e.key_name or ""], giving.area, self.displayed_scale or 1, self.view_size
	local each = giving.on_area_changed
	if e.key_name == "escape" then
		if each then return false end
		self:cancel_area_selection()
		return true
	end
	if not arrow and e.key_name ~= "enter" then return false end
	if area and not arrow then
		if each then return false end
		if not e.is_repeat then self:accept_area_selection() end
		return true
	end
	if area and arrow then
		local way, grid = max(1, floor(ARROW_KEY_DISTANCE_PX / scale + 0.5)), e.is_ctrl_pressed and giving.grid or nil
		-- At least one step, or it would stay where it is.
		area = move_area_edges(self, area, e.is_shift_pressed and BOTTOM_RIGHT_EDGES or ALL_EDGES, arrow.x * max(way, grid and grid.x.block_size_px or 0), arrow.y * max(way, grid and grid.y.block_size_px or 0))
		if grid then area = snap_area_to_grid(area, grid, self.content_width, self.content_height) end
	else
		-- Start with a third of the visible part.
		local left, top = max(0, self.left), max(0, self.top)
		local width, height = min(room.width, self.left + self.content_width * scale) - left, min(room.height, self.top + self.content_height * scale) - top
		local a, b = point_from_view_position(self, left + width / 3, top + height / 3), point_from_view_position(self, left + width * 2 / 3, top + height * 2 / 3)
		local smallest = { x = min(a.x, self.content_width - 1), y = min(a.y, self.content_height - 1), width = 1, height = 1 }
		--: is(smallest, PlaneArea)
		area = area_from_corners(self, a, b) or smallest
	end
	giving.area, giving.first_corner, self.area_to_reveal = area, nil, area
	self.changes:record_change("area")
	self.changes:record_change("wanted")
	if each then each(area) end
	return true
end

-- What the tool gets of raw pointer input; whether it used it.
local function pass_pointer_input_to_tool(self, hand, p)
	--: is(self, PlaneView); is(hand, PlaneTool); is(p, controls.PointerInput)
	--: returns(Boolean)
	local scale = self.displayed_scale or 1
	local at = { x = (p.x - self.left) / scale, y = (p.y - self.top) / scale, units_per_pixel = 1 / scale, press_count = p.press_count, is_shift_pressed = p.is_shift_pressed, is_ctrl_pressed = p.is_ctrl_pressed, button = p.button or "", device = p.device } --: is(at, PlanePointerEvent)
	local was_held, is_used = self.is_tool_active, false
	if p.discriminator == "press" and (p.button == "left" or p.button == "middle" and hand.uses_middle_button) then
		self.is_tool_active, is_used = true, true
		self:request_focus()
		hand.on_pointer_down(at)
	elseif was_held and p.discriminator == "release" then
		self.is_tool_active, is_used = false, true
		hand.on_pointer_up(at)
	elseif was_held and p.discriminator == "move" then
		is_used = true
		hand.on_pointer_move(at)
	end
	local pointer = hand.get_cursor_shape(at)
	if pointer ~= self.tool_cursor_shape then
		self.tool_cursor_shape = pointer
		self.changes:record_change("asks")
	end
	return is_used
end

-- Display ----------------------------------------------------------------------------------------------

local function compute_scale(self, w, h, room)
	--: is(self, PlaneView)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: returns(Number)
	local inner = self.fitted_area
	if inner then w, h = max(1, inner.width), max(1, inner.height) end
	if self.fit_mode == "whole" then return min(1, room.width / w, room.height / h) end
	if self.fit_mode == "all" then return min(room.width / w, room.height / h) end
	if self.fit_mode == "cover" then return max(room.width / w, room.height / h) end
	if self.fit_mode == "original" then return 1 end
	return self.fit_mode == "wide" and room.width / w or self.scale
end

function PlaneView:compute_scaled_size(w, h, room)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: returns(Number, Number)
	local scale = compute_scale(self, w, h, room)
	return w * scale, h * scale
end

-- The start of content with this length: centered, or 0 if it doesn't fit.
local function constrain_position(at, long, room)
	--: is(at, Number)
	--: is(long, Number)
	--: is(room, Number)
	--: returns(Number)
	if long <= room then return (room - long) / 2 end
	return max(room - long, min(0, floor(at + 0.5)))
end

-- The scroll position closest to `at` that makes the range from `from` visible, or fills the view with it if it's longer.
local function scroll_range_into_view(at, from, long, room)
	--: is(at, Number)
	--: is(from, Number)
	--: is(long, Number)
	--: is(room, Number)
	--: returns(Number)
	local a, b = -from, room - from - long
	return max(min(a, b), min(max(a, b), at))
end

function PlaneView:scroll_to_active_mark(on)
	--: is(on, PlaneContent)
	--: returns()
	local list = on.list_box
	if not list then return end
	local choice, pressed = list.list_options.list_selection, self.pressed_mark_key
	local active, asked = choice:get_active_key()
	if self.list_selection == choice and self.last_scroll_request_id == asked then return end
	local is_new = self.list_selection ~= choice
	self.list_selection, self.last_scroll_request_id, self.pressed_mark_key = choice, asked, nil
	-- A restored view keeps its saved position instead of scrolling to the active mark.
	if is_new or not active or active == pressed then return end
	for _, mark in ipairs(on.marks or {}) do
		if mark.key == active then
			local sight = { x = mark.x, y = mark.y, width = mark.width, height = mark.height }
			--: is(sight, PlaneArea)
			self.area_to_reveal = sight
		end
	end
end

function PlaneView:update_layout(w, h, room, rtl, x, y)
	--: is(w, Number)
	--: is(h, Number)
	--: is(room, ViewSize)
	--: is(rtl, Boolean)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number, Number)
	local wanted, frame = self.requested_view, self.resizable_window
	local has_come = wanted ~= nil and (room.width ~= self.view_size.width or room.height ~= self.view_size.height)
	if wanted and has_come then
		self.requested_view, self.fit_mode, self.scale, self.zoom_center = nil, wanted.shows_whole_plane and "all" or nil, wanted.scale, nil
		x, y = rtl and room.width - wanted.left - w * wanted.scale or wanted.left, wanted.top
	end
	local put_at = self.last_position
	-- Scrolling by a browser is in whole pixels.
	if self.pending_scroll or self.area_to_reveal or not self.fit_mode or put_at and abs(x - put_at.x) + abs(y - put_at.y) > 3 then self.is_centered = false end
	local scale, was, at, moved = compute_scale(self, w, h, room), self.displayed_scale, self.zoom_center, self.pending_scroll
	local width, height = w * scale, h * scale
	if was and was ~= scale and not has_come then
		local stays_x, stays_y = at and at.x or room.width / 2, at and at.y or room.height / 2
		if rtl then stays_x = room.width - stays_x end
		x, y = stays_x - (stays_x - x) * scale / was, stays_y - (stays_y - y) * scale / was
	end
	if moved then x, y = x + (rtl and moved.x or -moved.x), y - moved.y end
	local sight = self.area_to_reveal
	if sight then
		x = scroll_range_into_view(x, (rtl and w - sight.x - sight.width or sight.x) * scale, sight.width * scale, room.width)
		y = scroll_range_into_view(y, sight.y * scale, sight.height * scale, room.height)
	end
	self.zoom_center, self.pending_scroll, self.area_to_reveal = nil, nil, nil
	self.content_width, self.content_height, self.view_size = w, h, room
	if was ~= scale then
		self.displayed_scale = scale
		self.changes:record_change("")
	end
	if self.is_centered then
		local inner = self.fitted_area
		local middle_x, middle_y = inner and inner.x + inner.width / 2 or w / 2, inner and inner.y + inner.height / 2 or h / 2
		x, y = room.width / 2 - (rtl and w - middle_x or middle_x) * scale, room.height / 2 - middle_y * scale
	end
	x, y = constrain_position(x, width, room.width), constrain_position(y, height, room.height)
	local now_at = { x = x, y = y } --: is(now_at, Point)
	self.last_position = now_at
	self.left, self.top = rtl and room.width - x - width or x, y
	local pans = width > room.width + 0.5 or height > room.height + 0.5
	if pans ~= self.is_partly_hidden then
		self.is_partly_hidden = pans
		self.changes:record_change("pans")
	end
	if has_come and frame and self.pending_zoom then frame.schedule_after(0, function() self:process_pending_zoom() end) end
	return self.left, self.top, x
end

-- Whether some of the plane isn't visible, or won't be after the requested resize.
function PlaneView:is_partly_visible()
	--: returns(Boolean)
	self.changes:read("pans")
	local wanted = self.requested_view
	if wanted then return not wanted.shows_whole_plane end
	return self.is_partly_hidden
end

function PlaneView:set_position(left, top)
	--: is(left, Number)
	--: is(top, Number)
	--: returns()
	self.left, self.top = left, top
end

function PlaneView:get_control(on)
	--: is(on, PlaneContent)
	--: returns(controls.ControlProperties)
	self.changes:read("asks")
	self.changes:read("pans")
	return {
		role = "group", name = on.accessible_name, is_focusable = true, is_focus_requested = self.is_focus_requested, get_pixels_per_unit = function() return self.content_width > 1 and self.displayed_scale or nil end,
		on_focus_change = function(got) if got then self.is_focus_requested = false end end,
		on_key = function(e)
			local giving = self.area_selection
			if e.is_alt_pressed or e.is_super_pressed then return false end
			if giving and (not e.is_ctrl_pressed or giving.grid) and handle_area_key(self, giving, e) then return true end
			if e.is_ctrl_pressed then return false end
			local hand = self.tool
			local of_hand, name = hand and hand.on_key, e.key_name
			if of_hand and name and of_hand((e.is_shift_pressed and "shift+" or "") .. name) then return true end
			if e.text == "+" then self:zoom_by(ZOOM_FACTOR) elseif e.text == "-" then self:zoom_by(1 / ZOOM_FACTOR) elseif e.text == "0" then self:reset_zoom() else return false end
			return true
		end,
		-- One step of a mouse wheel is similar to a key press. Touchpads send many small steps.
		zoom_at = function(dy, x, y) self:zoom_by(1.01 ^ -max(-20, min(20, dy)), x, y) end,
		press = function(p)
			local giving = self.area_selection
			if giving then return handle_area_press(self, giving, p.x, p.y) end
			local list, marks, scale = on.list_box, on.marks or {}, self.displayed_scale or 1
			local x, y = (p.x - self.left) / scale, (p.y - self.top) / scale
			for i = #marks, 1, -1 do
				local mark = marks[i]
				if list and mark and x >= mark.x and y >= mark.y and x < mark.x + mark.width and y < mark.y + mark.height then
					self.pressed_mark_key = mark.key
					local press = list:get_option_control(mark.key).press
					if press then return press(p) end
				end
			end
			if on.on_press then on.on_press(p) end
		end,
		on_pointer_leave = self.on_pointer_move and function()
			local told = self.on_pointer_move
			if told then told(nil, nil) end
		end or nil,
		on_pointer_input = function(p)
			local giving, hand, told = self.area_selection, self.tool, self.on_pointer_move
			if told and p.discriminator == "move" then
				local scale = self.displayed_scale or 1
				told((p.x - self.left) / scale, (p.y - self.top) / scale)
			end
			if hand then return pass_pointer_input_to_tool(self, hand, p) end
			if p.discriminator ~= "move" or p.button then return false end
			local grip = giving and giving.on_area_changed and find_edge_grip(self, giving, point_from_view_position(self, p.x, p.y), GRIP_DISTANCE_PX) or nil
			local edge = grip and (grip.top and "top" or grip.bottom and "bottom" or "") .. ((grip.top or grip.bottom) and (grip.left or grip.right) and "_" or "") .. (grip.left and "left" or grip.right and "right" or "") .. "_resize" or nil
			if edge ~= self.edge then
				self.edge = edge
				self.changes:record_change("asks")
			end
			return false
		end,
		cursor_shape = self.tool and (self.tool_cursor_shape or self.tool.get_cursor_shape(nil)) or self.area_selection and self.edge or self.area_selection and "crosshair" or self.is_partly_hidden and "grab" or nil,
		can_drag = function()
			local scale, room = self.displayed_scale or 1, self.view_size
			-- Everything is visible, so there's nothing to scroll.
			return self.area_selection ~= nil or self.content_width * scale > room.width + 0.5 or self.content_height * scale > room.height + 0.5
		end,
		pan_by = function(dx, dy) self:scroll_by(-dx, -dy) end,
		can_pan = function()
			local scale, room = self.displayed_scale or 1, self.view_size
			return self.content_width * scale > room.width + 0.5 or self.content_height * scale > room.height + 0.5
		end,
		on_drag = function(d)
			local point, giving = self.drag_position, self.area_selection
			if giving and handle_area_drag(self, giving, d) then return end
			if point and not d.is_start then self:scroll_by(point.x - d.x, point.y - d.y) end
			local at = { x = d.x, y = d.y }
			--: is(at, Point)
			self.drag_position = at
		end,
	}
end

M.Plane, M.snap_area_to_grid = PlaneView, snap_area_to_grid

return M
