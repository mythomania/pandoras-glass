-- A layout that places children below each other with the full available width. Words that are too long for it are broken.
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local max = math.max

-- should_align_to_start: leave the remaining height empty at the end instead of distributing it among the children.
--: ColumnStyle = { discriminator = "down", gap_rem = Optional(Number), should_align_to_start = Optional(Boolean) }

function M.create_layout(style)
	--: is(style, ColumnStyle)
	--: returns(layout_interface.Layout)
	local gap = style.gap_rem or 0
	local arrangement = {
		compute_intrinsic_widths = function(kids)
			--: is(kids, layout_interface.LayoutChildren)
			local least, most = 0, 0
			for i = 1, kids.count do
				local a, b = kids.get_intrinsic_widths(i)
				least, most = max(least, kids.get_min_and_empty_width(i) or a), max(most, b)
			end
			return least, most
		end,
		place_children = function(room, kids)
			--: is(room, layout_interface.AvailableSize)
			--: is(kids, layout_interface.LayoutChildren)
			local w, height, heights = room.width, max(0, kids.count - 1) * gap, {}
			--: is(heights, List(Number))
			for i = 1, kids.count do
				local h = kids.measure_height(i, w)
				heights[i], height = h, height + h
			end
			local left = max(0, (room.height or 0) - height)
			local more, y = style.should_align_to_start and 0 or left / max(1, kids.count), 0
			for i = 1, kids.count do
				local h = (heights[i] or 0) + more
				kids.place_child(i, 0, y, w, more > 0 and h or nil)
				y = y + h + gap
			end
			return height + left
		end,
		create_css_declarations = function()
			local css = { "display: grid", "grid-template-columns: 100%" }
			--: is(css, List(String))
			if style.should_align_to_start then css[#css + 1] = "align-content: start" end
			if gap > 0 then css[#css + 1] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(arrangement, layout_interface.Layout)
	return arrangement
end

return M
