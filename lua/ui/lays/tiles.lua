-- Side by side in as many equal columns of at least a width as fit, line by line; all on a line are as high as the highest.
-- In a table, ui.arrange's grid does the same with the lines that are seen.
local types = require("ui.lays.types")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Tiles = { kind = "tiles", gap = Optional(Number), least = Number }

return function(o)
	--: is(o, Tiles)
	local gap, least = o.gap or 0, o.least
	local arrangement = {
		widths = function(kids, limits)
			--: is(kids, types.Kids)
			--: is(limits, types.Limits)
			-- How many columns there are goes by how wide all of it can be, or else has to be; without either, it is one.
			-- Only in the first case do pages know what the 100% in it are, and then only for how wide it would like to be;
			-- else a column is as wide as what is in it. That is Chromium; browsers differ here.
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
			local high, y = max(0, count - 1) * gap, 0
			for line = 1, count do high = high + (lines[line] or 0) end
			local more = max(0, (room.h or 0) - high) / max(1, count)
			for line = 1, count do
				local h = (lines[line] or 0) + more
				for column = 1, min(n, kids.count - (line - 1) * n) do
					kids.put((line - 1) * n + column, (column - 1) * (w + gap), y, w, h)
				end
				y = y + h + gap
			end
			return high + more * count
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
