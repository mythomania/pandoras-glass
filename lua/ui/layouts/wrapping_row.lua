-- Side by side, vertically centered, each at its preferred width but at most the available width. Wraps to another line if
-- they don't fit.
local types = require("ui.layouts.layout_interface")

local max, min = math.max, math.min

--: Across = { discriminator = "across", gap_rem = Optional(Number) }
-- The children on one line: from first to last.
--: Line = { first = Number, last = Number, high = Number }

return function(o)
	--: is(o, Across)
	local gap = o.gap_rem or 0
	local arrangement = {
		widths = function(kids)
			--: is(kids, types.Kids)
			local least, most = 0, max(0, kids.count - 1) * gap
			for i = 1, kids.count do
				local a, b = kids.widths(i)
				least, most = max(least, a), most + b
			end
			return least, most
		end,
		place = function(room, kids)
			--: is(room, types.Room)
			--: is(kids, types.Kids)
			local lines, xs, ws, hs, x, line = {}, {}, {}, {}, 0, nil
			--: is(lines, List(Line))
			--: is(line, Optional(Line))
			--: is(xs, List(Number))
			--: is(ws, List(Number))
			--: is(hs, List(Number))
			for i = 1, kids.count do
				local a, b = kids.widths(i)
				local w = max(kids.least(i) or a, min(b, room.w))
				local h = kids.height(i, w)
				if not line or x + w > room.w + 1e-4 then
					if line then lines[#lines + 1] = line end
					line, x = { first = i, last = i, high = 0 }, 0
				end
				line.last, line.high = i, max(line.high, h)
				xs[i], ws[i], hs[i], x = x, w, h, x + w + gap
			end
			if line then lines[#lines + 1] = line end
			local height = max(0, #lines - 1) * gap
			for _, line in ipairs(lines) do height = height + line.high end
			local more, y = max(0, (room.h or 0) - height) / max(1, #lines), 0
			for _, line in ipairs(lines) do
				local h = line.high + more
				for i = line.first, line.last do kids.put(i, xs[i] or 0, y + (h - (hs[i] or 0)) / 2, ws[i] or 0, nil) end
				y = y + h + gap
			end
			return height + more * #lines
		end,
		css = function()
			local css = { "display: flex", "flex-wrap: wrap", "align-items: center" }
			--: is(css, List(String))
			if gap > 0 then css[4] = "gap: " .. types.rem(gap) end
			return css
		end,
	}
	--: is(arrangement, types.Arrangement)
	return arrangement
end
