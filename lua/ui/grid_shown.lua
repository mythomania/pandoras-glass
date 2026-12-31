-- Displays a grid (ui.grid) in a window, as a document for ui.window_renderer: drawing, and the pointer.
--
--   shown.new(grid, { person, kept, colors, name }) -> Shown. colors(): the current colors. name: its label
--     size: the text size; nil: the default
--     small: for a preview; the Grid has to be a small one. It doesn't react to the pointer or the keyboard
--   shown:element(key, grows), shown.bar, shown.searched: as in ui.window_renderer. grows: it's as high as its rows, up to the available height
--   shown.menu(): the cell that a context menu applies to: grid.active. Set by the code that provides menus; nil: no menu
--   shown:resize(size): sets the text size, in logical pixels. shown:natural() -> w, h: the size of the whole table, as far as it's known
--   shown:offered(cut) -> the selection for the clipboard, or nil. cut: pasting it in a grid moves the cells; until then they are shown dimmed
--   shown:end_typing() -> whether no cell is being edited any more: the entered value was accepted, or there was none. false if it isn't valid
--   shown:point_at(x, y): makes the cell there active, unless it's selected, as for a right click
--   Colors: ink; ground: 0 if it's transparent; halo: around text, if the contrast is too low otherwise; solid: an opaque version of the ground; accent: for the selection
--
-- Text colors from the file keep their hue, but are made lighter or darker until they're readable on their background.
local arranges = require("ui.layout_functions")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local copied = require("tables.clipboard_cells")
local copied_page = require("tables.html_cells")
local display = require("draw.display_list")
local dresses = require("ui.window_styles")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local grids = require("ui.grid")
local highlights = require("ui.highlight")
local keeping = require("ui.persistent_state")
local layouts = require("text.layout")
local property = require("search.property")
local results = require("results")
local searching = require("ui.search")
local selections = require("window.data_exchange")
local tables = require("tables.table")
local timers = require("ui.timer")
local typing = require("ui.text_field_renderer")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min
local abs = math.abs

-- chosen: for selected cells where nobody knows what is behind them; nil: the accent, seen through.
--: Colors = {
--:   selection_highlight = Optional(highlights.Highlight), ink = Number, background_color = Number, solid = Number, accent = Number,
--:   halo = Optional(display.Halo),
--: }
-- size: of its letters. high: of all of it, round: its corners; logical pixels
--: Small = { size = Number, height_px = Number, corner_radius_px = Number }
--: Options = {
--:   person = elements.UserPreferences, ui_state = keeping.UiState, colors = Function({}, { Colors }), name = String,
--:   thumbnail_options = Optional(Small), size = Optional(Number),
--: }
-- A part of the grid that is drawn at once: some of the columns and rows. what: "names", "numbers", "corner" or "cells". dx, dy: the position of its content in the grid's scrolling area, from the first column and below the names
--: Region = {
--:   what = String, x = Number, y = Number, w = Number, h = Number, columns = List(grids.SeenColumn), rows = List(grids.SeenRow),
--:   dx = Number, dy = Number,
--: }
--: extends(layouts.Layout, display.RecordableTextLayout)
-- letter: the width of a digit, line: the height of a row, pad: the space above the text in it, head: the height of the column names, base: the distance from its middle down to the baseline
-- again: the offset at which text is drawn a second time as a substitute for a missing bold font
--: Measures = {
--:   style = layouts.TextStyle, bold = layouts.TextStyle, again = Number, letter = Number, base = Number, line = Number, head = Number,
--:   gap = Number, pad = Number,
--: }
-- Cached text layouts, by style and text.
--: Box = { x = Number, y = Number, width = Number, height = Number, wanted = Number, most = Number }
--: Laid = { by = Map(String, layouts.Layout), count = Number }

local SIZE, THUMB = 14, 28
-- The distance from the edge of a column's name at which it can be dragged, and the interval for scrolling while dragging beyond the grid's edge.
local NEAR, DRAG_MS = 5, 50
-- The opacity of cells that were cut and not pasted yet.
local DIMMED = 0.4
-- The width of the arrow in a column header that sorts by the column.
local ARROW = 8
-- Text colors for cells that have a background color but no text color.
local DARK, LIGHT = 0xff1c1c1e, 0xfff4f4f5
-- The maximum number of cached layouts.
local MOST_LAID = 4000

local WHOLE, PADDED, SIDE_BY_SIDE = arranges.create_padded_layout(0, 0), arranges.create_padded_layout(8, 3), arranges.create_row_layout(6)
-- As wide as its content prefers, centered at the bottom.
local AT_BOTTOM = { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
	local child = children.get_child(1)
	local _, wish = child:measure_intrinsic_widths()
	local w, h = child:measure(math.min(room.width, wish), nil)
	child:set_position(math.floor((room.width - w) / 2), math.max(0, (room.height or h) - h - 2 * dresses.BAR))
	return room.width, room.height or h
end } --: is(AT_BOTTOM, elements.LayoutManager)

local Shown = {}
Shown.__index = Shown

local thin = dresses.thin

-- Colors ----------------------------------------------------------------------------------------------------------------------------

local function parts_of(color)
	--: is(color, Number)
	--: returns(Number, Number, Number)
	return floor(color / 65536) % 256, floor(color / 256) % 256, color % 256
end
local function linear(one)
	--: is(one, Number)
	--: returns(Number)
	one = one / 255
	return one <= 0.04045 and one / 12.92 or ((one + 0.055) / 1.055) ^ 2.4
end
-- WCAG 2.2: relative luminance and contrast ratio.
local function light_of(color)
	--: is(color, Number)
	--: returns(Number)
	local r, g, b = parts_of(color)
	return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end
local function contrast(a, b)
	--: is(a, Number); is(b, Number)
	--: returns(Number)
	local one, other = light_of(a), light_of(b)
	return (max(one, other) + 0.05) / (min(one, other) + 0.05)
end
local function mixed(a, b, part)
	--: is(a, Number); is(b, Number); is(part, Number)
	--: returns(Number)
	local r, g, c = parts_of(a)
	local x, y, z = parts_of(b)
	return 0xff000000 + floor(r + (x - r) * part + 0.5) * 65536 + floor(g + (y - g) * part + 0.5) * 256 + floor(c + (z - c) * part + 0.5)
end
local function readable(ink, ground)
	--: is(ink, Number); is(ground, Number)
	--: returns(Number)
	local to, out = light_of(ground) > 0.18 and 0xff000000 or 0xffffffff, ink
	for i = 1, 10 do
		if contrast(out, ground) >= 4.5 then return out end
		out = mixed(ink, to, i / 10)
	end
	return out
end

-- Text ------------------------------------------------------------------------------------------------------------------------------

local function base_of(layout)
	--: is(layout, layouts.Layout)
	--: returns(Number)
	local line = layout.lines[1]
	return line and line.baseline or 0
end

local function measures(person, size, is_small)
	--: is(person, elements.UserPreferences); is(size, Number); is(is_small, Boolean)
	--: returns(Measures)
	local style, bold = person.get_text_style(size), person.get_text_style(size, person.has_font_weights and 600 or nil)
	local zeros = layouts.new(("0"):rep(100), style)
	local line = ceil(zeros.height * (is_small and 1.15 or 1.35))
	return { style = style, bold = bold, again = person.has_font_weights and 0 or size / 22, letter = zeros.width / 100, base = base_of(zeros) - zeros.height / 2, line = line, head = line + 2, gap = floor(size * 0.4 + 0.5), pad = (line - zeros.height) / 2 }
end

-- The layout of a text on one line, shortened with an ellipsis if it's wider than this many pixels. nil: no limit
local function laid_in(known, m, text, is_bold, most)
	--: is(known, Laid); is(m, Measures); is(text, String); is(is_bold, Boolean); is(most, Optional(Number))
	--: returns(layouts.Layout)
	local style = is_bold and m.bold or m.style
	local first = (is_bold and "b" or "r") .. text
	local layout = known.by[first]
	if not layout then
		if known.count > MOST_LAID then known.by, known.count = {}, 0 end
		layout = layouts.new(text, style)
		known.by[first], known.count = layout, known.count + 1
	end
	if not most or layout.width <= most then return layout end
	local second = first .. "\0" .. floor(most)
	local cut = known.by[second]
	if not cut then
		local position = layout:hit_test(max(0, most - m.letter), 0)
		cut = layouts.new(text:sub(1, position):gsub("%s+$", "") .. "…", style)
		-- hit_test returns the nearest edge of a letter, which can be the one after it.
		while cut.width > most and position > 0 do
			position = layout:move_logical(position, -1)
			cut = layouts.new(text:sub(1, position) .. "…", style)
		end
		known.by[second], known.count = cut, known.count + 1
	end
	return cut
end

-- The layout of a text that is wrapped to this width.
local function wrapped_in(known, m, text, is_bold, side, width)
	--: is(known, Laid); is(m, Measures); is(text, String); is(is_bold, Boolean); is(side, String); is(width, Number)
	--: returns(layouts.Layout)
	width = max(1, floor(width))
	local name = ("w%s %s %d "):format(is_bold and "b" or "r", side, width) .. text
	local layout = known.by[name]
	if not layout then
		if known.count > MOST_LAID then known.by, known.count = {}, 0 end
		local text_style = is_bold and m.bold or m.style
		layout = layouts.new(text, { fonts = text_style.fonts, size = text_style.size, align = side == "middle" and "center" or side == "end" and "right" or nil })
		layout:set_width(width, width)
		known.by[name], known.count = layout, known.count + 1
	end
	return layout
end
local function wrappable(text)
	--: is(text, String)
	--: returns(String)
	if #text > 4000 then text = text:sub(1, 4000):gsub("[\192-\255][\128-\191]*$", "") end
	return (text:gsub("\r\n?", "\n"):gsub("[%z\1-\9\11-\31]", " "))
end

-- The text on one line, with a sign for each line end.
local function one_line(text)
	--: is(text, String)
	--: returns(String)
	if #text > 2000 then text = text:sub(1, 2000):gsub("[\192-\255][\128-\191]*$", "") end
	if text:find("[%z\1-\31]") then text = text:gsub("[\r\n]+", " ⏎ "):gsub("[%z\1-\31]", " ") end
	return text
end

-- The value itself, or the result of a formula.
local function result_of(value)
	--: is(value, Optional(tables.Value))
	--: returns(Optional(tables.Value))
	if type(value) == "table" then if value.discriminator == "formula" then return value.cached_value else return value end end
	return value
end
-- Whether a shortened version would look like a different value: numbers and dates.
local function is_measured(value, column)
	--: is(value, Optional(tables.Value)); is(column, tables.Column)
	--: returns(Boolean)
	local own = result_of(value)
	if own == nil then return false end
	local kind = tables.get_value_type(own)
	return kind == "number" or kind == "integer" or kind == "moment" or kind == "text" and column.interpreted_type ~= nil and tables.get_value_type(tables.read(own, column.interpreted_type)) ~= "text"
end

-- "start", "middle" or "end"
local function side_of(value, look, column)
	--: is(value, Optional(tables.Value)); is(look, Optional(tables.CellStyle)); is(column, tables.Column)
	--: returns(String)
	if look and look.align then return look.align end
	if is_measured(value, column) then return "end" end
	return type(result_of(value)) == "boolean" and "middle" or "start"
end

local function draw_text(list, layout, x, y, color, is_slanted, again, halo)
	--: is(list, display.DisplayList); is(layout, layouts.Layout); is(x, Number); is(y, Number); is(color, Number); is(is_slanted, Boolean)
	--: is(again, Number); is(halo, Optional(display.Halo))
	--: returns()
	-- The original goes last, because its halo would cover the copy.
	if not is_slanted then
		list:text(layout, x, y, color, nil, halo)
		if again > 0 then list:text(layout, x + again, y, color) end
		return
	end
	if again > 0 then draw_text(list, layout, x + again, y, color, is_slanted, 0, halo) end
	local display_list, base = display.new(), layout.height * 0.75
	display_list:text(layout, 0, 0, color, nil, halo)
	list:group(display_list, { transform = { a = 1, b = 0, c = -0.2, d = 1, e = x + 0.2 * base, f = y } })
end

-- The layout of a number or date. If it's wider than its cell, it has fewer decimals if the file doesn't specify a format, or else it's "####", as in spreadsheets.
local function fitted(known, m, value, look, text, is_bold, most)
	--: is(known, Laid); is(m, Measures); is(value, Optional(tables.Value)); is(look, Optional(tables.CellStyle)); is(text, String)
	--: is(is_bold, Boolean); is(most, Number)
	--: returns(layouts.Layout)
	local whole, own = laid_in(known, m, text, is_bold, nil), result_of(value)
	if whole.width <= most then return whole end
	if look and not look.text and type(own) == "number" and abs(own) < 1e9 then
		local digits = #(text:match("^%-?%d+%.(%d+)$") or "")
		for left = min(digits, 9) - 1, 1, -1 do
			local rounded = floor(abs(own) * 10 ^ left + 0.5) / 10 ^ left
			if rounded == 0 then break end
			local layout = laid_in(known, m, (own < 0 and "-" or "") .. tables.text(rounded), is_bold, nil)
			if layout.width <= most then return layout end
		end
	end
	local sign = laid_in(known, m, "#", is_bold, nil).width
	return laid_in(known, m, ("#"):rep(max(1, min(200, floor(most / sign)))), is_bold, nil)
end

-- The distance from the top of a cell to a text with this height.
local function down_in(m, look, h, height)
	--: is(m, Measures); is(look, Optional(tables.CellStyle)); is(h, Number); is(height, Number)
	--: returns(Number)
	if h <= m.line then return (h - height) / 2 end
	local upright = look and look.upright
	-- If it doesn't fit, show its beginning.
	return height > h - m.pad and m.pad or upright == "top" and m.pad or upright == "middle" and (h - height) / 2 or h - height - m.pad
end

local function draw_value(list, known, m, colors, value, look, column, text, x, y, w, h, room)
	--: is(list, display.DisplayList); is(known, Laid); is(m, Measures); is(colors, Colors); is(value, Optional(tables.Value))
	--: is(look, Optional(tables.CellStyle)); is(column, tables.Column); is(text, String); is(x, Number); is(y, Number); is(w, Number)
	--: is(h, Number); is(room, Number)
	--: returns()
	local side, is_bold = side_of(value, look, column), look ~= nil and look.is_bold == true
	local most, line = max(0, (side == "start" and room or w) - 2 * m.gap), one_line(text)
	local layout = is_measured(value, column) and fitted(known, m, value, look, line, is_bold, most) or laid_in(known, m, line, is_bold, most)
	local fill, color = look and look.fill, look and look.ink or nil
	local halo = not fill and colors.halo or nil
	local behind = fill or colors.solid
	if not color then color = fill and (light_of(fill) > 0.18 and DARK or LIGHT) or colors.ink else color = readable(color, behind) end
	local at = side == "end" and x + w - m.gap - layout.width or side == "middle" and x + (w - layout.width) / 2 or x + m.gap
	if type(value) == "table" then
		-- A formula without a known result shows its source.
		if value.discriminator == "formula" then if value.cached_value == nil then color = thin(color, 0.55) end elseif value.discriminator == "null" or value.discriminator == "nested" then color = thin(color, 0.6) else at = at end
	end
	local is_old = look ~= nil and look.is_outdated == true
	if is_old then color = thin(color, 0.6) end
	if h < m.line * 0.6 then return end
	if look and look.is_wrapped and not is_measured(value, column) then
		local whole = wrapped_in(known, m, wrappable(text), is_bold, side, w - 2 * m.gap)
		local display_list, top = display.new(), y + down_in(m, look, h, whole.height)
		draw_text(display_list, whole, x + m.gap, top, color, is_old or look.is_slanted == true, is_bold and m.again or 0, halo)
		if top + whole.height <= y + h then return list:group(display_list, {}) end
		return list:group(display_list, { clip_shape = { x = x, y = y, width = w, height = h } })
	end
	local line_high = 2 * (m.line / 2 - m.pad)
	draw_text(list, layout, at, y + down_in(m, look, h, line_high) + line_high / 2 + m.base - base_of(layout), color, is_old or look ~= nil and look.is_slanted == true, is_bold and m.again or 0, halo)
end

-- An arrow that shows how a column is sorted.
local function draw_order(list, x, y, size, is_descending, color)
	--: is(list, display.DisplayList); is(x, Number); is(y, Number); is(size, Number); is(is_descending, Boolean); is(color, Number)
	--: returns()
	local a, b = is_descending and y or y + size / 2, is_descending and y + size / 2 or y
	list:stroke({ x, a, x + size / 2, b, x + size, a }, 1.6, color)
end

-- The mark in the corner of a cell with an unsaved change.
local function draw_corner(list, x, y, size, color)
	--: is(list, display.DisplayList); is(x, Number); is(y, Number); is(size, Number); is(color, Number)
	--: returns()
	for i = 0, size - 1 do list:fill(x + i, y + i, size - i, 1, color) end
end
-- The value in the file has changed since it was edited here.
local WARNS = 0xffe0702a
local function mark_of(row, colors)
	--: is(row, tables.Row); is(colors, Colors)
	--: returns(Optional(Number))
	local unsaved = row.unsaved
	if not unsaved then return nil end
	return next(unsaved.conflicting_values_by_column) ~= nil and WARNS or colors.accent
end

-- Regions ---------------------------------------------------------------------------------------------------------------------------

local function value_at(line, index)
	--: is(line, grids.Line); is(index, Number)
	--: returns(Optional(tables.Value), Optional(tables.CellStyle), String)
	local row, first = line.row, line.first
	local fixed = line.fixed
	if index < first and fixed then row, first = fixed, 1 end
	local looks = row.cell_styles
	return row.values[index - first + 1], looks and looks[index - first + 1], grids.get_cell_text(row, index, first)
end

-- Columns begin at whole pixels, so that all lines between them look the same.
local function pixels(m, letters)
	--: is(m, Measures); is(letters, Number)
	--: returns(Number)
	return floor(letters * m.letter + 0.5)
end
local function place_of(self, one, region)
	--: is(self, Shown); is(one, grids.SeenColumn); is(region, Region)
	--: returns(Number, Number)
	local m, from = self.measures, one.is_fixed and 0 or self.grid.left
	local x = pixels(m, one.x + from)
	return x - pixels(m, from) - region.dx, pixels(m, one.x + from + one.w) - x
end

-- Which sides of a selected cell have none beside it.
--: Sides = { above = Boolean, below = Boolean, left = Boolean, right = Boolean }
local EVERYWHERE = { above = true, below = true, left = true, right = true } --: is(EVERYWHERE, Sides)

local function fill_chosen(list, colors, x, y, w, h, sides)
	--: is(list, display.DisplayList); is(colors, Colors); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(sides, Sides)
	--: returns()
	local chosen = colors.selection_highlight
	if not chosen then return list:fill(x, y, w, h, thin(colors.accent, 0.16)) end
	list:fill(x, y, w, h, chosen.background_color)
	if sides.above then list:fill(x, y, w, 1, chosen.outline_color) end
	if sides.below then list:fill(x, y + h - 1, w, 1, chosen.outline_color) end
	if sides.left then list:fill(x, y, 1, h, chosen.outline_color) end
	if sides.right then list:fill(x + w - 1, y, 1, h, chosen.outline_color) end
end

local function draw_names(self, list, region)
	--: is(self, Shown); is(list, display.DisplayList); is(region, Region)
	--: returns()
	local m, colors, h = self.measures, self.colors, region.h
	list:fill(0, 0, region.w, h, thin(colors.ink, 0.045))
	for _, column in ipairs(region.columns) do
		local x, w = place_of(self, column, region)
		if self.is_rtl then x = region.w - x - w end
		if column.is_chosen then fill_chosen(list, colors, x, 0, w, h, EVERYWHERE) end
		local name, letter = column.column.name, column.column.letter
		local room = w - 2 * m.gap
		if column.order or self.sorts == column.index then
			-- Brighter when pressing it sorts. Without an order yet, it shows the one it would give.
			local is_at = self.sorts == column.index
			if is_at then list:round_rect(x + w - m.gap - ARROW - 4, 2, ARROW + 8, h - 5, 4, thin(colors.ink, 0.12)) end
			draw_order(list, x + w - m.gap - ARROW, h / 2 - 2, ARROW, column.order ~= nil and column.order.is_descending, column.order and colors.accent or thin(colors.ink, 0.6))
			room = room - ARROW - 3
		end
		if name ~= "" then
			local layout = laid_in(self.laid, m, one_line(name), true, max(0, room))
			draw_text(list, layout, x + m.gap, h / 2 + m.base - base_of(layout), colors.ink, false, m.again, colors.halo)
			room = room - layout.width - m.gap
		end
		if letter and (name == "" or room > 2 * m.letter) then
			local layout = laid_in(self.laid, m, letter, false, nil)
			local at = name == "" and x + (w - layout.width) / 2 or x + m.gap + (w - 2 * m.gap - room) + room - layout.width
			list:text(layout, at, h / 2 + m.base - base_of(layout), thin(colors.ink, colors.halo and 0.8 or name == "" and 0.7 or 0.4), nil, colors.halo)
		end
		list:fill(self.is_rtl and x or x + w - 1, 0, 1, h, thin(colors.ink, 0.12))
	end
	list:fill(0, h - 1, region.w, 1, thin(colors.ink, 0.2))
end

local function draw_numbers(self, list, region)
	--: is(self, Shown); is(list, display.DisplayList); is(region, Region)
	--: returns()
	local m, colors, grid = self.measures, self.colors, self.grid
	list:fill(0, 0, region.w, region.h, thin(colors.ink, 0.045))
	for _, row in ipairs(region.rows) do
		local y, number = row.y * m.line - region.dy, row.line.row.number
		local height = row.h * m.line
		if grid:is_row_chosen(row.line) then fill_chosen(list, colors, 0, y, region.w, height, EVERYWHERE) end
		if number and height >= m.line * 0.6 then
			local layout = laid_in(self.laid, m, ("%d"):format(number), false, nil)
			list:text(layout, self.is_rtl and m.gap or region.w - m.gap - layout.width, y + height / 2 + m.base - base_of(layout), thin(colors.ink, colors.halo and 0.8 or 0.5), nil, colors.halo)
		end
		local mark = mark_of(row.line.row, colors)
		if mark then list:fill(self.is_rtl and 0 or region.w - 4, y, 3, height - 1, mark) end
		if row.line.is_after_hidden then list:fill(0, y - 1, region.w, 2, thin(colors.ink, 0.4)) end
	end
	list:fill(self.is_rtl and 0 or region.w - 1, 0, 1, region.h, thin(colors.ink, 0.2))
end

-- Which visible cells are covered by a merged cell, and which one represents it, by "row column".
--: Areas = { parts = Set(String), at = Map(String, tables.MergedCellRange) }
local function merged_in(region, merged)
	--: is(region, Region); is(merged, List(tables.MergedCellRange))
	--: returns(Areas)
	local out, first, last = { parts = {}, at = {} }, region.rows[1], region.rows[#region.rows]
	--: is(out, Areas)
	local left, right = region.columns[1], region.columns[#region.columns]
	local from, to = first and first.line.row.number, last and last.line.row.number
	if not from or not to or not left or not right then return out end
	for _, merged_cell_range in ipairs(merged) do
		if merged_cell_range.from_number <= to and merged_cell_range.to_number >= from and merged_cell_range.from_column <= right.index and merged_cell_range.to_column >= left.index then
			for row = max(from, merged_cell_range.from_number), min(to, merged_cell_range.to_number) do for column = max(left.index, merged_cell_range.from_column), min(right.index, merged_cell_range.to_column) do out.parts[row .. " " .. column] = true end end
			-- If only a part of a merged cell is visible, its first visible cell represents it.
			out.at[max(from, merged_cell_range.from_number) .. " " .. max(left.index, merged_cell_range.from_column)] = merged_cell_range
		end
	end
	return out
end

local function draw_cells(self, list, region, is_focused)
	--: is(self, Shown); is(list, display.DisplayList); is(region, Region); is(is_focused, Boolean)
	--: returns()
	local m, colors, grid, seen = self.measures, self.colors, self.grid, self.seen
	if not seen then return end
	local rule, areas, offsets = thin(colors.ink, 0.09), merged_in(region, seen.merged), grid.offsets
	local function place(x, w)
		--: is(x, Number); is(w, Number)
		--: returns(Number)
		return self.is_rtl and region.w - x - w or x
	end
	local active, box = seen.active, nil
	--: is(box, Optional(Function({}, {})))
	local function sides_of(k, i)
		--: is(k, Number); is(i, Number)
		--: returns(Optional(Sides))
		local row, one = region.rows[k], region.columns[i]
		if not row or not one then return nil end
		local above, below, before, after = region.rows[k - 1], region.rows[k + 1], region.columns[i - 1], region.columns[i + 1]
		local x, w = place_of(self, one, region)
		local y = row.y * m.line - region.dy
		-- Without a neighbor it's the first or the last of all, or nobody knows here whether the selection goes on beyond what is seen.
		local function ends(neighbor, is_outermost)
			--: is(neighbor, Optional(Boolean)); is(is_outermost, Boolean)
			--: returns(Boolean)
			if neighbor == nil then return is_outermost end
			return not neighbor
		end
		local is_first, is_last = ends(before and grid:is_chosen(row.line, before.index), one.x == 0), ends(after and grid:is_chosen(row.line, after.index), x + w < region.w)
		return { above = ends(above and grid:is_chosen(above.line, one.index), row.y == 0), below = ends(below and grid:is_chosen(below.line, one.index), y + row.h * m.line < region.h),
			left = self.is_rtl and is_last or not self.is_rtl and is_first, right = self.is_rtl and is_first or not self.is_rtl and is_last }
	end
	-- What is opaque goes first, as a text can go on over the empty cells behind it.
	if colors.selection_highlight then
		for k, row in ipairs(region.rows) do
			for i, column in ipairs(region.columns) do
				local sides = grid:is_chosen(row.line, column.index) and sides_of(k, i)
				local x, w = place_of(self, column, region)
				if sides then fill_chosen(list, colors, place(x, w), row.y * m.line - region.dy, w, row.h * m.line, sides) end
			end
		end
	end
	for k, row in ipairs(region.rows) do
		local y, line, height = row.y * m.line - region.dy, row.line, row.h * m.line
		local open = {}
		--: is(open, Set(Number))
		for i, column in ipairs(region.columns) do
			local x, w = place_of(self, column, region)
			local h, index = height, column.index
			local top, from = y, line
			local name = (line.row.number or "") .. " " .. index
			local area = areas.at[name]
			if areas.parts[name] and not area then continue end
			if area then
				local first = line.row.number or 0
				if area.to_number > area.from_number then h, top = grid:span_high(area.from_number, area.to_number + 1) * m.line, y - grid:span_high(area.from_number, first) * m.line end
				x = x - pixels(m, offsets[index] or 0) + pixels(m, offsets[area.from_column] or 0)
				w = pixels(m, offsets[area.to_column + 1] or 0) - pixels(m, offsets[area.from_column] or 0)
				index = area.from_column
				if first ~= area.from_number then from = grid:line_numbered(area.from_number) or line end
			end
			local value, look, text = value_at(from, index)
			local own_fill = look and look.fill
			local is_chosen = grid:is_chosen(line, column.index)
			if own_fill and not (is_chosen and colors.selection_highlight) then list:fill(place(x, w), top, w, h, own_fill) end
			-- The others are filled already.
			if is_chosen and (area or not colors.selection_highlight) then fill_chosen(list, colors, place(x, w), top, w, h, EVERYWHERE) end
			-- A text goes on over the empty cells behind it.
			local room = w
			if text ~= "" and area == nil and side_of(value, look, column.column) == "start" and not is_measured(value, column.column) and not (look and look.is_wrapped) then
				local width = laid_in(self.laid, m, one_line(text), look ~= nil and look.is_bold == true, nil).width + 2 * m.gap
				for k = i + 1, #region.columns do
					local other = region.columns[k]
					if room >= width or not other or areas.parts[(line.row.number or "") .. " " .. other.index] then break end
					local _, behind, others = value_at(line, other.index)
					if others ~= "" or behind and behind.fill then break end
					local _, more = place_of(self, other, region)
					open[k - 1], room = true, room + more
				end
			end
			if not open[i] then list:fill(self.is_rtl and place(x, w) or x + w - 1, top, 1, h, rule) end
			list:fill(place(x, w), top + h - 1, w, 1, rule)

			if text ~= "" then
				local at = self.is_rtl and region.w - x - room or x
				local wide = self.is_rtl and room or w
				if grid:is_cut(line, column.index) then
					local display_list = display.new()
					draw_value(display_list, self.laid, m, colors, value, look, column.column, text, at, top, wide, h, room)
					list:group(display_list, { opacity = DIMMED })
				else draw_value(list, self.laid, m, colors, value, look, column.column, text, at, top, wide, h, room) end
			end
			local unsaved = from.row.unsaved
			if unsaved then
				local is_other = unsaved.conflicting_values_by_column[index] ~= nil
				if is_other or unsaved.columns[index] then draw_corner(list, place(x, w) + w - 9, top, 8, is_other and WARNS or colors.accent) end
			end
			if active and active.key == line.row.key and active.column == column.index then
				local whole = tables.text(tables.value_or_nothing(value))
				local is_wrapped = look ~= nil and look.is_wrapped == true and not is_measured(value, column.column)
				local is_cut = text ~= "" and is_wrapped and look ~= nil and wrapped_in(self.laid, m, wrappable(text), look.is_bold == true, side_of(value, look, column.column), w - 2 * m.gap).height > h or text ~= "" and not is_wrapped and (laid_in(self.laid, m, one_line(text), look ~= nil and look.is_bold == true, nil).width + 2 * m.gap > room or whole:find("[\r\n]") ~= nil)
				box = function()
					local width, height = w, h
					if is_cut then
						-- The whole text, above the neighboring cells.
						local layout = layouts.new(#whole > 4000 and whole:sub(1, 4000):gsub("[\192-\255][\128-\191]*$", "") .. "…" or whole, m.style)
						layout:set_width(max(w, min(region.w * 0.7, 60 * m.letter)) - 2 * m.gap)
						width, height = max(w, layout.width + 2 * m.gap), max(h, min(layout.height + m.line * 0.35, region.h))
						local left, up = max(0, min(place(x, width), region.w - width)), max(0, min(top, region.h - height))
						list:fill(left, up, width, height, colors.solid)
						local clipped = display.new()
						clipped:text(layout, left + m.gap, up + m.line * 0.17, colors.ink)
						list:group(clipped, { clip_shape = { x = left, y = up, width = width, height = height } })
						return list:round_rect(left, up, width, height, 2, nil, is_focused and 2 or 1, is_focused and colors.accent or thin(colors.ink, 0.4))
					end
					list:round_rect(place(x, w) - 1, top - 1, w + 1, h + 1, 2, nil, is_focused and 2 or 1, is_focused and colors.accent or thin(colors.ink, 0.4))
				end
			end
		end
		local mark, unsaved = mark_of(line.row, colors), line.row.unsaved
		if unsaved and mark then
			if unsaved.discriminator == "removed" then list:fill(0, y + floor(height / 2), region.w, 1, thin(colors.ink, 0.6)) end
			-- Without row numbers, the mark is at the edge.
			if self.gutter == 0 and region.dx == 0 then list:fill(self.is_rtl and region.w - 3 or 0, y, 3, height - 1, mark) end
		end
		if line.is_after_hidden then list:fill(0, y - 1, region.w, 1, thin(colors.ink, 0.3)) end
	end
	if box then box() end
end

local function draw_region(self, number)
	--: is(self, Shown); is(number, Number)
	--: returns(elements.DrawFunction)
	local known = self.draws[number]
	if known then return known end
	local function draw(list, _, _, _, status)
		--: is(list, display.DisplayList); is(status, elements.DrawingStatus)
		local region = self.regions[number]
		if not region then return end
		if region.what == "names" then draw_names(self, list, region) elseif region.what == "numbers" then draw_numbers(self, list, region)
		elseif region.what == "corner" then
			list:fill(0, 0, region.w, region.h, thin(self.colors.ink, 0.045))
			list:fill(0, region.h - 1, region.w, 1, thin(self.colors.ink, 0.2))
			list:fill(self.is_rtl and 0 or region.w - 1, 0, 1, region.h, thin(self.colors.ink, 0.2))
		else draw_cells(self, list, region, status.is_focused) end
	end
	--: is(draw, elements.DrawFunction)
	self.draws[number] = draw
	return draw
end

-- Element ---------------------------------------------------------------------------------------------------------------------------

-- The height of a row: as specified by the file, or as wrapped text requires. In whole pixels, so that lines between rows look the same.
local function high_of(self, line)
	--: is(self, Shown); is(line, grids.Line)
	--: returns(Number)
	local row, m, grid = line.row, self.measures, self.grid
	local out, looks, areas = row.height_in_default_rows or 1, row.cell_styles, grid.extras.merged
	if looks and not row.is_high_fixed then
		for i, look in ipairs(looks) do
			local index = line.first + i - 1
			local w, text = (grid.offsets[index + 1] or 0) - (grid.offsets[index] or 0), look.is_wrapped and grids.get_cell_text(row, index, line.first) or ""
			-- A short text without line ends fits on one line, so it doesn't need to be measured.
			if text ~= "" and w > 0 and (#text > w * 0.6 or text:find("\n", 1, true)) and not is_measured(row.values[i], grid.table.columns[index] or { id = "", name = "" }) then
				local is_merged, number = false, row.number or 0
				for _, merged_cell_range in ipairs(areas) do is_merged = is_merged or number >= merged_cell_range.from_number and number <= merged_cell_range.to_number and index >= merged_cell_range.from_column and index <= merged_cell_range.to_column end
				if not is_merged then out = max(out, (wrapped_in(self.laid, m, wrappable(text), look.is_bold == true, side_of(row.values[i], look, grid.table.columns[index] or { id = "", name = "" }), pixels(m, w) - 2 * m.gap).height + 2 * m.pad) / m.line) end
			end
		end
	end
	return max(1, floor(out * m.line + 0.5)) / m.line
end

function M.new(grid, options)
	--: is(grid, grids.Grid); is(options, Options)
	--: returns(Shown)
	local own, laid = measures(options.person, options.thumbnail_options and options.thumbnail_options.size or options.size or SIZE, options.thumbnail_options ~= nil), { by = {}, count = 0 }
	--: is(laid, Laid)
	local bar, across = bars.new(), bars.new()
	local self = setmetatable({ grid = grid, options = options, measures = own, colors = options.colors(), is_rtl = options.person.is_right_to_left, bar = bar, across = across, has_fixed_size = options.thumbnail_options ~= nil, searched = not options.thumbnail_options and grid:search() or nil, regions = {}, draws = {}, seen = nil, places = "", laid = laid, w = 0, h = 0, new_w = 0, new_h = 0, gutter = 0, grows = false, is = nil, make = nil, arrange = nil,
		menu = nil, resizing = nil, is_dragged = false, dragging = nil, pointer_x = 0, pointer_y = 0, is_near_edge = false, sorts = nil, finger = nil, has_moved = false, sizing = nil, typed = nil, field = nil, typed_at = nil, named = nil, typed_place = "", typed_arrange = nil, padded = arranges.create_padded_layout(own.gap, floor(own.pad + 0.5)) }, Shown)
	--: is(self.typed, Optional(grids.Typed)); is(self.field, Optional(fields.Field)); is(self.typed_at, Optional(Box))
	--: is(self.named, Optional(List(tables.Column))); is(self.typed_arrange, Optional(elements.LayoutManager))
	--: is(self.regions, List(Region)); is(self.draws, List(elements.DrawFunction)); is(self.seen, Optional(grids.Seen)); is(self.laid, Laid)
	--: is(self.is, Optional(controls.ControlProperties)); is(self.make, Optional(Function({ String }, { elements.Element })))
	--: is(self.arrange, Optional(elements.LayoutManager)); is(self.menu, Optional(Function({ controls.PressEvent }, {})))
	--: is(self.resizing, Optional(Number)); is(self.dragging, Optional(timers.Timer)); is(self.finger, Optional(controls.PointerInput))
	--: is(self.sizing, Optional(timers.Timer)); is(self.searched, Optional(searching.SearchableContent)); is(self.has_fixed_size, Optional(Boolean))
	grid.high = function(line) return high_of(self, line) end
	grid:stack()
	return self
end

-- The space for cells, in pixels. The horizontal scroll bar must not cover the last row.
local function room_of(self)
	--: is(self, Shown)
	--: returns(Number, Number)
	local from, to = self.grid:shows_across()
	return max(0, self.w - self.gutter), max(0, self.h - self.measures.head - (to - from < 1 and not self.options.thumbnail_options and dresses.BAR or 0))
end

local function tell_room(self)
	--: is(self, Shown)
	--: returns()
	local w, h = room_of(self)
	self.grid:room(h / self.measures.line, w / self.measures.letter)
end

local function lay_out(self)
	--: is(self, Shown)
	--: returns()
	local seen, m = self.grid:seen(), self.measures
	self.seen = seen
	local gutter = seen.digits > 0 and not self.options.thumbnail_options and ceil(seen.digits * m.letter + 2 * m.gap) or 0
	self.gutter = gutter
	if self.options.thumbnail_options then
		-- In a preview, the letters that formulas use for columns aren't useful.
		local has_names = false
		for _, column in ipairs(seen.columns) do has_names = has_names or column.column.name ~= "" end
		m.head = has_names and m.line or 0
	end
	local w, h = room_of(self)
	local held_w, held_h = min(w, pixels(m, seen.fixed_letters)), min(h, seen.fixed_high * m.line)
	local fixed, moving, held, others = {}, {}, {}, {}
	--: is(fixed, List(grids.SeenColumn)); is(moving, List(grids.SeenColumn)); is(held, List(grids.SeenRow))
	--: is(others, List(grids.SeenRow))
	for _, column in ipairs(seen.columns) do if column.is_fixed then fixed[#fixed + 1] = column else moving[#moving + 1] = column end end
	for _, row in ipairs(seen.rows) do if row.is_fixed then held[#held + 1] = row else others[#others + 1] = row end end
	local regions = {}
	--: is(regions, List(Region))
	local function add(what, x, y, width, height, columns, rows)
		--: is(what, String); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(columns, List(grids.SeenColumn))
		--: is(rows, List(grids.SeenRow))
		--: returns()
		if width <= 0 or height <= 0 then return end
		regions[#regions + 1] = { what = what, x = x, y = y, w = width, h = height, columns = columns, rows = rows, dx = max(0, x - gutter), dy = max(0, y - m.head) }
	end
	local x, y = gutter + held_w, m.head + held_h
	add("cells", x, y, w - held_w, h - held_h, moving, others)
	add("cells", gutter, y, held_w, h - held_h, fixed, others)
	add("cells", x, m.head, w - held_w, held_h, moving, held)
	add("cells", gutter, m.head, held_w, held_h, fixed, held)
	add("names", x, 0, w - held_w, m.head, moving, {})
	add("names", gutter, 0, held_w, m.head, fixed, {})
	add("numbers", 0, y, gutter, h - held_h, {}, others)
	add("numbers", 0, m.head, gutter, held_h, {}, held)
	add("corner", 0, 0, gutter, m.head, {}, {})
	self.regions = regions
end

local function has_room(self, w, h)
	--: is(self, Shown); is(w, Number); is(h, Number)
	--: returns()
	if w == self.new_w and h == self.new_h then return end
	self.new_w, self.new_h = w, h
	-- Updating immediately would interfere with the current layout pass.
	if self.sizing then return end
	self.sizing = self.options.ui_state:get_timer_queue():schedule_after(0, function()
		self.sizing, self.w, self.h = nil, self.new_w, self.new_h
		tell_room(self)
		self.grid.changes:record_change("")
	end)
end

-- Places each child at its region; the last one is the horizontal scroll bar.
local function arranged(self)
	--: is(self, Shown)
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return 12 * self.measures.letter, 80 * self.measures.letter end,
		place_children = function(children, room)
			--: is(children, elements.LayoutChildren); is(room, elements.AvailableSpace)
			local all = self.measures.head + max(1, (self.grid.count or #self.grid.lines) - #self.grid.lines + (self.grid.tops[#self.grid.lines + 1] or 0)) * self.measures.line + 1 + dresses.BAR
			local small = self.options.thumbnail_options
			local h = small and small.height_px or self.grows and min(all, room.height or all) or room.height or all
			has_room(self, room.width, h)
			for i = 1, children.count do
				local child, region = children.get_child(i), self.regions[i]
				if region then
					child:measure(region.w, region.h)
					child:set_position(room.is_right_to_left and room.width - region.x - region.w or region.x, region.y)
				elseif i == #self.regions + 1 and self.typed_at then
					child:measure(room.width, h)
					child:set_position(0, 0)
				elseif i == children.count then
					child:measure(max(0, room.width - self.gutter), dresses.BAR)
					child:set_position(room.is_right_to_left and 0 or self.gutter, h - dresses.BAR)
				else
					child:measure(max(0, room.width - 2 * self.measures.gap), nil)
					child:set_position(self.measures.gap, self.measures.head + self.measures.line)
				end
			end
			return room.width, h
		end,
	}
end

-- The field for editing, above its cell and as wide as needed, and the reason why a value isn't valid.
local function over_cell(self, box)
	--: is(self, Shown); is(box, Box)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return 0, 0 end, place_children = function(children, room)
		--: is(children, elements.LayoutChildren); is(room, elements.AvailableSpace)
		local all = room.height or 0
		local typed, problem = children.get_child(1), children.count > 1 and children.get_child(2) or nil
		local w = min(max(box.width, box.wanted), box.most)
		local _, h = typed:measure(w, nil)
		h = max(box.height, h)
		typed:measure(w, h)
		local x, y = max(0, min(box.x, room.width - w)), max(0, min(box.y, all - h))
		typed:set_position(room.is_right_to_left and room.width - x - w or x, y)
		if problem then
			local _, wish = problem:measure_intrinsic_widths()
			local width = min(room.width, wish)
			local _, height = problem:measure(width, nil)
			x = max(0, min(box.x, room.width - width))
			problem:set_position(room.is_right_to_left and room.width - x - width or x, y + h + 2 + height <= all and y + h + 2 or max(0, y - height - 2))
		end
		return room.width, all
	end }
end

local function draw_typed(list, w, h, args)
	list:fill(0, 0, w, h, args[1] or 0)
	list:round_rect(0, 0, w, h, 2, nil, 2, args[2] or 0)
end
--: is(draw_typed, elements.DrawFunction)
local function draw_problem(list, w, h, args) list:round_rect(0, 0, w, h, 4, args[1] or 0) end
--: is(draw_problem, elements.DrawFunction)

-- The field for editing, or nil if there is none or its cell isn't visible.
local function typed_of(self)
	--: is(self, Shown)
	--: returns(Optional(elements.Element))
	local grid, m, colors, seen = self.grid, self.measures, self.colors, self.seen
	local typed, column = grid.edited_cell, nil
	--: is(column, Optional(grids.SeenColumn))
	self.typed_at = nil
	if typed ~= self.typed then
		self.typed, self.field = typed, nil
		if typed then
			local field = fields.new({ text = typed.text, multiline = true, now_ms = grid.grid_options.event_loop.now_ms }, nil)
			field:ask()
			self.field = field
		end
	end
	local field = self.field
	if not typed or not field or not seen then return nil end
	for _, one in ipairs(seen.columns) do if one.index == typed.column then column = one end end
	for _, region in ipairs(self.regions) do
		if region.what ~= "cells" or not column then continue end
		local is_in, y, height = false, nil, m.line
		--: is(y, Optional(Number))
		for _, one in ipairs(region.columns) do is_in = is_in or one == column end
		for _, row in ipairs(region.rows) do if row.line.row.key == typed.key then y, height = row.y * m.line - region.dy + region.y, row.h * m.line end end
		if is_in and y then
			local x, w = place_of(self, column, region)
			local looks = typed.row.cell_styles
			local look = looks and looks[typed.column - typed.first + 1]
			local at = { x = region.x + x, y = y, width = w, height = height, wanted = 0, most = look and look.is_wrapped and w or max(w, self.w - self.gutter) } --: is(at, Box)
			self.typed_at = at
		end
	end
	local box = self.typed_at
	if not box then return nil end
	local ed = typing.wear(field, m.style)
	box.wanted = ceil(ed.layout.width) + 2 * m.gap + 2
	local is, on = typing.edit({ name = column and column.column.name or "", field = field, on_editing_ended = function(how)
		if how == "escape" then grid:cancel_cell_edit() elseif grid.edited_cell == typed then grid:finish(field:text(), "away") end
	end }), field.edited_text
	local key = is.on_key
	is.should_capture_key = function(e) return e.key_name == "tab" and not e.is_ctrl_pressed end
	is.on_key = function(e)
		if e.key_name == "enter" and not e.is_super_pressed then
			if e.is_alt_pressed or e.is_ctrl_pressed then
				on:type_text("\n")
				field:touched()
			elseif not e.is_repeat then grid:finish(field:text(), e.is_shift_pressed and "up" or "down") end
			return true
		elseif e.key_name == "tab" and not e.is_ctrl_pressed then
			grid:finish(field:text(), e.is_shift_pressed and "left" or "right")
			return true
		end
		if key and key(e) then return true end
		-- While a cell is edited, undo and redo apply to its text.
		return e.is_ctrl_pressed and (e.key_name == "z" or e.key_name == "y")
	end
	local text = { discriminator = "text", key = "field", text = on:text(), style = m.style, color = colors.ink, editor = ed, editor_revision = field:get_edit_revision(), highlight_revision = field:colored(), selection_color = thin(colors.accent, 0.35), caret_color = colors.ink, control = is }
	--: is(text, elements.Element)
	local children = { { discriminator = "group", key = "cell", layout_manager = self.padded, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_typed, draw_arguments = { colors.solid, colors.accent } }, text } } }
	--: is(children, List(elements.Element))
	local problem = typed.problem
	if problem then
		children[2] = { discriminator = "group", key = "problem", layout_manager = PADDED, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_problem, draw_arguments = { colors.ink } }, { discriminator = "text", text = problem, style = m.style, color = colors.solid, should_fill_width = true } } }
	end
	local now = ("%g %g %g %g %g %g %d"):format(box.x, box.y, box.width, box.height, box.wanted, box.most, #children)
	local arrange = now == self.typed_place and self.typed_arrange or over_cell(self, box)
	self.typed_place, self.typed_arrange = now, arrange
	return { discriminator = "group", key = "typed", layout_manager = arrange, children = children }
end

local function draw_back(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0) end
--: is(draw_back, elements.DrawFunction)
local function draw_chip(list, w, h, args, status) list:round_rect(0, 0, w, h, 6, thin(args[1] or 0, status.is_hovered and 0.16 or 0.09)) end
--: is(draw_chip, elements.DrawFunction)
local function draw_across(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local x, size = bars.compute_thumb_extent(from, to, w, THUMB)
	list:round_rect(x, 3, size, h - 6, 4, thin(args[3] or 0, status.is_pressed and 0.6 or status.is_hovered and 0.45 or 0.3))
end
--: is(draw_across, elements.DrawFunction)

-- Pointer ---------------------------------------------------------------------------------------------------------------------------

-- The row and column at a point, as for Grid.press, and the column whose right edge is there, if the point is in the names.
local function under(self, x, y)
	--: is(self, Shown); is(x, Number); is(y, Number)
	--: returns(Number, Number, Optional(Number))
	if self.is_rtl then x = self.w - x end
	local m, grid = self.measures, self.grid
	local row, column = grid:at((y - m.head) / m.line, (x - self.gutter) / m.letter)
	local edge = nil
	--: is(edge, Optional(Number))
	local seen = self.seen
	if y < m.head and seen then
		for _, one in ipairs(seen.columns) do if math.abs(self.gutter + (one.x + one.w) * m.letter - x) <= NEAR then edge = one.index end end
		row = 0
	end
	if x < self.gutter then column = 0 end
	return row, column, edge
end

-- The column whose header is there, and whether it's where the arrow is.
local function header_at(self, x, y)
	--: is(self, Shown); is(x, Number); is(y, Number)
	--: returns(Optional(Number), Boolean)
	local m, seen = self.measures, self.seen
	if self.is_rtl then x = self.w - x end
	if y < 0 or y >= m.head or x < self.gutter or not seen or self.options.thumbnail_options then return nil, false end
	for _, column in ipairs(seen.columns) do
		local right = self.gutter + (column.x + column.w) * m.letter
		-- Frozen columns come first, and are above the others.
		if x < right and x >= self.gutter + column.x * m.letter then return column.index, column.w * m.letter > 4 * ARROW and x >= right - m.gap - ARROW - 4 and x < right - NEAR end
	end
	return nil, false
end

local function stop_drag(self)
	--: is(self, Shown)
	--: returns()
	local timer = self.dragging
	if timer then self.options.ui_state:get_timer_queue():cancel_timer(timer) end
	self.dragging = nil
end

local function extend(self)
	--: is(self, Shown)
	--: returns()
	stop_drag(self)
	local m, x, y = self.measures, self.pointer_x, self.pointer_y
	if self.is_rtl then x = self.w - x end
	local down, right = 0, 0
	if y > self.h then down = 1 + (y - self.h) / m.line elseif y < m.head then down = -1 - (m.head - y) / m.line end
	if x > self.w then right = 2 + (x - self.w) / m.letter elseif x < self.gutter then right = -2 - (self.gutter - x) / m.letter end
	local area = self.grid.areas[#self.grid.areas]
	if area and area.is_columns then down = 0 end
	if area and area.is_rows then right = 0 end
	if down ~= 0 or right ~= 0 then
		self.grid:move(down, right)
		self.dragging = self.options.ui_state:get_timer_queue():schedule_after(DRAG_MS, function() extend(self) end)
	end
	local row, column = self.grid:at((max(m.head, min(y, self.h - 1)) - m.head) / m.line, (max(self.gutter, min(x, self.w - 1)) - self.gutter) / m.letter)
	self.grid:drag(row, column)
end

local function point(self, p)
	--: is(self, Shown); is(p, controls.PointerInput)
	--: returns(Boolean)
	local grid, m = self.grid, self.measures
	if p.discriminator == "wheel" then
		local dx, dy = p.scroll_dx, p.scroll_dy
		if p.is_shift_pressed and dx == 0 then dx, dy = dy, 0 end
		return grid:move(dy / m.line, (self.is_rtl and -dx or dx) / m.letter)
	end
	self.pointer_x, self.pointer_y = p.x, p.y
	if p.device == "touch" then
		local before = self.finger
		if p.discriminator == "press" then
			self.finger, self.has_moved = p, false
			return true
		elseif p.discriminator == "move" and before then
			if not self.has_moved and math.abs(p.y - before.y) < 10 and math.abs(p.x - before.x) < 10 then return true end
			self.has_moved, self.finger = true, p
			grid:move((before.y - p.y) / m.line, (before.x - p.x) * (self.is_rtl and -1 or 1) / m.letter)
			return true
		elseif p.discriminator == "release" and before then
			self.finger = nil
			if self.has_moved then return true end
		end
	end
	if p.discriminator == "press" or p.device == "touch" and p.discriminator == "release" then
		local row, column, edge = under(self, p.x, p.y)
		if p.button == "right" or p.button == "middle" then return false end
		if edge then
			if p.press_count == 2 then grid:set_column_width(edge, nil) else self.resizing = edge end
			return true
		end
		local header, is_arrow = header_at(self, p.x, p.y)
		if header and is_arrow then
			local first, own = grid.order[1], grid.table.columns[header]
			grid:sort(header, first and own and first.column == own.id and not first.is_descending and "down" or "up")
			return true
		end
		if row > #grid.lines or row == 0 and column == 0 and p.press_count > 1 then return true end
		local open = grid.grid_options.open
		if p.press_count == 2 and row > 0 and column > 0 and grid.can_change then
			grid:begin_cell_edit(nil)
			return true
		end
		if p.press_count == 2 and row > 0 and column > 0 and open then
			local line = grid.lines[row]
			if line then open(line.row.key, column) end
			return true
		end
		local how = { is_more = p.is_shift_pressed, is_further = p.is_ctrl_pressed } --: is(how, grids.How)
		grid:press(row, column, how)
		self.is_dragged = p.device ~= "touch"
		return true
	elseif p.discriminator == "release" then
		stop_drag(self)
		self.resizing, self.is_dragged = nil, false
		return true
	end
	local resized = self.resizing
	if resized then
		local x = (self.is_rtl and self.w - p.x or p.x) - self.gutter
		for _, one in ipairs(self.seen and self.seen.columns or {}) do if one.index == resized then grid:set_column_width(resized, max(2, floor(x / m.letter - one.x + 0.5))) end end
	elseif self.is_dragged then extend(self)
	else
		local _, _, edge = under(self, p.x, p.y)
		if (edge ~= nil) ~= self.is_near_edge then
			self.is_near_edge = edge ~= nil
			grid.changes:record_change("")
		end
		local header = header_at(self, p.x, p.y)
		if header ~= self.sorts then
			self.sorts = header
			grid.changes:record_change("")
		end
	end
	return true
end

-- Describes its cells for screen readers (controls.Cells).
local function cells_of(self)
	--: is(self, Shown)
	--: returns(controls.TableCells)
	local grid = self.grid
	return { count_rows = function() return grid.count end, find_row_index = function(key)
		local index = grid:index_called(key)
		return index and grid:row_of(index) or nil
	end, find_row_key = function(row)
		local line = grid:line_of(row)
		return line and line.row.key or nil
	end, describe_cell = function(key, column)
		local index = grid:index_called(key)
		local line = index and grid.lines[index]
		if not line or not grid.table.columns[column] then return nil end
		local _, _, text = value_at(line, column)
		local unsaved, box = line.row.unsaved, nil
		--: is(box, Optional(controls.Box))
		if unsaved then
			local other = unsaved.conflicting_values_by_column[column]
			if other ~= nil then text = text .. ", changed elsewhere to: " .. tables.text(other) elseif unsaved.discriminator == "removed" then text = text .. ", this row will be deleted" end
		end
		local seen, m = self.seen, self.measures
		for _, region in ipairs(seen and self.regions or {}) do
			if region.what == "cells" then
				for _, row in ipairs(region.rows) do
					for _, one in ipairs(row.line.row.key == key and region.columns or {}) do
						if one.index == column then
							local x, w = place_of(self, one, region)
							x = region.x + x
							box = { x = self.is_rtl and self.w - x - w or x, y = region.y + row.y * m.line - region.dy, width = w, height = row.h * m.line }
						end
					end
				end
			end
		end
		return { name = text, is_selected = grid:is_chosen(line, column), box = box }
	end, get_active_cell = function()
		local active = grid.active
		if not active then return nil, nil end
		return active.key, active.column
	end, find_cell_at = function(x, y)
		local row, column = under(self, x, y)
		local line = row > 0 and column > 0 and grid.lines[row] or nil
		if not line then return nil, nil end
		return line.row.key, column
	end }
end

-- The selection in all clipboard formats. It's read once and immediately, because the cells can have changed when it's pasted.
-- The cells that were cut last. There is only one clipboard.
local cut_last, cuts = nil, 0 --: is(cut_last, Optional({ id = String, grid = grids.Grid }))
local function offered_of(self, cut)
	--: is(self, Shown); is(cut, Boolean)
	--: returns(Optional(selections.DataSource))
	local grid, values, waiting, id, is_read = self.grid, nil, {}, nil, false
	--: is(id, Optional(String))
	--: is(values, Optional(results.Result(List(List(tables.Value))))); is(waiting, List(Function({}, {})))
	if #grid.areas == 0 then return nil end
	local before = cut_last
	if before then before.grid:end_cut(before.id) end
	cut_last = nil
	if cut then
		cuts = cuts + 1
		-- Another instance of this program, or an earlier run, doesn't use the same one.
		local new = grid.grid_options.event_loop.now_ms() .. " " .. cuts
		if grid:begin_cut(new) then id, cut_last = new, { id = new, grid = grid } end
	end
	grid:values(function(read)
		values = read
		if read.discriminator == "done" then is_read = true elseif read.discriminator == "failed" then grid:tell_hint(read.error_message) else grid:tell_hint("Not copied.") end
		if not is_read then grid:end_cut(id) end
		for _, go_on in ipairs(waiting) do go_on() end
	end)
	local types = { copied.OWN, "text/html" }
	--: is(types, List(String))
	local text = selections.create_text_source("")
	for _, one in ipairs(text.types) do types[#types + 1] = one end
	return { types = types, types_to_store = { copied.OWN, text.types[1] or "" }, on_offer_ended = id and function()
		grid:end_cut(id)
		local now = cut_last
		if now and now.id == id then cut_last = nil end
	end or nil, provide_data = function(type_, give)
		local function go_on()
			local read = values
			if not read or read.discriminator ~= "done" then return give(nil) end
			if type_ == copied.OWN then return give(copied.write(read.value, id)) elseif type_ == "text/html" then return give(copied.html(read.value)) end
			selections.create_text_source(grids.text_of_values(read.value)).provide_data(type_, give)
		end
		if values then return go_on() end
		waiting[#waiting + 1] = go_on
	end }
end

function Shown:create_clipboard_data_source(cut)
	--: is(cut, Boolean)
	--: returns(Optional(selections.DataSource))
	return offered_of(self, cut)
end

-- Pastes the format that preserves the most about the cells.
function Shown:paste_data(given)
	--: is(given, selections.DataOffer)
	--: returns()
	local grid = self.grid
	local function as_text()
		--: returns()
		selections.read_text(given, function(text) if text then grid:paste(text) end end)
	end
	if given.types[copied.OWN] then
		return given.read(copied.OWN, function(text)
			local rows, id = nil, nil --: is(rows, Optional(List(List(tables.Value)))); is(id, Optional(String))
			if text then rows, id = copied.read(text) end
			local cut = cut_last
			if rows and cut and cut.id == id and cut.grid.cut then grid:move_here(rows, cut.grid)
			elseif rows then grid:paste_values(rows, nil) else as_text() end
		end)
	end
	if not given.types["text/html"] then return as_text() end
	given.read("text/html", function(text)
		local cells = text and copied_page.read(text)
		if cells then grid:paste_values(cells.rows, cells.is_typed_input) else as_text() end
	end)
end

function Shown:point_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local row, column = under(self, x, y)
	local line, only = self.grid.lines[row], { is_more = false, is_further = false }
	--: is(only, grids.How)
	if row == 0 or column == 0 or line and not self.grid:is_chosen(line, column) then self.grid:press(row, column, only) end
end

function Shown:end_typing()
	--: returns(Boolean)
	local grid, field = self.grid, self.field
	if grid.edited_cell and grid.edited_cell == self.typed and field then grid:finish(field:text(), "stay") end
	return grid.edited_cell == nil
end

function Shown:resize(size)
	--: is(size, Number)
	--: returns()
	local own = measures(self.options.person, size, false)
	self.measures, self.padded, self.laid, self.places = own, arranges.create_padded_layout(own.gap, floor(own.pad + 0.5)), { by = {}, count = 0 }, ""
	self.grid:stack()
	if self.w > 0 then tell_room(self) end
	self.grid.changes:record_change("")
end

function Shown:natural()
	--: returns(Number, Number)
	local grid, m, digits = self.grid, self.measures, self.grid:seen().digits
	local gutter = digits > 0 and ceil(digits * m.letter + 2 * m.gap) or 0
	return ceil(gutter + (grid.offsets[#grid.offsets] or 0) * m.letter), ceil(m.head + max(1, (grid.count or #grid.lines) - #grid.lines + (grid.tops[#grid.lines + 1] or 0)) * m.line)
end

local function is_of(self)
	--: is(self, Shown)
	--: returns(controls.ControlProperties)
	return { role = "grid", table_cells = cells_of(self), name = self.options.name, is_focusable = true, should_capture_key = function(e) return self.grid:takes(e) end, on_focus_change = function() self.grid.is_focus_requested = false end, on_key = function(e)
		if self.is_rtl and (e.key_name == "left" or e.key_name == "right") then e.key_name = e.key_name == "left" and "right" or "left" end
		return self.grid:key(e)
	end, on_pointer_input = function(p) return point(self, p) end, get_copied_text = function(cut)
		local text = self.grid:copied()
		-- Only delete cells that were copied to the clipboard.
		if cut and (text or not self.grid.can_change) then self.grid:empty("cut") end
		return text
	end, paste_text = function(text) self.grid:paste(text) end, create_data_source = function(cut) return offered_of(self, cut) end, paste_data_offer = function(given)
		self:paste_data(given)
	end, open_context_menu = function(p)
		local menu = self.menu
		if not menu then return end
		if p.device ~= "keyboard" then self:point_at(p.x, p.y) end
		menu(p)
	end }
end

local function make(self)
	--: is(self, Shown)
	--: returns(elements.Element)
	local grid, bar, across, colors = self.grid, self.bar, self.across, self.options.colors()
	bar.changes:read("wanted")
	across.changes:read("wanted")
	self.colors = colors
	local down, right = bar.requested_visible_start, across.requested_visible_start
	bar.requested_visible_start, across.requested_visible_start = nil, nil
	if down then grid:go(down) end
	if right then grid:go_across(self.is_rtl and 1 - right - (across.visible_end - across.visible_start) or right) end
	lay_out(self)
	-- The row numbers may have become wider.
	if self.w > 0 then tell_room(self) end
	local from, to = grid:shows()
	bar:set_visible_range("grid", self.options.thumbnail_options and 0 or from, self.options.thumbnail_options and 1 or to)
	from, to = grid:shows_across()
	if self.is_rtl then from, to = 1 - to, 1 - from end
	across:set_visible_range("grid", from, to)
	local children, m, seen = {}, self.measures, self.seen
	--: is(children, List(elements.Element))
	for i, _ in ipairs(self.regions) do
		-- A drawing right in a group isn't cut off by it.
		local inner = { discriminator = "group", layout_manager = WHOLE, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_region(self, i), draw_arguments = { grid.changes.version, colors.ink, colors.solid, colors.accent, colors.selection_highlight and colors.selection_highlight.background_color or 0, m.letter } } } }
		--: is(inner, elements.Element)
		children[i] = { discriminator = "group", layout_manager = WHOLE, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { inner } }
	end
	local typed = typed_of(self)
	if typed then children[#children + 1] = typed end
	local said = seen and (seen.trouble or seen.is_empty and (#grid.conditions > 0 and "No matching rows" or "Empty table")) or nil
	if not said and #grid.lines == 0 and grid.is_busy and not self.options.thumbnail_options then said = "Loading…" end
	if said then children[#children + 1] = { discriminator = "text", key = "said", text = said, style = m.style, color = thin(colors.ink, 0.6), should_fill_width = true } end
	children[#children + 1] = { discriminator = "drawing", key = "across", width = 0, height = dresses.BAR, draw = draw_across, draw_arguments = { from, self.options.thumbnail_options and from + 1 or to, colors.ink }, control = to - from < 1 and not self.options.thumbnail_options and behaviors.create_scroll_bar_control({ name = self.options.name, scroll_bar_state = across, min_thumb_length_px = THUMB, is_horizontal = true, on_track_press = function(at)
		across:scroll_to_fraction(at)
		return true
	end }) or nil }
	-- The layout is only computed again if the arrangement is a different table.
	local places = {}
	--: is(places, List(String))
	for i, region in ipairs(self.regions) do places[i] = ("%g %g %g %g"):format(region.x, region.y, region.w, region.h) end
	places[#places + 1] = typed and "typed" or ""
	places[#places + 1] = ("%g %g"):format(self.gutter, self.grows and (grid.count or #grid.lines) + (grid.tops[#grid.lines + 1] or 0) or 0)
	local now = table.concat(places, ",")
	local is, arrange = self.is or is_of(self), now == self.places and self.arrange or arranged(self)
	self.places = now
	self.is, self.arrange = is, arrange
	is.is_focus_requested = grid.is_focus_requested
	if self.named ~= grid.table.columns then
		local names = {}
		--: is(names, List(String))
		for i, column in ipairs(grid.table.columns) do names[i] = column.name ~= "" and column.name or column.letter or column.id end
		self.named, is.column_names = grid.table.columns, names
	end
	is.cursor_shape = self.is_near_edge and "col_resize" or nil
	local about = grid:get_status()
	is.value_text = about.column ~= "" and about.column .. (about.number and " " .. about.number or "") .. ": " .. about.text or nil
	local back = { discriminator = "drawing", width = 0, height = 0, draw_arguments = { colors.background_color }, draw = draw_back }
	--: is(back, elements.Element)
	local inner = { { discriminator = "group", key = "cells", layout_manager = arrange, children = children } } --: is(inner, List(elements.Element))
	local waiting, part = grid:waiting()
	if waiting then
		local text = waiting .. (part and " " .. part .. "%" or "")
		local cancel = { discriminator = "group", key = "cancel", layout_manager = PADDED, clip_border = { border_width_px = 0, corner_radius_px = 0 }, control = behaviors.create_button_control({ name = "Cancel", press = function() grid:cancel() end }), children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_chip, draw_arguments = { colors.solid } }, { discriminator = "text", text = "Cancel (Esc)", style = m.style, color = colors.solid } } }
		--: is(cancel, elements.Element)
		local told = { discriminator = "group", key = "waiting", layout_manager = AT_BOTTOM, children = { { discriminator = "group", layout_manager = PADDED, clip_border = { border_width_px = 0, corner_radius_px = 0 }, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_problem, draw_arguments = { colors.ink } },
			{ discriminator = "group", layout_manager = SIDE_BY_SIDE, children = { { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_problem, draw_arguments = { colors.ink } }, { discriminator = "text", key = "how far", text = text, style = m.style, color = colors.solid } } }, cancel } } } } } }
		--: is(told, elements.Element)
		inner[2] = told
	end
	local cells = { discriminator = "group", key = "grid", control = not self.options.thumbnail_options and is or nil, layout_manager = WHOLE, clip_border = { border_width_px = 0, corner_radius_px = self.options.thumbnail_options and self.options.thumbnail_options.corner_radius_px or 0 }, children = inner }
	--: is(cells, elements.Element)
	return { discriminator = "group", key = "table", layout_manager = WHOLE, children = { back, cells } }
end

function Shown:element(own_key, grows)
	--: is(own_key, String); is(grows, Optional(Boolean))
	--: returns(elements.Element)
	self.grows = grows or false
	local own = self.make or function() return make(self) end
	self.make = own
	return elements.create_part(own_key, own)
end

M.Shown = Shown

return M
