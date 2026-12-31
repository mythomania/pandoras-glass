-- The state of a scroll bar. Create one outside of the parts, and pass it to the view as `bar` and
-- to ui.behaviors' scroll_bar. It doesn't define the appearance.
--
--   bar.new() -> bar
--   bar:shows() -> from, to: the visible part of the whole, from 0 to 1. A view measures it by height: of its items that have been in view as they are, of the
--     others as an estimate (ui.item_height_estimates), so it can change a little as more of them come into view.
--   bar:go(from): scrolls the view to this position
--   bar.thumb(from, to, length, least) -> start, size of the thumb on a track of this length; size is at least least
local changes = require("object_store.change_tracking")

local M = {}

local max, min = math.max, math.min

local Bar = {}
Bar.__index = Bar

-- view: the path of the view that last updated it. wanted: the position that the view should scroll to. held: the
-- position in the thumb where the pointer holds it.
-- changes: "" when the visible part changes, "wanted" for the view.
function M.new()
	local bar = setmetatable({ from = 0, to = 1, view = nil, requested_scroll_position = nil, held = nil, changes = changes.create_change_log() }, Bar)
	--: is(bar.held, Optional(Number))
	return bar
end

function Bar:shows()
	self.changes:record_read("")
	return self.from, self.to
end

function Bar:scroll_to(from)
	--: is(from, Number)
	--: returns()
	self.requested_scroll_position = max(0, min(from, 1))
	self.changes:record_change("wanted")
end

-- Called by the view.
function Bar:set(view, from, to)
	--: is(view, String)
	--: is(from, Number)
	--: is(to, Number)
	--: returns()
	self.view = view
	if from == self.from and to == self.to then return end
	self.from, self.to = from, to
	self.changes:record_change("")
end

function M.compute_thumb_extent(from, to, length, least)
	--: is(from, Number)
	--: is(to, Number)
	--: is(length, Number)
	--: is(least, Number)
	--: returns(Number, Number)
	local seen = to - from
	if seen >= 1 then return 0, length end
	local size = min(length, max(least, seen * length))
	return from / (1 - seen) * (length - size), size
end

M.Bar = Bar

return M
