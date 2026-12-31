-- Popups on Windows: windows without a title bar that lie over their window and never have the keyboard, placed by window.popup_positioning.
--
--   popups(sys, looks, tell, later) -> popups, those of a window. looks: of win.h, that each has besides its own; tell(what, popup): "resize" or "popup_closed", or "open" as soon as
--     there is one, and "gone" once there isn't; later(fn): runs it from within the next poll
--   popups.root: the pane that they belong to, nil as long as there is none
--   popups:open(parent, place), popups:own(popup), popups:close(told): as those of wayland.popup
--   popups:follow(): their window lies elsewhere. popups:pressed_elsewhere(): a press that none of this program's windows gets
local lists = require("draw.display_list")
local panes = require("windows.native_window")
local placing = require("window.popup_positioning")
local popups = require("window.popup")
local region = require("draw.region")

--: local Pane = panes.Pane
--: local System = panes.System
--: local Place = popups.PopupPlacement
--: local Margin = popups.Margin

local Popups = {}
Popups.__index = Popups
local Popup = {}
Popup.__index = Popup

local function whole(m)
	--: is(m, Optional(Margin))
	--: returns(Margin)
	if not m then return { top = 0, right = 0, bottom = 0, left = 0 } end
	local function up(v) return math.max(0, math.ceil(v)) end
	return { top = up(m.top), right = up(m.right), bottom = up(m.bottom), left = up(m.left) }
end

-- Where it goes on the screen, with its margin.
local function placed(self, base, around, place)
	--: is(self, Popups); is(base, Pane); is(around, Margin); is(place, Place)
	--: returns(Number, Number, Number, Number)
	base:look()
	local r = place.anchor_rect
	local rect = { x = base.x + r.x, y = base.y + r.y, width = r.width, height = r.height }
	--: is(rect, popups.DeviceRect)
	local screen = self.sys.desk.screen_at(rect.x + rect.width / 2, rect.y + rect.height / 2)
	local x, y, w, h = placing.compute_popup_rect(place, rect, screen and screen.free or rect)
	return x - around.left, y - around.top, w + around.left + around.right, h + around.top + around.bottom
end

function Popups:open(parent, place)
	--: is(parent, Optional(Popup)); is(place, Place)
	--: returns(Optional(Popup), Optional(String))
	local sys, root = self.sys, self.root
	if not root then return nil, "the window isn't shown" end
	local base = parent and parent.pane or root
	if parent and parent.is_popup_closed then return nil, "the popup that it belongs to is closed" end
	if not base.is_drawn then return nil, "what it belongs to isn't shown yet" end
	if place.has_grab then
		local top = nil
		--: is(top, Optional(Popup))
		for _, p in ipairs(self.list) do
			if p.grab then top = p end
		end
		if parent and not parent.grab then error("a popup with a grab can't belong to one without", 0) end
		if top ~= parent then error("another popup has the grab; it has to be closed first", 0) end
	end
	local c, around = sys.c, whole(place.margin)
	local pane, why = panes(sys, c.WIN_POPUP + ((place.is_translucent or place.margin) and c.WIN_CLEAR or 0) + self.looks, base, "")
	if not pane then return nil, why end
	c.win_window_margin(pane.window, around.left, around.top, around.right, around.bottom)
	pane:put(placed(self, base, around, place))
	pane:look()
	local popup = setmetatable({ popups = self, parent = parent, pane = pane, place = place, margin = around, grab = place.has_grab or false, device_width = pane.w, device_height = pane.h, scale = root.scale,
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

function Popups:own(popup)
	--: is(popup, popups.Popup)
	--: returns(Optional(Popup))
	for _, p in ipairs(self.list) do
		if p == popup then return p end
	end
	return nil
end

function Popups:close(told)
	--: is(told, Boolean)
	--: returns()
	for i = #self.list, 1, -1 do
		local p = self.list[i]
		if p then p:finish(told) end
	end
end

function Popups:pressed_elsewhere()
	for i = #self.list, 1, -1 do
		local p = self.list[i]
		if p and p.grab then p:finish(true) end
	end
end

function Popups:follow()
	for _, p in ipairs(self.list) do p:move(p.place) end
end

function Popup:get_position()
	local root = self.popups.root
	if not root then return 0, 0 end
	return self.pane.x - root.x, self.pane.y - root.y
end

function Popup:can_draw_frame() return self.is_told and self.pane:ready() end
function Popup:predict_position(place)
	--: is(place, Place)
	--: returns(Optional(Number), Number)
	local root = self.popups.root
	if not root then return nil, 0 end
	local x, y = placed(self.popups, self.parent and self.parent.pane or root, self.margin, place)
	return x - root.x, y - root.y
end
-- A move takes effect at once here.
function Popup:is_placed()
	--: returns(Boolean)
	return self.is_told
end
function Popup:present_frame(list, changed)
	--: is(list, lists.DisplayList); is(changed, List(region.PixelBounds))
	--: returns()
	if self.is_told then self.pane:show(list, changed) end
end

-- What lies behind it is blurred by nobody here.
function Popup:set_background_blur()
	--: returns(Boolean)
	return false
end

function Popup:open_popup(place)
	--: is(place, Place)
	return self.popups:open(self, place)
end

function Popup:move(place)
	--: is(place, Place)
	--: returns(Boolean)
	local popups, pane, root = self.popups, self.pane, self.popups.root
	if self.is_popup_closed or not root then return false end
	self.place = place
	pane:put(placed(popups, self.parent and self.parent.pane or root, self.margin, place))
	self:measure()
	return true
end

-- Its window may have another size now.
function Popup:measure()
	if not self.pane:look() then return end
	self.device_width, self.device_height = self.pane.w, self.pane.h
	if self.is_told then self.popups.tell("resize", self) end
end

-- Closes it after those in it.
function Popup:finish(told)
	--: is(told, Boolean)
	--: returns()
	if self.is_popup_closed then return end
	local popups = self.popups
	local list = popups.list
	for i = #list, 1, -1 do
		local p = list[i]
		if p and p.parent == self then p:finish(told) end
	end
	self.is_popup_closed = true
	for i, p in ipairs(list) do
		if p == self then
			table.remove(list, i)
			break
		end
	end
	popups.tell("gone", self)
	self.pane:close()
	if told then popups.tell("popup_closed", self) end
end

function Popup:close() self:finish(false) end
--: extends(Popup, popups.Popup)

return function(sys, looks, tell, later)
	--: is(sys, System); is(looks, Number)
	--: is(tell, Function({ String, Popup }, {})); is(later, Function({ Function({}, {}) }, {}))
	local list = {}
	--: is(list, List(Popup))
	local self = setmetatable({ sys = sys, looks = looks, tell = tell, later = later, root = nil, list = list }, Popups)
	--: is(self.root, Optional(Pane))
	return self
end
