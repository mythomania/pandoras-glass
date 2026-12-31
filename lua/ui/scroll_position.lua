-- The scroll position of a view, which the view keeps up to date. Views that share a ScrollPosition scroll together.
local change_tracking = require("object_store.change_tracking")

local M = {}

-- The item that a view starts with. Unlike a distance from the first item, it stays valid when the items before it change.
-- item_index: the last known index of the item. item_offset_px: where the item starts, relative to the start of the view.
-- horizontal_offset_px: where the content starts, relative to the side where reading starts; nil if the view doesn't scroll sideways.
--: ScrollAnchor = { item_key = Optional(String), item_index = Number, item_offset_px = Number, horizontal_offset_px = Optional(Number) }

local ScrollPosition = {}
ScrollPosition.__index = ScrollPosition

-- Without an anchor, the position is the start of the first item. changes: records "" after scrolling.
function M.new(anchor)
	--: is(anchor, Optional(ScrollAnchor))
	--: returns(ScrollPosition)
	return setmetatable({ item_key = anchor and anchor.item_key, item_index = anchor and anchor.item_index or 1, item_offset_px = anchor and anchor.item_offset_px or 0, horizontal_offset_px = anchor and anchor.horizontal_offset_px,
		changes = change_tracking.create_change_log() }, ScrollPosition)
end

function ScrollPosition:set_scroll_anchor(anchor)
	--: is(anchor, ScrollAnchor)
	--: returns()
	self.item_key, self.item_index, self.item_offset_px, self.horizontal_offset_px = anchor.item_key, anchor.item_index, anchor.item_offset_px, anchor.horizontal_offset_px
end

function ScrollPosition:get_scroll_anchor()
	--: returns(ScrollAnchor)
	local anchor = { item_key = self.item_key, item_index = self.item_index, item_offset_px = self.item_offset_px, horizontal_offset_px = self.horizontal_offset_px }
	--: is(anchor, ScrollAnchor)
	return anchor
end

function ScrollPosition:is_at_start()
	--: returns(Boolean)
	return self.item_index <= 1 and self.item_offset_px >= 0 and (self.horizontal_offset_px or 0) >= 0
end

M.ScrollPosition = ScrollPosition

return M
