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
	local arrangement = {
		compute_intrinsic_widths = function(children)
			--: is(children, layout_interface.LayoutChildren)
			local least, most = 0, max(0, children.count - 1) * gap
			for i = 1, children.count do
				local a, b = children.get_intrinsic_widths(i)
				least, most = max(least, a), most + b
			end
			return least, most
		end,
		place_children = function(available_size, children)
			--: is(available_size, layout_interface.AvailableSize)
			--: is(children, layout_interface.LayoutChildren)
			local lines, xs, ws, hs, x, line = {}, {}, {}, {}, 0, nil
			--: is(lines, List(RowLine))
			--: is(line, Optional(RowLine))
			--: is(xs, List(Number))
			--: is(ws, List(Number))
			--: is(hs, List(Number))
			for i = 1, children.count do
				local a, b = children.get_intrinsic_widths(i)
				local width = max(children.get_min_and_empty_width(i) or a, min(b, available_size.width))
				local height = children.measure_height(i, width)
				if not line or x + width > available_size.width + 1e-4 then
					if line then lines[#lines + 1] = line end
					line, x = { first_index = i, last_index = i, height = 0 }, 0
				end
				line.last_index, line.height = i, max(line.height, height)
				xs[i], ws[i], hs[i], x = x, width, height, x + width + gap
			end
			if line then lines[#lines + 1] = line end
			local height = max(0, #lines - 1) * gap
			for _, line in ipairs(lines) do height = height + line.height end
			local more, y = max(0, (available_size.height or 0) - height) / max(1, #lines), 0
			for _, line in ipairs(lines) do
				local h = line.height + more
				for i = line.first_index, line.last_index do children.place_child(i, xs[i] or 0, y + (h - (hs[i] or 0)) / 2, ws[i] or 0, nil) end
				y = y + h + gap
			end
			return height + more * #lines
		end,
		create_css_declarations = function()
			local css = { "display: flex", "flex-wrap: wrap", "align-items: center" }
			--: is(css, List(String))
			if gap > 0 then css[4] = "gap: " .. layout_interface.format_rem(gap) end
			return css
		end,
	}
	--: is(arrangement, layout_interface.Layout)
	return arrangement
end

return M
