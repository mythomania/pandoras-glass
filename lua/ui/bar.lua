-- The state of a scroll bar. Create one outside of the parts, and pass it to the view as `bar` and
-- to ui.behaviors' scroll_bar. It doesn't define the appearance.
--
--   bar.new() -> bar
--   bar:shows() -> from, to: the visible part of the whole, from 0 to 1. A view measures it by height: of its items that have been in view as they are, of the
--     others as an estimate (ui.heights), so it can change a little as more of them come into view.
--   bar:go(from): scrolls the view to this position
--   bar.thumb(from, to, length, least) -> start, size of the thumb on a track of this length; size is at least least
local changes = require("things.changes")

local M = {}

local max, min = math.max, math.min

local Bar = {}
Bar.__index = Bar

-- view: the path of the view that last updated it. wanted: the position that the view should scroll to. held: the
-- position in the thumb where the pointer holds it.
-- changes: "" when the visible part changes, "wanted" for the view.
function M.new()
	local bar = setmetatable({ from = 0, to = 1, view = nil, wanted = nil, held = nil, changes = changes.new() }, Bar)
	--: is(bar.held, Optional(Number))
	return bar
end

function Bar:shows()
	self.changes:read("")
	return self.from, self.to
end

function Bar:go(from)
	--: is(from, Number)
	self.wanted = max(0, min(from, 1))
	self.changes:wrote("wanted")
end

-- Called by the view.
function Bar:set(view, from, to)
	--: is(view, String)
	--: is(from, Number)
	--: is(to, Number)
	self.view = view
	if from == self.from and to == self.to then return end
	self.from, self.to = from, to
	self.changes:wrote("")
end

function M.thumb(from, to, length, least)
	--: is(from, Number)
	--: is(to, Number)
	--: is(length, Number)
	--: is(least, Number)
	local seen = to - from
	if seen >= 1 then return 0, length end
	local size = min(length, max(least, seen * length))
	return from / (1 - seen) * (length - size), size
end
--: is_function(M.thumb, { Number, Number, Number, Number }, { Number, Number })

M.Bar = Bar

return M
