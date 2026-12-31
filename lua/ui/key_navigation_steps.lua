-- How many items a key moves by in a list or in tiles.
--
--   steps(key, n, rtl, seen, index, count) -> number, or nil if the key doesn't move there. key: as in ui.elements' Key.
--     n: the number of columns. seen: the number of visible items. index: of the active item, 0 for none. count: of all items
local M = {}
local max, min, floor = math.max, math.min, math.floor

-- Up and down stay in their column, as in GTK's grids.
function M.find_item_delta(key, column_count, is_right_to_left, visible_item_count, active_index, item_count)
	--: is(key, String)
	--: is(column_count, Number)
	--: is(is_right_to_left, Boolean)
	--: is(visible_item_count, Number)
	--: is(active_index, Number)
	--: is(item_count, Number)
	--: returns(Optional(Number))
	if column_count > 1 and key == "right" then return is_right_to_left and -1 or 1 elseif column_count > 1 and key == "left" then return is_right_to_left and 1 or -1 end
	local rows = max(1, floor(visible_item_count / column_count) - 1)
	local by = key == "down" and 1 or key == "up" and -1 or key == "page_down" and rows or key == "page_up" and -rows or nil
	if not by then return nil end
	if active_index == 0 then return 1 end
	return max(-floor((active_index - 1) / column_count), min(by, floor((item_count - active_index) / column_count))) * column_count
end

return M
