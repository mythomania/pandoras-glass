-- Below each other, each with the full available width. Words that are too long for it are broken.
local types = require("ui.layouts.layout_interface")

local max = math.max

-- to_start: height that is left over stays empty at the end, instead of being shared among the children.
--: Down = { discriminator = "down", gap_rem = Optional(Number), to_start = Optional(Boolean) }

return function(o)
	--: is(o, Down)
	local gap = o.gap_rem or 0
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
			local w, height, heights = room.w, max(0, kids.count - 1) * gap, {}
			--: is(heights, List(Number))
			for i = 1, kids.count do
				local h = kids.height(i, w)
				heights[i], height = h, height + h
			end
			local left = max(0, (room.h or 0) - height)
			local more, y = o.to_start and 0 or left / max(1, kids.count), 0
			for i = 1, kids.count do
				local h = (heights[i] or 0) + more
				kids.put(i, 0, y, w, more > 0 and h or nil)
				y = y + h + gap
			end
			return height + left
		end,
		css = function()
			local css = { "display: grid", "grid-template-columns: 100%" }
			--: is(css, List(String))
			if o.to_start then css[#css + 1] = "align-content: start" end
			if gap > 0 then css[#css + 1] = "gap: " .. types.rem(gap) end
			return css
		end,
	}
	--: is(arrangement, types.Arrangement)
	return arrangement
end
