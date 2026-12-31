-- The state of a scroll bar. Create it outside of the parts of a UI, and pass it to the view that it scrolls and to the control from
-- ui.behaviors.
local change_tracking = require("object_store.change_tracking")

local M = {}

local max, min = math.max, math.min

local ScrollBarState = {}
ScrollBarState.__index = ScrollBarState

-- All positions are fractions of the content's length, from 0 to 1.
-- view_path: the view that last updated the state. requested_visible_start: the position that this view has to scroll to.
-- grab_offset_px: the distance from the start of the thumb to the pointer that drags it.
-- changes: records "" when the visible range changes, and "wanted" when a position is requested.
function M.new()
	--: returns(ScrollBarState)
	local scroll_bar_state = setmetatable({ visible_start = 0, visible_end = 1, view_path = nil, requested_visible_start = nil, grab_offset_px = nil, changes = change_tracking.create_change_log() }, ScrollBarState)
	--: is(scroll_bar_state.grab_offset_px, Optional(Number))
	return scroll_bar_state
end

-- Returns the start and the end of the visible range. Items that haven't been visible yet count with an estimated height, so the range can
-- change slightly while the user scrolls.
function ScrollBarState:get_visible_range()
	--: returns(Number, Number)
	self.changes:record_read("")
	return self.visible_start, self.visible_end
end

-- Requests that the view starts at this position.
function ScrollBarState:scroll_to_fraction(visible_start)
	--: is(visible_start, Number)
	--: returns()
	self.requested_visible_start = max(0, min(visible_start, 1))
	self.changes:record_change("wanted")
end

-- Reports what is visible. Only the view calls this.
function ScrollBarState:set_visible_range(view_path, visible_start, visible_end)
	--: is(view_path, String)
	--: is(visible_start, Number)
	--: is(visible_end, Number)
	--: returns()
	self.view_path = view_path
	if visible_start == self.visible_start and visible_end == self.visible_end then return end
	self.visible_start, self.visible_end = visible_start, visible_end
	self.changes:record_change("")
end

-- Returns the start and the length of the thumb on a track of this length.
function M.compute_thumb_extent(visible_start, visible_end, track_length_px, min_thumb_length_px)
	--: is(visible_start, Number)
	--: is(visible_end, Number)
	--: is(track_length_px, Number)
	--: is(min_thumb_length_px, Number)
	--: returns(Number, Number)
	local visible_fraction = visible_end - visible_start
	if visible_fraction >= 1 then return 0, track_length_px end
	local thumb_length_px = min(track_length_px, max(min_thumb_length_px, visible_fraction * track_length_px))
	return visible_start / (1 - visible_fraction) * (track_length_px - thumb_length_px), thumb_length_px
end

M.ScrollBarState = ScrollBarState

return M
