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
		compute_intrinsic_widths = function(children)
			--: is(children, layout_interface.LayoutChildren)
			local least, most = 0, 0
			for i = 1, children.count do
				local a, b = children.get_intrinsic_widths(i)
				least, most = max(least, children.get_min_and_empty_width(i) or a), max(most, b)
			end
			return least, most
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local width, height, heights = available_size.width, max(0, children.count - 1) * gap, {}
			--: is(heights, List(Number))
			for i = 1, children.count do
				local h = children.measure_height(i, width)
				heights[i], height = h, height + h
			end
			local left = max(0, (available_size.height or 0) - height)
			local more, y = style.should_align_to_start and 0 or left / max(1, children.count), 0
			for i = 1, children.count do
				local h = (heights[i] or 0) + more
				children.place_child(i, 0, y, width, more > 0 and h or nil)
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
