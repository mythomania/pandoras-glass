-- The scroll position of a view. Get one from ui.persistent_state. The view keeps it up to date. Views that share a Place scroll
-- together; otherwise they are independent.
local changes = require("object_store.change_tracking")

local M = {}

-- The item with this key starts at offset from the start of the view. index: its last known index. x: the horizontal scroll position, from
-- the side where reading starts, for views that scroll horizontally.
--: ScrollAnchor = { key = Optional(String), index = Number, offset = Number, x = Optional(Number) }

local Place = {}
Place.__index = Place

-- changes: "" is written after scrolling.
function M.new(at)
	--: is(at, Optional(ScrollAnchor))
	--: returns(Place)
	return setmetatable({ key = at and at.key, index = at and at.index or 1, offset = at and at.offset or 0, x = at and at.x,
		changes = changes.create_change_log() }, Place)
end

function Place:set(at)
	--: is(at, ScrollAnchor)
	--: returns()
	self.key, self.index, self.offset, self.x = at.key, at.index, at.offset, at.x
end

function Place:get_scroll_anchor()
	local at = { key = self.key, index = self.index, offset = self.offset, x = self.x }
	--: is(at, ScrollAnchor)
	return at
end

function Place:at_start() return self.index <= 1 and self.offset >= 0 and (self.x or 0) >= 0 end

M.Place = Place

return M
