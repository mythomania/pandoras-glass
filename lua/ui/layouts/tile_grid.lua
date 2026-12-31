-- A layout with as many columns of the same width as fit, row by row. All children in a row are as high as the highest one. For tables,
-- ui.layout_functions.create_scrolling_grid_layout() does the same with only the visible rows.
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: TileGridStyle = { discriminator = "tiles", gap_rem = Optional(Number), min_column_width_rem = Number }

function M.create_layout(style)
	--: is(style, TileGridStyle)
	--: returns(layout_interface.Layout)
	local gap, min_column_width_rem = style.gap_rem or 0, style.min_column_width_rem
	local arrangement = {
		compute_intrinsic_widths = function(children, limits)
			--: is(children, layout_interface.LayoutChildren)
			--: is(limits, layout_interface.ContainerWidthLimits)
			-- The number of columns depends on the maximum available width, or otherwise on the minimum. Without either, there is one
			-- column. In pages, the 100% in the widths of the columns can only be resolved in the first case, and only for the preferred
			-- width. Otherwise, a column is as wide as its content. This is the behavior of Chromium. Other browsers differ.
			local n, one, all, wide = 1, limits.max_width and min_column_width_rem or 0, 0, {}
			--: is(wide, Map(Number, Number))
			if limits.max_width then n = max(1, floor((limits.max_width + gap) / (min_column_width_rem + gap) + 1e-6))
			elseif limits.min_width then n = max(1, ceil((limits.min_width + gap) / (min_column_width_rem + gap) - 1e-6)) end
			for i = 1, children.count do
				local a, b = children.get_intrinsic_widths(i)
				local column = (i - 1) % n + 1
				one, wide[column] = max(one, a, b), max(wide[column] or 0, children.get_min_and_empty_width(i) or a)
			end
			for column = 1, n do all = all + (wide[column] or 0) end
			return all + (n - 1) * gap, n * one + (n - 1) * gap
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local n = max(1, floor((available_size.width + gap) / (min_column_width_rem + gap) + 1e-6))
			local width, lines, count = (available_size.width - (n - 1) * gap) / n, {}, math.ceil(children.count / n)
			--: is(lines, Map(Number, Number))
			for i = 1, children.count do
				local line = floor((i - 1) / n) + 1
				lines[line] = max(lines[line] or 0, children.measure_height(i, width))
			end
			local height, y = max(0, count - 1) * gap, 0
			for line = 1, count do height = height + (lines[line] or 0) end
			local more = max(0, (available_size.height or 0) - height) / max(1, count)
			for line = 1, count do
				local h = (lines[line] or 0) + more
				for column = 1, min(n, children.count - (line - 1) * n) do
					children.place_child((line - 1) * n + column, (column - 1) * (width + gap), y, width, h)
				end
				y = y + h + gap
			end
			return height + more * count
		end,
		create_css_declarations = function()
			local css = { "display: grid", ("grid-template-columns: repeat(auto-fill, minmax(min(%s, 100%%), 1fr))"):format(layout_interface.format_rem(min_column_width_rem)) }
			--: is(css, List(String))
			if gap > 0 then css[3] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(arrangement, layout_interface.Layout)
	return arrangement
end

return M
