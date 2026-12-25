-- Where a view stands. Get one from ui.kept. The view keeps it up to date; views that share one go along when somebody
-- scrolls in one of them, and otherwise each looks after itself.
local changes = require("things.changes")

local M = {}

-- The item key has its start at offset from the view's. index: where it was last. x: the same from side to side, from the side where the
-- person begins to read, in a view that can be scrolled that way.
--: At = { key = Optional(String), index = Number, offset = Number, x = Optional(Number) }

local Place = {}
Place.__index = Place

-- changes: "" is written when somebody has scrolled.
function M.new(at)
	--: is(at, Optional(At))
	return setmetatable({ key = at and at.key, index = at and at.index or 1, offset = at and at.offset or 0, x = at and at.x,
		changes = changes.new() }, Place)
end

function Place:set(at)
	--: is(at, At)
	self.key, self.index, self.offset, self.x = at.key, at.index, at.offset, at.x
end

function Place:out()
	local at = { key = self.key, index = self.index, offset = self.offset, x = self.x }
	--: is(at, At)
	return at
end

function Place:at_start() return self.index <= 1 and self.offset >= 0 and (self.x or 0) >= 0 end

M.Place = Place

return M
