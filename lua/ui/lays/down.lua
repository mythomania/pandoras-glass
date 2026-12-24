-- One below the other, each as wide as there is room. None is wider: a word that is too long is broken.
local types = require("ui.lays.types")

local max = math.max

--: Down = { kind = "down", gap = Optional(Number) }

return function(o)
	--: is(o, Down)
	local gap = o.gap or 0
	local arrangement = {
		widths = function(kids)
			--: is(kids, types.Kids)
			local least, most = 0, 0
			for i = 1, kids.count do
				local a, b = kids.widths(i)
				least, most = max(least, kids.least(i) or a), max(most, b)
			end
			return least, most
		end,
		place = function(room, kids)
			--: is(room, types.Room)
			--: is(kids, types.Kids)
			local w, high, heights = room.w, max(0, kids.count - 1) * gap, {}
			--: is(heights, List(Number))
			for i = 1, kids.count do
				local h = kids.height(i, w)
				heights[i], high = h, high + h
			end
			local more, y = max(0, (room.h or 0) - high) / max(1, kids.count), 0
			for i = 1, kids.count do
				local h = (heights[i] or 0) + more
				kids.put(i, 0, y, w, more > 0 and h or nil)
				y = y + h + gap
			end
			return high + more * kids.count
		end,
		css = function()
			local css = { "display: grid", "grid-template-columns: 100%" }
			--: is(css, List(String))
			if gap > 0 then css[3] = "gap: " .. types.rem(gap) end
			return css
		end,
	}
	--: is(arrangement, types.Arrangement)
	return arrangement
end
