-- How many items further a key goes in a list, or in tiles.
--
--   steps(key, n, rtl, seen, index, count) -> number, or nil if it goes nowhere there. key: as in ui.elements' Key.
--     n: how many are side by side. seen: how many are in sight. index: of the active one, 0 for none. count: of all
local max, min, floor = math.max, math.min, math.floor

-- Up and down stay in their column, as in GTK's grids.
return function(key, n, rtl, seen, index, count)
	--: is(key, String)
	--: is(n, Number)
	--: is(rtl, Boolean)
	--: is(seen, Number)
	--: is(index, Number)
	--: is(count, Number)
	if n > 1 and key == "right" then return rtl and -1 or 1 elseif n > 1 and key == "left" then return rtl and 1 or -1 end
	local rows = max(1, floor(seen / n) - 1)
	local by = key == "down" and 1 or key == "up" and -1 or key == "page_down" and rows or key == "page_up" and -rows or nil
	if not by then return nil end
	if index == 0 then return 1 end
	return max(-floor((index - 1) / n), min(by, floor((count - index) / n))) * n
end
