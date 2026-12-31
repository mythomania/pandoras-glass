-- A layout that places children beside each other, vertically centered, with their preferred width but at most the available width.
-- Children that don't fit start a new line.
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local max, min = math.max, math.min

--: WrappingRowStyle = { discriminator = "across", gap_rem = Optional(Number) }
-- The children on one line.
--: RowLine = { first_index = Number, last_index = Number, height = Number }

function M.create_layout(style)
	--: is(style, WrappingRowStyle)
	--: returns(layout_interface.Layout)
	local gap = style.gap_rem or 0
	local layout = {
		compute_intrinsic_widths = function(children)
			--: is(children, layout_interface.LayoutChildren)
			local min_width, preferred_width = 0, max(0, children.count - 1) * gap
			for i = 1, children.count do
				local child_min_width, child_preferred_width = children.get_intrinsic_widths(i)
				min_width, preferred_width = max(min_width, child_min_width), preferred_width + child_preferred_width
			end
			return min_width, preferred_width
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local rows, child_xs, child_widths, child_heights, x, row = {}, {}, {}, {}, 0, nil
			--: is(rows, List(RowLine))
			--: is(row, Optional(RowLine))
			--: is(child_xs, List(Number))
			--: is(child_widths, List(Number))
			--: is(child_heights, List(Number))
			for i = 1, children.count do
				local child_min_width, child_preferred_width = children.get_intrinsic_widths(i)
				local width = max(children.get_min_and_empty_width(i) or child_min_width, min(child_preferred_width, available_size.width))
				local height = children.measure_height(i, width)
				if not row or x + width > available_size.width + 1e-4 then
					if row then rows[#rows + 1] = row end
					row, x = { first_index = i, last_index = i, height = 0 }, 0
				end
				row.last_index, row.height = i, max(row.height, height)
				child_xs[i], child_widths[i], child_heights[i], x = x, width, height, x + width + gap
			end
			if row then rows[#rows + 1] = row end
			local height = max(0, #rows - 1) * gap
			for _, line in ipairs(rows) do height = height + line.height end
			local extra_row_height, y = max(0, (available_size.height or 0) - height) / max(1, #rows), 0
			for _, line in ipairs(rows) do
				local row_height = line.height + extra_row_height
				for i = line.first_index, line.last_index do children.place_child(i, child_xs[i] or 0, y + (row_height - (child_heights[i] or 0)) / 2, child_widths[i] or 0, nil) end
				y = y + row_height + gap
			end
			return height + extra_row_height * #rows
		end,
		create_css_declarations = function()
			local css = { "display: flex", "flex-wrap: wrap", "align-items: center" }
			--: is(css, List(String))
			if gap > 0 then css[4] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(layout, layout_interface.Layout)
	return layout
end

return M
