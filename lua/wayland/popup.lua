-- Popups (xdg_popup), such as menus: surfaces above the window that can extend beyond it.
-- docs/screens.md, "Fingers, and popups", has the reasons.
--
--   popups(shared, wm, surface, xdg_surface, tell) -> the popups of a window
--     shared: as for wayland.surface; wm: { id, version } of its
--     xdg_wm_base; surface: the window's wayland.surface; xdg_surface: its object, nil if it's pinned
--     tell(what, popup): "resize", "scale", "frame" or "popup_closed"
--   popups:belong_to(surface, xdg_surface, layer): the window has new objects; layer: the wayland.layer that it's pinned with
--   popups.seat: the wl_seat, or nil; popups.serial: of the last press or key
--     release, which a grab needs, or nil
--   popups:blurs_by(blurred): the wayland.background_blur of the window; nil: the compositor can't blur
--   popups:open(parent, place) -> popup, or nil and why; parent: a popup, or nil
--     for the window; place: as for window.window's open_popup
--   popups:set_surroundings(surroundings): Where the window is, or nil if that isn't known or needed.
--     is_attaching: What is opened for the window without a grab and without a margin is part of the window from now on (a wl_subsurface)
--     and no popup, so that the compositor stacks it with the window. What is open and of the other kind is closed, with "popup_closed".
--     docs/screens.md, "Part of the window", has the reasons.
--     work_areas: Those of the monitors that the window lies on, relative to its top left corner, in logical pixels. This module fits parts
--     of the window to them, as no compositor does that. If there are several, it fits the window's popups too, as compositors only fit
--     them to one: docs/screens.md, "Across several monitors".
--     The compositor still fits popups of popups.
--   popups.subcompositor: the bound wl_subcompositor; nil: nothing is attached
--   popups.look(): called when the surroundings may have changed with no event; whoever sets it answers with set_surroundings()
--   popups:get_spanned_width() -> the width of the monitors that the window lies on together, in logical pixels; nil if it's a single one
--   or unknown
--   popups:find(surface) -> the popup of a wl_surface, or nil. popups:own(popup) -> the same popup with this module's type, or nil
--   popups:close(told): closes all; told: whether to send "popup_closed" for each
--   popups:may_be_misplaced(): the window may have moved or changed: asks the compositor to place them again until nothing changes any
--     more, and then once a second. popups.is_carried: the window may be moving all the time, so it goes on asking as often
--   popups:run(now), popups:next_ms() -> when to call that, or nil
--   popup:offset() -> x, y: from the window's top left corner, in logical pixels
--   popup.surface: its wayland.surface
--   everything else: see window.window
local bit = require("bit")
local blurs = require("wayland.background_blur")
local layers = require("wayland.layer")
local lists = require("draw.display_list")
local region = require("draw.region")
local popups = require("window.popup")
local surfaces = require("wayland.surface")
local wire = require("wayland.wire_format")

local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local u32, read_i32, read_u32 = wire.u32, wire.read_i32, wire.read_u32

--: local Surface = surfaces.Surface
--: local Place = popups.PopupPlacement
--: local Margin = popups.Margin
--: Wm = { id = Number, version = Number }
-- In logical pixels, relative to the parent without its margin.
--: Configured = { x = Number, y = Number, w = Number, h = Number }
-- work_areas: at least one.
--: PopupSurroundings = { work_areas = List(lists.LogicalRect), is_attaching = Boolean }

-- The compositor moves popups along with their window, but it only fits them to the screen when they're placed. set_reactive asks for doing so again
-- after moves; Hyprland 0.57 ignores that, and while it animates a window, it fits them to where that is at the moment. So they're placed again: at
-- this distance (ms), until this many answers in a row have been the same. After that every RECHECK_MS, as long as one is open: a move by a
-- key binding or a command, or a change of the monitors or panels, may come with no event at all.
local AGAIN_MS, SAME, RECHECK_MS = 120, 4, 1000

local Popups = {}
Popups.__index = Popups
local Popup = {}
Popup.__index = Popup

-- xdg_positioner.anchor and gravity.
local SIDES = { center = 0, top = 1, bottom = 2, left = 3, right = 4, top_left = 5, bottom_left = 6, top_right = 7,
	bottom_right = 8 }
--: is(SIDES, Map(String, Number))
-- xdg_positioner.constraint_adjustment.
local ADJUSTMENTS = { slide_x = 1, slide_y = 2, flip_x = 4, flip_y = 8, resize_x = 16, resize_y = 32 }
--: is(ADJUSTMENTS, Map(String, Number))

local function named(names, name, what)
	--: is(names, Map(String, Number))
	--: is(name, String)
	--: is(what, String)
	--: returns(Number)
	return names[name] or error("a popup has no " .. what .. " " .. tostring(name), 0)
end

-- Converts a size from device to logical pixels, rounded up. The scale is a rounded
-- fraction, so the result for a whole number can be slightly too large.
local function logical(size, scale) return max(1, ceil(size / scale - 1e-6)) end

-- Converts the range [from, to) from device to logical pixels, limited to a parent of
-- this size, and at least 1 long: otherwise the compositor ends the connection.
local function inside(from, to, scale, size)
	--: is(from, Number); is(to, Number); is(scale, Number); is(size, Number)
	--: returns(Number, Number)
	local a = max(0, min(floor(from / scale), size - 1))
	return a, max(a + 1, min(ceil(to / scale), size))
end

local NONE = { top = 0, right = 0, bottom = 0, left = 0 }
--: is(NONE, Margin)

-- Converts a margin to whole logical pixels.
local function logical_margin(m, scale)
	--: is(m, Optional(Margin))
	--: is(scale, Number)
	--: returns(Margin)
	if not m then return NONE end
	local function whole(v) return max(0, ceil(v / scale - 1e-6)) end
	return { top = whole(m.top), right = whole(m.right), bottom = whole(m.bottom), left = whole(m.left) }
end

-- Returns the anchor point with the offset, in logical pixels, relative to what the place belongs to.
local function anchor_point(place, scale)
	--: is(place, Place); is(scale, Number)
	--: returns(Number, Number)
	local r, anchor = place.anchor_rect, place.anchor
	local x = anchor:find("left") and r.x or anchor:find("right") and r.x + r.width or r.x + r.width / 2
	local y = anchor:find("top") and r.y or anchor:find("bottom") and r.y + r.height or r.y + r.height / 2
	return (x + (place.offset_x or 0)) / scale, (y + (place.offset_y or 0)) / scale
end

-- Where a place is if nothing is in the way, in logical pixels, relative to what it belongs to.
local function unhindered(place, w, h, scale)
	--: is(place, Place); is(w, Number); is(h, Number); is(scale, Number)
	--: returns(Number, Number)
	local gravity = place.gravity
	local x, y = anchor_point(place, scale)
	return gravity:find("left") and x - w or gravity:find("right") and x or x - w / 2, gravity:find("top") and y - h or gravity:find("bottom") and y or y - h / 2
end

-- The alignments on the other side along one axis. The others are the same on both sides.
local MIRRORED_HORIZONTALLY = { left = "right", right = "left", top_left = "top_right", top_right = "top_left", bottom_left = "bottom_right", bottom_right = "bottom_left" }
local MIRRORED_VERTICALLY = { top = "bottom", bottom = "top", top_left = "bottom_left", bottom_left = "top_left", top_right = "bottom_right", bottom_right = "top_right" }
--: is(MIRRORED_HORIZONTALLY, Map(String, popups.PopupAlignment)); is(MIRRORED_VERTICALLY, Map(String, popups.PopupAlignment))

-- Where a place of this size is in `room`, by the rules of xdg_positioner: on the other side of its anchor if it has room only there, then slid into the room, each where the place
-- allows it. What is larger than the room begins where the room does. Logical pixels, relative to the window; scale: the window's.
local function fitted(place, w, h, scale, room)
	--: is(place, Place); is(w, Number); is(h, Number); is(scale, Number); is(room, lists.LogicalRect)
	--: returns(Number, Number)
	local can = {} --: is(can, Set(String))
	for _, name in ipairs(place.constraint_adjustments or {}) do can[name] = true end
	local x, y = unhindered(place, w, h, scale)
	local right, bottom = room.x + room.width, room.y + room.height
	if can.flip_x and (x < room.x or x + w > right) then
		local other = unhindered({ anchor_rect = place.anchor_rect, device_width = place.device_width, device_height = place.device_height, anchor = MIRRORED_HORIZONTALLY[place.anchor] or place.anchor, gravity = MIRRORED_HORIZONTALLY[place.gravity] or place.gravity, offset_x = place.offset_x, offset_y = place.offset_y }, w, h, scale)
		if other >= room.x and other + w <= right then x = other end
	end
	if can.flip_y and (y < room.y or y + h > bottom) then
		local _, other = unhindered({ anchor_rect = place.anchor_rect, device_width = place.device_width, device_height = place.device_height, anchor = MIRRORED_VERTICALLY[place.anchor] or place.anchor, gravity = MIRRORED_VERTICALLY[place.gravity] or place.gravity, offset_x = place.offset_x, offset_y = place.offset_y }, w, h, scale)
		if other >= room.y and other + h <= bottom then y = other end
	end
	if can.slide_x then x = max(room.x, min(x, right - w)) end
	if can.slide_y then y = max(room.y, min(y, bottom - h)) end
	return floor(x + 0.5), floor(y + 0.5)
end

-- Returns the work area that contains the point, or the nearest one.
local function nearest_work_area(work_areas, x, y)
	--: is(work_areas, List(lists.LogicalRect)); is(x, Number); is(y, Number)
	--: returns(Optional(lists.LogicalRect))
	local nearest, least = nil, math.huge --: is(nearest, Optional(lists.LogicalRect))
	for _, area in ipairs(work_areas) do
		local dx, dy = max(area.x - x, x - area.x - area.width, 0), max(area.y - y, y - area.y - area.height, 0)
		local distance = dx * dx + dy * dy
		if distance < least then nearest, least = area, distance end
	end
	return nearest
end

-- Returns how much of a rectangle is in the work areas, which may overlap.
local function covered_area(work_areas, x, y, w, h)
	--: is(work_areas, List(lists.LogicalRect)); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns(Number)
	local xs, ys = { x, x + w }, { y, y + h }
	for _, area in ipairs(work_areas) do
		for _, edge in ipairs({ area.x, area.x + area.width }) do if edge > x and edge < x + w then xs[#xs + 1] = edge end end
		for _, edge in ipairs({ area.y, area.y + area.height }) do if edge > y and edge < y + h then ys[#ys + 1] = edge end end
	end
	table.sort(xs)
	table.sort(ys)
	local covered = 0
	for i = 2, #xs do
		for j = 2, #ys do
			local left, right, top, bottom = xs[i - 1] or 0, xs[i] or 0, ys[j - 1] or 0, ys[j] or 0
			for _, area in ipairs(work_areas) do
				if left >= area.x and right <= area.x + area.width and top >= area.y and bottom <= area.y + area.height then
					covered = covered + (right - left) * (bottom - top)
					break
				end
			end
		end
	end
	return covered
end

-- Returns the position nearest to x, y at which as much as possible of a rectangle is in the work areas. Such a position always has its own
-- coordinate or an edge at an edge of a work area on each axis.
-- gravity: That of the place. A slide along the x axis goes in its direction if that covers as much, as xdg_positioner has it: a row
-- continues beyond a gap between monitors and doesn't turn back onto itself.
local function most_covered_position(work_areas, x, y, w, h, can_slide_x, can_slide_y, gravity)
	--: is(work_areas, List(lists.LogicalRect)); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(can_slide_x, Boolean); is(can_slide_y, Boolean); is(gravity, String)
	--: returns(Number, Number)
	local xs, ys = { x }, { y }
	for _, area in ipairs(work_areas) do
		if can_slide_x then xs[#xs + 1], xs[#xs + 2] = area.x, area.x + area.width - w end
		if can_slide_y then ys[#ys + 1], ys[#ys + 2] = area.y, area.y + area.height - h end
	end
	local best_x, best_y, most, least = x, y, -1, math.huge
	for _, other_x in ipairs(xs) do
		for _, other_y in ipairs(ys) do
			local covered, distance = covered_area(work_areas, other_x, other_y, w, h), math.abs(other_x - x) + math.abs(other_y - y)
			-- Differences below half a pixel are rounding errors.
			if covered > most + 0.5 or covered > most - 0.5 and distance < least then best_x, best_y, most, least = other_x, other_y, covered, distance end
		end
	end
	local direction = gravity:find("right") and 1 or gravity:find("left") and -1 or 0
	if (best_x - x) * direction < 0 then
		local nearest = math.huge
		for _, other_x in ipairs(xs) do
			local distance = (other_x - x) * direction
			if distance > 0 and distance < nearest and covered_area(work_areas, other_x, best_y, w, h) > most - 0.5 then best_x, nearest = other_x, distance end
		end
	end
	return best_x, best_y
end

-- As fitted(), for a place that can span monitors. The reserved part at the right only counts at the outer edges: what follows there is a
-- popup of its own, which avoids a gap or a step between the monitors by itself.
local function fitted_across(place, w, h, scale, work_areas)
	--: is(place, Place); is(w, Number); is(h, Number); is(scale, Number); is(work_areas, List(lists.LogicalRect))
	--: returns(Number, Number)
	local can = {} --: is(can, Set(String))
	for _, name in ipairs(place.constraint_adjustments or {}) do can[name] = true end
	local can_slide_x, can_slide_y = can.slide_x or false, can.slide_y or false
	local x, y = unhindered(place, w, h, scale)
	local own_w = max(1, w - floor((place.reserved_right_device_width or 0) / scale))
	if can_slide_x then
		-- The outer edges at the height where it comes to lie, as the monitors can differ there.
		local _, own_y = most_covered_position(work_areas, x, y, own_w, h, can_slide_x, can_slide_y, place.gravity)
		local left, right = math.huge, -math.huge
		for _, area in ipairs(work_areas) do
			if area.y < own_y + h and own_y < area.y + area.height then left, right = min(left, area.x), max(right, area.x + area.width) end
		end
		if left < right then x = max(left, min(x, right - w)) end
	end
	x, y = most_covered_position(work_areas, x, y, own_w, h, can_slide_x, can_slide_y, place.gravity)
	return floor(x + 0.5), floor(y + 0.5)
end

-- Returns the position of a place of the window on the monitors that the window lies on.
local function fitted_to_monitors(place, w, h, scale, work_areas)
	--: is(place, Place); is(w, Number); is(h, Number); is(scale, Number); is(work_areas, List(lists.LogicalRect))
	--: returns(Number, Number)
	if place.can_span_monitors and #work_areas > 1 then return fitted_across(place, w, h, scale, work_areas) end
	local area = nearest_work_area(work_areas, anchor_point(place, scale))
	if area then return fitted(place, w, h, scale, area) end
	local x, y = unhindered(place, w, h, scale)
	return floor(x + 0.5), floor(y + 0.5)
end

-- Returns whether this module fits a popup of the window to the monitors, and not the compositor. What can span monitors always is, so that
-- predict_position() gives the position that it gets.
local function is_fitted_here(place, surroundings)
	--: is(place, Place); is(surroundings, PopupSurroundings)
	--: returns(Boolean)
	return place.can_span_monitors or #surroundings.work_areas > 1
end

-- Creates an xdg_positioner for a popup of surface `on`, whose margin is `around` in logical
-- pixels. The caller has to destroy it.
function Popups:positioner(on, around, place)
	--: is(on, Surface)
	--: is(around, Margin)
	--: is(place, Place)
	--: returns(Number, Boolean)
	local conn, wm, scale = self.shared.conn, self.wm, on.scale
	local surroundings = self.surroundings
	if on == self.surface and surroundings and is_fitted_here(place, surroundings) then
		-- Without adjustments, so that the compositor doesn't move it.
		local at_x, at_y = fitted_to_monitors(place, logical(place.device_width, scale), logical(place.device_height, scale), scale, surroundings.work_areas)
		place = { anchor_rect = { x = 0, y = 0, width = 1, height = 1 }, device_width = place.device_width, device_height = place.device_height, anchor = "top_left", gravity = "bottom_right", offset_x = at_x * scale, offset_y = at_y * scale }
	end
	local r = place.anchor_rect
	-- The protocol counts from its window geometry.
	local w, h = (on.shown_w or on.logical_w) - around.left - around.right, (on.shown_h or on.logical_h) - around.top - around.bottom
	local x, y = r.x - around.left * scale, r.y - around.top * scale
	local anchor, gravity = named(SIDES, place.anchor, "anchor"), named(SIDES, place.gravity, "gravity")
	local adjust = 0
	for _, name in ipairs(place.constraint_adjustments or {}) do adjust = bit.bor(adjust, named(ADJUSTMENTS, name, "adjustment")) end
	-- The anchor rectangle has to be inside of what the parent shows. While that is behind its size, what is asked for can be larger.
	local is_cut = x + r.width > ceil(w * scale) or y + r.height > ceil(h * scale)
	local x0, x1 = inside(x, x + r.width, scale, w)
	local y0, y1 = inside(y, y + r.height, scale, h)
	local id = conn:new_id()
	conn:send(wm.id, 1, u32(id)) -- create_positioner
	conn:send(id, 1, u32(logical(place.device_width, scale)) .. u32(logical(place.device_height, scale))) -- set_size
	conn:send(id, 2, u32(x0) .. u32(y0) .. u32(x1 - x0) .. u32(y1 - y0)) -- set_anchor_rect
	conn:send(id, 3, u32(anchor)) -- set_anchor
	conn:send(id, 4, u32(gravity)) -- set_gravity
	conn:send(id, 5, u32(adjust)) -- set_constraint_adjustment
	conn:send(id, 6, u32(floor((place.offset_x or 0) / scale + 0.5)) .. u32(floor((place.offset_y or 0) / scale + 0.5))) -- set_offset
	if wm.version >= 3 then conn:send(id, 7) end -- set_reactive
	return id, is_cut
end

-- Opens what a place asks for as a part of the window: a wl_subsurface that draws by itself (desync). Its position counts from the window's top left corner and takes effect when the window commits.
function Popups:open_attached(place, subcompositor)
	--: is(place, Place); is(subcompositor, Number)
	--: returns(Popup)
	local shared, tell, on = self.shared, self.tell, self.surface
	local conn = shared.conn
	local surface = surfaces(shared, logical(place.device_width, on.scale), logical(place.device_height, on.scale), on.scale, place.is_translucent or false)
	local id = conn:new_id()
	conn:send(subcompositor, 1, u32(id) .. u32(surface.id) .. u32(on.id)) -- get_subsurface
	conn:send(id, 5) -- set_desync
	local popup = setmetatable({ popups = self, parent = nil, surface = surface, xdg_surface = nil, id = id,
		place = place, grab = false, device_width = surface.w, device_height = surface.h, scale = surface.scale, x = 0, y = 0, configured = true,
		is_popup_closed = false, pending = nil, later = nil, short = nil, around = NONE, margin = NONE, told_w = nil, told_h = nil, told_after = 0, blurred = nil,
		asked = 0, answering = nil, answered = 0, is_attached = true, at_x = nil, at_y = nil }, Popup)
	surface:adopt(function(what)
		popup.device_width, popup.device_height, popup.scale = surface.w, surface.h, surface.scale
		if what == "showing" then
			popup:tell_margin()
		elseif what ~= "shown" and what ~= "moved" then
			tell(what, popup)
		end
	end)
	self.list[#self.list + 1] = popup
	popup:settle()
	if not self.again_at then self:may_be_misplaced() end
	-- The window takes it with a commit, also if it's where it would be anyway.
	on:commit()
	surface:resized()
	return popup
end

function Popups:open(parent, place)
	--: is(parent, Optional(Popup))
	--: is(place, Place)
	local shared, tell = self.shared, self.tell
	local conn, on = shared.conn, parent and parent.surface or self.surface
	if conn.dead then return nil, conn.dead end
	if parent and parent.is_popup_closed then return nil, "the popup that it belongs to is closed" end
	if parent and parent.is_attached then return nil, "a part of the window has no popups" end
	if not on.shown_w then return nil, "what it belongs to isn't shown yet" end
	local subcompositor = self.subcompositor
	local surroundings = self.surroundings
	if surroundings and surroundings.is_attaching and subcompositor and not parent and not place.has_grab and not place.margin then return self:open_attached(place, subcompositor) end
	local seat, serial = self.seat, self.serial
	if place.has_grab then
		if not (seat and serial) then return nil, "there was no press to take the grab with" end
		local top = nil
		--: is(top, Optional(Popup))
		for _, p in ipairs(self.list) do
			if p.grab then top = p end
		end
		if parent and not parent.grab then error("a popup with a grab can't belong to one without", 0) end
		if top ~= parent then error("another popup has the grab; it has to be closed first", 0) end
	end
	local positioner, is_cut = self:positioner(on, parent and parent.around or NONE, place)
	local around = logical_margin(place.margin, on.scale)
	local surface = surfaces(shared, logical(place.device_width, on.scale) + around.left + around.right,
		logical(place.device_height, on.scale) + around.top + around.bottom, on.scale, place.is_translucent or place.margin ~= nil)
	local xdg_surface = conn:new_id()
	conn:send(self.wm.id, 2, u32(xdg_surface) .. u32(surface.id)) -- get_xdg_surface
	local id = conn:new_id()
	conn:send(xdg_surface, 2, u32(id) .. u32(parent and parent.xdg_surface or self.xdg_surface or 0) .. u32(positioner)) -- get_popup
	local layer = self.layer
	if layer and not parent then layer:adopt(id) end
	conn:destroy(positioner, 0)
	-- x, y: relative to the parent, in logical pixels; pending: until a
	-- configure; later: where to move it once it's shown. around: its margin in
	-- logical pixels; told_w, told_h: the size for which the window geometry
	-- was last sent; told_after: the place's room_after then. short: a place that didn't fit in what the parent showed.
	local popup = setmetatable({ popups = self, parent = parent, surface = surface, xdg_surface = xdg_surface, id = id,
		place = place, grab = place.has_grab or false, device_width = surface.w, device_height = surface.h, scale = surface.scale, x = 0, y = 0, configured = false,
		is_popup_closed = false, pending = nil, later = nil, short = is_cut and place or nil, around = around, margin = NONE, told_w = nil, told_h = nil, told_after = 0, blurred = nil,
		asked = 0, answering = nil, answered = 0, is_attached = false, at_x = nil, at_y = nil }, Popup)
	-- asked: the token of the last reposition. answering: the one whose position comes with the next configure. answered: the one that x and y answer.
	-- is_attached: it's a part of the window (open_attached), and id is its wl_subsurface. at_x, at_y: the position that was sent for it last.
	--: is(popup.answering, Optional(Number)); is(popup.xdg_surface, Optional(Number)); is(popup.at_x, Optional(Number)); is(popup.at_y, Optional(Number))
	local function measure()
		local scale = surface.scale
		popup.device_width, popup.device_height, popup.scale = surface.w, surface.h, scale
		popup.margin = { top = around.top * scale, right = around.right * scale, bottom = around.bottom * scale, left = around.left * scale }
	end
	measure()
	surface:adopt(function(what)
		measure()
		-- Its size is only known after the first configure.
		if what == "showing" then
			popup:tell_margin()
		elseif what == "shown" then
			popup:move_later()
		elseif what == "moved" then
			-- Popups don't depend on the output.
		elseif popup.configured then
			tell(what, popup)
		end
	end)
	conn:adopt(xdg_surface, function(opcode, m)
		if opcode == 0 then popup:configure(m) end
	end)
	conn:adopt(id, function(opcode, m)
		if opcode == 0 then
			popup.pending = { x = read_i32(m, 0), y = read_i32(m, 4), w = read_i32(m, 8), h = read_i32(m, 12) }
		elseif opcode == 1 then
			popup:finish(true)
		elseif opcode == 2 then -- repositioned
			popup.answering = read_u32(m, 0)
		end
	end)
	if place.has_grab and seat and serial then conn:send(id, 1, u32(seat) .. u32(serial)) end -- grab
	self.list[#self.list + 1] = popup
	if not self.again_at then self:may_be_misplaced() end
	surface:commit()
	return popup
end

function Popups:belong_to(surface, xdg_surface, layer)
	--: is(surface, Surface)
	--: is(xdg_surface, Optional(Number))
	--: is(layer, Optional(layers.Layer))
	--: returns()
	self.surface, self.xdg_surface, self.layer = surface, xdg_surface, layer
end

function Popups:blurs_by(blurred)
	--: is(blurred, Optional(blurs.Blur))
	--: returns()
	self.blurred = blurred
end

function Popups:find(surface)
	for _, p in ipairs(self.list) do
		if p.surface.id == surface then return p end
	end
	return nil
end

function Popups:own(popup)
	--: is(popup, popups.Popup)
	for _, p in ipairs(self.list) do
		if p == popup then return p end
	end
	return nil
end

function Popups:may_be_misplaced()
	if #self.list == 0 then return end
	self.left, self.is_asked = SAME, true
end

local function are_same_rects(rects, other_rects)
	--: is(rects, List(lists.LogicalRect)); is(other_rects, List(lists.LogicalRect))
	--: returns(Boolean)
	if #rects ~= #other_rects then return false end
	for i, a in ipairs(rects) do
		local b = other_rects[i]
		if not b or a.x ~= b.x or a.y ~= b.y or a.width ~= b.width or a.height ~= b.height then return false end
	end
	return true
end

function Popups:set_surroundings(surroundings)
	--: is(surroundings, Optional(PopupSurroundings))
	--: returns()
	local before = self.surroundings
	self.surroundings = surroundings
	local was_attaching, is_attaching = before ~= nil and before.is_attaching, surroundings ~= nil and surroundings.is_attaching
	if was_attaching ~= is_attaching then
		for i = #self.list, 1, -1 do
			local p = self.list[i]
			if p and not p.parent and not p.grab and (p.is_attached or not p.place.margin) then p:finish(true) end
		end
	end
	local old_areas, areas = before and before.work_areas or {}, surroundings and surroundings.work_areas or {}
	if are_same_rects(old_areas, areas) then return end
	local is_moved = false
	for _, p in ipairs(self.list) do
		if p.is_attached then
			if p:settle() then is_moved = true end
		elseif not p.parent and (before and is_fitted_here(p.place, before) or surroundings and is_fitted_here(p.place, surroundings)) then p:move(p.place) end
	end
	if is_moved then self.surface:commit() end
	-- The window is moving, possibly still.
	if before then self:may_be_misplaced() end
end

function Popups:get_spanned_width()
	--: returns(Optional(Number))
	local surroundings = self.surroundings
	if not surroundings or #surroundings.work_areas < 2 then return nil end
	local left, right = math.huge, -math.huge
	for _, area in ipairs(surroundings.work_areas) do left, right = min(left, area.x), max(right, area.x + area.width) end
	return right - left
end

function Popups:run(now)
	--: is(now, Number)
	--: returns()
	if self.is_asked then self.is_asked, self.again_at = false, min(self.again_at or math.huge, now + AGAIN_MS) end
	local at = self.again_at
	if not at or now < at then return end
	self.left = max(0, self.left - 1)
	if #self.list == 0 then
		self.again_at = nil
		return
	end
	for _, p in ipairs(self.list) do
		if not p.parent and not p.is_popup_closed and p.surface.shown_w then p:move(p.place) end
	end
	if self.look then self.look() end
	self.again_at = now + ((self.left > 0 or self.is_carried) and AGAIN_MS or RECHECK_MS)
end

function Popups:next_ms()
	--: returns(Optional(Number))
	return self.is_asked and 0 or self.again_at
end

function Popups:close(told)
	--: is(told, Optional(Boolean))
	--: returns()
	for i = #self.list, 1, -1 do
		local p = self.list[i]
		if p then p:finish(told or false) end
	end
end

function Popup:configure(m)
	--: is(m, String)
	--: returns()
	local surface, p, first = self.surface, self.pending, not self.configured
	local xdg_surface = self.xdg_surface
	if not xdg_surface then return end
	self.popups.shared.conn:send(xdg_surface, 4, m:sub(1, 4)) -- ack_configure
	self.configured, self.pending = true, nil
	local answering = self.answering
	if answering then self.answered, self.answering = answering, nil end
	local w, h = surface.logical_w, surface.logical_h
	local is_elsewhere = p ~= nil and (p.x ~= self.x or p.y ~= self.y)
	if is_elsewhere then self.popups:may_be_misplaced() end
	if p then
		self.x, self.y = p.x, p.y
		local around = self.around
		if p.w > 0 and p.h > 0 then w, h = p.w + around.left + around.right, p.h + around.top + around.bottom end
	end
	if first then
		surface.logical_w, surface.logical_h = w, h
		surface:resized()
	elseif w ~= surface.logical_w or h ~= surface.logical_h then
		surface:resize(w, h)
	elseif surface.shown_w and is_elsewhere then
		-- A new position only takes effect with a commit, and there's
		-- nothing new to draw.
		surface:commit()
	end
end

function Popup:offset()
	local x, y = self.x, self.y
	local above = self.parent
	while above do
		x, y, above = x + above.x, y + above.y, above.parent
	end
	return x - self.around.left, y - self.around.top
end

-- Excludes the margin from positioning and from input. Both take effect
-- with the next commit.
function Popup:tell_margin()
	local surface, around, shared = self.surface, self.around, self.popups.shared
	local w, h, conn = surface.logical_w, surface.logical_h, shared.conn
	local after = math.floor((self.place.reserved_right_device_width or 0) / surface.scale)
	local passes = self.place.is_pointer_transparent
	if around == NONE and after == 0 and self.told_after == 0 and not passes or w == self.told_w and h == self.told_h and after == self.told_after then return end
	self.told_w, self.told_h, self.told_after = w, h, after
	local taking = u32(around.left) .. u32(around.top) .. u32(max(1, w - around.left - around.right - after))
		.. u32(max(1, h - around.top - around.bottom))
	local inner = u32(around.left) .. u32(around.top) .. u32(max(1, w - around.left - around.right))
		.. u32(max(1, h - around.top - around.bottom))
	local xdg_surface = self.xdg_surface
	if xdg_surface then conn:send(xdg_surface, 3, inner) end -- set_window_geometry
	local area = conn:new_id()
	conn:send(shared.compositor, 1, u32(area)) -- create_region
	if not passes then conn:send(area, 1, taking) end -- add
	conn:send(surface.id, 5, u32(area)) -- set_input_region
	conn:destroy(area, 0)
end

function Popup:get_position()
	local x, y = self:offset()
	local scale = self.popups.surface.scale
	return x * scale, y * scale
end

function Popup:predict_position(place)
	--: is(place, Place)
	--: returns(Optional(Number), Number)
	local all = self.popups
	local surroundings, scale = all.surroundings, all.surface.scale
	if not surroundings or self.parent or not (self.is_attached or is_fitted_here(place, surroundings)) then return nil, 0 end
	local x, y = fitted_to_monitors(place, logical(place.device_width, scale), logical(place.device_height, scale), scale, surroundings.work_areas)
	return (x - self.around.left) * scale, (y - self.around.top) * scale
end

function Popup:can_draw_frame() return self.configured and not self.is_popup_closed and self.surface:ready() end

function Popup:is_placed()
	--: returns(Boolean)
	return self.configured and not self.later and self.answered == self.asked
end

function Popup:present_frame(list, changed)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: returns()
	if self.configured and not self.is_popup_closed then self.surface:show(list, changed) end
end

-- What is over the window is drawn with its effects by the window itself (backdrop.backdrop_renderer).
function Popup:set_background_blur(parts)
	--: is(parts, List(popups.RoundedRect))
	--: returns(Boolean)
	local all, surface = self.popups, self.surface
	local of_window = all.blurred
	if self.is_popup_closed or not of_window or not self.blurred and (#parts == 0 or not of_window.can) then return false end
	local own = self.blurred or of_window:another() --: is(own, blurs.Blur)
	self.blurred = own
	local x, y = self:offset()
	local window = all.surface
	local but = { x = -x, y = -y, width = window.shown_w or window.logical_w, height = window.shown_h or window.logical_h } --: is(but, lists.LogicalRect)
	return own:set(surface.id, parts, but)
end

function Popup:move_later()
	local later = self.later
	if later and self.surface.shown_w then
		self.later = nil
		self:move(later)
	end
end

-- The window has been shown: some places may only fit now.
function Popups:shown(is_resized)
	--: is(is_resized, Boolean)
	--: returns()
	if not is_resized then return end
	for _, p in ipairs(self.list) do
		local short = p.short
		if short and not p.parent then p:move(p.later or short) end
	end
end

function Popup:open_popup(place) return self.popups:open(self, place) end

-- Puts a part of the window where its place is in the room of the screen, with its place's size. Returns whether the window has to commit for it.
function Popup:settle()
	--: returns(Boolean)
	local all, surface, place = self.popups, self.surface, self.place
	local surroundings, scale = all.surroundings, all.surface.scale
	local w, h = logical(place.device_width, scale), logical(place.device_height, scale)
	local x, y = fitted_to_monitors(place, w, h, scale, surroundings and surroundings.work_areas or {})
	self.x, self.y = x, y
	surface:resize(w, h)
	if x == self.at_x and y == self.at_y then return false end
	self.at_x, self.at_y = x, y
	all.shared.conn:send(self.id, 1, u32(x) .. u32(y)) -- set_position
	return true
end

function Popup:move(place)
	--: is(place, Place)
	--: returns(Boolean)
	local popups, parent = self.popups, self.parent
	self.place = place
	if self.is_popup_closed then return false end
	if self.is_attached then
		if self:settle() then popups.surface:commit() end
		return true
	end
	if popups.wm.version < 3 then return false end
	-- xdg_popup.reposition requires a mapped popup.
	if not self.surface.shown_w then
		self.later = place
		return true
	end
	local positioner, is_cut = popups:positioner(parent and parent.surface or popups.surface, parent and parent.around or NONE, place)
	self.short = is_cut and place or nil
	self.asked = self.asked + 1
	popups.shared.conn:send(self.id, 2, u32(positioner) .. u32(self.asked)) -- reposition
	popups.shared.conn:destroy(positioner, 0)
	return true
end

-- Closes it after the popups that belong to it, as the protocol requires. told: whether
-- to send "popup_closed".
function Popup:finish(told)
	--: is(told, Boolean)
	--: returns()
	if self.is_popup_closed then return end
	local popups = self.popups
	local list, conn = popups.list, popups.shared.conn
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
	local blurred = self.blurred
	if blurred then blurred:leave() end
	conn:destroy(self.id, 0)
	local xdg_surface = self.xdg_surface
	if xdg_surface then conn:destroy(xdg_surface, 0) end
	self.surface:close()
	if told then popups.tell("popup_closed", self) end
end

function Popup:close() self:finish(false) end
--: extends(Popup, popups.Popup)

return function(shared, wm, surface, xdg_surface, tell)
	--: is(shared, surfaces.Shared)
	--: is(wm, Wm)
	--: is(surface, Surface)
	--: is(xdg_surface, Optional(Number))
	--: is(tell, Function({ String, Popup }, {}))
	local list = {}
	--: is(list, List(Popup))
	-- again_at: when to place them again; is_asked: soon, which run() makes a time of; left: how many answers have to be the same yet.
	local self = setmetatable({ shared = shared, wm = wm, surface = surface, xdg_surface = xdg_surface, tell = tell, list = list, layer = nil,
		seat = nil, serial = nil, blurred = nil, left = 0, again_at = nil, is_asked = false, is_carried = false, surroundings = nil, subcompositor = nil, look = nil }, Popups)
	--: is(self.is_carried, Boolean); is(self.again_at, Optional(Number)); is(self.surroundings, Optional(PopupSurroundings)); is(self.subcompositor, Optional(Number)); is(self.look, Optional(Function({}, {})))
	return self
end
