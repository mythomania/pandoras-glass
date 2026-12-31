local M = {}
local max, min, floor = math.max, math.min, math.floor

-- Returns by how many items a key moves in a list or grid, or nil if it doesn't move. key: as in control.Key. active_index: 0 if no item is
-- active.
-- Up and Down stay in their column, as in the grids of GTK.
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
	local item_delta = key == "down" and 1 or key == "up" and -1 or key == "page_down" and rows or key == "page_up" and -rows or nil
	if not item_delta then return nil end
	if active_index == 0 then return 1 end
	return max(-floor((active_index - 1) / column_count), min(item_delta, floor((item_count - active_index) / column_count))) * column_count
end

return M
