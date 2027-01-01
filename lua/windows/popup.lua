-- Popups on Windows: windows without a title bar that lie over their window and never have the keyboard, placed by window.popup_positioning.
--
--   popups(sys, looks, tell, later) -> popups, those of a window. looks: of win.h, that each has besides its own; tell(what, popup): "resize" or "popup_closed", or "open" as soon as
--     there is one, and "gone" once there isn't; later(fn): runs it from within the next poll
--   popups.root: the pane that they belong to, nil as long as there is none
--   popups:open(parent, place), popups:own(popup), popups:close(told): as those of wayland.popup
--   popups:follow(): their window lies elsewhere. popups:pressed_elsewhere(): a press that none of this program's windows gets
local display_lists = require("draw.display_list")
local native_windows = require("windows.native_window")
local popup_positioning = require("window.popup_positioning")
local popups = require("window.popup")
local region = require("draw.region")

--: local NativeWindow = native_windows.NativeWindow
--: local NativeWindowSystem = native_windows.NativeWindowSystem
--: local PopupPlacement = popups.PopupPlacement
--: local Margin = popups.Margin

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

-- Where it goes on the screen, with its margin.
local function compute_outer_rect(self, parent_window, margin, placement)
	--: is(self, Popups); is(parent_window, NativeWindow); is(margin, Margin); is(placement, PopupPlacement)
	--: returns(Number, Number, Number, Number)
	parent_window:refresh_geometry()
	local logical_anchor = placement.anchor_rect
	local anchor_rect = { x = parent_window.x + logical_anchor.x, y = parent_window.y + logical_anchor.y, width = logical_anchor.width, height = logical_anchor.height }
	--: is(anchor_rect, popups.DeviceRect)
	local monitor = self.sys.monitors.find_nearest_monitor(anchor_rect.x + anchor_rect.width / 2, anchor_rect.y + anchor_rect.height / 2)
	local x, y, width, height = popup_positioning.compute_popup_rect(placement, anchor_rect, monitor and monitor.work_area or anchor_rect)
	return x - margin.left, y - margin.top, width + margin.left + margin.right, height + margin.top + margin.bottom
end

function Popups:open(parent, placement)
	--: is(parent, Optional(Popup)); is(placement, PopupPlacement)
	--: returns(Optional(Popup), Optional(String))
	local system, root_window = self.sys, self.root
	if not root_window then return nil, "the window isn't shown" end
	local parent_window = parent and parent.pane or root_window
	if parent and parent.is_popup_closed then return nil, "the popup that it belongs to is closed" end
	if not parent_window.is_drawn then return nil, "what it belongs to isn't shown yet" end
	if placement.has_grab then
		local topmost_grab = nil
		--: is(topmost_grab, Optional(Popup))
		for _, popup in ipairs(self.list) do
			if popup.grab then topmost_grab = popup end
		end
		if parent and not parent.grab then error("a popup with a grab can't belong to one without", 0) end
		if topmost_grab ~= parent then error("another popup has the grab; it has to be closed first", 0) end
	end
	local c, margin = system.c, round_up_margin(placement.margin)
	local native_window, error_message = native_windows(system, c.WIN_POPUP + ((placement.is_translucent or placement.margin) and c.WIN_CLEAR or 0) + self.looks, parent_window, "")
	if not native_window then return nil, error_message end
	c.win_window_margin(native_window.win_window, margin.left, margin.top, margin.right, margin.bottom)
	native_window:move_and_resize(compute_outer_rect(self, parent_window, margin, placement))
	native_window:refresh_geometry()
	local popup = setmetatable({ popups = self, parent = parent, pane = native_window, placement = placement, margin = margin, grab = placement.has_grab or false, device_width = native_window.width, device_height = native_window.height, scale = root_window.scale,
		is_told = false, is_popup_closed = false }, Popup)
	self.list[#self.list + 1] = popup
	self.tell("open", popup)
	self.later(function()
		if popup.is_popup_closed then return end
		popup.is_told = true
		self.tell("resize", popup)
	end)
	return popup, nil
end

function Popups:find_popup(popup)
	--: is(popup, popups.Popup)
	--: returns(Optional(Popup))
	for _, open_popup in ipairs(self.list) do
		if open_popup == popup then return open_popup end
	end
	return nil
end

function Popups:close_all(should_notify)
	--: is(should_notify, Boolean)
	--: returns()
	for popup_index = #self.list, 1, -1 do
		local popup = self.list[popup_index]
		if popup then popup:close_with_children(should_notify) end
	end
end

function Popups:handle_outside_press()
	for popup_index = #self.list, 1, -1 do
		local popup = self.list[popup_index]
		if popup and popup.grab then popup:close_with_children(true) end
	end
end

function Popups:update_positions()
	for _, popup in ipairs(self.list) do popup:move(popup.placement) end
end

function Popup:get_position()
	local root_window = self.popups.root
	if not root_window then return 0, 0 end
	return self.pane.x - root_window.x, self.pane.y - root_window.y
end

function Popup:can_draw_frame() return self.is_told and self.pane:can_draw_frame() end
function Popup:predict_position(placement)
	--: is(placement, PopupPlacement)
	--: returns(Optional(Number), Number)
	local root_window = self.popups.root
	if not root_window then return nil, 0 end
	local x, y = compute_outer_rect(self.popups, self.parent and self.parent.pane or root_window, self.margin, placement)
	return x - root_window.x, y - root_window.y
end
-- A move takes effect at once here.
function Popup:is_placed()
	--: returns(Boolean)
	return self.is_told
end
function Popup:present_frame(display_list, changed_rects)
	--: is(display_list, display_lists.DisplayList); is(changed_rects, List(region.PixelBounds))
	--: returns()
	if self.is_told then self.pane:present_frame(display_list, changed_rects) end
end

-- What lies behind it is blurred by nobody here.
function Popup:set_background_blur()
	--: returns(Boolean)
	return false
end

function Popup:open_popup(placement)
	--: is(placement, PopupPlacement)
	return self.popups:open(self, placement)
end

function Popup:move(placement)
	--: is(placement, PopupPlacement)
	--: returns(Boolean)
	local popups, native_window, root_window = self.popups, self.pane, self.popups.root
	if self.is_popup_closed or not root_window then return false end
	self.placement = placement
	native_window:move_and_resize(compute_outer_rect(popups, self.parent and self.parent.pane or root_window, self.margin, placement))
	self:update_size()
	return true
end

-- Its window may have another size now.
function Popup:update_size()
	if not self.pane:refresh_geometry() then return end
	self.device_width, self.device_height = self.pane.width, self.pane.height
	if self.is_told then self.popups.tell("resize", self) end
end

-- Closes it after those in it.
function Popup:close_with_children(should_notify)
	--: is(should_notify, Boolean)
	--: returns()
	if self.is_popup_closed then return end
	local popups = self.popups
	local list = popups.list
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
	popups.tell("gone", self)
	self.pane:close()
	if should_notify then popups.tell("popup_closed", self) end
end

function Popup:close() self:close_with_children(false) end
--: extends(Popup, popups.Popup)

return function(system, window_flags, tell, schedule)
	--: is(system, NativeWindowSystem); is(window_flags, Number)
	--: is(tell, Function({ String, Popup }, {})); is(schedule, Function({ Function({}, {}) }, {}))
	local open_popups = {}
	--: is(open_popups, List(Popup))
	local self = setmetatable({ sys = system, looks = window_flags, tell = tell, later = schedule, root = nil, list = open_popups }, Popups)
	--: is(self.root, Optional(NativeWindow))
	return self
end
