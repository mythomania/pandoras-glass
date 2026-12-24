-- Where a view stands. Get one from ui.kept. The view keeps it up to date; views that share one go along when somebody
-- scrolls in one of them, and otherwise each looks after itself.
local changes = require("things.changes")

local M = {}

-- The item key has its start at offset from the view's. index: where it was last.
--: At = { key = Optional(String), index = Number, offset = Number }

local Place = {}
Place.__index = Place

-- changes: "" is written when somebody has scrolled.
function M.new(at)
	--: is(at, Optional(At))
	return setmetatable({ key = at and at.key, index = at and at.index or 1, offset = at and at.offset or 0,
		changes = changes.new() }, Place)
end

function Place:set(at)
	--: is(at, At)
	self.key, self.index, self.offset = at.key, at.index, at.offset
end

function Place:out()
	local at = { key = self.key, index = self.index, offset = self.offset }
	--: is(at, At)
	return at
end

function Place:at_start() return self.index <= 1 and self.offset >= 0 end

M.Place = Place

return M
