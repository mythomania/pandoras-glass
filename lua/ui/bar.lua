-- What a scroll bar shows of a view, and where it takes it. Make one outside the parts, give it to the view as `bar`, and
-- to ui.behaviors' scroll_bar. It has no looks.
--
--   bar.new() -> bar
--   bar:shows() -> from, to: the part of the whole that is seen, 0 to 1. It is counted in items, of which only those seen
--     have a height: with items of very different heights, to - from changes on the way.
--   bar:go(from): has the view begin there
--   bar.thumb(from, to, length, least) -> start, size of the thumb on a track of that length; size is at least least
local changes = require("things.changes")

local M = {}

local max, min = math.max, math.min

local Bar = {}
Bar.__index = Bar

-- view: the path of the view that filled it last. wanted: where the view has yet to go. held: where on the thumb
-- the pointer holds it.
-- changes: "" when it shows something else, "wanted" for the view.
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

-- For the view.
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
