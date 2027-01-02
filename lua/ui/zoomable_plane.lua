-- The view of a plane (page_description.PlaneElement): its scale and its position, and the area that the user is selecting on it. A plane
-- is a surface with a fixed size in its own units, such as an image, a map or a board, that can be zoomed and scrolled.
--
-- UiState:get_plane_view() creates one and keeps it for the next time that the plane is shown.
local change_tracking = require("object_store.change_tracking")
local list_selections = require("ui.choice")
local controls = require("ui.control")
local display_lists = require("draw.display_list")
local elements = require("ui.elements")
local list_boxes = require("ui.list")
local style_sheets = require("ui.style_sheets")
local windows = require("window.window")

local M = {}

local abs, floor, max, min = math.abs, math.floor, math.max, math.min

local MIN_SCALE, MAX_SCALE = 1 / 64, 32
-- The zoom factor per key press.
local ZOOM_FACTOR = 1.25
-- In logical pixels. ARROW_KEY_DISTANCE_PX: how far an arrow key moves an area. GRIP_DISTANCE_PX, TOUCH_GRIP_DISTANCE_PX: how close to an
-- edge a press grabs it. MIN_AREA_SIZE_PX: a smaller area is considered drawn by accident. CORNER_MARKER_SIZE_PX: the size of the mark for
-- the first of two corners.
local ARROW_KEY_DISTANCE_PX, GRIP_DISTANCE_PX, TOUCH_GRIP_DISTANCE_PX, MIN_AREA_SIZE_PX, CORNER_MARKER_SIZE_PX = 8, 6, 16, 4, 9
-- The minimum size of a window, and how close to the edge of the available area it counts as touching it. In logical pixels.
local MIN_WINDOW_SIZE_PX, EDGE_TOLERANCE_PX = 24, 1.5
-- By the edges that are dragged.
local RESIZE_CURSOR_SHAPES = { n = "n_resize", ne = "ne_resize", e = "e_resize", se = "se_resize", s = "s_resize", sw = "sw_resize", w = "w_resize", nw = "nw_resize" }
--: is(RESIZE_CURSOR_SHAPES, Map(String, windows.MouseCursorShape))
-- How long to wait until the window has the requested size.
local RESIZE_TIMEOUT_MS = 200

--: ViewSize = { width = Number, height = Number }
-- How the scale depends on the size of the view.
-- "whole": all of the plane is visible, but not enlarged. "all": as large as possible with all of it visible. "wide": fills the width.
-- "cover": as small as possible without empty space. "original": one logical pixel per unit.
--: PlaneFitMode = OneOf("whole", "all", "wide", "cover", "original")
local FIT_MODES_BY_NAME = { whole = "whole", all = "all", wide = "wide", cover = "cover", original = "original" } --: is(FIT_MODES_BY_NAME, Map(String, PlaneFitMode))
-- fit_mode: nil if the user has chosen a scale.
--: SavedPlaneView = { fit_mode = Optional(PlaneFitMode), scale = Number }
--: Point = { x = Number, y = Number }
-- A rectangle in whole units of the plane.
--: PlaneArea = { x = Number, y = Number, width = Number, height = Number }
-- The edges of an area that move with the pointer. All of them if it was grabbed in the middle.
--: GrippedEdges = { left = Boolean, right = Boolean, top = Boolean, bottom = Boolean }
-- The lines at start_offset_px, start_offset_px + block_size_px and so on, in units of the plane.
--: GridLines = { block_size_px = Number, start_offset_px = Number }
--: PlaneGrid = { x = GridLines, y = GridLines }
-- An area that the user is selecting.
-- is_new: there is no area to adjust, so the first one that is drawn is the result.
-- first_corner: the first of two pressed corners. drag_start: where the drag started. area_at_drag_start: the area at that time. nil if the
-- drag scrolls the plane.
--: AreaSelection = {
--:   on_area_changed = Optional(Function({ PlaneArea }, {})), grid = Optional(PlaneGrid), on_finished = Function({ Optional(PlaneArea) }, {}), is_new = Boolean,
--:   area = Optional(PlaneArea), first_corner = Optional(Point), drag_start = Optional(Point), area_at_drag_start = Optional(PlaneArea), gripped_edges = Optional(GrippedEdges),
--: }
-- A mark on the plane. x, y, width, height: in whole units of the plane. style_rule: takes precedence over the rule for marks. state_names:
-- as in ui.page_description.
-- text: shown inside on one line, cut off if it doesn't fit.
--: PlaneMark = {
--:   key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), x = Number, y = Number, width = Number, height = Number,
--:   text = Optional(String),
--: }
-- marks: later ones are above earlier ones. list_box: handles the selection of marks, by key, and what a press on a mark does.
-- on_press: called for a press where no mark handles it.
--: PlaneContent = {
--:   accessible_name = String, marks = Optional(List(PlaneMark)), list_box = Optional(list_boxes.ListBox),
--:   on_press = Optional(Function({ controls.PressEvent }, {})),
--: }
--: is_data_type(PlaneContent)

-- x, y: in units of the plane, with fractions. They can be outside of the plane. units_per_pixel: how many units a logical pixel is.
-- press_count: 2 for the second press of a double click. button: "left" or "middle", for on_pointer_down.
--: PlanePointerEvent = {
--:   x = Number, y = Number, units_per_pixel = Number, press_count = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, button = String, device = String,
--: }
-- Handles the left button, a finger or a pen on the plane instead of the plane itself. on_pointer_down, on_pointer_move and on_pointer_up
-- follow one press until its release.
-- uses_middle_button: it handles the middle button too.
-- on_key: receives the name of a key without Ctrl, such as "shift+left". Returns whether it used it.
-- cancel_stroke: called when the press was canceled. Returns whether there was one.
-- get_cursor_shape: returns the shape of the pointer, or nil for the usual one.
local PlaneTool = {} --: is_interface(PlaneTool)
PlaneTool.uses_middle_button = {} --: is_interface_field(PlaneTool.uses_middle_button, Optional(Boolean))
PlaneTool.on_key = {} --: is_interface_field(PlaneTool.on_key, Optional(Function({ String }, { Boolean })))
function PlaneTool.on_pointer_down(pointer_event)
	--: is(pointer_event, PlanePointerEvent)
	--: returns()
end
function PlaneTool.on_pointer_move(pointer_event)
	--: is(pointer_event, PlanePointerEvent)
	--: returns()
end
function PlaneTool.on_pointer_up(pointer_event)
	--: is(pointer_event, PlanePointerEvent)
	--: returns()
end
function PlaneTool.cancel_stroke()
	--: returns(Boolean)
end
function PlaneTool.get_cursor_shape(pointer_event)
	--: is(pointer_event, Optional(PlanePointerEvent))
	--: returns(Optional(windows.MouseCursorShape))
end
-- A drawing above the picture of the plane and below its marks. draw() receives the size of the whole plane in logical pixels. It must
-- always be the same function. It's called again when `version` has changed.
-- needs_visible_box: draw() receives the visible part in status.visible_box, and is called again when that changes.
--: PlaneOverlay = { draw = elements.DrawFunction, version = Number, needs_visible_box = Optional(Boolean) }
--: is_data_type(PlaneOverlay)
-- An element on the plane, above the overlay and below the marks. x, y, width, height: in units of the plane. The element is laid out in
-- this area at the current scale and clipped by it.
-- takes_pointer: if false, the pointer and the wheel affect the plane as if the element wasn't there. Only windows show these elements
-- (ui.window_renderer).
--: PlacedElement = { key = String, x = Number, y = Number, width = Number, height = Number, element = elements.Element, takes_pointer = Boolean }

--: WindowRectCallback = Function({ display_lists.LogicalRect }, { Optional(display_lists.LogicalRect) })
-- move_and_resize: as in window.window. schedule_after(ms, callback): calls the callback after this time.
local ResizableWindow = {} --: is_interface(ResizableWindow)
function ResizableWindow.move_and_resize(compute_rect, on_refused)
	--: is(compute_rect, WindowRectCallback); is(on_refused, Function({}, {}))
	--: returns()
end
function ResizableWindow.schedule_after(delay_ms, callback)
	--: is(delay_ms, Number); is(callback, Function({}, {}))
	--: returns()
end
-- The view when the window has this size: the whole plane, or this scale and position.
--: RequestedView = { scale = Number, left = Number, top = Number, width = Number, height = Number, shows_whole_plane = Boolean }
-- A zoom that waits until the window is resized. x, y: the point of the view that stays in place, nil for the center.
-- should_fit_whole_plane: show the whole plane at its original size at most, regardless of `factor`.
--: PendingZoom = { factor = Number, x = Optional(Number), y = Optional(Number), should_fit_whole_plane = Boolean }

local EMPTY_SIZE = { width = 0, height = 0 }
--: is(EMPTY_SIZE, ViewSize)

local PlaneView = {}
PlaneView.__index = PlaneView

-- Returns the fit mode with this name, or nil if there is none.
function M.find_fit_mode(name)
	--: is(name, String)
	--: returns(Optional(PlaneFitMode))
	return FIT_MODES_BY_NAME[name]
end

-- saved: a previous result of create_saved_state(). nil: show the whole plane.
--
-- Fields that need an explanation:
-- displayed_scale: the scale at the last layout, nil before the first one. zoom_center: the point that stays in place at the next layout.
-- pending_scroll: scrolling that the next layout applies. area_to_reveal: what the next layout scrolls into view. drag_position: the last
-- position of a drag that scrolls the plane.
-- content_width, content_height, view_size: those of the last layout.
-- pressed_mark_key: the mark that the user pressed, which isn't scrolled into view.
-- requested_view: the view for the size that was requested from the window. pending_zoom: the zoom that follows. is_resize_pending: the
-- window is about to be asked for its new size.
-- changes: reports "" for a new scale, "pans" when is_partly_visible() changes, "wanted" when a new layout is needed, "asks" for a focus
-- request, and "area" for the selected area.
function M.new(saved)
	--: is(saved, Optional(SavedPlaneView))
	--: returns(PlaneView)
	local plane = setmetatable({ fit_mode = saved and saved.fit_mode, scale = saved and saved.scale or 1, displayed_scale = nil, zoom_center = nil, pending_scroll = nil, drag_position = nil, left = 0, top = 0, area_to_reveal = nil, list_selection = nil, last_scroll_request_id = 0, pressed_mark_key = nil, is_focus_requested = false,
		area_selection = nil, tool = nil, is_tool_active = false, tool_cursor_shape = nil, content_width = 0, content_height = 0, view_size = EMPTY_SIZE, resizable_window = nil, requested_view = nil, pending_zoom = nil, is_resize_pending = false, is_partly_hidden = false, on_pointer_move = nil,
		default_fit_mode = "whole", is_centered = false, fitted_area = nil, is_new = saved == nil, last_position = nil, changes = change_tracking.create_change_log() }, PlaneView)
	--: is(plane.displayed_scale, Optional(Number))
	--: is(plane.zoom_center, Optional(Point))
	--: is(plane.pending_scroll, Optional(Point))
	--: is(plane.drag_position, Optional(Point))
	--: is(plane.area_to_reveal, Optional(PlaneArea))
	--: is(plane.list_selection, Optional(list_selections.ListSelection))
	--: is(plane.pressed_mark_key, Optional(String))
	--: is(plane.area_selection, Optional(AreaSelection)); is(plane.tool, Optional(PlaneTool)); is(plane.tool_cursor_shape, Optional(windows.MouseCursorShape)); is(plane.edge, Optional(windows.MouseCursorShape))
	--: is(plane.on_pointer_move, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: is(plane.view_size, ViewSize); is(plane.fitted_area, Optional(PlaneArea)); is(plane.is_new, Boolean)
	--: is(plane.resizable_window, Optional(ResizableWindow)); is(plane.requested_view, Optional(RequestedView)); is(plane.pending_zoom, Optional(PendingZoom))
	if not saved then plane.fit_mode = "whole" end
	return plane
end

function PlaneView:create_saved_state()
	--: returns(SavedPlaneView)
	local saved_plane_view = { fit_mode = self.fit_mode, scale = self.scale }
	--: is(saved_plane_view, SavedPlaneView)
	return saved_plane_view
end

-- Returns how many logical pixels a unit of the plane is.
function PlaneView:get_scale()
	--: returns(Number)
	self.changes:record_read("")
	return self.displayed_scale or self.scale
end

-- "cover" and "original" also center the plane until the user scrolls.
function PlaneView:set_fit_mode(fit_mode)
	--: is(fit_mode, PlaneFitMode)
	--: returns()
	self.fit_mode, self.zoom_center = fit_mode, nil
	self.is_centered, self.last_position = fit_mode == "cover" or fit_mode == "original" or self.fitted_area ~= nil, nil
	self.changes:record_change("wanted")
end

-- Sets the part of the plane that is fitted and centered, such as the content of a board that has empty space around it. nil: the whole
-- plane.
function PlaneView:set_fitted_area(area)
	--: is(area, Optional(PlaneArea))
	--: returns()
	-- A plane that was shown before keeps its position.
	if area and not self.fitted_area and self.is_new then self.is_centered = true end
	self.fitted_area, self.is_new = area, false
end

-- Sets the mode that reset_zoom() uses if zooming doesn't resize the window. If it isn't "whole", scroll bars cover the plane instead of
-- taking up space.
function PlaneView:set_default_fit_mode(fit_mode)
	--: is(fit_mode, PlaneFitMode)
	--: returns()
	self.default_fit_mode = fit_mode
end

-- Sets a window that zooming also resizes, until it fills the screen. nil: zooming doesn't resize the window.
function PlaneView:set_resizable_window(frame)
	--: is(frame, Optional(ResizableWindow))
	--: returns()
	self.resizable_window = frame
end

-- Computes one axis of compute_window_for_zoom(). Returns the size of the window, and where the image starts in it.
-- pointer_position, image_start: from the window's start. image_size: the new size of the image. available_end: from the window's start to
-- the end of the available area.
local function compute_window_axis(pointer_position, image_start, zoom_factor, image_size, window_size, previous_image_size, available_end, should_keep_window_size)
	--: is(pointer_position, Number); is(image_start, Number); is(zoom_factor, Number); is(image_size, Number); is(window_size, Number); is(previous_image_size, Number)
	--: is(available_end, Number); is(should_keep_window_size, Boolean)
	--: returns(Number, Number)
	local zoomed_image_start = pointer_position + (image_start - pointer_position) * zoom_factor
	-- A window that already extends beyond the available area doesn't get smaller because of that.
	local largest_window_size_px = max(window_size, available_end)
	-- If the user has made the window smaller than the image although there was enough space, keep its size until the whole image fits.
	if should_keep_window_size and previous_image_size > window_size + 1 and window_size < available_end - EDGE_TOLERANCE_PX then largest_window_size_px = window_size end
	local size = max(MIN_WINDOW_SIZE_PX, floor(min(image_size, largest_window_size_px) + 0.5))
	return size, min(0, max(zoomed_image_start, size - image_size))
end

-- Returns the view and the window for a zoom. The window doesn't move, so that controls beside its top left corner stay under the pointer.
-- It gets the size of the image if that fits between its top left corner and the end of the available area. This way, its size only depends
-- on the scale, and zooming out reverses zooming in. Where the window can't grow, the point under the pointer stays in place.
-- available_area: the available area, relative to the top left corner of the window.
local function compute_window_for_zoom(self, pending_zoom, available_area)
	--: is(self, PlaneView); is(pending_zoom, PendingZoom); is(available_area, display_lists.LogicalRect)
	--: returns(RequestedView, display_lists.LogicalRect)
	local scale, view_size = self.displayed_scale or 1, self.view_size
	-- The scale fits a window of whole pixels. If it wasn't replaced by the requested scale, the image would get a little smaller each time
	-- the user zooms in and out.
	if abs(self.scale - scale) * min(self.content_width, self.content_height) <= 1 then scale = self.scale end
	local available_area_right_edge, available_area_bottom_edge = available_area.x + available_area.width, available_area.y + available_area.height
	local new_scale = pending_zoom.should_fit_whole_plane and min(1, max(view_size.width, available_area_right_edge) / self.content_width, max(view_size.height, available_area_bottom_edge) / self.content_height) or max(MIN_SCALE, min(MAX_SCALE, scale * pending_zoom.factor))
	local zoom_factor, width, height = new_scale / scale, self.content_width * new_scale, self.content_height * new_scale
	local window_width, left = compute_window_axis(pending_zoom.x or view_size.width / 2, self.left, zoom_factor, width, view_size.width, self.content_width * scale, available_area_right_edge, not pending_zoom.should_fit_whole_plane)
	local window_height, top = compute_window_axis(pending_zoom.y or view_size.height / 2, self.top, zoom_factor, height, view_size.height, self.content_height * scale, available_area_bottom_edge, not pending_zoom.should_fit_whole_plane)
	local requested_view = { scale = new_scale, left = left, top = top, width = window_width, height = window_height, shows_whole_plane = width <= window_width + 1 and height <= window_height + 1 } --: is(requested_view, RequestedView)
	local box = { x = 0, y = 0, width = window_width, height = window_height } --: is(box, display_lists.LogicalRect)
	return requested_view, box
end

-- Asks the window for the size that the pending zoom needs.
function PlaneView:zoom_window(frame)
	--: is(frame, ResizableWindow)
	--: returns()
	self.is_resize_pending = true
	local function take_pending_zoom()
		--: returns(Optional(PendingZoom))
		local pending_zoom = self.pending_zoom
		self.is_resize_pending, self.pending_zoom = false, nil
		return pending_zoom
	end
	frame.move_and_resize(function(available_area)
		--: is(available_area, display_lists.LogicalRect)
		local pending_zoom = take_pending_zoom()
		if not pending_zoom then return nil end
		local requested_view, box = compute_window_for_zoom(self, pending_zoom, available_area)
		if box.width == self.view_size.width and box.height == self.view_size.height then
			self:zoom_without_resizing(pending_zoom)
			return nil
		end
		self.requested_view = requested_view
		frame.schedule_after(RESIZE_TIMEOUT_MS, function()
			if self.requested_view ~= requested_view then return end
			-- The window didn't get the requested size, or the size is the same as before.
			self.requested_view = nil
			self:zoom_without_resizing(pending_zoom)
			self:process_pending_zoom()
		end)
		return box
	end, function()
		local pending_zoom = take_pending_zoom()
		if pending_zoom then self:zoom_without_resizing(pending_zoom) end
	end)
end

-- Carries out the zoom that was requested while the plane was waiting for the window.
function PlaneView:process_pending_zoom()
	--: returns()
	local frame = self.resizable_window
	if frame and self.pending_zoom and not self.requested_view and not self.is_resize_pending then self:zoom_window(frame) end
end

-- Multiplies the scale by a factor, and resizes the window if there is one. x, y: the point of the view that stays in place. nil: the
-- center.
function PlaneView:zoom_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local frame, zooming = self.resizable_window, self.pending_zoom
	if not frame or self.area_selection or not self.displayed_scale then return self:scale_by(factor, x, y) end
	local pending_zoom = { factor = (zooming and zooming.factor or 1) * factor, x = x, y = y, should_fit_whole_plane = false } --: is(pending_zoom, PendingZoom)
	self:request_zoom(pending_zoom)
end

-- Zooms as soon as the window has the size of the previous zoom. Does nothing without a window.
function PlaneView:request_zoom(zooming)
	--: is(zooming, PendingZoom)
	--: returns()
	local frame = self.resizable_window
	if not frame then return end
	self.pending_zoom = zooming
	if not self.requested_view and not self.is_resize_pending then self:zoom_window(frame) end
end

-- Shows the plane at its original size, or as large as possible if there isn't enough space for that.
function PlaneView:reset_zoom()
	--: returns()
	if not self.resizable_window or self.area_selection or not self.displayed_scale then return self:set_fit_mode(self.default_fit_mode) end
	local pending_zoom = { factor = 1, x = nil, y = nil, should_fit_whole_plane = true } --: is(pending_zoom, PendingZoom)
	self:request_zoom(pending_zoom)
end

-- Applies a zoom to the current window size.
function PlaneView:zoom_without_resizing(zooming)
	--: is(zooming, PendingZoom)
	--: returns()
	if zooming.should_fit_whole_plane then self:set_fit_mode("whole") else self:scale_by(zooming.factor, zooming.x, zooming.y) end
end

-- Multiplies the scale without resizing the window.
function PlaneView:scale_by(factor, x, y)
	--: is(factor, Number)
	--: is(x, Optional(Number))
	--: is(y, Optional(Number))
	--: returns()
	local scale = self.fit_mode and self.displayed_scale or self.scale
	self.fit_mode, self.scale = nil, max(MIN_SCALE, min(MAX_SCALE, scale * factor))
	local zoom_center = x and y and { x = x, y = y } or nil
	--: is(zoom_center, Optional(Point))
	self.zoom_center = zoom_center
	self.changes:record_change("wanted")
end

-- Scrolls to the right and downward. In logical pixels.
function PlaneView:scroll_by(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local pending_scroll = self.pending_scroll
	local moved = { x = x + (pending_scroll and pending_scroll.x or 0), y = y + (pending_scroll and pending_scroll.y or 0) }
	--: is(moved, Point)
	self.pending_scroll = moved
	self.changes:record_change("wanted")
end

-- area: in units of the plane.
function PlaneView:scroll_into_view(area)
	--: is(area, PlaneArea)
	--: returns()
	self.area_to_reveal = area
	self.changes:record_change("wanted")
end

function PlaneView:request_focus()
	--: returns()
	self.is_focus_requested = true
	self.changes:record_change("wanted")
	self.changes:record_change("asks")
end

-- Takes back a focus request that is still pending, because the plane already had the focus. It would otherwise take the focus from the
-- next element that gets it.
function PlaneView:cancel_focus_request()
	--: returns()
	if not self.is_focus_requested then return end
	self.is_focus_requested = false
	self.changes:record_change("asks")
end

-- Areas ------------------------------------------------------------------------------------------------

-- Returns a range whose ends are on lines.
local function snap_range_to_grid(start_position, end_position, grid_lines, plane_size)
	--: is(start_position, Number); is(end_position, Number); is(grid_lines, GridLines); is(plane_size, Number)
	--: returns(Number, Number)
	local function snap_position(position)
		--: is(position, Number)
		--: returns(Number)
		local line = floor((position - grid_lines.start_offset_px) / grid_lines.block_size_px + 0.5) * grid_lines.block_size_px + grid_lines.start_offset_px
		local snapped_position = max(0, min(plane_size, line))
		if position < abs(snapped_position - position) then snapped_position = 0 end
		if plane_size - position < abs(snapped_position - position) then snapped_position = plane_size end
		return snapped_position
	end
	start_position, end_position = snap_position(start_position), snap_position(end_position)
	if end_position > start_position then return start_position, end_position end
	-- Use the next line, or at the end of the plane the previous one.
	if start_position >= plane_size then return max(0, floor((plane_size - 1 - grid_lines.start_offset_px) / grid_lines.block_size_px) * grid_lines.block_size_px + grid_lines.start_offset_px), plane_size end
	return start_position, min(plane_size, floor((start_position - grid_lines.start_offset_px) / grid_lines.block_size_px + 1) * grid_lines.block_size_px + grid_lines.start_offset_px)
end

local function snap_area_to_grid(area, grid, width, height)
	--: is(area, PlaneArea); is(grid, PlaneGrid); is(width, Number); is(height, Number)
	--: returns(PlaneArea)
	local left, right = snap_range_to_grid(area.x, area.x + area.width, grid.x, width)
	local top, bottom = snap_range_to_grid(area.y, area.y + area.height, grid.y, height)
	return { x = left, y = top, width = right - left, height = bottom - top }
end

-- Lets the user select an area.
-- A new area is finished when it's drawn, by dragging or by pressing two opposite corners. With the keyboard, an arrow key or Enter creates
-- an area in the center of the view. Arrow keys move it, or with Shift its right and bottom edges. Enter finishes and Escape cancels. The
-- user can also move and resize an existing area by dragging, and finish it with Enter.
-- on_finished: called once with the area, or nil if the user canceled.
-- area: an existing area to adjust, or nil.
-- grid: lines to which the edges snap while Ctrl is pressed. nil: only the edges of the plane.
-- on_area_changed: called after each change of the area. The selection then only ends when cancel_area_selection() is called, dragging
-- draws a new area except at the edges of the existing one, and a press without a drag does nothing.
function PlaneView:select_area(on_finished, area, grid, on_area_changed)
	--: is(grid, Optional(PlaneGrid)); is(on_area_changed, Optional(Function({ PlaneArea }, {})))
	--: is(on_finished, Function({ Optional(PlaneArea) }, {}))
	--: is(area, Optional(PlaneArea))
	--: returns()
	self:cancel_area_selection()
	local area_selection = { on_area_changed = on_area_changed, grid = grid, on_finished = on_finished, is_new = area == nil, area = area, first_corner = nil, drag_start = nil, area_at_drag_start = nil, gripped_edges = nil }
	--: is(area_selection, AreaSelection)
	self.area_selection = area_selection
	if area then self.area_to_reveal = area end
	self.changes:record_change("area")
	self.changes:record_change("asks")
	self:request_focus()
end

-- Replaces the area during a selection, for example for undo. Doesn't call on_area_changed().
function PlaneView:set_selected_area(area)
	--: is(area, PlaneArea)
	--: returns()
	local area_selection = self.area_selection
	if not area_selection then return end
	area_selection.area, area_selection.drag_start = area, nil
	self.changes:record_change("area")
end

local function finish_area_selection(self, area)
	--: is(self, PlaneView)
	--: is(area, Optional(PlaneArea))
	--: returns()
	local area_selection = self.area_selection
	self.area_selection = nil
	self.changes:record_change("area")
	self.changes:record_change("asks")
	if area_selection then area_selection.on_finished(area) end
end

-- Finishes the selection, like Enter.
function PlaneView:accept_area_selection()
	--: returns()
	local area_selection = self.area_selection
	if area_selection and area_selection.area then finish_area_selection(self, area_selection.area) end
end

-- Ends the selection without an area, like Escape.
function PlaneView:cancel_area_selection()
	--: returns()
	if self.area_selection then finish_area_selection(self, nil) end
end

-- callback(x, y): called when the pointer moves over the plane, with its position in units of the plane including fractions, and with nil
-- when it leaves the plane.
function PlaneView:set_pointer_move_callback(callback)
	--: is(callback, Optional(Function({ Optional(Number), Optional(Number) }, {})))
	--: returns()
	self.on_pointer_move = callback
	self.changes:record_change("asks")
end

-- Sets the tool that handles the pointer. nil: the plane handles it.
function PlaneView:set_tool(tool)
	--: is(tool, Optional(PlaneTool))
	--: returns()
	self.tool, self.is_tool_active, self.tool_cursor_shape = tool, false, nil
	if tool then self:request_focus() else self.changes:record_change("asks") end
end

-- Restores the area at the start of the drag. Must be called when the system cancels a drag.
function PlaneView:cancel_drag()
	--: returns()
	local tool = self.tool
	if tool and self.is_tool_active then
		self.is_tool_active = false
		tool.cancel_stroke()
	end
	local area_selection = self.area_selection
	if not area_selection or not area_selection.drag_start then return end
	area_selection.area, area_selection.drag_start = area_selection.area_at_drag_start, nil
	self.changes:record_change("area")
end

function PlaneView:is_selecting_area()
	--: returns(Boolean)
	self.changes:record_read("area")
	return self.area_selection ~= nil
end

-- Returns the area to display during a selection, or nil. If only the first corner is set, returns a small area there.
function PlaneView:get_visible_selected_area()
	--: returns(Optional(PlaneArea))
	self.changes:record_read("area")
	local area_selection = self.area_selection
	if not area_selection then return nil end
	local corner = area_selection.first_corner
	if not corner then return area_selection.area end
	self.changes:record_read("")
	local size = max(1, floor(CORNER_MARKER_SIZE_PX / (self.displayed_scale or 1) + 0.5))
	local marker_area = { x = corner.x - floor(size / 2), y = corner.y - floor(size / 2), width = size, height = size }
	--: is(marker_area, PlaneArea)
	return marker_area
end

-- Converts a point of the view to whole units, limited to the size of the plane.
local function point_from_view_position(self, x, y)
	--: is(self, PlaneView)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Point)
	local scale = self.displayed_scale or 1
	local point = { x = max(0, min(self.content_width, floor((x - self.left) / scale + 0.5))), y = max(0, min(self.content_height, floor((y - self.top) / scale + 0.5))) }
	--: is(point, Point)
	return point
end

-- Returns the area between two corners, or nil if it's too small.
local function area_from_corners(self, a, b)
	--: is(self, PlaneView)
	--: is(a, Point)
	--: is(b, Point)
	--: returns(Optional(PlaneArea))
	local min_size = MIN_AREA_SIZE_PX / (self.displayed_scale or 1)
	local width, height = max(a.x, b.x) - min(a.x, b.x), max(a.y, b.y) - min(a.y, b.y)
	if width < min_size and height < min_size then return nil end
	local area = { x = min(a.x, b.x, self.content_width - 1), y = min(a.y, b.y, self.content_height - 1), width = max(1, width), height = max(1, height) }
	--: is(area, PlaneArea)
	return area
end

-- Returns the edges of an area that a press at a point grabs, or nil.
local function find_grip(self, area, point, max_distance)
	--: is(self, PlaneView)
	--: is(area, PlaneArea)
	--: is(point, Point)
	--: is(max_distance, Number)
	--: returns(Optional(GrippedEdges))
	max_distance = max_distance / (self.displayed_scale or 1)
	local right, bottom = area.x + area.width, area.y + area.height
	if point.x < area.x - max_distance or point.y < area.y - max_distance or point.x > right + max_distance or point.y > bottom + max_distance then return nil end
	-- However small the area is, leave some space in the middle for moving it.
	local near_x, near_y = min(max_distance, area.width / 4), min(max_distance, area.height / 4)
	local gripped_edges = { left = point.x < area.x + near_x, right = point.x > right - near_x, top = point.y < area.y + near_y, bottom = point.y > bottom - near_y }
	--: is(gripped_edges, GrippedEdges)
	if not (gripped_edges.left or gripped_edges.right or gripped_edges.top or gripped_edges.bottom) then
		gripped_edges.left, gripped_edges.right, gripped_edges.top, gripped_edges.bottom = true, true, true, true
	end
	return gripped_edges
end

-- Returns an area whose grabbed edges have moved.
local function move_area_edges(self, area, gripped_edges, dx, dy)
	--: is(self, PlaneView)
	--: is(area, PlaneArea)
	--: is(gripped_edges, GrippedEdges)
	--: is(dx, Number)
	--: is(dy, Number)
	--: returns(PlaneArea)
	local x, y, right, bottom = area.x, area.y, area.x + area.width, area.y + area.height
	if gripped_edges.left and gripped_edges.right then
		x = max(0, min(self.content_width - area.width, x + dx))
		right = x + area.width
	elseif gripped_edges.left then x = max(0, min(right - 1, x + dx))
	elseif gripped_edges.right then right = max(x + 1, min(self.content_width, right + dx)) end
	if gripped_edges.top and gripped_edges.bottom then
		y = max(0, min(self.content_height - area.height, y + dy))
		bottom = y + area.height
	elseif gripped_edges.top then y = max(0, min(bottom - 1, y + dy))
	elseif gripped_edges.bottom then bottom = max(y + 1, min(self.content_height, bottom + dy)) end
	local moved_area = { x = x, y = y, width = right - x, height = bottom - y }
	--: is(moved_area, PlaneArea)
	return moved_area
end

-- Returns the edges that a press grabs during a selection with on_area_changed(): never the middle, and none if the area covers the whole
-- plane, because the edges would prevent the user from drawing a new area there.
local function find_edge_grip(self, area_selection, point, max_distance)
	--: is(self, PlaneView); is(area_selection, AreaSelection); is(point, Point); is(max_distance, Number)
	--: returns(Optional(GrippedEdges))
	local area = area_selection.area
	if not area or area.width >= self.content_width and area.height >= self.content_height then return nil end
	local gripped_edges = find_grip(self, area, point, max_distance)
	return gripped_edges and not (gripped_edges.left and gripped_edges.right and gripped_edges.top and gripped_edges.bottom) and gripped_edges or nil
end

-- Handles a drag during a selection. Returns whether it changes the area instead of scrolling the plane.
local function handle_area_drag(self, area_selection, drag_event)
	--: is(self, PlaneView)
	--: is(area_selection, AreaSelection)
	--: is(drag_event, controls.DragEvent)
	--: returns(Boolean)
	local point = point_from_view_position(self, drag_event.x, drag_event.y)
	if drag_event.is_start then
		-- An area with only its first corner can't be grabbed.
		local area = not area_selection.first_corner and area_selection.area or nil
		local max_distance, on_area_changed = drag_event.device == "touch" and TOUCH_GRIP_DISTANCE_PX or GRIP_DISTANCE_PX, area_selection.on_area_changed
		area_selection.drag_start, area_selection.area_at_drag_start = point, area
		if on_area_changed then area_selection.gripped_edges = find_edge_grip(self, area_selection, point, max_distance) else area_selection.gripped_edges = area and find_grip(self, area, point, max_distance) end
		-- The press was beside an existing area.
		if not area_selection.gripped_edges and not area_selection.is_new and not on_area_changed then area_selection.drag_start = nil else area_selection.first_corner = nil end
	end
	local drag_start, area_at_drag_start, gripped_edges = area_selection.drag_start, area_selection.area_at_drag_start, area_selection.gripped_edges
	if not drag_start then return false end
	if area_at_drag_start and gripped_edges then area_selection.area = move_area_edges(self, area_at_drag_start, gripped_edges, point.x - drag_start.x, point.y - drag_start.y)
	else area_selection.area = area_from_corners(self, drag_start, point) or area_selection.on_area_changed and area_at_drag_start or nil end
	local area, grid = area_selection.area, area_selection.grid
	if area and area ~= area_at_drag_start and grid and drag_event.is_ctrl_pressed then area_selection.area = snap_area_to_grid(area, grid, self.content_width, self.content_height) end
	self.changes:record_change("area")
	if drag_event.is_end then
		area_selection.drag_start = nil
		local on_area_changed, new_area = area_selection.on_area_changed, area_selection.area
		if on_area_changed then
			if new_area and area_at_drag_start and (new_area.x ~= area_at_drag_start.x or new_area.y ~= area_at_drag_start.y or new_area.width ~= area_at_drag_start.width or new_area.height ~= area_at_drag_start.height) then on_area_changed(new_area) end
		elseif area_selection.is_new and not gripped_edges then self:accept_area_selection() end
	end
	return true
end

local function handle_area_press(self, area_selection, x, y)
	--: is(self, PlaneView)
	--: is(area_selection, AreaSelection)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	if area_selection.on_area_changed then return end
	local point, corner = point_from_view_position(self, x, y), area_selection.first_corner
	local area = corner and area_from_corners(self, corner, point)
	if area then
		area_selection.area, area_selection.first_corner = area, nil
		if area_selection.is_new then return self:accept_area_selection() end
	else area_selection.first_corner = point end
	self.changes:record_change("area")
end

local DIRECTION_BY_KEY = { left = { x = -1, y = 0 }, right = { x = 1, y = 0 }, up = { x = 0, y = -1 }, down = { x = 0, y = 1 } }
--: is(DIRECTION_BY_KEY, Map(String, Point))
local ALL_EDGES, BOTTOM_RIGHT_EDGES = { left = true, right = true, top = true, bottom = true }, { left = false, right = true, top = false, bottom = true }
--: is(ALL_EDGES, GrippedEdges)
--: is(BOTTOM_RIGHT_EDGES, GrippedEdges)

-- Handles a key during a selection. Returns whether it used the key.
local function handle_area_key(self, area_selection, key_event)
	--: is(self, PlaneView)
	--: is(area_selection, AreaSelection)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local arrow, area, scale, view_size = DIRECTION_BY_KEY[key_event.key_name or ""], area_selection.area, self.displayed_scale or 1, self.view_size
	local on_area_changed = area_selection.on_area_changed
	if key_event.key_name == "escape" then
		if on_area_changed then return false end
		self:cancel_area_selection()
		return true
	end
	if not arrow and key_event.key_name ~= "enter" then return false end
	if area and not arrow then
		if on_area_changed then return false end
		if not key_event.is_repeat then self:accept_area_selection() end
		return true
	end
	if area and arrow then
		local distance, grid = max(1, floor(ARROW_KEY_DISTANCE_PX / scale + 0.5)), key_event.is_ctrl_pressed and area_selection.grid or nil
		-- Move by at least one line of the grid. Otherwise, the area would snap back.
		area = move_area_edges(self, area, key_event.is_shift_pressed and BOTTOM_RIGHT_EDGES or ALL_EDGES, arrow.x * max(distance, grid and grid.x.block_size_px or 0), arrow.y * max(distance, grid and grid.y.block_size_px or 0))
		if grid then area = snap_area_to_grid(area, grid, self.content_width, self.content_height) end
	else
		-- Start with a third of the visible part.
		local left, top = max(0, self.left), max(0, self.top)
		local width, height = min(view_size.width, self.left + self.content_width * scale) - left, min(view_size.height, self.top + self.content_height * scale) - top
		local a, b = point_from_view_position(self, left + width / 3, top + height / 3), point_from_view_position(self, left + width * 2 / 3, top + height * 2 / 3)
		local smallest = { x = min(a.x, self.content_width - 1), y = min(a.y, self.content_height - 1), width = 1, height = 1 }
		--: is(smallest, PlaneArea)
		area = area_from_corners(self, a, b) or smallest
	end
	area_selection.area, area_selection.first_corner, self.area_to_reveal = area, nil, area
	self.changes:record_change("area")
	self.changes:record_change("wanted")
	if on_area_changed then on_area_changed(area) end
	return true
end

-- Passes a raw pointer event to the tool. Returns whether the tool used it.
local function pass_pointer_input_to_tool(self, tool, pointer_input)
	--: is(self, PlaneView); is(tool, PlaneTool); is(pointer_input, controls.PointerInput)
	--: returns(Boolean)
	local scale = self.displayed_scale or 1
	local tool_input = { x = (pointer_input.x - self.left) / scale, y = (pointer_input.y - self.top) / scale, units_per_pixel = 1 / scale, press_count = pointer_input.press_count, is_shift_pressed = pointer_input.is_shift_pressed, is_ctrl_pressed = pointer_input.is_ctrl_pressed, button = pointer_input.button or "", device = pointer_input.device } --: is(tool_input, PlanePointerEvent)
	local was_held, is_used = self.is_tool_active, false
	if pointer_input.discriminator == "press" and (pointer_input.button == "left" or pointer_input.button == "middle" and tool.uses_middle_button) then
		self.is_tool_active, is_used = true, true
		self:request_focus()
		tool.on_pointer_down(tool_input)
	elseif was_held and pointer_input.discriminator == "release" then
		self.is_tool_active, is_used = false, true
		tool.on_pointer_up(tool_input)
	elseif was_held and pointer_input.discriminator == "move" then
		is_used = true
		tool.on_pointer_move(tool_input)
	end
	local pointer = tool.get_cursor_shape(tool_input)
	if pointer ~= self.tool_cursor_shape then
		self.tool_cursor_shape = pointer
		self.changes:record_change("asks")
	end
	return is_used
end

-- Display ----------------------------------------------------------------------------------------------

local function compute_scale(self, width, height, view_size)
	--: is(self, PlaneView)
	--: is(width, Number)
	--: is(height, Number)
	--: is(view_size, ViewSize)
	--: returns(Number)
	local fitted_area = self.fitted_area
	if fitted_area then width, height = max(1, fitted_area.width), max(1, fitted_area.height) end
	if self.fit_mode == "whole" then return min(1, view_size.width / width, view_size.height / height) end
	if self.fit_mode == "all" then return min(view_size.width / width, view_size.height / height) end
	if self.fit_mode == "cover" then return max(view_size.width / width, view_size.height / height) end
	if self.fit_mode == "original" then return 1 end
	return self.fit_mode == "wide" and view_size.width / width or self.scale
end

-- Returns the size of the whole plane in logical pixels at the scale for a view of this size. width, height: its size in units.
function PlaneView:compute_scaled_size(width, height, view_size)
	--: is(width, Number)
	--: is(height, Number)
	--: is(view_size, ViewSize)
	--: returns(Number, Number)
	local scale = compute_scale(self, width, height, view_size)
	return width * scale, height * scale
end

-- Returns the position of content on one axis: centered, or limited to the edges if it doesn't fit.
local function constrain_position(position, content_size, view_size)
	--: is(position, Number)
	--: is(content_size, Number)
	--: is(view_size, Number)
	--: returns(Number)
	if content_size <= view_size then return (view_size - content_size) / 2 end
	return max(view_size - content_size, min(0, floor(position + 0.5)))
end

-- Returns the position closest to `position` at which a range is visible, or fills the view if it's longer.
local function scroll_range_into_view(position, range_start, range_size, view_size)
	--: is(position, Number)
	--: is(range_start, Number)
	--: is(range_size, Number)
	--: is(view_size, Number)
	--: returns(Number)
	local a, b = -range_start, view_size - range_start - range_size
	return max(min(a, b), min(max(a, b), position))
end

-- Scrolls the active mark into view if it has changed. Must be called before update_layout().
function PlaneView:scroll_to_active_mark(plane_content)
	--: is(plane_content, PlaneContent)
	--: returns()
	local list_box = plane_content.list_box
	if not list_box then return end
	local list_selection, pressed_mark_key = list_box.list_options.list_selection, self.pressed_mark_key
	local active_key, scroll_request_id = list_selection:get_active_key()
	if self.list_selection == list_selection and self.last_scroll_request_id == scroll_request_id then return end
	local is_new = self.list_selection ~= list_selection
	self.list_selection, self.last_scroll_request_id, self.pressed_mark_key = list_selection, scroll_request_id, nil
	-- A view with a saved position keeps it.
	if is_new or not active_key or active_key == pressed_mark_key then return end
	for _, mark in ipairs(plane_content.marks or {}) do
		if mark.key == active_key then
			local area = { x = mark.x, y = mark.y, width = mark.width, height = mark.height }
			--: is(area, PlaneArea)
			self.area_to_reveal = area
		end
	end
end

-- Computes the scale and the position. content_width, content_height: the size of the plane in units. x, y: the previous position.
-- Returns the new position from the left, from the top, and from the side where reading starts.
function PlaneView:update_layout(content_width, content_height, view_size, is_right_to_left, x, y)
	--: is(content_width, Number)
	--: is(content_height, Number)
	--: is(view_size, ViewSize)
	--: is(is_right_to_left, Boolean)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number, Number)
	local requested_view, frame = self.requested_view, self.resizable_window
	local has_window_resized = requested_view ~= nil and (view_size.width ~= self.view_size.width or view_size.height ~= self.view_size.height)
	if requested_view and has_window_resized then
		self.requested_view, self.fit_mode, self.scale, self.zoom_center = nil, requested_view.shows_whole_plane and "all" or nil, requested_view.scale, nil
		x, y = is_right_to_left and view_size.width - requested_view.left - content_width * requested_view.scale or requested_view.left, requested_view.top
	end
	local last_position = self.last_position
	-- Browsers only scroll by whole pixels.
	if self.pending_scroll or self.area_to_reveal or not self.fit_mode or last_position and abs(x - last_position.x) + abs(y - last_position.y) > 3 then self.is_centered = false end
	local scale, displayed_scale, zoom_center, pending_scroll = compute_scale(self, content_width, content_height, view_size), self.displayed_scale, self.zoom_center, self.pending_scroll
	local scaled_width, scaled_height = content_width * scale, content_height * scale
	if displayed_scale and displayed_scale ~= scale and not has_window_resized then
		local fixed_x, fixed_y = zoom_center and zoom_center.x or view_size.width / 2, zoom_center and zoom_center.y or view_size.height / 2
		if is_right_to_left then fixed_x = view_size.width - fixed_x end
		x, y = fixed_x - (fixed_x - x) * scale / displayed_scale, fixed_y - (fixed_y - y) * scale / displayed_scale
	end
	if pending_scroll then x, y = x + (is_right_to_left and pending_scroll.x or -pending_scroll.x), y - pending_scroll.y end
	local area_to_reveal = self.area_to_reveal
	if area_to_reveal then
		x = scroll_range_into_view(x, (is_right_to_left and content_width - area_to_reveal.x - area_to_reveal.width or area_to_reveal.x) * scale, area_to_reveal.width * scale, view_size.width)
		y = scroll_range_into_view(y, area_to_reveal.y * scale, area_to_reveal.height * scale, view_size.height)
	end
	self.zoom_center, self.pending_scroll, self.area_to_reveal = nil, nil, nil
	self.content_width, self.content_height, self.view_size = content_width, content_height, view_size
	if displayed_scale ~= scale then
		self.displayed_scale = scale
		self.changes:record_change("")
	end
	if self.is_centered then
		local fitted_area = self.fitted_area
		local center_x, center_y = fitted_area and fitted_area.x + fitted_area.width / 2 or content_width / 2, fitted_area and fitted_area.y + fitted_area.height / 2 or content_height / 2
		x, y = view_size.width / 2 - (is_right_to_left and content_width - center_x or center_x) * scale, view_size.height / 2 - center_y * scale
	end
	x, y = constrain_position(x, scaled_width, view_size.width), constrain_position(y, scaled_height, view_size.height)
	local position = { x = x, y = y } --: is(position, Point)
	self.last_position = position
	self.left, self.top = is_right_to_left and view_size.width - x - scaled_width or x, y
	local is_partly_hidden = scaled_width > view_size.width + 0.5 or scaled_height > view_size.height + 0.5
	if is_partly_hidden ~= self.is_partly_hidden then
		self.is_partly_hidden = is_partly_hidden
		self.changes:record_change("pans")
	end
	if has_window_resized and frame and self.pending_zoom then frame.schedule_after(0, function() self:process_pending_zoom() end) end
	return self.left, self.top, x
end

-- Returns whether a part of the plane is outside of the view, or will be when the window has the requested size.
function PlaneView:is_partly_visible()
	--: returns(Boolean)
	self.changes:record_read("pans")
	local requested_view = self.requested_view
	if requested_view then return not requested_view.shows_whole_plane end
	return self.is_partly_hidden
end

-- Must be called when something other than update_layout() has moved the plane, because browsers scroll by themselves.
function PlaneView:set_position(left, top)
	--: is(left, Number)
	--: is(top, Number)
	--: returns()
	self.left, self.top = left, top
end

-- Returns the control for the element that shows the plane.
function PlaneView:get_control(plane_content)
	--: is(plane_content, PlaneContent)
	--: returns(controls.ControlProperties)
	self.changes:record_read("asks")
	self.changes:record_read("pans")
	return {
		role = "group", name = plane_content.accessible_name, is_focusable = true, is_focus_requested = self.is_focus_requested, get_pixels_per_unit = function() return self.content_width > 1 and self.displayed_scale or nil end,
		on_focus_change = function(focus_change) if focus_change.is_focused then self.is_focus_requested = false end end,
		on_key = function(key_event)
			local area_selection = self.area_selection
			if key_event.is_alt_pressed or key_event.is_super_pressed then return false end
			if area_selection and (not key_event.is_ctrl_pressed or area_selection.grid) and handle_area_key(self, area_selection, key_event) then return true end
			if key_event.is_ctrl_pressed then return false end
			local tool = self.tool
			local on_tool_key, key_name = tool and tool.on_key, key_event.key_name
			if on_tool_key and key_name and on_tool_key((key_event.is_shift_pressed and "shift+" or "") .. key_name) then return true end
			if key_event.text == "+" then self:zoom_by(ZOOM_FACTOR) elseif key_event.text == "-" then self:zoom_by(1 / ZOOM_FACTOR) elseif key_event.text == "0" then self:reset_zoom() else return false end
			return true
		end,
		-- Limits one step, because the wheel of a mouse sends a few large steps and touchpads send many small ones.
		zoom_at = function(dy, x, y) self:zoom_by(1.01 ^ -max(-20, min(20, dy)), x, y) end,
		press = function(pointer_input)
			local area_selection = self.area_selection
			if area_selection then return handle_area_press(self, area_selection, pointer_input.x, pointer_input.y) end
			local list_box, marks, scale = plane_content.list_box, plane_content.marks or {}, self.displayed_scale or 1
			local x, y = (pointer_input.x - self.left) / scale, (pointer_input.y - self.top) / scale
			for i = #marks, 1, -1 do
				local mark = marks[i]
				if list_box and mark and x >= mark.x and y >= mark.y and x < mark.x + mark.width and y < mark.y + mark.height then
					self.pressed_mark_key = mark.key
					local press = list_box:get_option_control(mark.key).press
					if press then return press(pointer_input) end
				end
			end
			if plane_content.on_press then plane_content.on_press(pointer_input) end
		end,
		on_pointer_leave = self.on_pointer_move and function()
			local on_pointer_move = self.on_pointer_move
			if on_pointer_move then on_pointer_move(nil, nil) end
		end or nil,
		on_pointer_input = function(pointer_input)
			local area_selection, tool, on_pointer_move = self.area_selection, self.tool, self.on_pointer_move
			if on_pointer_move and pointer_input.discriminator == "move" then
				local scale = self.displayed_scale or 1
				on_pointer_move((pointer_input.x - self.left) / scale, (pointer_input.y - self.top) / scale)
			end
			if tool then return pass_pointer_input_to_tool(self, tool, pointer_input) end
			if pointer_input.discriminator ~= "move" or pointer_input.button then return false end
			local gripped_edges = area_selection and area_selection.on_area_changed and find_edge_grip(self, area_selection, point_from_view_position(self, pointer_input.x, pointer_input.y), GRIP_DISTANCE_PX) or nil
			local edge = gripped_edges and RESIZE_CURSOR_SHAPES[(gripped_edges.top and "n" or gripped_edges.bottom and "s" or "") .. (gripped_edges.left and "w" or gripped_edges.right and "e" or "")] or nil
			if edge ~= self.edge then
				self.edge = edge
				self.changes:record_change("asks")
			end
			return false
		end,
		cursor_shape = self.tool and (self.tool_cursor_shape or self.tool.get_cursor_shape(nil)) or self.area_selection and self.edge or self.area_selection and "crosshair" or self.is_partly_hidden and "grab" or nil,
		can_drag = function()
			local scale, view_size = self.displayed_scale or 1, self.view_size
			-- The whole plane is visible, so there is nothing to scroll.
			return self.area_selection ~= nil or self.content_width * scale > view_size.width + 0.5 or self.content_height * scale > view_size.height + 0.5
		end,
		pan_by = function(dx, dy) self:scroll_by(-dx, -dy) end,
		can_pan = function()
			local scale, view_size = self.displayed_scale or 1, self.view_size
			return self.content_width * scale > view_size.width + 0.5 or self.content_height * scale > view_size.height + 0.5
		end,
		on_drag = function(drag_event)
			local previous_position, area_selection = self.drag_position, self.area_selection
			if area_selection and handle_area_drag(self, area_selection, drag_event) then return end
			if previous_position and not drag_event.is_start then self:scroll_by(previous_position.x - drag_event.x, previous_position.y - drag_event.y) end
			local position = { x = drag_event.x, y = drag_event.y }
			--: is(position, Point)
			self.drag_position = position
		end,
	}
end

M.snap_area_to_grid = snap_area_to_grid

M.PlaneTool = PlaneTool
M.ResizableWindow = ResizableWindow

return M
