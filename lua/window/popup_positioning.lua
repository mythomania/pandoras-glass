-- Computes the position of a popup, for systems where the program has to do that. Wayland compositors use the same rules (xdg_positioner).
local popups = require("window.popup")

--: local DeviceRect = popups.DeviceRect
--: local PopupPlacement = popups.PopupPlacement
-- One axis. anchor_side: The anchor point on the rectangle. gravity_side: The side of that point on which the popup lies. Both are -1, 0 or
-- 1.
--: PopupAxis = { anchor_rect_start = Number, anchor_rect_size = Number, anchor_side = Number, gravity_side = Number, offset_px = Number, popup_size = Number, min_position = Number, max_position = Number }

local M = {}

local function side_from_name(name, negative_name, positive_name)
	--: is(name, String); is(negative_name, String); is(positive_name, String)
	--: returns(Number)
	return name:find(negative_name, 1, true) and -1 or name:find(positive_name, 1, true) and 1 or 0
end

local function compute_start(axis, anchor_side, gravity_side, offset_px)
	--: is(axis, PopupAxis)
	--: is(anchor_side, Number); is(gravity_side, Number); is(offset_px, Number)
	--: returns(Number)
	return axis.anchor_rect_start + axis.anchor_rect_size * (anchor_side + 1) / 2 + axis.popup_size * (gravity_side - 1) / 2 + offset_px
end

local function fit_axis(axis, allowed_adjustments)
	--: is(axis, PopupAxis)
	--: is(allowed_adjustments, Map(String, Boolean))
	--: returns(Number, Number)
	local min_position, max_position, size = axis.min_position, axis.max_position, axis.popup_size
	local function fits(start)
		--: is(start, Number)
		--: returns(Boolean)
		return start >= min_position and start + size <= max_position
	end
	local start = compute_start(axis, axis.anchor_side, axis.gravity_side, axis.offset_px)
	if allowed_adjustments.flip and not fits(start) then
		local flipped_start = compute_start(axis, -axis.anchor_side, -axis.gravity_side, -axis.offset_px)
		if fits(flipped_start) then start = flipped_start end
	end
	-- If the popup is larger than the available space, its start stays visible.
	if allowed_adjustments.slide then start = math.max(min_position, math.min(start, max_position - size)) end
	if allowed_adjustments.resize and not fits(start) then
		local finish = math.min(start + size, max_position)
		start = math.max(start, min_position)
		size = math.max(1, finish - start)
	end
	return math.floor(start + 0.5), math.floor(size + 0.5)
end

-- Returns the x, y, width and height of the popup without its margin. All values, including those of the placement, are in screen pixels.
-- anchor_rect: Used instead of placement.anchor_rect.
function M.compute_popup_rect(placement, anchor_rect, available_rect)
	--: is(placement, PopupPlacement)
	--: is(anchor_rect, DeviceRect); is(available_rect, DeviceRect)
	--: returns(Number, Number, Number, Number)
	local horizontal_adjustments, vertical_adjustments = {}, {}
	--: is(horizontal_adjustments, Map(String, Boolean)); is(vertical_adjustments, Map(String, Boolean))
	for _, name in ipairs(placement.constraint_adjustments or {}) do
		local adjustment, axis = name:match("^(%a+)_([xy])$")
		if adjustment then (axis == "x" and horizontal_adjustments or vertical_adjustments)[adjustment] = true end
	end
	local x, width = fit_axis({ anchor_rect_start = anchor_rect.x, anchor_rect_size = anchor_rect.width, anchor_side = side_from_name(placement.anchor, "left", "right"), gravity_side = side_from_name(placement.gravity, "left", "right"), offset_px = placement.offset_x or 0, popup_size = placement.device_width,
		min_position = available_rect.x, max_position = available_rect.x + available_rect.width }, horizontal_adjustments)
	local y, height = fit_axis({ anchor_rect_start = anchor_rect.y, anchor_rect_size = anchor_rect.height, anchor_side = side_from_name(placement.anchor, "top", "bottom"), gravity_side = side_from_name(placement.gravity, "top", "bottom"), offset_px = placement.offset_y or 0, popup_size = placement.device_height,
		min_position = available_rect.y, max_position = available_rect.y + available_rect.height }, vertical_adjustments)
	return x, y, width, height
end

return M
