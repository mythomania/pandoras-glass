-- Shows a grid (ui.grid) in a window as a DocumentView (ui.window_renderer): draws it, and handles the pointer.
--
-- Text colors from the file keep their hue, but are lightened or darkened until they're readable on their background.
local layout_functions = require("ui.layout_functions")
local scroll_bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local clipboard_cells = require("tables.clipboard_cells")
local html_cells = require("tables.html_cells")
local display_lists = require("draw.display_list")
local window_styles = require("ui.window_styles")
local elements = require("ui.elements")
local text_fields = require("ui.text_field")
local grids = require("ui.grid")
local highlight = require("ui.highlight")
local persistent_state = require("ui.persistent_state")
local text_layouts = require("text.layout")
local properties = require("search.property")
local results = require("results")
local search_bars = require("ui.search")
local data_exchange = require("window.data_exchange")
local tables = require("tables.table")
local timers = require("ui.timer")
local text_field_renderer = require("ui.text_field_renderer")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min
local abs = math.abs

-- background_color: 0 if it's transparent. opaque_background_color: the color to assume then. text_halo: drawn around text whose contrast
-- would be too low without it. accent_color: for the selection.
-- selection_highlight: for selected cells whose surroundings aren't known. nil: use the accent color, partly transparent.
--: Colors = {
--:   selection_highlight = Optional(highlight.Highlight), text_color = Number, background_color = Number, opaque_background_color = Number, accent_color = Number,
--:   text_halo = Optional(display_lists.Halo),
--: }
-- For a preview, which doesn't react to the pointer or the keyboard. Its grid must have been created with `is_small`.
--: ThumbnailOptions = { text_size_px = Number, height_px = Number, corner_radius_px = Number }
-- text_size_px: nil for the default size.
--: GridViewOptions = {
--:   user_preferences = elements.UserPreferences, ui_state = persistent_state.UiState, get_colors = Function({}, { Colors }), accessible_name = String,
--:   thumbnail_options = Optional(ThumbnailOptions), text_size_px = Optional(Number),
--: }
--: RegionContentKind = OneOf("names", "numbers", "corner", "cells")
-- A part of the grid that is drawn at once: some of the columns and rows. content_x, content_y: the position of its content in the
-- scrolling area, from the first column and from below the header.
--: GridRegion = {
--:   content_kind = RegionContentKind, x = Number, y = Number, width = Number, height = Number,
--:   columns = List(grids.VisibleColumn), rows = List(grids.VisibleRow),
--:   content_x = Number, content_y = Number,
--: }
--: extends(text_layouts.Layout, display_lists.RecordableTextLayout)
-- digit_width_px: the unit of column widths. baseline_offset_px: the distance from the middle of a line down to its baseline.
-- fake_bold_offset_px: if the font has no bold style, text is drawn a second time with this offset.
--: GridMeasures = {
--:   text_style = text_layouts.TextStyle, bold_text_style = text_layouts.TextStyle, fake_bold_offset_px = Number, digit_width_px = Number, baseline_offset_px = Number, row_height_px = Number, header_height_px = Number,
--:   horizontal_padding_px = Number, vertical_padding_px = Number,
--: }
-- The position of the field that edits a cell.
--: CellEditorBox = { x = Number, y = Number, width = Number, height = Number, preferred_width = Number, max_width = Number }
-- Text layouts by style and text.
--: TextLayoutCache = { layouts_by_key = Map(String, text_layouts.Layout), layout_count = Number }

local DEFAULT_TEXT_SIZE_PX, MIN_THUMB_SIZE_PX = 14, 28
-- The distance from the edge of a column header within which it can be dragged, and how often the grid scrolls while the user drags beyond
-- its edge.
local COLUMN_EDGE_TOLERANCE_PX, DRAG_SCROLL_INTERVAL_MS = 5, 50
-- The opacity of cells that were cut but not pasted yet.
local CUT_CELL_OPACITY = 0.4
-- The size of the arrow in a column header.
local SORT_ARROW_SIZE_PX = 8
-- Text colors for cells that have a background color but no text color.
local DARK_TEXT_COLOR, LIGHT_TEXT_COLOR = 0xff1c1c1e, 0xfff4f4f5
local MAX_CACHED_LAYOUT_COUNT = 4000

local FILL_LAYOUT, PADDED_LAYOUT, ROW_LAYOUT = layout_functions.create_padded_layout(0, 0), layout_functions.create_padded_layout(8, 3), layout_functions.create_row_layout(6)
-- Centered at the bottom, with the preferred width of its content.
local BOTTOM_CENTER_LAYOUT = { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
	local child = children.get_child(1)
	local _, wish = child:measure_intrinsic_widths()
	local width, height = child:measure(math.min(room.width, wish), nil)
	child:set_position(math.floor((room.width - width) / 2), math.max(0, (room.height or height) - height - 2 * window_styles.SCROLL_BAR_WIDTH_PX))
	return room.width, room.height or height
end } --: is(BOTTOM_CENTER_LAYOUT, elements.LayoutManager)

local GridView = {}
GridView.__index = GridView

local apply_opacity = window_styles.apply_opacity

-- Colors ----------------------------------------------------------------------------------------------------------------------------

local function split_color(color)
	--: is(color, Number)
	--: returns(Number, Number, Number)
	return floor(color / 65536) % 256, floor(color / 256) % 256, color % 256
end
local function mix_colors(from_color, to_color, fraction)
	--: is(from_color, Number); is(to_color, Number); is(fraction, Number)
	--: returns(Number)
	local r, g, c = split_color(from_color)
	local x, y, z = split_color(to_color)
	return 0xff000000 + floor(r + (x - r) * fraction + 0.5) * 65536 + floor(g + (y - g) * fraction + 0.5) * 256 + floor(c + (z - c) * fraction + 0.5)
end
local function adjust_for_contrast(text_color, background_color)
	--: is(text_color, Number); is(background_color, Number)
	--: returns(Number)
	local to, out = highlight.compute_luminance(background_color) > 0.18 and 0xff000000 or 0xffffffff, text_color
	for i = 1, 10 do
		if highlight.compute_contrast(out, background_color) >= 4.5 then return out end
		out = mix_colors(text_color, to, i / 10)
	end
	return out
end

-- Text ------------------------------------------------------------------------------------------------------------------------------

local function get_first_baseline(layout)
	--: is(layout, text_layouts.Layout)
	--: returns(Number)
	local line = layout.lines[1]
	return line and line.baseline or 0
end

local function compute_measures(user_preferences, text_size_px, is_thumbnail)
	--: is(user_preferences, elements.UserPreferences); is(text_size_px, Number); is(is_thumbnail, Boolean)
	--: returns(GridMeasures)
	local style, bold = user_preferences.get_text_style(text_size_px), user_preferences.get_text_style(text_size_px, user_preferences.has_font_weights and 600 or nil)
	local zeros = text_layouts.new(("0"):rep(100), style)
	local line = ceil(zeros.height * (is_thumbnail and 1.15 or 1.35))
	return { text_style = style, bold_text_style = bold, fake_bold_offset_px = user_preferences.has_font_weights and 0 or text_size_px / 22, digit_width_px = zeros.width / 100, baseline_offset_px = get_first_baseline(zeros) - zeros.height / 2, row_height_px = line, header_height_px = line + 2, horizontal_padding_px = floor(text_size_px * 0.4 + 0.5), vertical_padding_px = (line - zeros.height) / 2 }
end

-- Returns the layout of a text on one line, shortened with an ellipsis if it's wider than max_width. nil: no maximum.
local function get_line_layout(cache, grid_measures, text, is_bold, max_width)
	--: is(cache, TextLayoutCache); is(grid_measures, GridMeasures); is(text, String); is(is_bold, Boolean); is(max_width, Optional(Number))
	--: returns(text_layouts.Layout)
	local style = is_bold and grid_measures.bold_text_style or grid_measures.text_style
	local first = (is_bold and "b" or "r") .. text
	local layout = cache.layouts_by_key[first]
	if not layout then
		if cache.layout_count > MAX_CACHED_LAYOUT_COUNT then cache.layouts_by_key, cache.layout_count = {}, 0 end
		layout = text_layouts.new(text, style)
		cache.layouts_by_key[first], cache.layout_count = layout, cache.layout_count + 1
	end
	if not max_width or layout.width <= max_width then return layout end
	local second = first .. "\0" .. floor(max_width)
	local cut = cache.layouts_by_key[second]
	if not cut then
		local position = layout:hit_test(max(0, max_width - grid_measures.digit_width_px), 0)
		cut = text_layouts.new(text:sub(1, position):gsub("%s+$", "") .. "…", style)
		-- hit_test returns the nearest edge of a letter, which can be the one after it.
		while cut.width > max_width and position > 0 do
			position = layout:move_logical(position, -1)
			cut = text_layouts.new(text:sub(1, position) .. "…", style)
		end
		cache.layouts_by_key[second], cache.layout_count = cut, cache.layout_count + 1
	end
	return cut
end

-- Returns the layout of a text that wraps at this width.
local function get_wrapped_layout(cache, grid_measures, text, is_bold, alignment, width)
	--: is(cache, TextLayoutCache); is(grid_measures, GridMeasures); is(text, String); is(is_bold, Boolean); is(alignment, String); is(width, Number)
	--: returns(text_layouts.Layout)
	width = max(1, floor(width))
	local name = ("w%s %s %d "):format(is_bold and "b" or "r", alignment, width) .. text
	local layout = cache.layouts_by_key[name]
	if not layout then
		if cache.layout_count > MAX_CACHED_LAYOUT_COUNT then cache.layouts_by_key, cache.layout_count = {}, 0 end
		local text_style = is_bold and grid_measures.bold_text_style or grid_measures.text_style
		layout = text_layouts.new(text, { fonts = text_style.fonts, size = text_style.size, align = alignment == "middle" and "center" or alignment == "end" and "right" or nil })
		layout:set_width(width, width)
		cache.layouts_by_key[name], cache.layout_count = layout, cache.layout_count + 1
	end
	return layout
end
local function normalize_wrapped_text(text)
	--: is(text, String)
	--: returns(String)
	if #text > 4000 then text = text:sub(1, 4000):gsub("[\192-\255][\128-\191]*$", "") end
	return (text:gsub("\r\n?", "\n"):gsub("[%z\1-\9\11-\31]", " "))
end

-- Returns the text on one line, with a sign for each line break.
local function normalize_single_line_text(text)
	--: is(text, String)
	--: returns(String)
	if #text > 2000 then text = text:sub(1, 2000):gsub("[\192-\255][\128-\191]*$", "") end
	if text:find("[%z\1-\31]") then text = text:gsub("[\r\n]+", " ⏎ "):gsub("[%z\1-\31]", " ") end
	return text
end

-- Returns the value, or the result if it's a formula.
local function get_result_value(value)
	--: is(value, Optional(tables.Value))
	--: returns(Optional(tables.Value))
	if type(value) == "table" then if value.discriminator == "formula" then return value.cached_value else return value end end
	return value
end
-- Returns whether the value would look like a different one if it was shortened: numbers and dates.
local function is_number_or_date(value, column)
	--: is(value, Optional(tables.Value)); is(column, tables.Column)
	--: returns(Boolean)
	local result_value = get_result_value(value)
	if result_value == nil then return false end
	local kind = tables.get_value_type(result_value)
	return kind == "number" or kind == "integer" or kind == "moment" or kind == "text" and column.interpreted_type ~= nil and tables.get_value_type(tables.read(result_value, column.interpreted_type)) ~= "text"
end

-- Returns "start", "middle" or "end": the horizontal alignment from the cell style or, without one, from the type of the value.
local function compute_alignment(value, cell_style, column)
	--: is(value, Optional(tables.Value)); is(cell_style, Optional(tables.CellStyle)); is(column, tables.Column)
	--: returns(String)
	if cell_style and cell_style.align then return cell_style.align end
	if is_number_or_date(value, column) then return "end" end
	return type(get_result_value(value)) == "boolean" and "middle" or "start"
end

local function draw_text(list, layout, x, y, color, is_slanted, fake_bold_offset_px, halo)
	--: is(list, display_lists.DisplayList); is(layout, text_layouts.Layout); is(x, Number); is(y, Number); is(color, Number); is(is_slanted, Boolean)
	--: is(fake_bold_offset_px, Number); is(halo, Optional(display_lists.Halo))
	--: returns()
	-- Draw the original last. Otherwise, the halo of the copy would cover it.
	if not is_slanted then
		list:text(layout, x, y, color, nil, halo)
		if fake_bold_offset_px > 0 then list:text(layout, x + fake_bold_offset_px, y, color) end
		return
	end
	if fake_bold_offset_px > 0 then draw_text(list, layout, x + fake_bold_offset_px, y, color, is_slanted, 0, halo) end
	local display_list, base = display_lists.new(), layout.height * 0.75
	display_list:text(layout, 0, 0, color, nil, halo)
	list:group(display_list, { transform = { a = 1, b = 0, c = -0.2, d = 1, e = x + 0.2 * base, f = y } })
end

-- Returns the layout of a number or date. If it's wider than its cell, it gets fewer decimals, or "####" if the file specifies its format,
-- as in spreadsheets.
local function get_fitted_number_layout(cache, grid_measures, value, cell_style, text, is_bold, max_width)
	--: is(cache, TextLayoutCache); is(grid_measures, GridMeasures); is(value, Optional(tables.Value)); is(cell_style, Optional(tables.CellStyle)); is(text, String)
	--: is(is_bold, Boolean); is(max_width, Number)
	--: returns(text_layouts.Layout)
	local line_layout, result_value = get_line_layout(cache, grid_measures, text, is_bold, nil), get_result_value(value)
	if line_layout.width <= max_width then return line_layout end
	if cell_style and not cell_style.text and type(result_value) == "number" and abs(result_value) < 1e9 then
		local digits = #(text:match("^%-?%d+%.(%d+)$") or "")
		for left = min(digits, 9) - 1, 1, -1 do
			local rounded = floor(abs(result_value) * 10 ^ left + 0.5) / 10 ^ left
			if rounded == 0 then break end
			local layout = get_line_layout(cache, grid_measures, (result_value < 0 and "-" or "") .. tables.text(rounded), is_bold, nil)
			if layout.width <= max_width then return layout end
		end
	end
	local sign = get_line_layout(cache, grid_measures, "#", is_bold, nil).width
	return get_line_layout(cache, grid_measures, ("#"):rep(max(1, min(200, floor(max_width / sign)))), is_bold, nil)
end

-- Returns the distance from the top of a cell to its text.
local function compute_text_top(grid_measures, cell_style, cell_height, text_height)
	--: is(grid_measures, GridMeasures); is(cell_style, Optional(tables.CellStyle)); is(cell_height, Number); is(text_height, Number)
	--: returns(Number)
	if cell_height <= grid_measures.row_height_px then return (cell_height - text_height) / 2 end
	local upright = cell_style and cell_style.upright
	-- If the text doesn't fit, show its start.
	return text_height > cell_height - grid_measures.vertical_padding_px and grid_measures.vertical_padding_px or upright == "top" and grid_measures.vertical_padding_px or upright == "middle" and (cell_height - text_height) / 2 or cell_height - text_height - grid_measures.vertical_padding_px
end

local function draw_cell_text(list, cache, grid_measures, colors, value, cell_style, column, text, x, y, width, height, available_width)
	--: is(list, display_lists.DisplayList); is(cache, TextLayoutCache); is(grid_measures, GridMeasures); is(colors, Colors); is(value, Optional(tables.Value))
	--: is(cell_style, Optional(tables.CellStyle)); is(column, tables.Column); is(text, String); is(x, Number); is(y, Number); is(width, Number)
	--: is(height, Number); is(available_width, Number)
	--: returns()
	local side, is_bold = compute_alignment(value, cell_style, column), cell_style ~= nil and cell_style.is_bold == true
	local most, line = max(0, (side == "start" and available_width or width) - 2 * grid_measures.horizontal_padding_px), normalize_single_line_text(text)
	local layout = is_number_or_date(value, column) and get_fitted_number_layout(cache, grid_measures, value, cell_style, line, is_bold, most) or get_line_layout(cache, grid_measures, line, is_bold, most)
	local fill, color = cell_style and cell_style.fill, cell_style and cell_style.ink or nil
	local halo = not fill and colors.text_halo or nil
	local behind = fill or colors.opaque_background_color
	if not color then color = fill and (highlight.compute_luminance(fill) > 0.18 and DARK_TEXT_COLOR or LIGHT_TEXT_COLOR) or colors.text_color else color = adjust_for_contrast(color, behind) end
	local at = side == "end" and x + width - grid_measures.horizontal_padding_px - layout.width or side == "middle" and x + (width - layout.width) / 2 or x + grid_measures.horizontal_padding_px
	if type(value) == "table" then
		-- A formula whose result isn't known shows its source.
		if value.discriminator == "formula" then if value.cached_value == nil then color = apply_opacity(color, 0.55) end elseif value.discriminator == "null" or value.discriminator == "nested" then color = apply_opacity(color, 0.6) else at = at end
	end
	local is_old = cell_style ~= nil and cell_style.is_outdated == true
	if is_old then color = apply_opacity(color, 0.6) end
	if height < grid_measures.row_height_px * 0.6 then return end
	if cell_style and cell_style.is_wrapped and not is_number_or_date(value, column) then
		local wrapped_layout = get_wrapped_layout(cache, grid_measures, normalize_wrapped_text(text), is_bold, side, width - 2 * grid_measures.horizontal_padding_px)
		local display_list, top = display_lists.new(), y + compute_text_top(grid_measures, cell_style, height, wrapped_layout.height)
		draw_text(display_list, wrapped_layout, x + grid_measures.horizontal_padding_px, top, color, is_old or cell_style.is_slanted == true, is_bold and grid_measures.fake_bold_offset_px or 0, halo)
		if top + wrapped_layout.height <= y + height then return list:group(display_list, {}) end
		return list:group(display_list, { clip_shape = { x = x, y = y, width = width, height = height } })
	end
	local line_high = 2 * (grid_measures.row_height_px / 2 - grid_measures.vertical_padding_px)
	draw_text(list, layout, at, y + compute_text_top(grid_measures, cell_style, height, line_high) + line_high / 2 + grid_measures.baseline_offset_px - get_first_baseline(layout), color, is_old or cell_style ~= nil and cell_style.is_slanted == true, is_bold and grid_measures.fake_bold_offset_px or 0, halo)
end

-- Draws the arrow that shows how a column is sorted.
local function draw_sort_arrow(display_list, x, y, size, is_descending, color)
	--: is(display_list, display_lists.DisplayList); is(x, Number); is(y, Number); is(size, Number); is(is_descending, Boolean); is(color, Number)
	--: returns()
	local a, b = is_descending and y or y + size / 2, is_descending and y + size / 2 or y
	display_list:stroke({ x, a, x + size / 2, b, x + size, a }, 1.6, color)
end

-- Draws the mark in the corner of a cell with an unsaved change.
local function draw_change_corner(display_list, x, y, size, color)
	--: is(display_list, display_lists.DisplayList); is(x, Number); is(y, Number); is(size, Number); is(color, Number)
	--: returns()
	for i = 0, size - 1 do display_list:fill(x + i, y + i, size - i, 1, color) end
end
-- Marks cells whose value in the file has changed since they were edited here.
local CONFLICT_COLOR = 0xffe0702a
local function get_change_color(row, colors)
	--: is(row, tables.Row); is(colors, Colors)
	--: returns(Optional(Number))
	local unsaved = row.unsaved
	if not unsaved then return nil end
	return next(unsaved.conflicting_values_by_column) ~= nil and CONFLICT_COLOR or colors.accent_color
end

-- Regions ---------------------------------------------------------------------------------------------------------------------------

local function get_cell_content(line, column_index)
	--: is(line, grids.GridLine); is(column_index, Number)
	--: returns(Optional(tables.Value), Optional(tables.CellStyle), String)
	local row, first = line.row, line.first_value_column
	local fixed = line.frozen_row
	if column_index < first and fixed then row, first = fixed, 1 end
	local cell_styles = row.cell_styles
	return row.values[column_index - first + 1], cell_styles and cell_styles[column_index - first + 1], grids.get_cell_text(row, column_index, first)
end

-- Converts a width to whole pixels, so that all lines between columns look the same.
local function letters_to_px(grid_measures, width_in_letters)
	--: is(grid_measures, GridMeasures); is(width_in_letters, Number)
	--: returns(Number)
	return floor(width_in_letters * grid_measures.digit_width_px + 0.5)
end
local function compute_column_x_and_width(self, visible_column, region)
	--: is(self, GridView); is(visible_column, grids.VisibleColumn); is(region, GridRegion)
	--: returns(Number, Number)
	local measures, from = self.measures, visible_column.is_frozen and 0 or self.grid.scroll_left
	local x = letters_to_px(measures, visible_column.x + from)
	return x - letters_to_px(measures, from) - region.content_x, letters_to_px(measures, visible_column.x + from + visible_column.width) - x
end

-- Which sides of a selected cell are at the edge of the selection.
--: OutlinedSides = { above = Boolean, below = Boolean, left = Boolean, right = Boolean }
local ALL_SIDES = { above = true, below = true, left = true, right = true } --: is(ALL_SIDES, OutlinedSides)

local function draw_selection_background(display_list, colors, x, y, width, height, outlined_sides)
	--: is(display_list, display_lists.DisplayList); is(colors, Colors); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(outlined_sides, OutlinedSides)
	--: returns()
	local chosen = colors.selection_highlight
	if not chosen then return display_list:fill(x, y, width, height, apply_opacity(colors.accent_color, 0.16)) end
	display_list:fill(x, y, width, height, chosen.background_color)
	if outlined_sides.above then display_list:fill(x, y, width, 1, chosen.outline_color) end
	if outlined_sides.below then display_list:fill(x, y + height - 1, width, 1, chosen.outline_color) end
	if outlined_sides.left then display_list:fill(x, y, 1, height, chosen.outline_color) end
	if outlined_sides.right then display_list:fill(x + width - 1, y, 1, height, chosen.outline_color) end
end

local function draw_column_labels(self, display_list, region)
	--: is(self, GridView); is(display_list, display_lists.DisplayList); is(region, GridRegion)
	--: returns()
	local measures, colors, height = self.measures, self.resolved_colors, region.height
	display_list:fill(0, 0, region.width, height, apply_opacity(colors.text_color, 0.045))
	for _, column in ipairs(region.columns) do
		local x, width = compute_column_x_and_width(self, column, region)
		if self.is_rtl then x = region.width - x - width end
		if column.is_selected then draw_selection_background(display_list, colors, x, 0, width, height, ALL_SIDES) end
		local name, letter = column.column.name, column.column.letter
		local room = width - 2 * measures.horizontal_padding_px
		if column.sort_order or self.hovered_header_index == column.index then
			-- Make the arrow brighter if a press sorts by this column. If the column isn't sorted, show the order that a press would
			-- create.
			local is_at = self.hovered_header_index == column.index
			if is_at then display_list:round_rect(x + width - measures.horizontal_padding_px - SORT_ARROW_SIZE_PX - 4, 2, SORT_ARROW_SIZE_PX + 8, height - 5, 4, apply_opacity(colors.text_color, 0.12)) end
			draw_sort_arrow(display_list, x + width - measures.horizontal_padding_px - SORT_ARROW_SIZE_PX, height / 2 - 2, SORT_ARROW_SIZE_PX, column.sort_order ~= nil and column.sort_order.is_descending, column.sort_order and colors.accent_color or apply_opacity(colors.text_color, 0.6))
			room = room - SORT_ARROW_SIZE_PX - 3
		end
		if name ~= "" then
			local layout = get_line_layout(self.text_layout_cache, measures, normalize_single_line_text(name), true, max(0, room))
			draw_text(display_list, layout, x + measures.horizontal_padding_px, height / 2 + measures.baseline_offset_px - get_first_baseline(layout), colors.text_color, false, measures.fake_bold_offset_px, colors.text_halo)
			room = room - layout.width - measures.horizontal_padding_px
		end
		if letter and (name == "" or room > 2 * measures.digit_width_px) then
			local layout = get_line_layout(self.text_layout_cache, measures, letter, false, nil)
			local at = name == "" and x + (width - layout.width) / 2 or x + measures.horizontal_padding_px + (width - 2 * measures.horizontal_padding_px - room) + room - layout.width
			display_list:text(layout, at, height / 2 + measures.baseline_offset_px - get_first_baseline(layout), apply_opacity(colors.text_color, colors.text_halo and 0.8 or name == "" and 0.7 or 0.4), nil, colors.text_halo)
		end
		display_list:fill(self.is_rtl and x or x + width - 1, 0, 1, height, apply_opacity(colors.text_color, 0.12))
	end
	display_list:fill(0, height - 1, region.width, 1, apply_opacity(colors.text_color, 0.2))
end

local function draw_row_numbers(self, display_list, region)
	--: is(self, GridView); is(display_list, display_lists.DisplayList); is(region, GridRegion)
	--: returns()
	local measures, colors, grid = self.measures, self.resolved_colors, self.grid
	display_list:fill(0, 0, region.width, region.height, apply_opacity(colors.text_color, 0.045))
	for _, row in ipairs(region.rows) do
		local y, number = row.y * measures.row_height_px - region.content_y, row.line.row.number
		local height = row.height * measures.row_height_px
		if grid:is_row_selected(row.line) then draw_selection_background(display_list, colors, 0, y, region.width, height, ALL_SIDES) end
		if number and height >= measures.row_height_px * 0.6 then
			local layout = get_line_layout(self.text_layout_cache, measures, ("%d"):format(number), false, nil)
			display_list:text(layout, self.is_rtl and measures.horizontal_padding_px or region.width - measures.horizontal_padding_px - layout.width, y + height / 2 + measures.baseline_offset_px - get_first_baseline(layout), apply_opacity(colors.text_color, colors.text_halo and 0.8 or 0.5), nil, colors.text_halo)
		end
		local mark = get_change_color(row.line.row, colors)
		if mark then display_list:fill(self.is_rtl and 0 or region.width - 4, y, 3, height - 1, mark) end
		if row.line.is_after_hidden then display_list:fill(0, y - 1, region.width, 2, apply_opacity(colors.text_color, 0.4)) end
	end
	display_list:fill(self.is_rtl and 0 or region.width - 1, 0, 1, region.height, apply_opacity(colors.text_color, 0.2))
end

-- covered_cells: the visible cells that belong to a merged cell. range_by_cell: the merged cell that a visible cell represents. Both use
-- "row column" as keys.
--: VisibleMergedCells = { covered_cells = Set(String), range_by_cell = Map(String, tables.MergedCellRange) }
local function find_visible_merged_cells(region, merged_ranges)
	--: is(region, GridRegion); is(merged_ranges, List(tables.MergedCellRange))
	--: returns(VisibleMergedCells)
	local out, first, last = { covered_cells = {}, range_by_cell = {} }, region.rows[1], region.rows[#region.rows]
	--: is(out, VisibleMergedCells)
	local left, right = region.columns[1], region.columns[#region.columns]
	local from, to = first and first.line.row.number, last and last.line.row.number
	if not from or not to or not left or not right then return out end
	for _, merged_cell_range in ipairs(merged_ranges) do
		if merged_cell_range.from_number <= to and merged_cell_range.to_number >= from and merged_cell_range.from_column <= right.index and merged_cell_range.to_column >= left.index then
			for row = max(from, merged_cell_range.from_number), min(to, merged_cell_range.to_number) do for column = max(left.index, merged_cell_range.from_column), min(right.index, merged_cell_range.to_column) do out.covered_cells[row .. " " .. column] = true end end
			-- If only a part of a merged cell is visible, its first visible cell represents it.
			out.range_by_cell[max(from, merged_cell_range.from_number) .. " " .. max(left.index, merged_cell_range.from_column)] = merged_cell_range
		end
	end
	return out
end

local function draw_cells(self, list, region, is_focused)
	--: is(self, GridView); is(list, display_lists.DisplayList); is(region, GridRegion); is(is_focused, Boolean)
	--: returns()
	local measures, colors, grid, visible_cells = self.measures, self.resolved_colors, self.grid, self.visible_cells
	if not visible_cells then return end
	local rule, areas, offsets = apply_opacity(colors.text_color, 0.09), find_visible_merged_cells(region, visible_cells.merged_ranges), grid.column_offsets
	local function place(x, width)
		--: is(x, Number); is(width, Number)
		--: returns(Number)
		return self.is_rtl and region.width - x - width or x
	end
	local active, box = visible_cells.active_cell, nil
	--: is(box, Optional(Function({}, {})))
	local function sides_of(k, i)
		--: is(k, Number); is(i, Number)
		--: returns(Optional(OutlinedSides))
		local row, visible_column = region.rows[k], region.columns[i]
		if not row or not visible_column then return nil end
		local above, below, before, after = region.rows[k - 1], region.rows[k + 1], region.columns[i - 1], region.columns[i + 1]
		local x, width = compute_column_x_and_width(self, visible_column, region)
		local y = row.y * measures.row_height_px - region.content_y
		-- Without a neighbor, the cell is the first or last one of all, or it isn't known here whether the selection continues.
		local function ends(neighbor, is_outermost)
			--: is(neighbor, Optional(Boolean)); is(is_outermost, Boolean)
			--: returns(Boolean)
			if neighbor == nil then return is_outermost end
			return not neighbor
		end
		local is_first, is_last = ends(before and grid:is_cell_selected(row.line, before.index), visible_column.x == 0), ends(after and grid:is_cell_selected(row.line, after.index), x + width < region.width)
		return { above = ends(above and grid:is_cell_selected(above.line, visible_column.index), row.y == 0), below = ends(below and grid:is_cell_selected(below.line, visible_column.index), y + row.height * measures.row_height_px < region.height),
			left = self.is_rtl and is_last or not self.is_rtl and is_first, right = self.is_rtl and is_first or not self.is_rtl and is_last }
	end
	-- Draw opaque backgrounds first, because text can extend over the empty cells next to it.
	if colors.selection_highlight then
		for k, row in ipairs(region.rows) do
			for i, column in ipairs(region.columns) do
				local sides = grid:is_cell_selected(row.line, column.index) and sides_of(k, i)
				local x, width = compute_column_x_and_width(self, column, region)
				if sides then draw_selection_background(list, colors, place(x, width), row.y * measures.row_height_px - region.content_y, width, row.height * measures.row_height_px, sides) end
			end
		end
	end
	for k, row in ipairs(region.rows) do
		local y, line, height = row.y * measures.row_height_px - region.content_y, row.line, row.height * measures.row_height_px
		local open = {}
		--: is(open, Set(Number))
		for i, column in ipairs(region.columns) do
			local x, w = compute_column_x_and_width(self, column, region)
			local h, index = height, column.index
			local top, from = y, line
			local name = (line.row.number or "") .. " " .. index
			local area = areas.range_by_cell[name]
			if areas.covered_cells[name] and not area then continue end
			if area then
				local first = line.row.number or 0
				if area.to_number > area.from_number then h, top = grid:compute_rows_height(area.from_number, area.to_number + 1) * measures.row_height_px, y - grid:compute_rows_height(area.from_number, first) * measures.row_height_px end
				x = x - letters_to_px(measures, offsets[index] or 0) + letters_to_px(measures, offsets[area.from_column] or 0)
				w = letters_to_px(measures, offsets[area.to_column + 1] or 0) - letters_to_px(measures, offsets[area.from_column] or 0)
				index = area.from_column
				if first ~= area.from_number then from = grid:find_line_by_row_number(area.from_number) or line end
			end
			local value, look, text = get_cell_content(from, index)
			local own_fill = look and look.fill
			local is_chosen = grid:is_cell_selected(line, column.index)
			if own_fill and not (is_chosen and colors.selection_highlight) then list:fill(place(x, w), top, w, h, own_fill) end
			-- The other backgrounds are already drawn.
			if is_chosen and (area or not colors.selection_highlight) then draw_selection_background(list, colors, place(x, w), top, w, h, ALL_SIDES) end
			-- Text extends over the empty cells next to it.
			local room = w
			if text ~= "" and area == nil and compute_alignment(value, look, column.column) == "start" and not is_number_or_date(value, column.column) and not (look and look.is_wrapped) then
				local width = get_line_layout(self.text_layout_cache, measures, normalize_single_line_text(text), look ~= nil and look.is_bold == true, nil).width + 2 * measures.horizontal_padding_px
				for k = i + 1, #region.columns do
					local other_visible_column = region.columns[k]
					if room >= width or not other_visible_column or areas.covered_cells[(line.row.number or "") .. " " .. other_visible_column.index] then break end
					local _, behind, others = get_cell_content(line, other_visible_column.index)
					if others ~= "" or behind and behind.fill then break end
					local _, more = compute_column_x_and_width(self, other_visible_column, region)
					open[k - 1], room = true, room + more
				end
			end
			if not open[i] then list:fill(self.is_rtl and place(x, w) or x + w - 1, top, 1, h, rule) end
			list:fill(place(x, w), top + h - 1, w, 1, rule)

			if text ~= "" then
				local at = self.is_rtl and region.width - x - room or x
				local wide = self.is_rtl and room or w
				if grid:is_cut(line, column.index) then
					local display_list = display_lists.new()
					draw_cell_text(display_list, self.text_layout_cache, measures, colors, value, look, column.column, text, at, top, wide, h, room)
					list:group(display_list, { opacity = CUT_CELL_OPACITY })
				else draw_cell_text(list, self.text_layout_cache, measures, colors, value, look, column.column, text, at, top, wide, h, room) end
			end
			local unsaved = from.row.unsaved
			if unsaved then
				local is_other = unsaved.conflicting_values_by_column[index] ~= nil
				if is_other or unsaved.columns[index] then draw_change_corner(list, place(x, w) + w - 9, top, 8, is_other and CONFLICT_COLOR or colors.accent_color) end
			end
			if active and active.key == line.row.key and active.column == column.index then
				local whole = tables.text(tables.value_or_nothing(value))
				local is_wrapped = look ~= nil and look.is_wrapped == true and not is_number_or_date(value, column.column)
				local is_cut = text ~= "" and is_wrapped and look ~= nil and get_wrapped_layout(self.text_layout_cache, measures, normalize_wrapped_text(text), look.is_bold == true, compute_alignment(value, look, column.column), w - 2 * measures.horizontal_padding_px).height > h or text ~= "" and not is_wrapped and (get_line_layout(self.text_layout_cache, measures, normalize_single_line_text(text), look ~= nil and look.is_bold == true, nil).width + 2 * measures.horizontal_padding_px > room or whole:find("[\r\n]") ~= nil)
				box = function()
					local width, height = w, h
					if is_cut then
						-- Show the whole text on top of the neighboring cells.
						local layout = text_layouts.new(#whole > 4000 and whole:sub(1, 4000):gsub("[\192-\255][\128-\191]*$", "") .. "…" or whole, measures.text_style)
						layout:set_width(max(w, min(region.width * 0.7, 60 * measures.digit_width_px)) - 2 * measures.horizontal_padding_px)
						width, height = max(w, layout.width + 2 * measures.horizontal_padding_px), max(h, min(layout.height + measures.row_height_px * 0.35, region.height))
						local left, up = max(0, min(place(x, width), region.width - width)), max(0, min(top, region.height - height))
						list:fill(left, up, width, height, colors.opaque_background_color)
						local clipped = display_lists.new()
						clipped:text(layout, left + measures.horizontal_padding_px, up + measures.row_height_px * 0.17, colors.text_color)
						list:group(clipped, { clip_shape = { x = left, y = up, width = width, height = height } })
						return list:round_rect(left, up, width, height, 2, nil, is_focused and 2 or 1, is_focused and colors.accent_color or apply_opacity(colors.text_color, 0.4))
					end
					list:round_rect(place(x, w) - 1, top - 1, w + 1, h + 1, 2, nil, is_focused and 2 or 1, is_focused and colors.accent_color or apply_opacity(colors.text_color, 0.4))
				end
			end
		end
		local mark, unsaved = get_change_color(line.row, colors), line.row.unsaved
		if unsaved and mark then
			if unsaved.discriminator == "removed" then list:fill(0, y + floor(height / 2), region.width, 1, apply_opacity(colors.text_color, 0.6)) end
			-- Without row numbers, the mark is at the edge.
			if self.row_number_width == 0 and region.content_x == 0 then list:fill(self.is_rtl and region.width - 3 or 0, y, 3, height - 1, mark) end
		end
		if line.is_after_hidden then list:fill(0, y - 1, region.width, 1, apply_opacity(colors.text_color, 0.3)) end
	end
	if box then box() end
end

local function get_region_drawing(self, region_index)
	--: is(self, GridView); is(region_index, Number)
	--: returns(elements.DrawFunction)
	local known = self.region_drawings[region_index]
	if known then return known end
	local function draw(display_list, _, _, _, status)
		--: is(display_list, display_lists.DisplayList); is(status, elements.DrawingStatus)
		local region = self.regions[region_index]
		if not region then return end
		if region.content_kind == "names" then draw_column_labels(self, display_list, region) elseif region.content_kind == "numbers" then draw_row_numbers(self, display_list, region)
		elseif region.content_kind == "corner" then
			display_list:fill(0, 0, region.width, region.height, apply_opacity(self.resolved_colors.text_color, 0.045))
			display_list:fill(0, region.height - 1, region.width, 1, apply_opacity(self.resolved_colors.text_color, 0.2))
			display_list:fill(self.is_rtl and 0 or region.width - 1, 0, 1, region.height, apply_opacity(self.resolved_colors.text_color, 0.2))
		else draw_cells(self, display_list, region, status.is_focused) end
	end
	--: is(draw, elements.DrawFunction)
	self.region_drawings[region_index] = draw
	return draw
end

-- Element ---------------------------------------------------------------------------------------------------------------------------

-- Returns the height of a row: the one in the file, or the one that wrapped text requires. In whole pixels, so that the lines between rows
-- look the same.
local function compute_line_height(self, line)
	--: is(self, GridView); is(line, grids.GridLine)
	--: returns(Number)
	local row, measures, grid = line.row, self.measures, self.grid
	local out, cell_styles, areas = row.height_in_default_rows or 1, row.cell_styles, grid.layout_details.merged
	if cell_styles and not row.is_high_fixed then
		for i, look in ipairs(cell_styles) do
			local index = line.first_value_column + i - 1
			local width, text = (grid.column_offsets[index + 1] or 0) - (grid.column_offsets[index] or 0), look.is_wrapped and grids.get_cell_text(row, index, line.first_value_column) or ""
			-- A short text without line breaks fits on one line, so it doesn't have to be measured.
			if text ~= "" and width > 0 and (#text > width * 0.6 or text:find("\n", 1, true)) and not is_number_or_date(row.values[i], grid.table.columns[index] or { id = "", name = "" }) then
				local is_merged, number = false, row.number or 0
				for _, merged_cell_range in ipairs(areas) do is_merged = is_merged or number >= merged_cell_range.from_number and number <= merged_cell_range.to_number and index >= merged_cell_range.from_column and index <= merged_cell_range.to_column end
				if not is_merged then out = max(out, (get_wrapped_layout(self.text_layout_cache, measures, normalize_wrapped_text(text), look.is_bold == true, compute_alignment(row.values[i], look, grid.table.columns[index] or { id = "", name = "" }), letters_to_px(measures, width) - 2 * measures.horizontal_padding_px).height + 2 * measures.vertical_padding_px) / measures.row_height_px) end
			end
		end
	end
	return max(1, floor(out * measures.row_height_px + 0.5)) / measures.row_height_px
end

function M.new(grid, options)
	--: is(grid, grids.Grid); is(options, GridViewOptions)
	--: returns(GridView)
	local measures, laid = compute_measures(options.user_preferences, options.thumbnail_options and options.thumbnail_options.text_size_px or options.text_size_px or DEFAULT_TEXT_SIZE_PX, options.thumbnail_options ~= nil), { layouts_by_key = {}, layout_count = 0 }
	--: is(laid, TextLayoutCache)
	local bar, across = scroll_bars.new(), scroll_bars.new()
	local self = setmetatable({ grid = grid, options = options, measures = measures, resolved_colors = options.get_colors(), is_rtl = options.user_preferences.is_right_to_left, scroll_bar_state = bar, horizontal_scroll_bar_state = across, has_fixed_size = options.thumbnail_options ~= nil, searchable_content = not options.thumbnail_options and grid:get_searchable_content() or nil, regions = {}, region_drawings = {}, visible_cells = nil, layout_signature = "", text_layout_cache = laid, width = 0, height = 0, requested_width = 0, requested_height = 0, row_number_width = 0, should_fit_content = false, control = nil, create_table_element = nil, layout_manager = nil,
		on_context_menu = nil, resized_column_index = nil, is_selecting_by_drag = false, drag_scroll_timer = nil, pointer_x = 0, pointer_y = 0, is_over_column_edge = false, hovered_header_index = nil, last_touch_input = nil, has_touch_moved = false, resize_timer = nil, edited_cell = nil, edit_field = nil, editor_box = nil, named_columns = nil, editor_layout_signature = "", editor_layout_manager = nil, editor_padding_layout = layout_functions.create_padded_layout(measures.horizontal_padding_px, floor(measures.vertical_padding_px + 0.5)) }, GridView)
	--: is(self.edited_cell, Optional(grids.CellEditState)); is(self.edit_field, Optional(text_fields.Field)); is(self.editor_box, Optional(CellEditorBox))
	--: is(self.named_columns, Optional(List(tables.Column))); is(self.editor_layout_manager, Optional(elements.LayoutManager))
	--: is(self.regions, List(GridRegion)); is(self.region_drawings, List(elements.DrawFunction)); is(self.visible_cells, Optional(grids.VisibleCells)); is(self.text_layout_cache, TextLayoutCache)
	--: is(self.control, Optional(controls.ControlProperties)); is(self.create_table_element, Optional(Function({ String }, { elements.Element })))
	--: is(self.layout_manager, Optional(elements.LayoutManager)); is(self.on_context_menu, Optional(Function({ controls.PressEvent }, {})))
	--: is(self.resized_column_index, Optional(Number)); is(self.drag_scroll_timer, Optional(timers.Timer)); is(self.last_touch_input, Optional(controls.PointerInput))
	--: is(self.resize_timer, Optional(timers.Timer)); is(self.searchable_content, Optional(search_bars.SearchableContent)); is(self.has_fixed_size, Optional(Boolean))
	grid.compute_line_height = function(line) return compute_line_height(self, line) end
	grid:update_line_heights()
	return self
end

-- Returns the size of the area for cells in pixels. The horizontal scroll bar must not cover the last row.
local function measure_cell_area(self)
	--: is(self, GridView)
	--: returns(Number, Number)
	local from, to = self.grid:get_visible_column_range()
	return max(0, self.width - self.row_number_width), max(0, self.height - self.measures.header_height_px - (to - from < 1 and not self.options.thumbnail_options and window_styles.SCROLL_BAR_WIDTH_PX or 0))
end

local function update_grid_view_size(self)
	--: is(self, GridView)
	--: returns()
	local width, height = measure_cell_area(self)
	self.grid:set_view_size(height / self.measures.row_height_px, width / self.measures.digit_width_px)
end

local function update_regions(self)
	--: is(self, GridView)
	--: returns()
	local visible_cells, measures = self.grid:get_visible_cells(), self.measures
	self.visible_cells = visible_cells
	local gutter = visible_cells.row_number_digits > 0 and not self.options.thumbnail_options and ceil(visible_cells.row_number_digits * measures.digit_width_px + 2 * measures.horizontal_padding_px) or 0
	self.row_number_width = gutter
	if self.options.thumbnail_options then
		-- The column letters that formulas use aren't useful in a preview.
		local has_names = false
		for _, column in ipairs(visible_cells.columns) do has_names = has_names or column.column.name ~= "" end
		measures.header_height_px = has_names and measures.row_height_px or 0
	end
	local w, h = measure_cell_area(self)
	local held_w, held_h = min(w, letters_to_px(measures, visible_cells.frozen_width)), min(h, visible_cells.frozen_height * measures.row_height_px)
	local fixed, moving, visible_rows, others = {}, {}, {}, {}
	--: is(fixed, List(grids.VisibleColumn)); is(moving, List(grids.VisibleColumn)); is(visible_rows, List(grids.VisibleRow))
	--: is(others, List(grids.VisibleRow))
	for _, column in ipairs(visible_cells.columns) do if column.is_frozen then fixed[#fixed + 1] = column else moving[#moving + 1] = column end end
	for _, row in ipairs(visible_cells.rows) do if row.is_frozen then visible_rows[#visible_rows + 1] = row else others[#others + 1] = row end end
	local regions = {}
	--: is(regions, List(GridRegion))
	local function add(what, x, y, width, height, columns, rows)
		--: is(what, RegionContentKind); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(columns, List(grids.VisibleColumn))
		--: is(rows, List(grids.VisibleRow))
		--: returns()
		if width <= 0 or height <= 0 then return end
		regions[#regions + 1] = { content_kind = what, x = x, y = y, width = width, height = height, columns = columns, rows = rows, content_x = max(0, x - gutter), content_y = max(0, y - measures.header_height_px) }
	end
	local x, y = gutter + held_w, measures.header_height_px + held_h
	add("cells", x, y, w - held_w, h - held_h, moving, others)
	add("cells", gutter, y, held_w, h - held_h, fixed, others)
	add("cells", x, measures.header_height_px, w - held_w, held_h, moving, visible_rows)
	add("cells", gutter, measures.header_height_px, held_w, held_h, fixed, visible_rows)
	add("names", x, 0, w - held_w, measures.header_height_px, moving, {})
	add("names", gutter, 0, held_w, measures.header_height_px, fixed, {})
	add("numbers", 0, y, gutter, h - held_h, {}, others)
	add("numbers", 0, measures.header_height_px, gutter, held_h, {}, visible_rows)
	add("corner", 0, 0, gutter, measures.header_height_px, {}, {})
	self.regions = regions
end

local function request_size_update(self, width, height)
	--: is(self, GridView); is(width, Number); is(height, Number)
	--: returns()
	if width == self.requested_width and height == self.requested_height then return end
	self.requested_width, self.requested_height = width, height
	-- An immediate update would interfere with the current layout.
	if self.resize_timer then return end
	self.resize_timer = self.options.ui_state:get_timer_queue():schedule_after(0, function()
		self.resize_timer, self.width, self.height = nil, self.requested_width, self.requested_height
		update_grid_view_size(self)
		self.grid.changes:record_change("")
	end)
end

-- Places each child in its region. The last child is the horizontal scroll bar.
local function create_grid_layout(self)
	--: is(self, GridView)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return 12 * self.measures.digit_width_px, 80 * self.measures.digit_width_px end,
		place_children = function(children, available_space)
			--: is(children, elements.LayoutChildren); is(available_space, elements.AvailableSpace)
			local all = self.measures.header_height_px + max(1, (self.grid.row_count or #self.grid.lines) - #self.grid.lines + (self.grid.line_tops[#self.grid.lines + 1] or 0)) * self.measures.row_height_px + 1 + window_styles.SCROLL_BAR_WIDTH_PX
			local thumbnail_options = self.options.thumbnail_options
			local height = thumbnail_options and thumbnail_options.height_px or self.should_fit_content and min(all, available_space.height or all) or available_space.height or all
			request_size_update(self, available_space.width, height)
			for i = 1, children.count do
				local child, region = children.get_child(i), self.regions[i]
				if region then
					child:measure(region.width, region.height)
					child:set_position(available_space.is_right_to_left and available_space.width - region.x - region.width or region.x, region.y)
				elseif i == #self.regions + 1 and self.editor_box then
					child:measure(available_space.width, height)
					child:set_position(0, 0)
				elseif i == children.count then
					child:measure(max(0, available_space.width - self.row_number_width), window_styles.SCROLL_BAR_WIDTH_PX)
					child:set_position(available_space.is_right_to_left and 0 or self.row_number_width, height - window_styles.SCROLL_BAR_WIDTH_PX)
				else
					child:measure(max(0, available_space.width - 2 * self.measures.horizontal_padding_px), nil)
					child:set_position(self.measures.horizontal_padding_px, self.measures.header_height_px + self.measures.row_height_px)
				end
			end
			return available_space.width, height
		end,
	}
end

-- Places the field that edits a cell over the cell, as wide as its text needs, with the error message below.
local function create_editor_layout(self, editor_box)
	--: is(self, GridView); is(editor_box, CellEditorBox)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, available_space)
		--: is(children, elements.LayoutChildren); is(available_space, elements.AvailableSpace)
		local all = available_space.height or 0
		local typed, problem = children.get_child(1), children.count > 1 and children.get_child(2) or nil
		local w = min(max(editor_box.width, editor_box.preferred_width), editor_box.max_width)
		local _, h = typed:measure(w, nil)
		h = max(editor_box.height, h)
		typed:measure(w, h)
		local x, y = max(0, min(editor_box.x, available_space.width - w)), max(0, min(editor_box.y, all - h))
		typed:set_position(available_space.is_right_to_left and available_space.width - x - w or x, y)
		if problem then
			local _, wish = problem:measure_intrinsic_widths()
			local width = min(available_space.width, wish)
			local _, height = problem:measure(width, nil)
			x = max(0, min(editor_box.x, available_space.width - width))
			problem:set_position(available_space.is_right_to_left and available_space.width - x - width or x, y + h + 2 + height <= all and y + h + 2 or max(0, y - height - 2))
		end
		return available_space.width, all
	end }
end

local function draw_editor_background(list, width, height, arguments)
	list:fill(0, 0, width, height, arguments[1] or 0)
	list:round_rect(0, 0, width, height, 2, nil, 2, arguments[2] or 0)
end
--: is(draw_editor_background, elements.DrawFunction)
local function draw_error_background(list, width, height, arguments) list:round_rect(0, 0, width, height, 4, arguments[1] or 0) end
--: is(draw_error_background, elements.DrawFunction)

-- Returns the field that edits a cell, or nil if no cell is being edited or the cell isn't visible.
local function create_editor_element(self)
	--: is(self, GridView)
	--: returns(Optional(elements.Element))
	local grid, measures, colors, visible_cells = self.grid, self.measures, self.resolved_colors, self.visible_cells
	local typed, column = grid.edited_cell, nil
	--: is(column, Optional(grids.VisibleColumn))
	self.editor_box = nil
	if typed ~= self.edited_cell then
		self.edited_cell, self.edit_field = typed, nil
		if typed then
			local field = text_fields.new({ text = typed.text, is_multiline = true, now_ms = grid.grid_options.event_loop.now_ms }, nil)
			field:request_focus()
			self.edit_field = field
		end
	end
	local field = self.edit_field
	if not typed or not field or not visible_cells then return nil end
	for _, one in ipairs(visible_cells.columns) do if one.index == typed.column_index then column = one end end
	for _, region in ipairs(self.regions) do
		if region.content_kind ~= "cells" or not column then continue end
		local is_in, y, height = false, nil, measures.row_height_px
		--: is(y, Optional(Number))
		for _, one in ipairs(region.columns) do is_in = is_in or one == column end
		for _, row in ipairs(region.rows) do if row.line.row.key == typed.key then y, height = row.y * measures.row_height_px - region.content_y + region.y, row.height * measures.row_height_px end end
		if is_in and y then
			local x, width = compute_column_x_and_width(self, column, region)
			local cell_styles = typed.row.cell_styles
			local look = cell_styles and cell_styles[typed.column_index - typed.first_value_column + 1]
			local at = { x = region.x + x, y = y, width = width, height = height, preferred_width = 0, max_width = look and look.is_wrapped and width or max(width, self.width - self.row_number_width) } --: is(at, CellEditorBox)
			self.editor_box = at
		end
	end
	local box = self.editor_box
	if not box then return nil end
	local editor = text_field_renderer.prepare_editor(field, measures.text_style)
	box.preferred_width = ceil(editor.layout.width) + 2 * measures.horizontal_padding_px + 2
	local is, on = text_field_renderer.create_text_field_control({ accessible_name = column and column.column.name or "", text_field = field, on_editing_ended = function(how)
		if how == "escape" then grid:cancel_cell_edit() elseif grid.edited_cell == typed then grid:finish_cell_edit(field:get_text(), "away") end
	end }), field.edited_text
	local key = is.on_key
	is.should_capture_key = function(e) return e.key_name == "tab" and not e.is_ctrl_pressed end
	is.on_key = function(e)
		if e.key_name == "enter" and not e.is_super_pressed then
			if e.is_alt_pressed or e.is_ctrl_pressed then
				on:type_text("\n")
				field:record_change()
			elseif not e.is_repeat then grid:finish_cell_edit(field:get_text(), e.is_shift_pressed and "up" or "down") end
			return true
		elseif e.key_name == "tab" and not e.is_ctrl_pressed then
			grid:finish_cell_edit(field:get_text(), e.is_shift_pressed and "left" or "right")
			return true
		end
		if key and key(e) then return true end
		-- While a cell is being edited, undo and redo apply to its text.
		return e.is_ctrl_pressed and (e.key_name == "z" or e.key_name == "y")
	end
	local text = { discriminator = "text", key = "field", text = on:text(), style = measures.text_style, color = colors.text_color, editor = editor, editor_revision = field:get_edit_revision(), highlight_revision = field:get_highlight_revision(), selection_color = apply_opacity(colors.accent_color, 0.35), caret_color = colors.text_color, control = is }
	--: is(text, elements.Element)
	local children = { { discriminator = "group", key = "cell", layout_manager = self.editor_padding_layout, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_editor_background, draw_arguments = { colors.opaque_background_color, colors.accent_color } }, text } } }
	--: is(children, List(elements.Element))
	local problem = typed.error_message
	if problem then
		children[2] = { discriminator = "group", key = "problem", layout_manager = PADDED_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_error_background, draw_arguments = { colors.text_color } }, { discriminator = "text", text = problem, style = measures.text_style, color = colors.opaque_background_color, should_fill_width = true } } }
	end
	local now = ("%g %g %g %g %g %g %d"):format(box.x, box.y, box.width, box.height, box.preferred_width, box.max_width, #children)
	local arrange = now == self.editor_layout_signature and self.editor_layout_manager or create_editor_layout(self, box)
	self.editor_layout_signature, self.editor_layout_manager = now, arrange
	return { discriminator = "group", key = "typed", layout_manager = arrange, children = children }
end

local function draw_background(list, width, height, arguments) list:fill(0, 0, width, height, arguments[1] or 0) end
--: is(draw_background, elements.DrawFunction)
local function draw_chip_background(list, width, height, arguments, status) list:round_rect(0, 0, width, height, 6, apply_opacity(arguments[1] or 0, status.is_hovered and 0.16 or 0.09)) end
--: is(draw_chip_background, elements.DrawFunction)
local function draw_horizontal_scroll_bar(list, width, height, arguments, status)
	local from, to = arguments[1] or 0, arguments[2] or 1
	if to - from >= 1 then return end
	local x, size = scroll_bars.compute_thumb_extent(from, to, width, MIN_THUMB_SIZE_PX)
	list:round_rect(x, 3, size, height - 6, 4, apply_opacity(arguments[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_horizontal_scroll_bar, elements.DrawFunction)

-- Pointer ---------------------------------------------------------------------------------------------------------------------------

-- Returns the row and column at a point, as in Grid:select_at(), and the column whose right edge is there if the point is in the header.
local function find_cell_and_edge_at(self, x, y)
	--: is(self, GridView); is(x, Number); is(y, Number)
	--: returns(Number, Number, Optional(Number))
	if self.is_rtl then x = self.width - x end
	local measures, grid = self.measures, self.grid
	local row, column = grid:find_cell_at((y - measures.header_height_px) / measures.row_height_px, (x - self.row_number_width) / measures.digit_width_px)
	local edge = nil
	--: is(edge, Optional(Number))
	local visible_cells = self.visible_cells
	if y < measures.header_height_px and visible_cells then
		for _, one in ipairs(visible_cells.columns) do if math.abs(self.row_number_width + (one.x + one.width) * measures.digit_width_px - x) <= COLUMN_EDGE_TOLERANCE_PX then edge = one.index end end
		row = 0
	end
	if x < self.row_number_width then column = 0 end
	return row, column, edge
end

-- Returns the column whose header is at a point, and whether the point is on its arrow.
local function find_header_at(self, x, y)
	--: is(self, GridView); is(x, Number); is(y, Number)
	--: returns(Optional(Number), Boolean)
	local measures, visible_cells = self.measures, self.visible_cells
	if self.is_rtl then x = self.width - x end
	if y < 0 or y >= measures.header_height_px or x < self.row_number_width or not visible_cells or self.options.thumbnail_options then return nil, false end
	for _, column in ipairs(visible_cells.columns) do
		local right = self.row_number_width + (column.x + column.width) * measures.digit_width_px
		-- Frozen columns come first and cover the others.
		if x < right and x >= self.row_number_width + column.x * measures.digit_width_px then return column.index, column.width * measures.digit_width_px > 4 * SORT_ARROW_SIZE_PX and x >= right - measures.horizontal_padding_px - SORT_ARROW_SIZE_PX - 4 and x < right - COLUMN_EDGE_TOLERANCE_PX end
	end
	return nil, false
end

local function stop_drag_scrolling(self)
	--: is(self, GridView)
	--: returns()
	local timer = self.drag_scroll_timer
	if timer then self.options.ui_state:get_timer_queue():cancel_timer(timer) end
	self.drag_scroll_timer = nil
end

local function extend_selection_to_pointer(self)
	--: is(self, GridView)
	--: returns()
	stop_drag_scrolling(self)
	local measures, x, y = self.measures, self.pointer_x, self.pointer_y
	if self.is_rtl then x = self.width - x end
	local down, right = 0, 0
	if y > self.height then down = 1 + (y - self.height) / measures.row_height_px elseif y < measures.header_height_px then down = -1 - (measures.header_height_px - y) / measures.row_height_px end
	if x > self.width then right = 2 + (x - self.width) / measures.digit_width_px elseif x < self.row_number_width then right = -2 - (self.row_number_width - x) / measures.digit_width_px end
	local area = self.grid.selected_ranges[#self.grid.selected_ranges]
	if area and area.is_columns then down = 0 end
	if area and area.is_rows then right = 0 end
	if down ~= 0 or right ~= 0 then
		self.grid:scroll_by(down, right)
		self.drag_scroll_timer = self.options.ui_state:get_timer_queue():schedule_after(DRAG_SCROLL_INTERVAL_MS, function() extend_selection_to_pointer(self) end)
	end
	local row, column = self.grid:find_cell_at((max(measures.header_height_px, min(y, self.height - 1)) - measures.header_height_px) / measures.row_height_px, (max(self.row_number_width, min(x, self.width - 1)) - self.row_number_width) / measures.digit_width_px)
	self.grid:extend_selection_to(row, column)
end

local function handle_pointer_input(self, input)
	--: is(self, GridView); is(input, controls.PointerInput)
	--: returns(Boolean)
	local grid, measures = self.grid, self.measures
	if input.discriminator == "wheel" then
		local dx, dy = input.scroll_dx, input.scroll_dy
		if input.is_shift_pressed and dx == 0 then dx, dy = dy, 0 end
		return grid:scroll_by(dy / measures.row_height_px, (self.is_rtl and -dx or dx) / measures.digit_width_px)
	end
	self.pointer_x, self.pointer_y = input.x, input.y
	if input.device == "touch" then
		local last_touch_input = self.last_touch_input
		if input.discriminator == "press" then
			self.last_touch_input, self.has_touch_moved = input, false
			return true
		elseif input.discriminator == "move" and last_touch_input then
			if not self.has_touch_moved and math.abs(input.y - last_touch_input.y) < 10 and math.abs(input.x - last_touch_input.x) < 10 then return true end
			self.has_touch_moved, self.last_touch_input = true, input
			grid:scroll_by((last_touch_input.y - input.y) / measures.row_height_px, (last_touch_input.x - input.x) * (self.is_rtl and -1 or 1) / measures.digit_width_px)
			return true
		elseif input.discriminator == "release" and last_touch_input then
			self.last_touch_input = nil
			if self.has_touch_moved then return true end
		end
	end
	if input.discriminator == "press" or input.device == "touch" and input.discriminator == "release" then
		local row, column, edge = find_cell_and_edge_at(self, input.x, input.y)
		if input.button == "right" or input.button == "middle" then return false end
		if edge then
			if input.press_count == 2 then grid:set_column_width(edge, nil) else self.resized_column_index = edge end
			return true
		end
		local header, is_arrow = find_header_at(self, input.x, input.y)
		if header and is_arrow then
			local first, own = grid.order[1], grid.table.columns[header]
			grid:sort(header, first and own and first.column == own.id and not first.is_descending and "down" or "up")
			return true
		end
		if row > #grid.lines or row == 0 and column == 0 and input.press_count > 1 then return true end
		local open_cell = grid.grid_options.open_cell
		if input.press_count == 2 and row > 0 and column > 0 and grid.can_change then
			grid:begin_cell_edit(nil)
			return true
		end
		if input.press_count == 2 and row > 0 and column > 0 and open_cell then
			local line = grid.lines[row]
			if line then open_cell(line.row.key, column) end
			return true
		end
		local selection_mode = { should_extend = input.is_shift_pressed, should_add = input.is_ctrl_pressed } --: is(selection_mode, grids.SelectionMode)
		grid:select_at(row, column, selection_mode)
		self.is_selecting_by_drag = input.device ~= "touch"
		return true
	elseif input.discriminator == "release" then
		stop_drag_scrolling(self)
		self.resized_column_index, self.is_selecting_by_drag = nil, false
		return true
	end
	local resized = self.resized_column_index
	if resized then
		local x = (self.is_rtl and self.width - input.x or input.x) - self.row_number_width
		for _, visible_column in ipairs(self.visible_cells and self.visible_cells.columns or {}) do if visible_column.index == resized then grid:set_column_width(resized, max(2, floor(x / measures.digit_width_px - visible_column.x + 0.5))) end end
	elseif self.is_selecting_by_drag then extend_selection_to_pointer(self)
	else
		local _, _, edge = find_cell_and_edge_at(self, input.x, input.y)
		if (edge ~= nil) ~= self.is_over_column_edge then
			self.is_over_column_edge = edge ~= nil
			grid.changes:record_change("")
		end
		local header = find_header_at(self, input.x, input.y)
		if header ~= self.hovered_header_index then
			self.hovered_header_index = header
			grid.changes:record_change("")
		end
	end
	return true
end

-- Returns the description of the cells for screen readers.
local function create_table_cells(self)
	--: is(self, GridView)
	--: returns(controls.TableCells)
	local grid = self.grid
	return { count_rows = function() return grid.row_count end, find_row_index = function(key)
		local index = grid:find_line_index_by_key(key)
		return index and grid:row_number_from_line_index(index) or nil
	end, find_row_key = function(row)
		local line = grid:find_line_by_absolute_row(row)
		return line and line.row.key or nil
	end, describe_cell = function(key, column)
		local index = grid:find_line_index_by_key(key)
		local line = index and grid.lines[index]
		if not line or not grid.table.columns[column] then return nil end
		local _, _, text = get_cell_content(line, column)
		local unsaved, box = line.row.unsaved, nil
		--: is(box, Optional(controls.Box))
		if unsaved then
			local other = unsaved.conflicting_values_by_column[column]
			if other ~= nil then text = text .. ", changed elsewhere to: " .. tables.text(other) elseif unsaved.discriminator == "removed" then text = text .. ", this row will be deleted" end
		end
		local visible_cells, measures = self.visible_cells, self.measures
		for _, region in ipairs(visible_cells and self.regions or {}) do
			if region.content_kind == "cells" then
				for _, row in ipairs(region.rows) do
					for _, visible_column in ipairs(row.line.row.key == key and region.columns or {}) do
						if visible_column.index == column then
							local x, width = compute_column_x_and_width(self, visible_column, region)
							x = region.x + x
							box = { x = self.is_rtl and self.width - x - width or x, y = region.y + row.y * measures.row_height_px - region.content_y, width = width, height = row.height * measures.row_height_px }
						end
					end
				end
			end
		end
		return { name = text, is_selected = grid:is_cell_selected(line, column), box = box }
	end, get_active_cell = function()
		local active = grid.active_cell
		if not active then return nil, nil end
		return active.key, active.column
	end, find_cell_at = function(x, y)
		local row, column = find_cell_and_edge_at(self, x, y)
		local line = row > 0 and column > 0 and grid.lines[row] or nil
		if not line then return nil, nil end
		return line.row.key, column
	end }
end

-- The grid whose cells were cut last. There is only one, because there is only one clipboard.
local last_cut, cut_count = nil, 0 --: is(last_cut, Optional({ id = String, grid = grids.Grid }))
-- Returns the selection in all clipboard formats. Reads it once and immediately, because the cells can change before they are pasted.
local function create_selection_data_source(self, is_cut)
	--: is(self, GridView); is(is_cut, Boolean)
	--: returns(Optional(data_exchange.DataSource))
	local grid, values, waiting, id, is_read = self.grid, nil, {}, nil, false
	--: is(id, Optional(String))
	--: is(values, Optional(results.Result(List(List(tables.Value))))); is(waiting, List(Function({}, {})))
	if #grid.selected_ranges == 0 then return nil end
	local before = last_cut
	if before then before.grid:end_cut(before.id) end
	last_cut = nil
	if is_cut then
		cut_count = cut_count + 1
		-- Make the id unique, because other instances and later runs of this program use the same clipboard.
		local new = grid.grid_options.event_loop.now_ms() .. " " .. cut_count
		if grid:begin_cut(new) then id, last_cut = new, { id = new, grid = grid } end
	end
	grid:read_selected_values(function(read)
		values = read
		if read.discriminator == "done" then is_read = true elseif read.discriminator == "failed" then grid:show_hint(read.error_message) else grid:show_hint("Not copied.") end
		if not is_read then grid:end_cut(id) end
		for _, go_on in ipairs(waiting) do go_on() end
	end)
	local types = { clipboard_cells.OWN, "text/html" }
	--: is(types, List(String))
	local text = data_exchange.create_text_source("")
	for _, one in ipairs(text.types) do types[#types + 1] = one end
	return { types = types, types_to_store = { clipboard_cells.OWN, text.types[1] or "" }, on_offer_ended = id and function()
		grid:end_cut(id)
		local now = last_cut
		if now and now.id == id then last_cut = nil end
	end or nil, provide_data = function(type_, give)
		local function go_on()
			local read = values
			if not read or read.discriminator ~= "done" then return give(nil) end
			if type_ == clipboard_cells.OWN then return give(clipboard_cells.write(read.value, id)) elseif type_ == "text/html" then return give(clipboard_cells.html(read.value)) end
			data_exchange.create_text_source(grids.text_of_values(read.value)).provide_data(type_, give)
		end
		if values then return go_on() end
		waiting[#waiting + 1] = go_on
	end }
end

-- Returns the selection for the clipboard, or nil if there is none.
-- is_cut: pasting the cells into a grid moves them. They are dimmed until then.
function GridView:create_selection_data_source(is_cut)
	--: is(is_cut, Boolean)
	--: returns(Optional(data_exchange.DataSource))
	return create_selection_data_source(self, is_cut)
end

-- Pastes the format that preserves most of the cells' properties.
function GridView:paste_data(data_offer)
	--: is(data_offer, data_exchange.DataOffer)
	--: returns()
	local grid = self.grid
	local function as_text()
		--: returns()
		data_exchange.read_text(data_offer, function(text) if text then grid:paste(text) end end)
	end
	if data_offer.types[clipboard_cells.OWN] then
		return data_offer.read(clipboard_cells.OWN, function(text)
			local rows, id = nil, nil --: is(rows, Optional(List(List(tables.Value)))); is(id, Optional(String))
			if text then rows, id = clipboard_cells.read(text) end
			local cut = last_cut
			if rows and cut and cut.id == id and cut.grid.cut_range then grid:move_cut_cells(rows, cut.grid)
			elseif rows then grid:paste_values(rows, nil) else as_text() end
		end)
	end
	if not data_offer.types["text/html"] then return as_text() end
	data_offer.read("text/html", function(text)
		local cells = text and html_cells.read(text)
		if cells then grid:paste_values(cells.rows, cells.is_typed_input) else as_text() end
	end)
end

-- Activates the cell at a point unless it's selected, as a right click does.
function GridView:select_cell_at_point(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local row, column = find_cell_and_edge_at(self, x, y)
	local line, only = self.grid.lines[row], { should_extend = false, should_add = false }
	--: is(only, grids.SelectionMode)
	if row == 0 or column == 0 or line and not self.grid:is_cell_selected(line, column) then self.grid:select_at(row, column, only) end
end

-- Enters the text of the cell that is being edited. Returns false if it isn't valid, and true otherwise, also if no cell is being edited.
function GridView:finish_cell_edit()
	--: returns(Boolean)
	local grid, field = self.grid, self.edit_field
	if grid.edited_cell and grid.edited_cell == self.edited_cell and field then grid:finish_cell_edit(field:get_text(), "stay") end
	return grid.edited_cell == nil
end

function GridView:set_text_size(text_size_px)
	--: is(text_size_px, Number)
	--: returns()
	local measures = compute_measures(self.options.user_preferences, text_size_px, false)
	self.measures, self.editor_padding_layout, self.text_layout_cache, self.layout_signature = measures, layout_functions.create_padded_layout(measures.horizontal_padding_px, floor(measures.vertical_padding_px + 0.5)), { layouts_by_key = {}, layout_count = 0 }, ""
	self.grid:update_line_heights()
	if self.width > 0 then update_grid_view_size(self) end
	self.grid.changes:record_change("")
end

-- Returns the size of the whole table in pixels, as far as it's known.
function GridView:compute_content_size()
	--: returns(Number, Number)
	local grid, measures, digits = self.grid, self.measures, self.grid:get_visible_cells().row_number_digits
	local gutter = digits > 0 and ceil(digits * measures.digit_width_px + 2 * measures.horizontal_padding_px) or 0
	return ceil(gutter + (grid.column_offsets[#grid.column_offsets] or 0) * measures.digit_width_px), ceil(measures.header_height_px + max(1, (grid.row_count or #grid.lines) - #grid.lines + (grid.line_tops[#grid.lines + 1] or 0)) * measures.row_height_px)
end

local function create_control(self)
	--: is(self, GridView)
	--: returns(controls.ControlProperties)
	return { role = "grid", table_cells = create_table_cells(self), name = self.options.accessible_name, is_focusable = true, should_capture_key = function(e) return self.grid:can_handle_key(e) end, on_focus_change = function() self.grid.is_focus_requested = false end, on_key = function(e)
		if self.is_rtl and (e.key_name == "left" or e.key_name == "right") then e.key_name = e.key_name == "left" and "right" or "left" end
		return self.grid:handle_key(e)
	end, on_pointer_input = function(p) return handle_pointer_input(self, p) end, get_copied_text = function(cut)
		local text = self.grid:copy_selection()
		-- Only clear cells that are on the clipboard.
		if cut and (text or not self.grid.can_change) then self.grid:clear_selected_cells("cut") end
		return text
	end, paste_text = function(text) self.grid:paste(text) end, create_data_source = function(cut) return create_selection_data_source(self, cut) end, paste_data_offer = function(given)
		self:paste_data(given)
	end, open_context_menu = function(p)
		local menu = self.on_context_menu
		if not menu then return end
		if p.device ~= "keyboard" then self:select_cell_at_point(p.x, p.y) end
		menu(p)
	end }
end

local function create_element(self)
	--: is(self, GridView)
	--: returns(elements.Element)
	local grid, bar, across, colors = self.grid, self.scroll_bar_state, self.horizontal_scroll_bar_state, self.options.get_colors()
	bar.changes:read("wanted")
	across.changes:read("wanted")
	self.resolved_colors = colors
	local requested_visible_start, right = bar.requested_visible_start, across.requested_visible_start
	bar.requested_visible_start, across.requested_visible_start = nil, nil
	if requested_visible_start then grid:scroll_to_row_fraction(requested_visible_start) end
	if right then grid:scroll_to_column_fraction(self.is_rtl and 1 - right - (across.visible_end - across.visible_start) or right) end
	update_regions(self)
	-- More digits may make the row numbers wider.
	if self.width > 0 then update_grid_view_size(self) end
	local from, to = grid:get_visible_row_range()
	bar:set_visible_range("grid", self.options.thumbnail_options and 0 or from, self.options.thumbnail_options and 1 or to)
	from, to = grid:get_visible_column_range()
	if self.is_rtl then from, to = 1 - to, 1 - from end
	across:set_visible_range("grid", from, to)
	local children, measures, visible_cells = {}, self.measures, self.visible_cells
	--: is(children, List(elements.Element))
	for i, _ in ipairs(self.regions) do
		-- A group doesn't clip a drawing that is its direct child.
		local inner = { discriminator = "group", layout_manager = FILL_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = get_region_drawing(self, i), draw_arguments = { grid.changes.version, colors.text_color, colors.opaque_background_color, colors.accent_color, colors.selection_highlight and colors.selection_highlight.background_color or 0, measures.digit_width_px } } } }
		--: is(inner, elements.Element)
		children[i] = { discriminator = "group", layout_manager = FILL_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { inner } }
	end
	local typed = create_editor_element(self)
	if typed then children[#children + 1] = typed end
	local said = visible_cells and (visible_cells.error_message or visible_cells.is_empty and (#grid.conditions > 0 and "No matching rows" or "Empty table")) or nil
	if not said and #grid.lines == 0 and grid.is_command_running and not self.options.thumbnail_options then said = "Loading…" end
	if said then children[#children + 1] = { discriminator = "text", key = "said", text = said, style = measures.text_style, color = apply_opacity(colors.text_color, 0.6), should_fill_width = true } end
	children[#children + 1] = { discriminator = "drawing", key = "across", width = 0, height = window_styles.SCROLL_BAR_WIDTH_PX, draw = draw_horizontal_scroll_bar, draw_arguments = { from, self.options.thumbnail_options and from + 1 or to, colors.text_color }, control = to - from < 1 and not self.options.thumbnail_options and behaviors.create_scroll_bar_control({ name = self.options.accessible_name, scroll_bar_state = across, min_thumb_length_px = MIN_THUMB_SIZE_PX, is_horizontal = true, on_track_press = function(at)
		across:scroll_to_fraction(at)
		return true
	end }) or nil }
	-- Only compute the layout again when the layout manager is a different table.
	local places = {}
	--: is(places, List(String))
	for i, region in ipairs(self.regions) do places[i] = ("%g %g %g %g"):format(region.x, region.y, region.width, region.height) end
	places[#places + 1] = typed and "typed" or ""
	places[#places + 1] = ("%g %g"):format(self.row_number_width, self.should_fit_content and (grid.row_count or #grid.lines) + (grid.line_tops[#grid.lines + 1] or 0) or 0)
	local now = table.concat(places, ",")
	local is, arrange = self.control or create_control(self), now == self.layout_signature and self.layout_manager or create_grid_layout(self)
	self.layout_signature = now
	self.control, self.layout_manager = is, arrange
	is.is_focus_requested = grid.is_focus_requested
	if self.named_columns ~= grid.table.columns then
		local names = {}
		--: is(names, List(String))
		for i, column in ipairs(grid.table.columns) do names[i] = column.name ~= "" and column.name or column.letter or column.id end
		self.named_columns, is.column_names = grid.table.columns, names
	end
	is.cursor_shape = self.is_over_column_edge and "col_resize" or nil
	local about = grid:get_status()
	is.value_text = about.column_label ~= "" and about.column_label .. (about.row_number and " " .. about.row_number or "") .. ": " .. about.cell_text or nil
	local back = { discriminator = "drawing", width = 0, height = 0, draw_arguments = { colors.background_color }, draw = draw_background }
	--: is(back, elements.Element)
	local inner = { { discriminator = "group", key = "cells", layout_manager = arrange, children = children } } --: is(inner, List(elements.Element))
	local waiting, part = grid:get_query_progress()
	if waiting then
		local text = waiting .. (part and " " .. part .. "%" or "")
		local cancel = { discriminator = "group", key = "cancel", layout_manager = PADDED_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, control = behaviors.create_button_control({ name = "Cancel", press = function() grid:cancel_query() end }), children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_chip_background, draw_arguments = { colors.opaque_background_color } }, { discriminator = "text", text = "Cancel (Esc)", style = measures.text_style, color = colors.opaque_background_color } } }
		--: is(cancel, elements.Element)
		local element = { discriminator = "group", key = "waiting", layout_manager = BOTTOM_CENTER_LAYOUT, children = { { discriminator = "group", layout_manager = PADDED_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_error_background, draw_arguments = { colors.text_color } },
			{ discriminator = "group", layout_manager = ROW_LAYOUT, children = { { discriminator = "group", layout_manager = PADDED_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_error_background, draw_arguments = { colors.text_color } }, { discriminator = "text", key = "how far", text = text, style = measures.text_style, color = colors.opaque_background_color } } }, cancel } } } } } }
		--: is(element, elements.Element)
		inner[2] = element
	end
	local cells = { discriminator = "group", key = "grid", control = not self.options.thumbnail_options and is or nil, layout_manager = FILL_LAYOUT, clip_border = { border_width_px = 0, corner_radius_px = self.options.thumbnail_options and self.options.thumbnail_options.corner_radius_px or 0 }, children = inner }
	--: is(cells, elements.Element)
	return { discriminator = "group", key = "table", layout_manager = FILL_LAYOUT, children = { back, cells } }
end

-- should_fit_content: make the element as high as its rows, up to the available height.
function GridView:create_element(key, should_fit_content)
	--: is(key, String); is(should_fit_content, Optional(Boolean))
	--: returns(elements.Element)
	self.should_fit_content = should_fit_content or false
	local own = self.create_table_element or function() return create_element(self) end
	self.create_table_element = own
	return elements.create_part(key, own)
end

M.GridView = GridView

return M
