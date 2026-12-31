-- The scroll position of a view. Get one from ui.persistent_state. The view keeps it up to date. Views that share a Place scroll
-- together; otherwise they are independent.
local change_tracking = require("object_store.change_tracking")

local M = {}

-- The item with this key starts at offset from the start of the view. index: its last known index. x: the horizontal scroll position, from
-- the side where reading starts, for views that scroll horizontally.
--: ScrollAnchor = { item_key = Optional(String), item_index = Number, item_offset_px = Number, horizontal_offset_px = Optional(Number) }

local ScrollPosition = {}
ScrollPosition.__index = ScrollPosition

-- changes: "" is written after scrolling.
function M.new(anchor)
	--: is(anchor, Optional(ScrollAnchor))
	--: returns(ScrollPosition)
	return setmetatable({ item_key = anchor and anchor.item_key, item_index = anchor and anchor.item_index or 1, item_offset_px = anchor and anchor.item_offset_px or 0, horizontal_offset_px = anchor and anchor.horizontal_offset_px,
		changes = change_tracking.new() }, ScrollPosition)
end

function ScrollPosition:set_scroll_anchor(anchor)
	--: is(anchor, ScrollAnchor)
	--: returns()
	self.item_key, self.item_index, self.item_offset_px, self.horizontal_offset_px = anchor.item_key, anchor.item_index, anchor.item_offset_px, anchor.horizontal_offset_px
end

function ScrollPosition:get_scroll_anchor()
	local anchor = { item_key = self.item_key, item_index = self.item_index, item_offset_px = self.item_offset_px, horizontal_offset_px = self.horizontal_offset_px }
	--: is(anchor, ScrollAnchor)
	return anchor
end

function ScrollPosition:is_at_start() return self.item_index <= 1 and self.item_offset_px >= 0 and (self.horizontal_offset_px or 0) >= 0 end

M.Place = ScrollPosition

return M
