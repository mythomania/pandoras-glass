-- As many equal columns of at least a given width as fit, row by row. All items in a row are as high as the highest.
-- For tables, ui.layout_functions's grid does the same with only the visible rows.
local types = require("ui.layouts.layout_interface")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Tiles = { discriminator = "tiles", gap_rem = Optional(Number), min_column_width_rem = Number }

return function(o)
	--: is(o, Tiles)
	local gap, least = o.gap_rem or 0, o.min_column_width_rem
	local arrangement = {
		widths = function(kids, limits)
			--: is(kids, types.Kids)
			--: is(limits, types.Limits)
			-- The number of columns depends on the maximum available width, or else on the minimum; without either, it's one.
			-- In pages, the 100% in the columns' widths can only be resolved in the first case, and only for the preferred width;
			-- otherwise a column is as wide as its content. This matches Chromium; browsers differ here.
			local n, one, all, wide = 1, limits.most and least or 0, 0, {}
			--: is(wide, Map(Number, Number))
			if limits.most then n = max(1, floor((limits.most + gap) / (least + gap) + 1e-6))
			elseif limits.least then n = max(1, ceil((limits.least + gap) / (least + gap) - 1e-6)) end
			for i = 1, kids.count do
				local a, b = kids.widths(i)
				local column = (i - 1) % n + 1
				one, wide[column] = max(one, a, b), max(wide[column] or 0, kids.least(i) or a)
			end
			for column = 1, n do all = all + (wide[column] or 0) end
			return all + (n - 1) * gap, n * one + (n - 1) * gap
		end,
		place = function(room, kids)
			--: is(room, types.Room)
			--: is(kids, types.Kids)
			local n = max(1, floor((room.w + gap) / (least + gap) + 1e-6))
			local w, lines, count = (room.w - (n - 1) * gap) / n, {}, math.ceil(kids.count / n)
			--: is(lines, Map(Number, Number))
			for i = 1, kids.count do
				local line = floor((i - 1) / n) + 1
				lines[line] = max(lines[line] or 0, kids.height(i, w))
			end
			local height, y = max(0, count - 1) * gap, 0
			for line = 1, count do height = height + (lines[line] or 0) end
			local more = max(0, (room.h or 0) - height) / max(1, count)
			for line = 1, count do
				local h = (lines[line] or 0) + more
				for column = 1, min(n, kids.count - (line - 1) * n) do
					kids.put((line - 1) * n + column, (column - 1) * (w + gap), y, w, h)
				end
				y = y + h + gap
			end
			return height + more * count
		end,
		css = function()
			local css = { "display: grid", ("grid-template-columns: repeat(auto-fill, minmax(min(%s, 100%%), 1fr))"):format(types.rem(least)) }
			--: is(css, List(String))
			if gap > 0 then css[3] = "gap: " .. types.rem(gap) end
			return css
		end,
	}
	--: is(arrangement, types.Arrangement)
	return arrangement
end
