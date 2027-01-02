-- Popups on Windows: windows without a title bar that stay above their parent and never get the keyboard focus. Windows doesn't position
-- them, so window.popup_positioning does.
local display_lists = require("draw.display_list")
local native_windows = require("windows.native_window")
local popup_positioning = require("window.popup_positioning")
local popups = require("window.popup")
local region = require("draw.region")

--: local NativeWindow = native_windows.NativeWindow
--: local NativeWindowSystem = native_windows.NativeWindowSystem
--: local PopupPlacement = popups.PopupPlacement
--: local Margin = popups.Margin

-- root_window: The window that the popups belong to; nil while it has no native window. Whoever creates the Popups sets it.
-- open_popups: In the order in which they were opened.
local Popups = {}
Popups.__index = Popups
local Popup = {}
Popup.__index = Popup

local function round_up_margin(margin)
	--: is(margin, Optional(Margin))
	--: returns(Margin)
	if not margin then return { top = 0, right = 0, bottom = 0, left = 0 } end
	local function round_up(length) return math.max(0, math.ceil(length)) end
	return { top = round_up(margin.top), right = round_up(margin.right), bottom = round_up(margin.bottom), left = round_up(margin.left) }
end

-- Returns the position on the screen and the size, including the margin, in device pixels.
local function compute_outer_rect(self, parent_window, margin, placement)
	--: is(self, Popups); is(parent_window, NativeWindow); is(margin, Margin); is(placement, PopupPlacement)
	--: returns(Number, Number, Number, Number)
	parent_window:refresh_geometry()
	local logical_anchor = placement.anchor_rect
	local anchor_rect = { x = parent_window.x + logical_anchor.x, y = parent_window.y + logical_anchor.y, width = logical_anchor.width, height = logical_anchor.height }
	--: is(anchor_rect, popups.DeviceRect)
	local monitor = self.system.monitors.find_nearest_monitor(anchor_rect.x + anchor_rect.width / 2, anchor_rect.y + anchor_rect.height / 2)
	local x, y, width, height = popup_positioning.compute_popup_rect(placement, anchor_rect, monitor and monitor.work_area or anchor_rect)
	return x - margin.left, y - margin.top, width + margin.left + margin.right, height + margin.top + margin.bottom
end

-- parent: nil for a popup of the window itself. Returns nil and an error message if it can't be opened. Raises an error if the placement
-- asks for a grab and the parent isn't the popup that has the grab.
function Popups:open(parent, placement)
	--: is(parent, Optional(Popup)); is(placement, PopupPlacement)
	--: returns(Optional(Popup), Optional(String))
	local system, root_window = self.system, self.root_window
	if not root_window then return nil, "the window isn't shown" end
	local parent_window = parent and parent.native_window or root_window
	if parent and parent.is_popup_closed then return nil, "the popup that it belongs to is closed" end
	if not parent_window.is_drawn then return nil, "what it belongs to isn't shown yet" end
	if placement.has_grab then
		local topmost_grab = nil
		--: is(topmost_grab, Optional(Popup))
		for _, popup in ipairs(self.open_popups) do
			if popup.has_grab then topmost_grab = popup end
		end
		if parent and not parent.has_grab then error("a popup with a grab can't belong to one without", 0) end
		if topmost_grab ~= parent then error("another popup has the grab; it has to be closed first", 0) end
	end
	local c, margin = system.c, round_up_margin(placement.margin)
	local native_window, error_message = native_windows(system, c.WIN_POPUP + ((placement.is_translucent or placement.margin) and c.WIN_CLEAR or 0) + self.window_flags, parent_window, "")
	if not native_window then return nil, error_message end
	c.win_window_margin(native_window.win_window, margin.left, margin.top, margin.right, margin.bottom)
	native_window:move_and_resize(compute_outer_rect(self, parent_window, margin, placement))
	native_window:refresh_geometry()
	local popup = setmetatable({ popups = self, parent = parent, native_window = native_window, placement = placement, margin = margin, has_grab = placement.has_grab or false, device_width = native_window.width, device_height = native_window.height, scale = root_window.scale,
		is_configured = false, is_popup_closed = false }, Popup)
	self.open_popups[#self.open_popups + 1] = popup
	self.listener.on_popup_opened(popup)
	self.schedule(function()
		if popup.is_popup_closed then return end
		popup.is_configured = true
		self.listener.on_popup_resized(popup)
	end)
	return popup, nil
end

-- Returns the same popup with the type of this module, or nil if it isn't open.
function Popups:find_popup(popup)
	--: is(popup, popups.Popup)
	--: returns(Optional(Popup))
	for _, open_popup in ipairs(self.open_popups) do
		if open_popup == popup then return open_popup end
	end
	return nil
end

-- should_notify: Whether to call on_popup_dismissed for each popup.
function Popups:close_all(should_notify)
	--: is(should_notify, Boolean)
	--: returns()
	for popup_index = #self.open_popups, 1, -1 do
		local popup = self.open_popups[popup_index]
		if popup then popup:close_with_children(should_notify) end
	end
end

-- Must be called for WIN_PRESSED_ELSEWHERE: The user pressed a title bar of this program, or switched to another program. Dismisses the
-- popups that have a grab.
function Popups:handle_outside_press()
	--: returns()
	for popup_index = #self.open_popups, 1, -1 do
		local popup = self.open_popups[popup_index]
		if popup and popup.has_grab then popup:close_with_children(true) end
	end
end

-- Must be called after the window has moved.
function Popups:update_positions()
	--: returns()
	for _, popup in ipairs(self.open_popups) do popup:move(popup.placement) end
end

function Popup:get_position()
	--: returns(Number, Number)
	local root_window = self.popups.root_window
	if not root_window then return 0, 0 end
	return self.native_window.x - root_window.x, self.native_window.y - root_window.y
end

function Popup:can_draw_frame()
	--: returns(Boolean)
	return self.is_configured and self.native_window:can_draw_frame()
end

function Popup:predict_position(placement)
	--: is(placement, PopupPlacement)
	--: returns(Optional(Number), Number)
	local root_window = self.popups.root_window
	if not root_window then return nil, 0 end
	local x, y = compute_outer_rect(self.popups, self.parent and self.parent.native_window or root_window, self.margin, placement)
	return x - root_window.x, y - root_window.y
end

-- On Windows, a move takes effect immediately.
function Popup:is_placed()
	--: returns(Boolean)
	return self.is_configured
end

function Popup:present_frame(display_list, changed_rects)
	--: is(display_list, display_lists.DisplayList); is(changed_rects, List(region.PixelBounds))
	--: returns()
	if self.is_configured then self.native_window:present_frame(display_list, changed_rects) end
end

-- Not supported on Windows, see docs/windows.md.
function Popup:set_background_blur()
	--: returns(Boolean)
	return false
end

function Popup:open_popup(placement)
	--: is(placement, PopupPlacement)
	--: returns(Optional(Popup), Optional(String))
	return self.popups:open(self, placement)
end

function Popup:move(placement)
	--: is(placement, PopupPlacement)
	--: returns(Boolean)
	local popups, native_window, root_window = self.popups, self.native_window, self.popups.root_window
	if self.is_popup_closed or not root_window then return false end
	self.placement = placement
	native_window:move_and_resize(compute_outer_rect(popups, self.parent and self.parent.native_window or root_window, self.margin, placement))
	self:update_size()
	return true
end

-- Must be called after the size of the native window may have changed.
function Popup:update_size()
	--: returns()
	if not self.native_window:refresh_geometry() then return end
	self.device_width, self.device_height = self.native_window.width, self.native_window.height
	if self.is_configured then self.popups.listener.on_popup_resized(self) end
end

-- Closes the popups that belong to this one first. should_notify: Whether to call on_popup_dismissed for each.
function Popup:close_with_children(should_notify)
	--: is(should_notify, Boolean)
	--: returns()
	if self.is_popup_closed then return end
	local popups = self.popups
	local list = popups.open_popups
	for popup_index = #list, 1, -1 do
		local child_popup = list[popup_index]
		if child_popup and child_popup.parent == self then child_popup:close_with_children(should_notify) end
	end
	self.is_popup_closed = true
	for popup_index, popup in ipairs(list) do
		if popup == self then
			table.remove(list, popup_index)
			break
		end
	end
	popups.listener.on_popup_closed(self)
	self.native_window:close()
	if should_notify then popups.listener.on_popup_dismissed(self) end
end

function Popup:close()
	--: returns()
	self:close_with_children(false)
end
--: extends(Popup, popups.Popup)

-- Receives what happens to the popups of one window.
-- on_popup_opened(popup): Called before open returns.
-- on_popup_resized(popup): Also called once after opening, as soon as the popup can be drawn.
-- on_popup_closed(popup): Called for every popup, just before its native window is closed.
-- on_popup_dismissed(popup): Called after on_popup_closed, if the popup wasn't closed by popup:close().
--: PopupListener = { on_popup_opened = Function({ Popup }, {}), on_popup_resized = Function({ Popup }, {}), on_popup_closed = Function({ Popup }, {}), on_popup_dismissed = Function({ Popup }, {}) }
--: is_data_type(PopupListener)

-- Creates the empty collection of popups of one window.
-- window_flags: Flags of win.h that every popup gets in addition to its own.
-- schedule(callback): Calls callback() during the next poll of the window.
return function(system, window_flags, listener, schedule)
	--: is(system, NativeWindowSystem); is(window_flags, Number); is(listener, PopupListener); is(schedule, Function({ Function({}, {}) }, {}))
	--: returns(Popups)
	local open_popups = {}
	--: is(open_popups, List(Popup))
	local self = setmetatable({ system = system, window_flags = window_flags, listener = listener, schedule = schedule, root_window = nil, open_popups = open_popups }, Popups)
	--: is(self.root_window, Optional(NativeWindow))
	return self
end
