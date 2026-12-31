-- The state of a scroll bar. Create one outside of the parts, and pass it to the view as `bar` and
-- to ui.behaviors' scroll_bar. It doesn't define the appearance.
--
--   bar.new() -> bar
--   bar:shows() -> from, to: the visible part of the whole, from 0 to 1. A view measures it by height: of its items that have been in view as they are, of the
--     others as an estimate (ui.item_height_estimates), so it can change a little as more of them come into view.
--   bar:go(from): scrolls the view to this position
--   bar.thumb(from, to, length, least) -> start, size of the thumb on a track of this length; size is at least least
local change_tracking = require("object_store.change_tracking")

local M = {}

local max, min = math.max, math.min

local ScrollBarState = {}
ScrollBarState.__index = ScrollBarState

-- view: the path of the view that last updated it. wanted: the position that the view should scroll to. held: the
-- position in the thumb where the pointer holds it.
-- changes: "" when the visible part changes, "wanted" for the view.
function M.new()
	local bar = setmetatable({ visible_start = 0, visible_end = 1, view_path = nil, requested_visible_start = nil, grab_offset_px = nil, changes = change_tracking.new() }, ScrollBarState)
	--: is(bar.grab_offset_px, Optional(Number))
	return bar
end

function ScrollBarState:get_visible_range()
	self.changes:read("")
	return self.visible_start, self.visible_end
end

function ScrollBarState:scroll_to_fraction(visible_start)
	--: is(visible_start, Number)
	--: returns()
	self.requested_visible_start = max(0, min(visible_start, 1))
	self.changes:record_change("wanted")
end

-- Called by the view.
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

M.Bar = ScrollBarState

return M
