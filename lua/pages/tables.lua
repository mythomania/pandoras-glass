-- Lays out tables (CSS Tables 3), like browsers where the specification leaves details open.
local boxes = require("pages.box_tree")
local box_fragments = require("pages.box_fragments")
local properties = require("pages.properties")
local values = require("pages.css_values")

local M = {}

local max, min = math.max, math.min

--: local Style = properties.Style
--: local BorderSide = properties.BorderSide
--: local BoxFragment = box_fragments.BoxFragment
--: local Box = boxes.Box
-- How to lay out the boxes in a table. measure_contents: the min-content and max-content width without border and padding. layout_contents:
-- gets a width, returns a fragment as high as the content. layout_block, measure_block: for captions, with margins, border and padding.
--: CellLayout = { measure_contents = Function({ Box }, { Number, Number }), layout_contents = Function({ Box, Number }, { BoxFragment }), layout_block = Function({ Box, Number }, { BoxFragment }), measure_block = Function({ Box }, { Number, Number }) }
--: is_data_type(CellLayout)
-- measure: the min-content and max-content width of the table's border box. get_used_width, layout: get the available width.
--: TableLayout = { measure = Function({ Box }, { Number, Number }), get_used_width = Function({ Box, Number }, { Number }), layout = Function({ Box, Number }, { BoxFragment }) }
-- row, column: from 1. border_and_padding: percentages count as 0. percentage: of `width`, or 0. is_constrained: `width` is a length
-- ("constrainedness" in CSS Tables 3).
--: GridCell = { cell = boxes.Cell, style = Style, row = Number, column = Number, row_span = Number, column_span = Number, border_and_padding = box_fragments.EdgeWidths, min_content_width = Number, max_content_width = Number, percentage = Number, is_constrained = Boolean }
--: BorderCandidate = { border_side = BorderSide, color = Number, origin_rank = Number }
-- has_starting_cell: a cell starts in this column, or a <col> or <colgroup> defines it. Otherwise only cells that span it reach it, and
-- spacing_before is 0.
--: GridColumn = { has_starting_cell = Boolean, spacing_before = Number, min_content_width = Number, max_content_width = Number, percentage = Number, is_constrained = Boolean, column = Optional(boxes.Column) }
--: GridRow = { row = boxes.Row, row_group = boxes.RowGroup, is_first_in_group = Boolean, is_last_in_group = Boolean }
-- vertical_borders, horizontal_borders: the collapsed borders at the right and at the bottom of each slot, by row * SLOTS_PER_ROW + column,
-- with row or column 0 for the table's left and top edge. Empty in the separated borders model.
--: Grid = { cells = List(GridCell), rows = List(GridRow), columns = List(GridColumn), vertical_borders = Map(Number, BorderCandidate), horizontal_borders = Map(Number, BorderCandidate), border_widths = box_fragments.EdgeWidths, spacing_x = Number, spacing_y = Number, min_content_width = Number, max_content_width = Number }

local SLOTS_PER_ROW = 100000

local BORDER_STYLE_RANKS = { inset = 1, groove = 2, outset = 3, ridge = 4, dotted = 5, dashed = 6, solid = 7, double = 8 }
--: is(BORDER_STYLE_RANKS, Map(String, Number))

-- Resolves the conflict between two collapsing borders (CSS 2.2, 17.6.2.1).
local function choose_border(first, second)
	--: is(first, Optional(BorderCandidate)); is(second, Optional(BorderCandidate))
	--: returns(Optional(BorderCandidate))
	if not first then return second end
	if not second then return first end
	if first.border_side.style == "hidden" then return first elseif second.border_side.style == "hidden" then return second end
	local first_width, second_width = box_fragments.get_used_border_width(first.border_side), box_fragments.get_used_border_width(second.border_side)
	if first_width ~= second_width then return first_width > second_width and first or second end
	local first_rank, second_rank = BORDER_STYLE_RANKS[first.border_side.style] or 0, BORDER_STYLE_RANKS[second.border_side.style] or 0
	if first_rank ~= second_rank then return first_rank > second_rank and first or second end
	return second.origin_rank > first.origin_rank and second or first
end

function M.create(cell_layout)
	--: is(cell_layout, CellLayout)
	--: returns(TableLayout)
	local grids = weak_map()
	--: is(grids, Map(Box, Grid))

	local function get_candidate_width(candidate)
		--: is(candidate, Optional(BorderCandidate))
		--: returns(Number)
		return candidate and box_fragments.get_used_border_width(candidate.border_side) or 0
	end

	local function get_grid(box, table_content)
		--: is(box, Box); is(table_content, boxes.TableContent)
		--: returns(Grid)
		local known_grid = grids[box]
		if known_grid then return known_grid end
		local style = box.style
		local has_collapsed_borders = style.has_collapsed_borders
		local rows, cells, cell_by_slot, column_count = {}, {}, {}, 0
		--: is(rows, List(GridRow)); is(cells, List(GridCell)); is(cell_by_slot, Map(Number, GridCell))
		for _, row_group in ipairs(table_content.row_groups) do
			for index, row in ipairs(row_group.rows) do rows[#rows + 1] = { row = row, row_group = row_group, is_first_in_group = index == 1, is_last_in_group = index == #row_group.rows } end
		end
		-- Assign cells to slots.
		local row_number = 0
		for _, row_group in ipairs(table_content.row_groups) do
			local last_row_of_group = row_number + #row_group.rows
			for _, row in ipairs(row_group.rows) do
				row_number = row_number + 1
				local column = 1
				for _, cell in ipairs(row.cells) do
					while cell_by_slot[row_number * SLOTS_PER_ROW + column] do column = column + 1 end
					local row_span = cell.row_span == 0 and last_row_of_group - row_number + 1 or min(cell.row_span, last_row_of_group - row_number + 1)
					local grid_cell = { cell = cell, style = cell.box.style, row = row_number, column = column, row_span = row_span, column_span = cell.column_span, border_and_padding = box_fragments.get_border_and_padding(cell.box.style, 0), min_content_width = 0, max_content_width = 0, percentage = 0, is_constrained = false }
					--: is(grid_cell, GridCell)
					cells[#cells + 1] = grid_cell
					for row_index = row_number, row_number + row_span - 1 do for column_index = column, column + cell.column_span - 1 do cell_by_slot[row_index * SLOTS_PER_ROW + column_index] = grid_cell end end
					column = column + cell.column_span
					column_count = max(column_count, column - 1)
				end
			end
		end
		local columns = {}
		--: is(columns, List(GridColumn))
		for _, table_column in ipairs(table_content.columns) do
			for _ = 1, table_column.span do
				local width = table_column.style.width
				local grid_column = { has_starting_cell = true, spacing_before = 0, min_content_width = 0, max_content_width = 0, percentage = width and width.percentage > 0 and width.percentage or 0, is_constrained = width ~= nil and width.percentage == 0, column = table_column }
				--: is(grid_column, GridColumn)
				if width and width.percentage == 0 then grid_column.max_content_width = width.px end
				if table_column.style.min_width.px > 0 then grid_column.min_content_width, grid_column.max_content_width = table_column.style.min_width.px, max(grid_column.max_content_width, table_column.style.min_width.px) end
				columns[#columns + 1] = grid_column
			end
		end
		while #columns < column_count do columns[#columns + 1] = { has_starting_cell = false, spacing_before = 0, min_content_width = 0, max_content_width = 0, percentage = 0, is_constrained = false, column = nil } end
		column_count = #columns

		-- Collapse borders.
		local vertical_borders, horizontal_borders = {}, {}
		--: is(vertical_borders, Map(Number, BorderCandidate)); is(horizontal_borders, Map(Number, BorderCandidate))
		local border_widths = box_fragments.get_border_and_padding(style, 0)
		if has_collapsed_borders then
			local function add_candidate(borders, row, column, origin_style, border_side, origin_rank)
				--: is(borders, Map(Number, BorderCandidate)); is(row, Number); is(column, Number); is(origin_style, Style); is(border_side, BorderSide); is(origin_rank, Number)
				--: returns()
				if border_side.style == "none" then return end
				local candidate = { border_side = border_side, color = border_side.color or origin_style.color, origin_rank = origin_rank }
				--: is(candidate, BorderCandidate)
				borders[row * SLOTS_PER_ROW + column] = choose_border(borders[row * SLOTS_PER_ROW + column], candidate)
			end
			-- If borders are otherwise equal, the one further to the top and left wins, so those come first.
			for _, grid_cell in ipairs(cells) do
				local cell_style = grid_cell.style
				for row_index = grid_cell.row, grid_cell.row + grid_cell.row_span - 1 do
					add_candidate(vertical_borders, row_index, grid_cell.column - 1, cell_style, cell_style.border_left, 6)
					add_candidate(vertical_borders, row_index, grid_cell.column + grid_cell.column_span - 1, cell_style, cell_style.border_right, 6)
				end
				for column_index = grid_cell.column, grid_cell.column + grid_cell.column_span - 1 do
					add_candidate(horizontal_borders, grid_cell.row - 1, column_index, cell_style, cell_style.border_top, 6)
					add_candidate(horizontal_borders, grid_cell.row + grid_cell.row_span - 1, column_index, cell_style, cell_style.border_bottom, 6)
				end
			end
			for row_index, grid_row in ipairs(rows) do
				local row_style, group_style = grid_row.row.style, grid_row.row_group.style
				add_candidate(vertical_borders, row_index, 0, row_style, row_style.border_left, 5)
				add_candidate(vertical_borders, row_index, column_count, row_style, row_style.border_right, 5)
				add_candidate(vertical_borders, row_index, 0, group_style, group_style.border_left, 4)
				add_candidate(vertical_borders, row_index, column_count, group_style, group_style.border_right, 4)
				for column_index = 1, column_count do
					local cell_above, cell_below = cell_by_slot[(row_index - 1) * SLOTS_PER_ROW + column_index], cell_by_slot[(row_index + 1) * SLOTS_PER_ROW + column_index]
					local cell = cell_by_slot[row_index * SLOTS_PER_ROW + column_index]
					if not cell or cell ~= cell_above then add_candidate(horizontal_borders, row_index - 1, column_index, row_style, row_style.border_top, 5) end
					if not cell or cell ~= cell_below then add_candidate(horizontal_borders, row_index, column_index, row_style, row_style.border_bottom, 5) end
					if grid_row.is_first_in_group then add_candidate(horizontal_borders, row_index - 1, column_index, group_style, group_style.border_top, 4) end
					if grid_row.is_last_in_group then add_candidate(horizontal_borders, row_index, column_index, group_style, group_style.border_bottom, 4) end
				end
			end
			for column_index, grid_column in ipairs(columns) do
				local table_column = grid_column.column
				if table_column then
					local column_style = table_column.style
					for row_index = 1, #rows do
						if cell_by_slot[row_index * SLOTS_PER_ROW + column_index] ~= cell_by_slot[row_index * SLOTS_PER_ROW + column_index - 1] or column_index == 1 then add_candidate(vertical_borders, row_index, column_index - 1, column_style, column_style.border_left, 3) end
						if cell_by_slot[row_index * SLOTS_PER_ROW + column_index] ~= cell_by_slot[row_index * SLOTS_PER_ROW + column_index + 1] or column_index == column_count then add_candidate(vertical_borders, row_index, column_index, column_style, column_style.border_right, 3) end
					end
					add_candidate(horizontal_borders, 0, column_index, column_style, column_style.border_top, 3)
					add_candidate(horizontal_borders, #rows, column_index, column_style, column_style.border_bottom, 3)
				end
			end
			for row_index = 1, #rows do
				add_candidate(vertical_borders, row_index, 0, style, style.border_left, 1)
				add_candidate(vertical_borders, row_index, column_count, style, style.border_right, 1)
			end
			for column_index = 1, column_count do
				add_candidate(horizontal_borders, 0, column_index, style, style.border_top, 1)
				add_candidate(horizontal_borders, #rows, column_index, style, style.border_bottom, 1)
			end
			border_widths = { top = 0, right = 0, bottom = 0, left = 0 }
			--: is(border_widths, box_fragments.EdgeWidths)
			for row_index = 1, #rows do
				border_widths.left, border_widths.right = max(border_widths.left, get_candidate_width(vertical_borders[row_index * SLOTS_PER_ROW]) / 2), max(border_widths.right, get_candidate_width(vertical_borders[row_index * SLOTS_PER_ROW + column_count]) / 2)
			end
			for column_index = 1, column_count do
				border_widths.top, border_widths.bottom = max(border_widths.top, get_candidate_width(horizontal_borders[column_index]) / 2), max(border_widths.bottom, get_candidate_width(horizontal_borders[#rows * SLOTS_PER_ROW + column_index]) / 2)
			end
			for _, grid_cell in ipairs(cells) do
				local left, right, top, bottom = 0, 0, 0, 0
				for row_index = grid_cell.row, grid_cell.row + grid_cell.row_span - 1 do
					left = max(left, get_candidate_width(vertical_borders[row_index * SLOTS_PER_ROW + grid_cell.column - 1]))
					right = max(right, get_candidate_width(vertical_borders[row_index * SLOTS_PER_ROW + grid_cell.column + grid_cell.column_span - 1]))
				end
				for column_index = grid_cell.column, grid_cell.column + grid_cell.column_span - 1 do
					top = max(top, get_candidate_width(horizontal_borders[(grid_cell.row - 1) * SLOTS_PER_ROW + column_index]))
					bottom = max(bottom, get_candidate_width(horizontal_borders[(grid_cell.row + grid_cell.row_span - 1) * SLOTS_PER_ROW + column_index]))
				end
				local cell_style = grid_cell.style
				grid_cell.border_and_padding = { top = top / 2 + box_fragments.resolve_length(cell_style.padding_top, 0), right = right / 2 + box_fragments.resolve_length(cell_style.padding_right, 0), bottom = bottom / 2 + box_fragments.resolve_length(cell_style.padding_bottom, 0), left = left / 2 + box_fragments.resolve_length(cell_style.padding_left, 0) }
			end
		end

		-- Measure cells and columns.
		local spacing_x = has_collapsed_borders and 0 or style.border_spacing_x
		for _, grid_column in ipairs(columns) do if grid_column.column then grid_column.spacing_before = spacing_x end end
		for _, grid_cell in ipairs(cells) do
			local first_column = columns[grid_cell.column]
			if first_column then first_column.spacing_before, first_column.has_starting_cell = spacing_x, true end
		end
		for _, grid_cell in ipairs(cells) do
			local cell_style, horizontal_edges = grid_cell.style, grid_cell.border_and_padding.left + grid_cell.border_and_padding.right
			local min_content_width, max_content_width = cell_layout.measure_contents(grid_cell.cell.box)
			min_content_width, max_content_width = min_content_width + horizontal_edges, max_content_width + horizontal_edges
			local width = cell_style.width
			if width and width.percentage > 0 then grid_cell.percentage = width.percentage
			elseif width and width.percentage == 0 and width.px > 0 then
				max_content_width, grid_cell.is_constrained = max(min_content_width, cell_style.has_border_box and width.px or width.px + horizontal_edges), true
			end
			local min_width = cell_style.min_width.px > 0 and (cell_style.has_border_box and cell_style.min_width.px or cell_style.min_width.px + horizontal_edges) or 0
			min_content_width, max_content_width = max(min_content_width, min_width), max(max_content_width, min_width)
			local max_width = cell_style.max_width
			if max_width and max_width.percentage == 0 then max_content_width = max(min_content_width, min(max_content_width, cell_style.has_border_box and max_width.px or max_width.px + horizontal_edges)) end
			grid_cell.min_content_width, grid_cell.max_content_width = min_content_width, max_content_width
			if grid_cell.column_span == 1 then
				local grid_column = columns[grid_cell.column]
				if grid_column then
					-- Constrained cells have priority over others.
					if grid_cell.is_constrained and not grid_column.is_constrained then grid_column.is_constrained, grid_column.max_content_width = true, max(grid_cell.max_content_width, grid_column.min_content_width)
					elseif grid_cell.is_constrained or not grid_column.is_constrained then grid_column.max_content_width = max(grid_column.max_content_width, max_content_width) end
					grid_column.min_content_width = max(grid_column.min_content_width, min_content_width)
					grid_column.percentage = max(grid_column.percentage, grid_cell.percentage)
				end
			end
		end
		for _, grid_column in ipairs(columns) do grid_column.max_content_width = max(grid_column.max_content_width, grid_column.min_content_width) end
		-- Distribute the widths of spanning cells, beginning with the smallest spans.
		local spanning_cells = {}
		--: is(spanning_cells, List(GridCell))
		for _, grid_cell in ipairs(cells) do if grid_cell.column_span > 1 then spanning_cells[#spanning_cells + 1] = grid_cell end end
		table.sort(spanning_cells, function(a, b)
			--: is(a, GridCell); is(b, GridCell)
			if a.column_span ~= b.column_span then return a.column_span < b.column_span end
			if a.row ~= b.row then return a.row < b.row end
			return a.column < b.column
		end)
		for _, grid_cell in ipairs(spanning_cells) do
			local spanned_columns = {}
			--: is(spanned_columns, List(GridColumn))
			local min_content_width, max_content_width, percentage = 0, 0, 0
			for column_index = grid_cell.column, grid_cell.column + grid_cell.column_span - 1 do
				local grid_column = columns[column_index]
				-- Columns without a starting cell get no width.
				if grid_column and (column_index == grid_cell.column or grid_column.has_starting_cell) then spanned_columns[#spanned_columns + 1], min_content_width, max_content_width, percentage = grid_column, min_content_width + grid_column.min_content_width, max_content_width + grid_column.max_content_width, percentage + grid_column.percentage end
			end
			local inner_spacing = 0
			for index, grid_column in ipairs(spanned_columns) do if index > 1 then inner_spacing = inner_spacing + grid_column.spacing_before end end
			if grid_cell.percentage > percentage then
				-- The columns without a percentage share the rest in proportion to their max-content widths.
				local total_width, free_count = 0, 0
				for _, grid_column in ipairs(spanned_columns) do if grid_column.percentage == 0 then total_width, free_count = total_width + grid_column.max_content_width, free_count + 1 end end
				for _, grid_column in ipairs(spanned_columns) do
					if grid_column.percentage == 0 then grid_column.percentage = (grid_cell.percentage - percentage) * (total_width > 0 and grid_column.max_content_width / total_width or 1 / free_count) end
				end
			end
			local excess = grid_cell.min_content_width - inner_spacing - min_content_width
			if excess > 0 then
				-- Columns first grow up to their max-content widths, and then in proportion to these.
				local growable_width = max_content_width - min_content_width
				local grown_width = min(excess, growable_width)
				for _, grid_column in ipairs(spanned_columns) do if growable_width > 0 then grid_column.min_content_width = grid_column.min_content_width + grown_width * (grid_column.max_content_width - grid_column.min_content_width) / growable_width end end
				excess = excess - grown_width
				if excess > 0 then
					local total_width, free_count = 0, 0
					for _, grid_column in ipairs(spanned_columns) do if not grid_column.is_constrained and grid_column.percentage == 0 then total_width, free_count = total_width + grid_column.max_content_width, free_count + 1 end end
					local uses_all_columns = free_count == 0
					if uses_all_columns then for _, grid_column in ipairs(spanned_columns) do total_width, free_count = total_width + grid_column.max_content_width, free_count + 1 end end
					for _, grid_column in ipairs(spanned_columns) do
						if uses_all_columns or not grid_column.is_constrained and grid_column.percentage == 0 then
							grid_column.min_content_width = grid_column.min_content_width + excess * (total_width > 0 and grid_column.max_content_width / total_width or 1 / free_count)
							grid_column.max_content_width = max(grid_column.max_content_width, grid_column.min_content_width)
						end
					end
				end
			end
			max_content_width = 0
			for _, grid_column in ipairs(spanned_columns) do max_content_width = max_content_width + grid_column.max_content_width end
			excess = grid_cell.max_content_width - inner_spacing - max_content_width
			if excess > 0 then
				local total_width, free_count = 0, 0
				for _, grid_column in ipairs(spanned_columns) do if not grid_column.is_constrained and grid_column.percentage == 0 then total_width, free_count = total_width + grid_column.max_content_width, free_count + 1 end end
				local uses_all_columns = free_count == 0
				if uses_all_columns then for _, grid_column in ipairs(spanned_columns) do total_width, free_count = total_width + grid_column.max_content_width, free_count + 1 end end
				for _, grid_column in ipairs(spanned_columns) do
					if uses_all_columns or not grid_column.is_constrained and grid_column.percentage == 0 then grid_column.max_content_width = grid_column.max_content_width + excess * (total_width > 0 and grid_column.max_content_width / total_width or 1 / free_count) end
				end
			end
		end

		-- Measure the table.
		local fixed_width = border_widths.left + border_widths.right + (column_count > 0 and spacing_x or 0)
		for _, grid_column in ipairs(columns) do fixed_width = fixed_width + grid_column.spacing_before end
		local min_content_width, max_content_width, percentage_sum, non_percentage_width, width_by_percentage = 0, 0, 0, 0, 0
		for _, grid_column in ipairs(columns) do
			min_content_width, max_content_width = min_content_width + grid_column.min_content_width, max_content_width + grid_column.max_content_width
			local percentage = min(grid_column.percentage, 100 - percentage_sum)
			if grid_column.percentage > 0 then
				percentage_sum = percentage_sum + percentage
				if percentage > 0 then width_by_percentage = max(width_by_percentage, grid_column.max_content_width * 100 / percentage) end
			else non_percentage_width = non_percentage_width + grid_column.max_content_width end
		end
		if percentage_sum > 0 then
			max_content_width = max(max_content_width, width_by_percentage)
			if non_percentage_width > 0 then max_content_width = max(max_content_width, percentage_sum < 100 and non_percentage_width * 100 / (100 - percentage_sum) or 1e6) end
		end
		local grid = { cells = cells, rows = rows, columns = columns, vertical_borders = vertical_borders, horizontal_borders = horizontal_borders, border_widths = border_widths, spacing_x = spacing_x, spacing_y = (has_collapsed_borders or column_count == 0) and 0 or style.border_spacing_y, min_content_width = min_content_width + fixed_width, max_content_width = max(min_content_width, max_content_width) + fixed_width }
		--: is(grid, Grid)
		grids[box] = grid
		return grid
	end

	local function get_caption_min_width(table_content)
		--: is(table_content, boxes.TableContent)
		--: returns(Number)
		local min_width = 0
		for _, caption in ipairs(table_content.captions) do min_width = max(min_width, (cell_layout.measure_block(caption))) end
		return min_width
	end

	-- Resolves a `width`, `min-width` or `max-width` of the table to the width of its border box.
	local function resolve_border_box_width(style, grid, length, percentage_base)
		--: is(style, Style); is(grid, Grid); is(length, values.Length); is(percentage_base, Number)
		--: returns(Number)
		local resolved = box_fragments.resolve_length(length, percentage_base)
		if style.has_border_box then return resolved end
		return resolved + grid.border_widths.left + grid.border_widths.right
	end

	local function measure(box)
		--: is(box, Box)
		--: returns(Number, Number)
		local table_content = box.content
		if table_content.discriminator ~= "table" then return 0, 0 end
		local grid, style = get_grid(box, table_content), box.style
		local min_content_width, max_content_width = max(grid.min_content_width, get_caption_min_width(table_content)), grid.max_content_width
		local width = style.width
		if width and width.percentage == 0 then
			local own_width = resolve_border_box_width(style, grid, width, 0)
			if style.has_fixed_table_layout then min_content_width, max_content_width = own_width, own_width else min_content_width, max_content_width = max(min_content_width, own_width), max(min_content_width, own_width) end
		end
		if style.min_width.percentage == 0 then min_content_width = max(min_content_width, resolve_border_box_width(style, grid, style.min_width, 0) * (style.min_width.px > 0 and 1 or 0)) end
		return min_content_width, max(min_content_width, max_content_width)
	end

	-- Returns the used width of each column.
	local function distribute_width(grid, available_width, has_fixed_layout)
		--: is(grid, Grid); is(available_width, Number); is(has_fixed_layout, Boolean)
		--: returns(List(Number))
		local columns, column_widths = grid.columns, {}
		--: is(column_widths, List(Number))
		if has_fixed_layout then
			local fixed_columns = {}
			--: is(fixed_columns, List(GridColumn))
			for index, grid_column in ipairs(columns) do
				local table_column = grid_column.column
				local width = table_column and table_column.style.width
				fixed_columns[index] = { has_starting_cell = grid_column.has_starting_cell, spacing_before = grid_column.spacing_before, min_content_width = 0, max_content_width = width and width.px or 0, percentage = width and width.percentage or 0, is_constrained = width ~= nil and width.percentage == 0, column = table_column }
			end
			for _, grid_cell in ipairs(grid.cells) do
				local width = grid_cell.style.width
				if grid_cell.row == 1 and width then
					local px = width.px + (grid_cell.style.has_border_box and 0 or grid_cell.border_and_padding.left + grid_cell.border_and_padding.right)
					for column_index = grid_cell.column, grid_cell.column + grid_cell.column_span - 1 do
						local grid_column = fixed_columns[column_index]
						if grid_column and not grid_column.is_constrained and grid_column.percentage == 0 then
							if width.percentage > 0 then grid_column.percentage = width.percentage / grid_cell.column_span else grid_column.max_content_width, grid_column.is_constrained = (px - (grid_cell.column_span - 1) * grid.spacing_x) / grid_cell.column_span, true end
						end
					end
				end
			end
			local used_width, free_count = 0, 0
			for index, grid_column in ipairs(fixed_columns) do
				column_widths[index] = grid_column.is_constrained and grid_column.max_content_width or grid_column.percentage > 0 and grid_column.percentage * available_width / 100 or 0
				used_width = used_width + (column_widths[index] or 0)
				if not grid_column.is_constrained and grid_column.percentage == 0 then free_count = free_count + 1 end
			end
			if free_count > 0 then
				for index, grid_column in ipairs(fixed_columns) do if not grid_column.is_constrained and grid_column.percentage == 0 then column_widths[index] = max(0, available_width - used_width) / free_count end end
			elseif used_width > 0 and available_width > used_width then for index in ipairs(fixed_columns) do column_widths[index] = (column_widths[index] or 0) * available_width / used_width end end
			return column_widths
		end
		-- The four sizing guesses of CSS Tables 3, 4.5.3, each at least as wide as the one before. The result is interpolated between two
		-- of them.
		local guesses = { {}, {}, {}, {} }
		--: is(guesses, List(List(Number)))
		local guess_widths = { 0, 0, 0, 0 }
		--: is(guess_widths, List(Number))
		local remaining_percentage = 100
		for index, grid_column in ipairs(columns) do
			local percentage = min(grid_column.percentage, remaining_percentage)
			remaining_percentage = remaining_percentage - percentage
			local percentage_width = max(grid_column.min_content_width, percentage * available_width / 100)
			for guess_index, guess in ipairs(guesses) do
				local width = grid_column.min_content_width
				if grid_column.percentage > 0 then width = guess_index > 1 and percentage_width or grid_column.min_content_width
				elseif grid_column.is_constrained then width = guess_index > 2 and grid_column.max_content_width or grid_column.min_content_width
				else width = guess_index > 3 and grid_column.max_content_width or grid_column.min_content_width end
				guess[index] = width
				guess_widths[guess_index] = (guess_widths[guess_index] or 0) + width
			end
		end
		for guess_index = 1, 3 do
			local smaller_guess, larger_guess, smaller_width, larger_width = guesses[guess_index], guesses[guess_index + 1], guess_widths[guess_index] or 0, guess_widths[guess_index + 1] or 0
			if smaller_guess and larger_guess and available_width < larger_width then
				local fraction = larger_width > smaller_width and max(0, available_width - smaller_width) / (larger_width - smaller_width) or 0
				for index in ipairs(columns) do column_widths[index] = (smaller_guess[index] or 0) + ((larger_guess[index] or 0) - (smaller_guess[index] or 0)) * fraction end
				return column_widths
			end
		end
		local max_content_guess, excess = guesses[4] or {}, available_width - (guess_widths[4] or 0)
		--: IsInGroup = Function({ GridColumn }, { Boolean })
		local distribution_groups = {
			function(grid_column) return not grid_column.is_constrained and grid_column.percentage == 0 and grid_column.max_content_width > 0 end,
			function(grid_column) return grid_column.is_constrained and grid_column.percentage == 0 and grid_column.max_content_width > 0 end,
			function(grid_column) return grid_column.percentage > 0 end,
		}
		--: is(distribution_groups, List(IsInGroup))
		for index in ipairs(columns) do column_widths[index] = max_content_guess[index] or 0 end
		if excess <= 0 then return column_widths end
		for group_index, is_in_group in ipairs(distribution_groups) do
			local group_total = 0
			for _, grid_column in ipairs(columns) do if is_in_group(grid_column) then group_total = group_total + (group_index == 3 and grid_column.percentage or grid_column.max_content_width) end end
			if group_total > 0 then
				for index, grid_column in ipairs(columns) do if is_in_group(grid_column) then column_widths[index] = (column_widths[index] or 0) + excess * (group_index == 3 and grid_column.percentage or grid_column.max_content_width) / group_total end end
				return column_widths
			end
		end
		for index in ipairs(columns) do column_widths[index] = (column_widths[index] or 0) + excess / #columns end
		return column_widths
	end

	local function get_used_width(box, available_width)
		--: is(box, Box); is(available_width, Number)
		--: returns(Number)
		local table_content, style = box.content, box.style
		if table_content.discriminator ~= "table" then return 0 end
		local grid, width = get_grid(box, table_content), style.width
		local has_fixed_layout = style.has_fixed_table_layout and width ~= nil
		local used_width = width and resolve_border_box_width(style, grid, width, available_width) or min(max(grid.min_content_width, available_width), grid.max_content_width)
		local max_width = style.max_width
		if max_width then used_width = min(used_width, resolve_border_box_width(style, grid, max_width, available_width)) end
		if style.min_width.px > 0 or style.min_width.percentage > 0 then used_width = max(used_width, resolve_border_box_width(style, grid, style.min_width, available_width)) end
		if not has_fixed_layout then used_width = max(used_width, grid.min_content_width) end
		return max(used_width, get_caption_min_width(table_content))
	end

	local function layout(box, available_width)
		--: is(box, Box); is(available_width, Number)
		--: returns(BoxFragment)
		local table_content, style = box.content, box.style
		if table_content.discriminator ~= "table" then error("not a table", 0) end
		local grid = get_grid(box, table_content)
		local has_fixed_layout = style.has_fixed_table_layout and style.width ~= nil
		local table_width = get_used_width(box, available_width)
		local column_count = #grid.columns
		local border_widths = grid.border_widths
		local columns_width = table_width - border_widths.left - border_widths.right - (column_count > 0 and grid.spacing_x or 0)
		for _, grid_column in ipairs(grid.columns) do columns_width = columns_width - grid_column.spacing_before end
		local column_widths = distribute_width(grid, max(0, columns_width), has_fixed_layout)
		if has_fixed_layout then
			local column_sum = 0
			for _, column_width in ipairs(column_widths) do column_sum = column_sum + column_width end
			table_width = max(table_width, table_width - columns_width + column_sum)
		end
		-- Calculated as for `direction: ltr` and mirrored later.
		local column_lefts, x = {}, border_widths.left
		--: is(column_lefts, List(Number))
		for index, column_width in ipairs(column_widths) do
			local grid_column = grid.columns[index]
			if grid_column then x = x + grid_column.spacing_before end
			column_lefts[index] = x
			x = x + column_width
		end

		--: CellFragment = { grid_cell = GridCell, contents = BoxFragment, width = Number, height = Number, baseline = Number }
		local cell_fragments, row_heights, row_baselines = {}, {}, {}
		--: is(cell_fragments, List(CellFragment)); is(row_heights, List(Number)); is(row_baselines, List(Number))
		local is_row_constrained = {}
		--: is(is_row_constrained, Set(Number))
		for row_index, grid_row in ipairs(grid.rows) do
			local row_height = grid_row.row.style.height
			row_heights[row_index], row_baselines[row_index] = row_height and row_height.percentage == 0 and row_height.px or 0, 0
			if row_height and row_height.percentage == 0 and row_height.px > 0 then is_row_constrained[row_index] = true end
		end
		for _, grid_cell in ipairs(grid.cells) do
			local width = 0
			for column_index = grid_cell.column, grid_cell.column + grid_cell.column_span - 1 do
				local grid_column = grid.columns[column_index]
				width = width + (column_widths[column_index] or 0) + (grid_column and column_index > grid_cell.column and grid_column.spacing_before or 0)
			end
			local contents = cell_layout.layout_contents(grid_cell.cell.box, max(0, width - grid_cell.border_and_padding.left - grid_cell.border_and_padding.right))
			local cell_style, cell_height = grid_cell.style, contents.height + grid_cell.border_and_padding.top + grid_cell.border_and_padding.bottom
			local specified_height = cell_style.height
			if specified_height and specified_height.percentage == 0 and specified_height.px > 0 then is_row_constrained[grid_cell.row] = true end
			if specified_height and specified_height.percentage == 0 then cell_height = max(cell_height, cell_style.has_border_box and specified_height.px or specified_height.px + grid_cell.border_and_padding.top + grid_cell.border_and_padding.bottom) end
			if cell_style.min_height.px > 0 then cell_height = max(cell_height, cell_style.has_border_box and cell_style.min_height.px or cell_style.min_height.px + grid_cell.border_and_padding.top + grid_cell.border_and_padding.bottom) end
			local cell_fragment = { grid_cell = grid_cell, contents = contents, width = width, height = cell_height, baseline = grid_cell.border_and_padding.top + (contents.first_baseline or contents.height) }
			--: is(cell_fragment, CellFragment)
			cell_fragments[#cell_fragments + 1] = cell_fragment
			if cell_style.vertical_align ~= "top" and cell_style.vertical_align ~= "middle" and cell_style.vertical_align ~= "bottom" then row_baselines[grid_cell.row] = max(row_baselines[grid_cell.row] or 0, cell_fragment.baseline) end
		end
		local function is_baseline_aligned(grid_cell)
			--: is(grid_cell, GridCell)
			--: returns(Boolean)
			local vertical_align = grid_cell.style.vertical_align
			return vertical_align ~= "top" and vertical_align ~= "middle" and vertical_align ~= "bottom"
		end
		for _, cell_fragment in ipairs(cell_fragments) do
			local row_index = cell_fragment.grid_cell.row
			if cell_fragment.grid_cell.row_span == 1 then
				local height = cell_fragment.height
				if is_baseline_aligned(cell_fragment.grid_cell) then height = max(height, (row_baselines[row_index] or 0) + cell_fragment.height - cell_fragment.baseline) end
				row_heights[row_index] = max(row_heights[row_index] or 0, height)
			end
		end
		-- Distribute the heights of spanning cells, beginning with the smallest spans.
		local spanning_cells = {}
		--: is(spanning_cells, List(CellFragment))
		for _, cell_fragment in ipairs(cell_fragments) do if cell_fragment.grid_cell.row_span > 1 then spanning_cells[#spanning_cells + 1] = cell_fragment end end
		table.sort(spanning_cells, function(a, b)
			--: is(a, CellFragment); is(b, CellFragment)
			if a.grid_cell.row_span ~= b.grid_cell.row_span then return a.grid_cell.row_span < b.grid_cell.row_span end
			return a.grid_cell.row < b.grid_cell.row
		end)
		local function distribute_height(first_row, last_row, excess)
			--: is(first_row, Number); is(last_row, Number); is(excess, Number)
			--: returns()
			-- In proportion to the heights of the rows without a specified height.
			local total_height, row_count = 0, 0
			for row_index = first_row, last_row do if not is_row_constrained[row_index] and (row_heights[row_index] or 0) > 0 then total_height = total_height + (row_heights[row_index] or 0) end end
			if total_height == 0 then
				-- If these all have no height, they get equal shares.
				local empty_rows = {}
				--: is(empty_rows, List(Number))
				for row_index = first_row, last_row do if not is_row_constrained[row_index] and row_heights[row_index] == 0 then empty_rows[#empty_rows + 1] = row_index end end
				for _, row_index in ipairs(empty_rows) do row_heights[row_index] = excess / #empty_rows end
				if #empty_rows > 0 then return end
			end
			local uses_all_rows = total_height == 0
			if uses_all_rows then for row_index = first_row, last_row do total_height, row_count = total_height + (row_heights[row_index] or 0), row_count + 1 end end
			for row_index = first_row, last_row do
				local row_height = row_heights[row_index] or 0
				if uses_all_rows or not is_row_constrained[row_index] then row_heights[row_index] = row_height + excess * (total_height > 0 and row_height / total_height or uses_all_rows and 1 / row_count or 0) end
			end
		end
		for _, cell_fragment in ipairs(spanning_cells) do
			local spanned_height, last_row = grid.spacing_y * (cell_fragment.grid_cell.row_span - 1), cell_fragment.grid_cell.row + cell_fragment.grid_cell.row_span - 1
			for row_index = cell_fragment.grid_cell.row, last_row do spanned_height = spanned_height + (row_heights[row_index] or 0) end
			if cell_fragment.height > spanned_height then
				-- The last row without a height gets all of it.
				local last_empty_row = nil
				--: is(last_empty_row, Optional(Number))
				for row_index = cell_fragment.grid_cell.row, last_row do if row_heights[row_index] == 0 then last_empty_row = row_index end end
				if last_empty_row then row_heights[last_empty_row] = cell_fragment.height - spanned_height else distribute_height(cell_fragment.grid_cell.row, last_row, cell_fragment.height - spanned_height) end
			end
		end
		local table_height = border_widths.top + border_widths.bottom + grid.spacing_y * (#grid.rows > 0 and #grid.rows + 1 or 0)
		for _, row_height in ipairs(row_heights) do table_height = table_height + row_height end
		local min_height = 0
		local specified_height = style.height
		if specified_height and specified_height.percentage == 0 then min_height = specified_height.px + (style.has_border_box and 0 or border_widths.top + border_widths.bottom) end
		if style.min_height.px > 0 then min_height = max(min_height, style.min_height.px + (style.has_border_box and 0 or border_widths.top + border_widths.bottom)) end
		if min_height > table_height then
			if #grid.rows > 0 then
				-- The rows from the first to the last body row grow, or all rows if there is no body.
				local first_body_row, last_body_row = nil, 0
				--: is(first_body_row, Optional(Number))
				for row_index, grid_row in ipairs(grid.rows) do if grid_row.row_group.display == "table-row-group" then first_body_row, last_body_row = first_body_row or row_index, row_index end end
				distribute_height(first_body_row or 1, first_body_row and last_body_row or #grid.rows, min_height - table_height)
			end
			table_height = min_height
		end
		local row_tops, y = {}, border_widths.top + grid.spacing_y
		--: is(row_tops, List(Number))
		for row_index in ipairs(grid.rows) do
			row_tops[row_index] = y
			y = y + (row_heights[row_index] or 0) + grid.spacing_y
		end

		-- Create the fragments.
		local table_fragment = box_fragments.create(0, 0, table_width, table_height)
		table_fragment.style, table_fragment.element = style, box.element
		if style.has_collapsed_borders then
			-- The table's border is among the collapsed borders.
			local background_style = properties.create_inherited_style(style)
			background_style.background_color, background_style.box_shadows, background_style.border_top_left_radius, background_style.border_top_right_radius, background_style.border_bottom_left_radius, background_style.border_bottom_right_radius = style.background_color, style.box_shadows, style.border_top_left_radius, style.border_top_right_radius, style.border_bottom_left_radius, style.border_bottom_right_radius
			table_fragment.style = background_style
		end
		local group_fragment = nil
		--: is(group_fragment, Optional(BoxFragment))
		for row_index, grid_row in ipairs(grid.rows) do
			local row_top, row_height = row_tops[row_index] or 0, row_heights[row_index] or 0
			local grid_left = grid.spacing_x + border_widths.left
			if grid_row.is_first_in_group and grid_row.row_group.element then
				group_fragment = box_fragments.create(grid_left, row_top, table_width - grid_left - grid.spacing_x - border_widths.right, row_height)
				group_fragment.element = grid_row.row_group.element
				table_fragment.children[#table_fragment.children + 1] = group_fragment
			end
			if group_fragment and grid_row.row_group.element then group_fragment.height = row_top + row_height - group_fragment.y end
			if grid_row.row.element then
				local row_fragment = box_fragments.create(grid_left, row_top, table_width - grid_left - grid.spacing_x - border_widths.right, row_height)
				row_fragment.element = grid_row.row.element
				table_fragment.children[#table_fragment.children + 1] = row_fragment
			end
		end
		local first_baseline, last_baseline = nil, nil
		--: is(first_baseline, Optional(Number)); is(last_baseline, Optional(Number))
		for _, cell_fragment in ipairs(cell_fragments) do
			local grid_cell, contents = cell_fragment.grid_cell, cell_fragment.contents
			local cell_style = grid_cell.style
			local cell_height = grid.spacing_y * (grid_cell.row_span - 1)
			for row_index = grid_cell.row, grid_cell.row + grid_cell.row_span - 1 do cell_height = cell_height + (row_heights[row_index] or 0) end
			local cell_left = column_lefts[grid_cell.column] or 0
			if style.is_rtl then cell_left = table_width - cell_left - cell_fragment.width end
			local cell_top = row_tops[grid_cell.row] or 0
			local fragment = box_fragments.create(cell_left, cell_top, cell_fragment.width, cell_height)
			local grid_row = grid.rows[grid_cell.row]
			local is_painted = cell_style.is_visible and not (cell_style.hides_empty_cells and not style.has_collapsed_borders and #contents.children == 0 and not contents.content)
			if is_painted then
				local grid_column = grid.columns[grid_cell.column]
				local table_column = grid_column and grid_column.column
				if table_column then
					if table_column.column_group_style and table_column.column_group_style.background_color ~= table_column.style.background_color then fragment.table_background_colors[#fragment.table_background_colors + 1] = table_column.column_group_style.background_color end
					fragment.table_background_colors[#fragment.table_background_colors + 1] = table_column.style.background_color
				end
				if grid_row then
					fragment.table_background_colors[#fragment.table_background_colors + 1] = grid_row.row_group.style.background_color
					fragment.table_background_colors[#fragment.table_background_colors + 1] = grid_row.row.style.background_color
				end
				if style.has_collapsed_borders then fragment.table_background_colors[#fragment.table_background_colors + 1] = cell_style.background_color else fragment.style = cell_style end
			end
			fragment.element, fragment.opacity, fragment.is_visible = grid_cell.cell.box.element, cell_style.opacity, cell_style.is_visible
			local content_top, vertical_align = grid_cell.border_and_padding.top, cell_style.vertical_align
			local free_height = cell_height - grid_cell.border_and_padding.top - grid_cell.border_and_padding.bottom - contents.height
			if vertical_align == "middle" then content_top = content_top + free_height / 2 elseif vertical_align == "bottom" then content_top = content_top + free_height
			elseif vertical_align ~= "top" then content_top = (row_baselines[grid_cell.row] or 0) - cell_fragment.baseline + grid_cell.border_and_padding.top end
			contents.x, contents.y = grid_cell.border_and_padding.left, content_top
			fragment.clips_overflow = cell_style.overflow_x ~= "visible"
			fragment.children[1] = contents
			local contents_baseline = contents.first_baseline
			if contents_baseline and grid_cell.row == 1 and not first_baseline and vertical_align ~= "top" and vertical_align ~= "middle" and vertical_align ~= "bottom" then first_baseline = cell_top + content_top + contents_baseline end
			if contents.last_baseline then last_baseline = cell_top + content_top + contents.last_baseline end
			table_fragment.children[#table_fragment.children + 1] = fragment
		end
		if not first_baseline then
			for _, cell_fragment in ipairs(cell_fragments) do
				if cell_fragment.grid_cell.row == 1 and cell_fragment.contents.first_baseline and not first_baseline then first_baseline = (row_tops[1] or 0) + cell_fragment.contents.y + cell_fragment.contents.first_baseline end
			end
		end
		if style.has_collapsed_borders then
			local borders = {}
			--: is(borders, List(box_fragments.CollapsedBorder))
			local function get_column_edge_x(column_index)
				--: is(column_index, Number)
				--: returns(Number)
				local edge_x = column_index < column_count and column_lefts[column_index + 1] or (column_lefts[column_count] or border_widths.left) + (column_widths[column_count] or 0)
				return style.is_rtl and table_width - edge_x or edge_x
			end
			local function get_row_edge_y(row_index)
				--: is(row_index, Number)
				--: returns(Number)
				return row_index < #grid.rows and row_tops[row_index + 1] or (row_tops[#grid.rows] or border_widths.top) + (row_heights[#grid.rows] or 0)
			end
			local function get_border_width(borders_by_slot, row_index, column_index)
				--: is(borders_by_slot, Map(Number, BorderCandidate)); is(row_index, Number); is(column_index, Number)
				--: returns(Number)
				return get_candidate_width(borders_by_slot[row_index * SLOTS_PER_ROW + column_index])
			end
			for row_index = 1, #grid.rows do
				for column_index = 0, column_count do
					local candidate = grid.vertical_borders[row_index * SLOTS_PER_ROW + column_index]
					local border_width = get_candidate_width(candidate)
					if candidate and border_width > 0 then borders[#borders + 1] = { x = get_column_edge_x(column_index) - border_width / 2, y = get_row_edge_y(row_index - 1), width = border_width, height = row_heights[row_index] or 0, border_side = candidate.border_side, color = candidate.color, is_horizontal = false } end
				end
			end
			for row_index = 0, #grid.rows do
				for column_index = 1, column_count do
					local candidate = grid.horizontal_borders[row_index * SLOTS_PER_ROW + column_index]
					local border_width = get_candidate_width(candidate)
					if candidate and border_width > 0 then
						-- Horizontal borders include the corners.
						local left_extension, right_extension = max(get_border_width(grid.vertical_borders, row_index, column_index - 1), get_border_width(grid.vertical_borders, row_index + 1, column_index - 1)) / 2, max(get_border_width(grid.vertical_borders, row_index, column_index), get_border_width(grid.vertical_borders, row_index + 1, column_index)) / 2
						local left_x, right_x = get_column_edge_x(column_index - 1), get_column_edge_x(column_index)
						if style.is_rtl then left_x, right_x, left_extension, right_extension = right_x, left_x, right_extension, left_extension end
						borders[#borders + 1] = { x = left_x - left_extension, y = get_row_edge_y(row_index) - border_width / 2, width = right_x - left_x + left_extension + right_extension, height = border_width, border_side = candidate.border_side, color = candidate.color, is_horizontal = true }
					end
				end
			end
			local borders_fragment = box_fragments.create(0, 0, table_width, table_height)
			local collapsed_borders = { discriminator = "collapsed_borders", borders = borders }
			--: is(collapsed_borders, box_fragments.CollapsedBorders)
			borders_fragment.content = collapsed_borders
			table_fragment.children[#table_fragment.children + 1] = borders_fragment
		end

		if #table_content.captions == 0 then
			table_fragment.first_baseline, table_fragment.last_baseline = first_baseline, last_baseline
			return table_fragment
		end
		local wrapper_fragment = box_fragments.create(0, 0, table_width, 0)
		local next_y = 0
		local function add_captions(is_at_bottom)
			--: is(is_at_bottom, Boolean)
			--: returns()
			for _, caption in ipairs(table_content.captions) do
				if caption.style.is_caption_at_bottom == is_at_bottom then
					local caption_fragment = cell_layout.layout_block(caption, table_width)
					caption_fragment.y = caption_fragment.y + next_y
					wrapper_fragment.children[#wrapper_fragment.children + 1] = caption_fragment
					next_y = caption_fragment.y + caption_fragment.height
				end
			end
		end
		add_captions(false)
		wrapper_fragment.element, table_fragment.element = box.element, nil
		table_fragment.y = next_y
		wrapper_fragment.children[#wrapper_fragment.children + 1] = table_fragment
		next_y = next_y + table_height
		add_captions(true)
		wrapper_fragment.height, wrapper_fragment.content_height = next_y, next_y
		wrapper_fragment.first_baseline, wrapper_fragment.last_baseline = first_baseline and first_baseline + table_fragment.y, last_baseline and last_baseline + table_fragment.y
		return wrapper_fragment
	end

	return { measure = measure, get_used_width = get_used_width, layout = layout }
end

return M
