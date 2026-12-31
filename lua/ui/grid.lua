-- Handles navigation, selection, sorting, filtering and editing in a table of any size. Doesn't depend on how the table is displayed or
-- where its rows come from (tables.Table), so windows and pages share it.
--
-- It only requests the rows and columns near the visible area. Answers arrive later and never block anything.
--
-- The keyboard shortcuts are those that the grid pattern of the ARIA Authoring Practices and spreadsheets have in common. Where these
-- differ, the grid follows ARIA.
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local json = require("web.json")
local tab_separated_cells = require("tables.tab_separated_cells")
local properties = require("search.property")
local results = require("results")
local search_bars = require("ui.search")
local tables = require("tables.table")
local json_validation = require("web.json_validation")

local M = {}

local floor, huge, max, min = math.floor, math.huge, math.max, math.min

-- copy_text: puts a text on the clipboard that copy_selection() couldn't return immediately.
-- open_cell(key, column): called for Enter and double clicks that have no other use in the cell.
-- table_writer: receives the changes. nil: the table is read-only.
-- is_small: only read and show the first rows.
-- read_only_message: the hint when the user tries to edit while editing is turned off.
-- show_message: shows a hint to the user.
-- saved_state: a previous result of serialize_state().
--: GridOptions = {
--:   event_loop = results.EventLoop, table = tables.Table, copy_text = Optional(Function({ String }, {})),
--:   open_cell = Optional(Function({ String, Number }, {})), table_writer = Optional(tables.TableEditor), is_small = Optional(Boolean),
--:   read_only_message = Optional(String), show_message = Optional(Function({ String }, {})), saved_state = Optional(json.Json),
--: }
-- A loaded row.
-- first_value_column: the column of the row's first value.
-- frozen_row: the values of the frozen columns, if `row` doesn't contain them.
-- is_after_hidden: the file hides rows directly above this one.
--: GridLine = { row = tables.Row, first_value_column = Number, frozen_row = Optional(tables.Row), is_after_hidden = Boolean }
-- The position of a cell. sort_position: that of the row, for comparing the order of rows. column: 0 for the whole row.
--: CellPosition = { key = String, sort_position = Number, row_number = Optional(Number), column = Number }
-- The cells between two cells, inclusive. is_rows: whole rows. is_columns: whole columns.
--: CellRange = { start_cell = CellPosition, end_cell = CellPosition, is_rows = Boolean, is_columns = Boolean }
-- A column that is at least partly visible. x, width: in letters, from the left edge of the visible area. is_frozen: it doesn't scroll.
--: VisibleColumn = {
--:   index = Number, x = Number, width = Number, is_frozen = Boolean, column = tables.Column, is_selected = Boolean,
--:   sort_order = Optional(tables.Order),
--: }
-- A row that is at least partly visible. y, height: in default row heights, from the top of the visible area, below the header.
--: VisibleRow = { index = Number, y = Number, height = Number, is_frozen = Boolean, line = GridLine }
-- What the grid currently shows. frozen_height, frozen_width: the size of the part that doesn't scroll. merged_ranges: empty if the rows
-- aren't in their original order.
--: VisibleCells = {
--:   columns = List(VisibleColumn), rows = List(VisibleRow), frozen_height = Number, frozen_width = Number, row_number_digits = Number,
--:   active_cell = Optional(CellPosition), merged_ranges = List(tables.MergedCellRange), error_message = Optional(String), is_empty = Boolean,
--: }
-- should_extend: extend the last range to the cell. should_add: keep the other ranges.
--: SelectionMode = { should_extend = Boolean, should_add = Boolean }
--: GridStatus = {
--:   name = String, column_label = String, row_number = Optional(Number), cell_text = String, row_count = Optional(Number), error_message = Optional(String),
--:   hint = Optional(String), omitted_content_labels = List(String),
--: }
-- The cell that is being edited. text: the initial text. column_index: the column in the table. is_new_text: the text replaces the cell's
-- content. error_message: why the entered value isn't valid.
--: CellEditState = {
--:   key = String, sort_position = Number, column_index = Number, column = tables.Column, text = String, row = tables.Row, first_value_column = Number,
--:   previous_value = tables.Value, is_new_text = Boolean, error_message = Optional(String),
--: }
-- How often a value occurs in the loaded rows, and the first of these rows.
--: ValueFrequency = { condition = properties.Condition, count = Number, first_line_index = Number }
-- Cells that will be moved to where they are pasted.
--: CutRange = { id = String, range = CellRange }
-- The cells that were copied last. If the same text is pasted, their values keep their types.
--: CopiedCells = { text = String, values = List(List(tables.Value)) }
--: GridCommand = Function({ Function({}, {}) }, {})

-- MIN_ROWS_PER_REQUEST: a request also covers at least three times the visible rows. COLUMN_MARGIN: how many columns to request on each
-- side of the visible ones. MAX_FULLY_LOADED_COLUMN_COUNT: request all columns of tables with at most this many.
local MIN_ROWS_PER_REQUEST, MAX_LOADED_LINE_COUNT, COLUMN_MARGIN, MAX_FULLY_LOADED_COLUMN_COUNT = 100, 800, 50, 200
-- In letters.
local MIN_FITTED_WIDTH, MAX_FITTED_WIDTH, MAX_THUMBNAIL_COLUMN_WIDTH, MIN_COLUMN_WIDTH = 4, 40, 14, 1
-- The maximum size of copied text, in bytes.
local MAX_COPIED_BYTES = 2 ^ 26
-- The maximum number of cells in one change.
local MAX_CHANGED_CELL_COUNT = 100000
-- How long to wait before showing what the grid is waiting for.
local PROGRESS_DELAY_MS = 400
-- The sorting and filters of the rows that are currently loaded.
--: CompletedQuery = { order = List(tables.Order), conditions = List(properties.Condition) }
-- A request for rows that haven't arrived yet.
--: QueryProgress = { query_started_at_ms = Number, percent = Optional(Number) }
local NO_CONDITIONS = {} --: is(NO_CONDITIONS, List(properties.Condition))
local NO_SHAPE = { column_widths_in_characters = {}, frozen_row_count = 0, columns_in_sight = 0, hidden = {} } --: is(NO_SHAPE, tables.Shape)
local NO_EXTRAS = { merged = {}, omitted_content_labels = {} } --: is(NO_EXTRAS, tables.TableLayoutDetails)
local NO_MERGED = {} --: is(NO_MERGED, List(tables.MergedCellRange))

local function get_column_label(column)
	--: is(column, tables.Column)
	--: returns(String)
	return column.name ~= "" and column.name or column.letter or column.id
end

local Grid = {}
Grid.__index = Grid

-- A scroll position and active cell from an earlier run of the program.
--: SavedGridPosition = { top_row_key = Optional(String), offset_below_top_row = Number, active_key = Optional(String), active_column = Number }
local function number_or_default(value, other)
	--: is(value, Optional(json.Json)); is(other, Number)
	--: returns(Number)
	return type(value) == "number" and value or other
end
local function condition_to_json(condition)
	--: is(condition, properties.Condition)
	--: returns(json.Json)
	if condition.discriminator == "not" then return { discriminator = "object", fields = { is = condition.discriminator, condition = condition_to_json(condition.condition) } } end
	if condition.discriminator == "any of" then
		local all = {}
		--: is(all, List(json.Json))
		for i, each in ipairs(condition.conditions) do all[i] = condition_to_json(each) end
		return { discriminator = "object", fields = { is = condition.discriminator, conditions = { discriminator = "list", items = all } } }
	end
	local out = { is = condition.discriminator }
	--: is(out, Map(String, json.Json))
	local name = condition.name
	if name then out.name = name end
	if condition.discriminator == "text has" or condition.discriminator == "text is" then out.text = condition.text
	elseif condition.discriminator == "number from to" then
		local min_number, max_number = condition.min_number, condition.max_number
		if min_number then out.from = min_number end
		if max_number then out.to = max_number end
	elseif condition.discriminator == "time from before" then
		local from_unix_seconds, before_unix_seconds = condition.from_unix_seconds, condition.before_unix_seconds
		if from_unix_seconds then out.from = from_unix_seconds end
		if before_unix_seconds then out.to = before_unix_seconds end
	elseif condition.discriminator == "is so" then out.is_so = condition.is_true else return { discriminator = "object", fields = out } end
	return { discriminator = "object", fields = out }
end
local function condition_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(properties.Condition)
	local f = json_validation.expect_fields(value)
	local is, said_name, said_text, from, to = json_validation.expect_text(f.is), f.name, f.text, f.from, f.to
	local name, text = type(said_name) == "string" and said_name or nil, type(said_text) == "string" and said_text or ""
	if is == "not" then return { discriminator = "not", condition = condition_from_json(f.condition) } end
	if is == "any of" then
		local all = {}
		--: is(all, List(properties.Condition))
		for i, each in ipairs(json_validation.expect_items(f.conditions)) do all[i] = condition_from_json(each) end
		return { discriminator = "any of", conditions = all }
	end
	if is == "has" then return { discriminator = "has", name = name or "" }
	elseif is == "text is" then return { discriminator = "text is", name = name, text = text }
	elseif is == "number from to" then return { discriminator = "number from to", name = name, min_number = type(from) == "number" and from or nil, max_number = type(to) == "number" and to or nil }
	elseif is == "time from before" then return { discriminator = "time from before", name = name, from_unix_seconds = type(from) == "number" and from or nil, before_unix_seconds = type(to) == "number" and to or nil }
	elseif is == "is so" then return { discriminator = "is so", name = name, is_true = f.is_so == true } end
	return { discriminator = "text has", name = name, text = text }
end

local function restore_saved_state(self, saved)
	--: is(self, Grid); is(saved, json.Json)
	--: returns()
	pcall(function()
		local f = json_validation.expect_fields(saved)
		local order, conditions = {}, {}
		--: is(order, List(tables.Order)); is(conditions, List(properties.Condition))
		for _, one in ipairs(json_validation.expect_items(f.order)) do
			local own = json_validation.expect_fields(one)
			for _, column in ipairs(self.table.columns) do if column.id == own.column then order[#order + 1] = { column = column.id, is_descending = own.is_descending == true } end end
		end
		for i, one in ipairs(json_validation.expect_items(f.conditions)) do conditions[i] = condition_from_json(one) end
		self.order, self.conditions = order, conditions
		for index, wide in pairs(json_validation.expect_fields(f.widths)) do
			local at = tonumber(index)
			if at and type(wide) == "number" and wide >= MIN_COLUMN_WIDTH then self.chosen_widths[at] = wide end
		end
		self.scroll_left = max(0, number_or_default(f.left, 0))
		local top, active = f.top, f.active
		local from_saved = { top_row_key = type(top) == "string" and top or nil, offset_below_top_row = number_or_default(f.below, 0), active_key = type(active) == "string" and active or nil, active_column = max(1, floor(number_or_default(f.column, 1))) } --: is(from_saved, SavedGridPosition)
		self.from_saved = from_saved
	end)
end

-- Fields of the grid that need an explanation:
-- changes: reports "" when anything visible changes, and "about" when a result of get_status() changes.
-- lines: the loaded rows, without gaps. line_tops: where each line starts and the last one ends, in default row heights from the top of the
-- first line. is_first, is_last: whether the lines include the first and the last row of the table. start_fraction, end_fraction: the part
-- of all rows that the lines cover.
-- scroll_top: in default row heights from the first line. scroll_left: in letters. column_offsets: where each column starts and the last
-- one ends.
-- first_column, last_column: the requested columns.
-- command_queue: the pending commands, which run in order. query_number: increases with each new query, so that late answers to earlier
-- ones are ignored.
-- row_count: how many rows match the filters. total_row_count: how many rows the table has. Both are nil while they aren't known.
-- edited_cell: nil if no cell is being edited.
-- pending_change_count: more than 0 while rows are being read for a change. The change can't be saved before that.
-- compute_line_height: set by the view. Returns the height of a line in default row heights. nil: all lines have the default height. After
-- its results change, call update_line_heights().
function M.new(options)
	--: is(options, GridOptions)
	--: returns(Grid)
	local self = setmetatable({ grid_options = options, table = options.table, changes = change_tracking.new(), order = {}, conditions = NO_CONDITIONS, lines = {}, frozen_lines = {}, scroll_top = 0, scroll_left = 0, is_first = false, is_last = false, start_fraction = 0, end_fraction = 1, view_height = 20, view_width = 80, shape = NO_SHAPE, layout_details = NO_EXTRAS, chosen_widths = {}, fitted_widths = {}, column_offsets = { 0 },
		first_column = 1, last_column = 0, active_cell = nil, selected_ranges = {}, command_queue = {}, is_command_running = false, is_started = false, query_number = 0, running_operation = nil, query_progress = nil, completed_query = nil, error_message = nil, row_count = nil, total_row_count = nil, compute_line_height = nil, line_tops = { 0 }, line_index_by_row_number = {}, is_dragged = false, can_change = false, edited_cell = nil, last_copied_cells = nil, cut_range = nil, hint = nil, is_focus_requested = false, pending_change_count = 0, search_text = "", match_count = nil, current_match_index = nil, searchable_content = nil, last_status_text = "", last_shown_hint = nil, from_saved = nil }, Grid)
	--: is(self.table, tables.Table); is(self.order, List(tables.Order)); is(self.conditions, List(properties.Condition))
	--: is(self.lines, List(GridLine)); is(self.frozen_lines, List(GridLine)); is(self.shape, tables.Shape); is(self.layout_details, tables.TableLayoutDetails)
	--: is(self.chosen_widths, Map(Number, Number)); is(self.fitted_widths, Map(Number, Number)); is(self.column_offsets, List(Number))
	--: is(self.active_cell, Optional(CellPosition)); is(self.selected_ranges, List(CellRange)); is(self.command_queue, List(GridCommand))
	--: is(self.running_operation, Optional(results.Operation)); is(self.error_message, Optional(String)); is(self.row_count, Optional(Number)); is(self.total_row_count, Optional(Number))
	--: is(self.match_count, Optional(Number)); is(self.current_match_index, Optional(Number)); is(self.searchable_content, Optional(search_bars.SearchableContent))
	--: is(self.edited_cell, Optional(CellEditState)); is(self.last_copied_cells, Optional(CopiedCells)); is(self.cut_range, Optional(CutRange))
	--: is(self.hint, Optional(String)); is(self.compute_line_height, Optional(Function({ GridLine }, { Number }))); is(self.line_tops, List(Number))
	--: is(self.line_index_by_row_number, Map(Number, Number)); is(self.query_progress, Optional(QueryProgress)); is(self.completed_query, Optional(CompletedQuery))
	--: is(self.from_saved, Optional(SavedGridPosition)); is(self.last_shown_hint, Optional(String))
	local saved = options.saved_state
	if saved then restore_saved_state(self, saved) end
	self:update_column_offsets()
	return self
end

local function notify_changed(self)
	--: is(self, Grid)
	--: returns()
	self.changes:record_change("")
	local hint, say = self.hint, self.grid_options.show_message
	if hint ~= self.last_shown_hint then
		self.last_shown_hint = hint
		if hint and say then say(hint) end
	end
	-- Don't update the elements around the grid for each scrolled row.
	local active = self.active_cell
	local now = ("%s\0%s\0%s\0%s\0%d %d %d"):format(self.hint or "", self.error_message or "", self.row_count or "", active and active.column or "", #self.layout_details.omitted_content_labels, #self.order, #self.conditions)
	if now ~= self.last_status_text then
		self.last_status_text = now
		self.changes:record_change("about")
	end
end

local function create_cell_range(from, to, is_rows, is_columns)
	--: is(from, CellPosition); is(to, CellPosition); is(is_rows, Boolean); is(is_columns, Boolean)
	--: returns(CellRange)
	return { start_cell = from, end_cell = to, is_rows = is_rows, is_columns = is_columns }
end

local function read_rows(table_, rows_request, callback)
	--: is(table_, tables.Table); is(rows_request, tables.RowsRequest); is(callback, results.ResultCallback(tables.RowPage))
	--: returns(results.Operation)
	return table_.read_rows(rows_request, callback)
end
local function count_table_rows(table_, conditions, callback)
	--: is(table_, tables.Table); is(conditions, List(properties.Condition)); is(callback, results.ResultCallback(Number))
	--: returns(results.Operation)
	return table_.count_rows(conditions, callback)
end

local function cell_position_from_line(line, column)
	--: is(line, GridLine); is(column, Number)
	--: returns(CellPosition)
	return { key = line.row.key, sort_position = line.row.sort_position or 0, row_number = line.row.number, column = column }
end

-- Widths ----------------------------------------------------------------------------------------------------------------------------

local function count_letters(text)
	--: is(text, String)
	--: returns(Number)
	local _, further = text:gsub("[\128-\191]", "")
	return #text - further
end

local function get_cell_text(row, index, first)
	--: is(row, tables.Row); is(index, Number); is(first, Number)
	--: returns(String)
	local value, cell_styles = row.values[index - first + 1], row.cell_styles
	if value == nil then return "" end
	local look = cell_styles and cell_styles[index - first + 1]
	if look and look.text then return look.text end
	if type(value) == "table" then
		-- The value hasn't been computed since the last change.
		if value.discriminator == "formula" and value.cached_value == nil then return "=" .. value.source end
	end
	return tables.text(value)
end

-- Computes the column positions again. Must be called after a column width or the compute_line_height function has changed.
function Grid:update_column_offsets()
	--: returns()
	local columns, shape, offsets, most = self.table.columns, self.shape, { 0 }, self.grid_options.is_small and MAX_THUMBNAIL_COLUMN_WIDTH or huge
	--: is(offsets, List(Number))
	local at = 0
	for i = 1, #columns do
		local width = min(most, self.chosen_widths[i] or shape.hidden[i] and 0 or shape.column_widths_in_characters[i] or self.fitted_widths[i] or 10)
		at = at + width
		offsets[i + 1] = at
	end
	self.column_offsets = offsets
	self:update_line_heights()
end

-- Returns the index of the line at a height below the top of the first line.
local function find_line_index_at_height(self, y)
	--: is(self, Grid); is(y, Number)
	--: returns(Number)
	local line_tops, low, high = self.line_tops, 1, max(1, #self.lines)
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (line_tops[middle] or 0) <= y then low = middle else high = middle - 1 end
	end
	return low
end
local function get_line_height(self, line)
	--: is(self, Grid); is(line, GridLine)
	--: returns(Number)
	local line_height = self.compute_line_height
	return line_height and line_height(line) or 1
end
-- Converts a height below the first line to a number of rows, with a fraction for a part of a row.
local function height_to_row_position(self, y)
	--: is(self, Grid); is(y, Number)
	--: returns(Number)
	local index = find_line_index_at_height(self, y)
	local from, to = self.line_tops[index] or 0, self.line_tops[index + 1] or 0
	return index - 1 + (to > from and min(1, (y - from) / (to - from)) or 0)
end
-- Converts a number of rows to the height below the first line.
local function row_position_to_height(self, rows)
	--: is(self, Grid); is(rows, Number)
	--: returns(Number)
	local index = max(1, min(floor(rows) + 1, #self.lines))
	local from, to = self.line_tops[index] or 0, self.line_tops[index + 1] or 0
	return from + (to - from) * min(1, rows - index + 1)
end

-- Computes the heights of the loaded lines again. The first visible line keeps its position.
function Grid:update_line_heights()
	--: returns()
	local index = find_line_index_at_height(self, self.scroll_top)
	local before, tops, by_number, at = self.line_tops[index] or 0, { 0 }, {}, 0
	--: is(tops, List(Number)); is(by_number, Map(Number, Number))
	for i, line in ipairs(self.lines) do
		at = at + get_line_height(self, line)
		tops[i + 1] = at
		local number = line.row.number
		if number then by_number[number] = i end
	end
	self.line_tops, self.line_index_by_row_number = tops, by_number
	self.scroll_top = self.scroll_top + (tops[index] or 0) - before
end

-- Returns the total height of the rows from from_number up to, but not including, to_number, in default row heights. The numbers are those
-- that the user sees.
function Grid:compute_rows_height(from_number, to_number)
	--: is(from_number, Number); is(to_number, Number)
	--: returns(Number)
	local all = 0
	for number = from_number, min(to_number - 1, from_number + 10000) do
		local index = self.line_index_by_row_number[number]
		local line = index and self.lines[index] or nil
		if not line then for _, frozen_line in ipairs(self.frozen_lines) do if frozen_line.row.number == number then line = frozen_line end end end
		-- Hidden rows aren't loaded, and they take no space.
		if line then all = all + get_line_height(self, line) end
	end
	return all
end

local function find_column_order(self, column)
	--: is(self, Grid); is(column, tables.Column)
	--: returns(Optional(tables.Order))
	for _, order in ipairs(self.order) do if order.column == column.id then return order end end
	return nil
end

-- Returns the column width that fits the loaded content. most: nil means no maximum.
local function compute_fitted_width(self, index, lines, most)
	--: is(self, Grid); is(index, Number); is(lines, List(GridLine)); is(most, Optional(Number))
	--: returns(Optional(Number))
	local column = self.table.columns[index]
	if not column then return nil end
	local width = max(MIN_FITTED_WIDTH, count_letters(column.name ~= "" and column.name or column.letter or "") * 1.1 + (find_column_order(self, column) and 4 or 2))
	for _, line in ipairs(lines) do
		if index >= line.first_value_column then width = max(width, count_letters(get_cell_text(line.row, index, line.first_value_column):match("^[^\r\n]*") or "") + 2) end
	end
	return min(width, most or huge)
end

-- Widens the columns to fit new lines. Never makes them narrower, to avoid movement.
local function widen_columns(self, lines)
	--: is(self, Grid); is(lines, List(GridLine))
	--: returns()
	if #lines == 0 then return end
	local is_other, most = false, self.grid_options.is_small and MAX_THUMBNAIL_COLUMN_WIDTH or MAX_FITTED_WIDTH
	for i = self.first_column, self.last_column do
		local before = self.fitted_widths[i]
		if not self.shape.column_widths_in_characters[i] and (before or 0) < most then
			local width = compute_fitted_width(self, i, lines, most)
			if width and (not before or width > before) then self.fitted_widths[i], is_other = width, true end
		end
	end
	if is_other then self:update_column_offsets() end
end

-- Sets the width of a column. letters: nil fits the width to the content.
function Grid:set_column_width(index, letters)
	--: is(index, Number); is(letters, Optional(Number))
	--: returns()
	self.chosen_widths[index] = letters and max(MIN_COLUMN_WIDTH, letters) or compute_fitted_width(self, index, self.lines)
	self:update_column_offsets()
	notify_changed(self)
end

-- Returns the column at a distance in letters from the start of the first column.
local function find_column_at(self, x)
	--: is(self, Grid); is(x, Number)
	--: returns(Number)
	local offsets, low, high = self.column_offsets, 1, #self.table.columns
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (offsets[middle] or 0) <= x then low = middle else high = middle - 1 end
	end
	return low
end

-- Returns how many columns are frozen: the number that the table specifies, or 0 if that would leave less than half of the visible area.
local function count_frozen_columns(self)
	--: is(self, Grid)
	--: returns(Number)
	local count = min(self.shape.columns_in_sight, #self.table.columns)
	return (self.column_offsets[count + 1] or 0) <= self.view_width / 2 and count or 0
end
local function is_in_original_order(self)
	--: is(self, Grid)
	--: returns(Boolean)
	return #self.order == 0 and #self.conditions == 0
end
local function measure_frozen_rows(self)
	--: is(self, Grid)
	--: returns(Number, Number)
	if not is_in_original_order(self) then return 0, 0 end
	local all = 0
	for _, line in ipairs(self.frozen_lines) do all = all + get_line_height(self, line) end
	if all > self.view_height / 2 then return 0, 0 end
	return #self.frozen_lines, all
end
local function get_loaded_height(self)
	--: is(self, Grid)
	--: returns(Number)
	return self.line_tops[#self.lines + 1] or 0
end
-- Returns how many loaded lines are below the visible area.
local function count_lines_below(self)
	--: is(self, Grid)
	--: returns(Number)
	return #self.lines - height_to_row_position(self, self.scroll_top + self.view_height)
end
local function count_lines_above(self)
	--: is(self, Grid)
	--: returns(Number)
	return height_to_row_position(self, self.scroll_top)
end

-- Rows ------------------------------------------------------------------------------------------------------------------------------

local function clamp_scroll_position(self)
	--: is(self, Grid)
	--: returns()
	local all = self.column_offsets[#self.column_offsets] or 0
	self.scroll_left = max(0, min(self.scroll_left, all - self.view_width))
	if self.is_last then self.scroll_top = min(self.scroll_top, get_loaded_height(self) - self.view_height) end
	if self.is_first or self.scroll_top < 0 then self.scroll_top = max(self.scroll_top, 0) end
end

-- Returns the first and last column to request.
local function compute_column_span(self)
	--: is(self, Grid)
	--: returns(Number, Number)
	local count = #self.table.columns
	if count <= MAX_FULLY_LOADED_COLUMN_COUNT then return 1, count end
	return max(1, find_column_at(self, self.scroll_left) - COLUMN_MARGIN), min(count, find_column_at(self, self.scroll_left + self.view_width) + COLUMN_MARGIN)
end

-- Requests rows and passes them to next_, together with their lines, which don't include hidden rows. next_ isn't called if another query
-- has started since.
local function request_lines(self, row_position, count, next_, done)
	--: is(self, Grid); is(row_position, tables.RowPosition); is(count, Number); is(next_, Function({ tables.RowPage, List(GridLine) }, {}))
	--: is(done, Function({}, {}))
	--: returns()
	local turn, first_column, last_column, columns_in_sight = self.query_number, self.first_column, self.last_column, self.shape.columns_in_sight
	local function fail(result)
		--: is(result, results.ErrorResult)
		--: returns()
		if turn ~= self.query_number then return end
		self.error_message = result.discriminator == "stopped" and "it was stopped" or result.discriminator ~= "stopped" and result.error_message or ""
		self.is_first, self.is_last = true, true
		notify_changed(self)
		done()
	end
	local function go_on(rows, fixed)
		--: is(rows, tables.RowPage); is(fixed, Optional(List(tables.Row)))
		--: returns()
		local lines, is_after_hidden = {}, false
		--: is(lines, List(GridLine))
		for i, row in ipairs(rows.rows) do
			-- Conditions for missing values match empty rows, but those aren't useful results.
			if row.is_hidden or #self.conditions > 0 and #row.values == 0 and first_column == 1 then is_after_hidden = row.is_hidden or false
			else
				lines[#lines + 1] = { row = row, first_value_column = first_column, frozen_row = fixed and fixed[i] or nil, is_after_hidden = is_after_hidden }
				is_after_hidden = false
			end
		end
		next_(rows, lines)
	end
	local function read(at, how_many, from, to, callback)
		--: is(at, tables.RowPosition); is(how_many, Number); is(from, Number); is(to, Number); is(callback, Function({ tables.RowPage }, {}))
		--: returns()
		local rows_request = { conditions = self.conditions, order = self.order, row_position = at, count = how_many, from_column = from, to_column = to } --: is(rows_request, tables.RowsRequest)
		self.running_operation = read_rows(self.table, rows_request, function(result)
			--: is(result, results.Result(tables.RowPage))
			if turn ~= self.query_number then return end
			self.running_operation = nil
			if result.discriminator ~= "done" then return fail(result) end
			self.error_message = nil
			callback(result.value)
		end)
	end
	read(row_position, count, first_column, last_column, function(rows)
		local top = rows.rows[1]
		if columns_in_sight < first_column and columns_in_sight > 0 and top then return read({ discriminator = "from", key = top.key }, #rows.rows, 1, columns_in_sight, function(fixed) go_on(rows, fixed.rows) end) end
		go_on(rows, nil)
	end)
end

local function compute_request_size(self)
	--: is(self, Grid)
	--: returns(Number)
	return self.grid_options.is_small and floor(self.view_height) + 1 or max(MIN_ROWS_PER_REQUEST, 3 * floor(self.view_height))
end

-- Replaces all loaded lines.
local function replace_lines(self, rows, lines)
	--: is(self, Grid); is(rows, tables.RowPage); is(lines, List(GridLine))
	--: returns()
	self.lines, self.is_first, self.is_last, self.start_fraction, self.end_fraction = lines, rows.is_first, rows.is_last, rows.start_fraction, rows.end_fraction
	self:update_line_heights()
	widen_columns(self, lines)
end

-- Loads more lines after or before the loaded ones. next_ receives how much the indexes of the lines have changed.
local function load_more_lines(self, is_after, next_, done)
	--: is(self, Grid); is(is_after, Boolean); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	--: returns()
	local function add(rows, lines)
		--: is(rows, tables.RowPage); is(lines, List(GridLine))
		--: returns()
		widen_columns(self, lines)
		local before, part = #self.lines, (self.end_fraction - self.start_fraction) / max(1, #self.lines)
		if is_after then
			for _, line in ipairs(lines) do self.lines[#self.lines + 1] = line end
			self.is_last, self.end_fraction = rows.is_last, max(self.end_fraction, rows.end_fraction)
			local gone = min(#self.lines - MAX_LOADED_LINE_COUNT, floor(count_lines_above(self)) - MIN_ROWS_PER_REQUEST)
			if gone > 0 then
				local grid_lines = {}
				--: is(grid_lines, List(GridLine))
				for i = gone + 1, #self.lines do grid_lines[#grid_lines + 1] = self.lines[i] end
				self.lines, self.is_first, self.start_fraction = grid_lines, false, self.start_fraction + gone * part
				self.scroll_top, self.line_tops = self.scroll_top - (self.line_tops[gone + 1] or 0), { 0 }
			end
			local top = self.scroll_top
			self:update_line_heights()
			self.scroll_top = top
			-- All of the rows are hidden.
			if #lines == 0 and not self.is_last and #rows.rows > 0 then
				local last = rows.rows[#rows.rows]
				return request_lines(self, { discriminator = "after", key = last and last.key or "" }, compute_request_size(self), add, done)
			end
			return next_(gone > 0 and -gone or 0)
		end
		for _, line in ipairs(self.lines) do lines[#lines + 1] = line end
		local came = #lines - before
		self.lines, self.is_first, self.start_fraction = lines, rows.is_first, min(self.start_fraction, rows.start_fraction)
		local top = self.scroll_top
		self:update_line_heights()
		self.scroll_top = top + (self.line_tops[came + 1] or 0)
		if #lines > MAX_LOADED_LINE_COUNT and count_lines_below(self) > MIN_ROWS_PER_REQUEST then
			self.is_last, self.end_fraction = false, self.end_fraction - (#lines - MAX_LOADED_LINE_COUNT) * part
			while #lines > MAX_LOADED_LINE_COUNT do lines[#lines] = nil end
			self:update_line_heights()
		end
		if came == 0 and not self.is_first and #rows.rows > 0 then
			local first = rows.rows[1]
			return request_lines(self, { discriminator = "before", key = first and first.key or "" }, compute_request_size(self), add, done)
		end
		next_(came)
	end
	local line = self.lines[is_after and #self.lines or 1]
	if not line then return next_(0) end
	request_lines(self, { discriminator = is_after and "after" or "before", key = line.row.key }, compute_request_size(self), add, done)
end

local run_next_command = nil
--: is(run_next_command, Optional(Function({ Grid }, {})))

-- Loads the lines that are missing around the visible area.
local function load_missing_lines(self, done)
	--: is(self, Grid); is(done, Function({}, {}))
	--: returns()
	local first, last = compute_column_span(self)
	if first < self.first_column and find_column_at(self, self.scroll_left) < self.first_column + 1 and self.first_column > 1 or last > self.last_column and find_column_at(self, self.scroll_left + self.view_width) > self.last_column - 1 and self.last_column < #self.table.columns then
		self.first_column, self.last_column = first, last
		local line = self.lines[1]
		if line then
			local count = #self.lines
			return request_lines(self, { discriminator = "from", key = line.row.key }, max(count, compute_request_size(self)), function(rows, lines)
				self.lines, self.is_last, self.end_fraction = lines, rows.is_last, rows.end_fraction
				self:update_line_heights()
				widen_columns(self, lines)
				notify_changed(self)
				done()
			end, done)
		end
	end
	local function heard()
		--: returns()
		clamp_scroll_position(self)
		notify_changed(self)
		done()
	end
	if count_lines_below(self) < MIN_ROWS_PER_REQUEST / 2 and not self.is_last then return load_more_lines(self, true, heard, done) end
	if count_lines_above(self) < MIN_ROWS_PER_REQUEST / 2 and not self.is_first then return load_more_lines(self, false, heard, done) end
	done()
end

local function needs_more_lines(self)
	--: is(self, Grid)
	--: returns(Boolean)
	if #self.lines == 0 or self.grid_options.is_small then return false end
	return count_lines_below(self) < MIN_ROWS_PER_REQUEST / 2 and not self.is_last or count_lines_above(self) < MIN_ROWS_PER_REQUEST / 2 and not self.is_first or #self.table.columns > MAX_FULLY_LOADED_COLUMN_COUNT and
		(find_column_at(self, self.scroll_left + self.view_width) > self.last_column - 1 and self.last_column < #self.table.columns or find_column_at(self, self.scroll_left) < self.first_column + 1 and self.first_column > 1)
end

run_next_command = function(self)
	--: is(self, Grid)
	--: returns()
	if self.is_command_running then return end
	local command = table.remove(self.command_queue, 1)
	if not command then
		if not needs_more_lines(self) then return end
		command = function(done) load_missing_lines(self, done) end
	end
	self.is_command_running = true
	local turn = self.query_number
	command(function()
		if turn ~= self.query_number then return end
		self.is_command_running = false
		if run_next_command then run_next_command(self) end
	end)
end

local function process_commands(self)
	--: is(self, Grid)
	--: returns()
	local own = run_next_command
	if own then own(self) end
end

local function queue_command(self, command)
	--: is(self, Grid); is(command, GridCommand)
	--: returns()
	self.command_queue[#self.command_queue + 1] = command
	process_commands(self)
end

-- Starts a new query. All earlier ones become obsolete.
local function restart_query(self, row_position, next_)
	--: is(self, Grid); is(row_position, tables.RowPosition); is(next_, Optional(Function({}, {})))
	--: returns()
	local running, order, conditions, now_ms = self.running_operation, self.order, self.conditions, self.grid_options.event_loop.now_ms
	self.query_number, self.running_operation, self.command_queue, self.is_command_running = self.query_number + 1, nil, {}, false
	if running then running.cancel() end
	self.first_column, self.last_column = compute_column_span(self)
	local turn, waits = self.query_number, { query_started_at_ms = now_ms(), percent = nil } --: is(waits, QueryProgress)
	self.query_progress = (#order > 0 or #conditions > 0) and not self.grid_options.is_small and waits or nil
	if self.query_progress then self.grid_options.event_loop.schedule(function() if self.query_progress == waits then notify_changed(self) end end, now_ms() + PROGRESS_DELAY_MS) end
	queue_command(self, function(done)
		request_lines(self, row_position, compute_request_size(self), function(rows, lines)
			local answered = { order = order, conditions = conditions } --: is(answered, CompletedQuery)
			self.query_progress, self.completed_query = nil, answered
			replace_lines(self, rows, lines)
			self.scroll_top = 0
			clamp_scroll_position(self)
			if next_ then next_() end
			notify_changed(self)
			done()
		end, function()
			self.query_progress = nil
			notify_changed(self)
			done()
		end)
		local operation = self.running_operation
		if operation and operation.subscribe_to_progress and turn == self.query_number then operation.subscribe_to_progress(function(progress)
			local total = progress.total_count
			local part = total and total > 0 and floor(progress.completed_count / total * 100) or nil
			if self.query_progress ~= waits or part == waits.percent then return end
			waits.percent = part
			if self:get_query_progress() then notify_changed(self) end
		end) end
	end)
end

local function count_rows(self)
	--: is(self, Grid)
	--: returns()
	self.row_count = nil
	local table_, conditions = self.table, self.conditions
	if #conditions > 0 and not self.total_row_count then
		count_table_rows(table_, {}, function(counted)
			--: is(counted, results.Result(Number))
			if counted.discriminator ~= "done" or self.table ~= table_ then return end
			self.total_row_count = counted.value
			notify_changed(self)
		end)
	end
	count_table_rows(table_, conditions, function(counted)
		--: is(counted, results.Result(Number))
		if counted.discriminator ~= "done" or self.table ~= table_ or self.conditions ~= conditions then return end
		self.row_count = counted.value
		if #conditions == 0 then self.total_row_count = counted.value end
		notify_changed(self)
	end)
end

-- Activates a row that may not be loaded yet.
local function activate_by_key(self, key, column)
	--: is(self, Grid); is(key, String); is(column, Number)
	--: returns()
	queue_command(self, function(done)
		read_rows(self.table, { conditions = self.conditions, order = self.order, row_position = { discriminator = "from", key = key }, count = 1, from_column = 1, to_column = 1 }, function(told)
			local row = told.discriminator == "done" and told.value.rows[1] or nil
			self.active_cell = row and { key = row.key, sort_position = row.sort_position or 0, row_number = row.number, column = column } or nil
			local cell_position = self.active_cell
			if cell_position then self.selected_ranges = { create_cell_range(cell_position, cell_position, false, false) } end
			notify_changed(self)
			done()
		end)
	end)
end

local function read_layout_details(self)
	--: is(self, Grid)
	--: returns()
	local table_ = self.table
	local read = table_.read_extras
	if not read or self.grid_options.is_small then return end
	read(function(result)
		--: is(result, results.Result(tables.TableLayoutDetails))
		if result.discriminator ~= "done" or self.table ~= table_ then return end
		self.layout_details = result.value
		self:update_line_heights()
		notify_changed(self)
	end)
end

-- Calls next_ when the layout and the frozen rows are known, so that the first frame already uses the column widths of the file.
local function read_shape(self, next_)
	--: is(self, Grid); is(next_, Function({}, {}))
	--: returns()
	local table_ = self.table
	local read = table_.read_shape
	if not read then return next_() end
	read(function(result)
		--: is(result, results.Result(tables.Shape))
		if self.table ~= table_ then return end
		if result.discriminator ~= "done" then return next_() end
		self.shape = result.value
		self:update_column_offsets()
		local count = result.value.frozen_row_count - (table_.is_first_row_names and 1 or 0)
		if count <= 0 or count > 50 or self.grid_options.is_small then
			self.frozen_lines = {}
			return next_()
		end
		read_rows(table_, { conditions = NO_CONDITIONS, order = {}, row_position = { discriminator = "first" }, count = count, from_column = 1, to_column = min(#table_.columns, MAX_FULLY_LOADED_COLUMN_COUNT) }, function(rows)
			if self.table ~= table_ then return end
			if rows.discriminator == "done" then
				local fixed = {}
				--: is(fixed, List(GridLine))
				for i, row in ipairs(rows.value.rows) do if i <= count and not row.is_hidden then fixed[#fixed + 1] = { row = row, first_value_column = 1, frozen_row = nil, is_after_hidden = false } end end
				self.frozen_lines = fixed
				self:update_line_heights()
			else self.frozen_lines = {} end
			next_()
		end)
	end)
end

-- Loads the rows again when the layout is known. Commands that are queued until then run afterwards.
local function restart_with_shape(self, begin_now)
	--: is(self, Grid); is(begin_now, Function({}, {}))
	--: returns()
	local running = self.running_operation
	self.query_number, self.running_operation, self.command_queue, self.is_command_running = self.query_number + 1, nil, {}, true
	if running then running.cancel() end
	local turn = self.query_number
	read_shape(self, function()
		-- For example, the grid was sorted in the meantime.
		if turn ~= self.query_number then return end
		local waiting = self.command_queue
		begin_now()
		for _, command in ipairs(waiting) do queue_command(self, command) end
	end)
	read_layout_details(self)
end

local function load_initially(self)
	--: is(self, Grid)
	--: returns()
	self.is_started = true
	local active = self.active_cell
	if not self.grid_options.is_small and #self.conditions == 0 then count_rows(self) end
	local saved = self.from_saved
	local top, held = saved and saved.top_row_key, saved and saved.active_key
	restart_with_shape(self, function()
		restart_query(self, active and { discriminator = "from", key = active.key } or top and { discriminator = "from", key = top } or { discriminator = "first" }, function() if saved and top and not active then self.scroll_top = saved.offset_below_top_row end
			if #self.conditions > 0 and not self.grid_options.is_small then count_rows(self) end
		end)
		if saved and held then activate_by_key(self, held, min(saved.active_column, #self.table.columns)) end
	end)
end

-- Returns whether all columns of a condition still exist. Their ids change when the first row becomes the header.
local function do_condition_columns_exist(condition, is_there)
	--: is(condition, properties.Condition); is(is_there, Set(String))
	--: returns(Boolean)
	if condition.discriminator == "not" then return do_condition_columns_exist(condition.condition, is_there) end
	if condition.discriminator == "any of" then
		for _, each in ipairs(condition.conditions) do if not do_condition_columns_exist(each, is_there) then return false end end
		return true
	end
	local name = condition.name
	return name == nil or is_there[name] == true
end

-- Returns the new column index for each previous one. If the id of a column doesn't exist anymore, a new column at the same position is
-- considered the same column with a new name.
local function map_column_indexes(before, now)
	--: is(before, List(tables.Column)); is(now, List(tables.Column))
	--: returns(Map(Number, Number))
	local places, was, out = {}, {}, {}
	--: is(places, Map(String, Number)); is(was, Set(String)); is(out, Map(Number, Number))
	for i, column in ipairs(now) do places[column.id] = i end
	for _, column in ipairs(before) do was[column.id] = true end
	for i, column in ipairs(before) do
		local same = now[i]
		out[i] = places[column.id] or same and not was[same.id] and i or nil
	end
	return out
end

-- Shows a new version of the same table, for example after it was saved. Keeps the position.
function Grid:show_table(table_)
	--: is(table_, tables.Table)
	--: returns()
	local before, active, top, turned = self.table, self.active_cell, self.lines[find_line_index_at_height(self, self.scroll_top)], self.scroll_top - (self.line_tops[find_line_index_at_height(self, self.scroll_top)] or 0)
	self.table, self.active_cell, self.selected_ranges, self.edited_cell, self.cut_range = table_, nil, {}, nil, nil
	local is_same_shape = #before.columns == #table_.columns and before.name == table_.name
	if not is_same_shape then self.shape, self.layout_details, self.frozen_lines = NO_SHAPE, NO_EXTRAS, {} end
	-- Column widths and the active cell move along with their columns.
	local at, by_hand, fitting = map_column_indexes(before.columns, table_.columns), {}, {}
	--: is(by_hand, Map(Number, Number)); is(fitting, Map(Number, Number))
	if before.name == table_.name then
		for from, to in pairs(at) do by_hand[to], fitting[to] = self.chosen_widths[from], self.fitted_widths[from] end
	end
	self.chosen_widths, self.fitted_widths = by_hand, fitting
	local active_column = active and (at[active.column] or max(1, min(active.column, #table_.columns))) or 1
	local order, is_there = {}, {}
	--: is(order, List(tables.Order)); is(is_there, Set(String))
	for _, column in ipairs(table_.columns) do is_there[column.id] = true end
	for _, one in ipairs(self.order) do if is_there[one.column] then order[#order + 1] = one end end
	self.order = order
	local conditions = {}
	--: is(conditions, List(properties.Condition))
	for _, condition in ipairs(self.conditions) do if do_condition_columns_exist(condition, is_there) then conditions[#conditions + 1] = condition end end
	if #conditions ~= #self.conditions then self.conditions = conditions end
	self:update_column_offsets()
	local table_writer = self.grid_options.table_writer
	local function now_called(key)
		--: is(key, Optional(String))
		--: returns(Optional(String))
		if key and table_writer then return table_writer.find_current_key(key) end
		return key
	end
	self.is_started = true
	if not self.grid_options.is_small then count_rows(self) end
	local first, key = now_called(top and top.row.key), now_called(active and active.key)
	-- The previous rows stay visible until the new ones are loaded. So does the active cell if both tables have it.
	if active and key == active.key and is_same_shape and active_column == active.column then self.active_cell, self.selected_ranges = active, { create_cell_range(active, active, false, false) } end
	restart_with_shape(self, function()
		restart_query(self, first and { discriminator = "from", key = first } or { discriminator = "first" }, function() if first then self.scroll_top = turned end end)
		if active and key then activate_by_key(self, key, active_column) end
	end)
	notify_changed(self)
end

-- Reads the rows again. Must be called when the rows of the table have changed.
function Grid:reload()
	--: returns()
	local index = find_line_index_at_height(self, self.scroll_top)
	local line, top = self.lines[index], self.scroll_top - (self.line_tops[index] or 0)
	count_rows(self)
	restart_query(self, line and { discriminator = "from", key = line.row.key } or { discriminator = "first" }, function()
		self.scroll_top = top
		local active = self.active_cell
		if not active then return end
		local lines, index = self.lines, 1
		for i, one in ipairs(lines) do if (one.row.sort_position or 0) <= active.sort_position then index = i end end
		-- If the row doesn't exist anymore, use the closest one.
		local now = lines[index]
		if now and now.row.key ~= active.key and (index > 1 and index < #lines or self.is_first and self.is_last) then
			local cell_position = cell_position_from_line(now, active.column)
			self.active_cell, self.selected_ranges = cell_position, { create_cell_range(cell_position, cell_position, false, false) }
		end
	end)
end

-- Calls f when everything that was requested so far is loaded.
function Grid:run_when_ready(f)
	--: is(f, Function({}, {}))
	--: returns()
	queue_command(self, function(done)
		f()
		done()
	end)
end

-- Returns the sorting, filters, column widths, position and active cell.
function Grid:serialize_state()
	--: returns(json.Json)
	local order, conditions, widths, active, top = {}, {}, {}, self.active_cell, self.lines[find_line_index_at_height(self, self.scroll_top)]
	--: is(order, List(json.Json)); is(conditions, List(json.Json)); is(widths, Map(String, json.Json))
	for i, one in ipairs(self.order) do order[i] = { discriminator = "object", fields = { column = one.column, is_descending = one.is_descending } } end
	for i, condition in ipairs(self.conditions) do conditions[i] = condition_to_json(condition) end
	for index, width in pairs(self.chosen_widths) do widths[("%d"):format(index)] = width end
	local out = { order = { discriminator = "list", items = order }, conditions = { discriminator = "list", items = conditions }, widths = { discriminator = "object", fields = widths }, left = self.scroll_left }
	--: is(out, Map(String, json.Json))
	if top then out.top, out.below = top.row.key, self.scroll_top - (self.line_tops[find_line_index_at_height(self, self.scroll_top)] or 0) end
	if active then out.active, out.column = active.key, active.column end
	return { discriminator = "object", fields = out }
end

-- Sets the size of the visible area without the header and the row numbers. height: in default row heights. width: in letters. Both can
-- have fractions. The first call starts loading.
function Grid:set_view_size(height, width)
	--: is(height, Number); is(width, Number)
	--: returns()
	height, width = max(1, height), max(1, width)
	if height == self.view_height and width == self.view_width and self.is_started then return end
	self.view_height, self.view_width = height, width
	if not self.is_started then return load_initially(self) end
	clamp_scroll_position(self)
	notify_changed(self)
	process_commands(self)
end

-- Scrolling -------------------------------------------------------------------------------------------------------------------------

-- Scrolls down by dy default row heights and to the right by dx letters. Returns whether the grid moved.
function Grid:scroll_by(dy, dx)
	--: is(dy, Number); is(dx, Number)
	--: returns(Boolean)
	local top, left = self.scroll_top, self.scroll_left
	self.scroll_top, self.scroll_left = top + dy, left + dx
	-- The grid can't scroll to rows that aren't loaded yet. They are being requested.
	self.scroll_top = max(0, min(self.scroll_top, max(0, get_loaded_height(self) - self.view_height)))
	clamp_scroll_position(self)
	process_commands(self)
	if self.scroll_top == top and self.scroll_left == left then return false end
	notify_changed(self)
	return true
end

-- Returns the start and end of the visible rows, as fractions of all rows.
function Grid:get_visible_row_range()
	--: returns(Number, Number)
	local count = max(1, #self.lines)
	local part = (self.end_fraction - self.start_fraction) / count
	local _, held = measure_frozen_rows(self)
	local from = self.start_fraction + count_lines_above(self) * part
	return from, self.is_first and self.is_last and get_loaded_height(self) <= self.view_height and 1 or min(1, self.start_fraction + height_to_row_position(self, self.scroll_top + max(0, self.view_height - held)) * part)
end
-- Returns the start and end of the visible columns, as fractions of the total width.
function Grid:get_visible_column_range()
	--: returns(Number, Number)
	local all, held = max(1, self.column_offsets[#self.column_offsets] or 1), 0
	return (self.scroll_left + held) / all, min(1, (self.scroll_left + self.view_width) / all)
end

-- Scrolls to a fraction of all rows.
function Grid:scroll_to_row_fraction(fraction)
	--: is(fraction, Number)
	--: returns()
	if self.start_fraction <= fraction and fraction <= self.end_fraction and self.end_fraction > self.start_fraction then
		local top = row_position_to_height(self, (fraction - self.start_fraction) / (self.end_fraction - self.start_fraction) * #self.lines)
		if (self.is_first or top > 1) and (self.is_last or top + self.view_height < get_loaded_height(self)) then
			self:scroll_by(top - self.scroll_top, 0)
			return
		end
	end
	restart_query(self, { discriminator = "about", fraction = fraction }, function()
		if self.end_fraction > self.start_fraction then self.scroll_top = row_position_to_height(self, max(0, (fraction - self.start_fraction) / (self.end_fraction - self.start_fraction) * #self.lines)) end
		clamp_scroll_position(self)
	end)
end
-- Scrolls to a fraction of the total width.
function Grid:scroll_to_column_fraction(fraction)
	--: is(fraction, Number)
	--: returns()
	self:scroll_by(0, fraction * (self.column_offsets[#self.column_offsets] or 0) - self.scroll_left)
end

-- Active cell and selection ---------------------------------------------------------------------------------------------------------

local function find_line_index(self, cell_position)
	--: is(self, Grid); is(cell_position, Optional(CellPosition))
	--: returns(Optional(Number))
	if not cell_position then return nil end
	local lines, low, high = self.lines, 1, #self.lines + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local line = lines[middle]
		if line and (line.row.sort_position or 0) < cell_position.sort_position then low = middle + 1 else high = middle end
	end
	local line = lines[low]
	return line and line.row.key == cell_position.key and low or nil
end


local function scroll_cell_into_view(self, index, column)
	--: is(self, Grid); is(index, Number); is(column, Number)
	--: returns()
	local frozen_rows, held_high = measure_frozen_rows(self)
	local held_columns = count_frozen_columns(self)
	if index > frozen_rows or not self.is_first then
		local from, to = self.line_tops[index] or 0, self.line_tops[index + 1] or 0
		if to - self.scroll_top > self.view_height then self.scroll_top = to - self.view_height end
		if from - held_high < self.scroll_top then self.scroll_top = from - held_high end
	end
	if column > held_columns then
		local from, to, fixed = self.column_offsets[column] or 0, self.column_offsets[column + 1] or 0, self.column_offsets[held_columns + 1] or 0
		if to - self.scroll_left > self.view_width then self.scroll_left = to - self.view_width end
		if from - self.scroll_left < fixed then self.scroll_left = from - fixed end
	end
	clamp_scroll_position(self)
end

-- Activates a cell of a loaded line and updates the selection.
local function activate_line_cell(self, index, column, selection_mode)
	--: is(self, Grid); is(index, Number); is(column, Number); is(selection_mode, SelectionMode)
	--: returns()
	local line = self.lines[index]
	if not line then return end
	column = max(1, min(column, #self.table.columns))
	local cell_position, last = cell_position_from_line(line, column), self.selected_ranges[#self.selected_ranges]
	if selection_mode.should_extend and last then last.end_cell = cell_position
	else
		if not selection_mode.should_add then self.selected_ranges = {} end
		self.selected_ranges[#self.selected_ranges + 1] = create_cell_range(cell_position, cell_position, false, false)
		self.active_cell = cell_position
	end
	scroll_cell_into_view(self, index, column)
	notify_changed(self)
end

-- Returns the cell from which the next key press moves: the end of the range that is being extended, or the active cell.
local function get_moving_position(self, selection_mode)
	--: is(self, Grid); is(selection_mode, SelectionMode)
	--: returns(Optional(CellPosition))
	local last = self.selected_ranges[#self.selected_ranges]
	return selection_mode.should_extend and last and last.end_cell or self.active_cell
end

-- Calls next_ with the index of a line as soon as it is loaded, or with the index of the closest line that exists.
local function load_line_at(self, index, next_, done)
	--: is(self, Grid); is(index, Number); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	--: returns()
	local count = #self.lines
	if index < 1 and not self.is_first and count > 0 then return load_more_lines(self, false, function(by) load_line_at(self, index + by, next_, done) end, done) end
	if index > count and not self.is_last and count > 0 then return load_more_lines(self, true, function(by) load_line_at(self, index + by, next_, done) end, done) end
	next_(max(1, min(index, count)))
end

-- Calls next_ with the line index of the row with this key as soon as the row and those around it are loaded.
local function load_row_by_key(self, key, next_, done)
	--: is(self, Grid); is(key, String); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	--: returns()
	for i, line in ipairs(self.lines) do if line.row.key == key then return next_(i) end end
	request_lines(self, { discriminator = "from", key = key }, compute_request_size(self), function(rows, lines)
		local first = lines[1]
		if rows.is_first or not first then
			replace_lines(self, rows, lines)
			self.scroll_top = 0
			return next_(1)
		end
		-- Don't show anything until the rows before and after it are loaded.
		request_lines(self, { discriminator = "before", key = first.row.key }, compute_request_size(self), function(before, all)
			local count = #all
			for _, line in ipairs(lines) do all[#all + 1] = line end
			replace_lines(self, { rows = {}, start_fraction = before.start_fraction, end_fraction = rows.end_fraction, is_first = before.is_first, is_last = rows.is_last }, all)
			self.scroll_top = max(0, (self.line_tops[count + 1] or 0) - floor(self.view_height / 2))
			next_(count + 1)
		end, done)
	end, done)
end

local function move_by_cells(self, rows, columns, selection_mode)
	--: is(self, Grid); is(rows, Number); is(columns, Number); is(selection_mode, SelectionMode)
	--: returns()
	local function go(done)
		--: is(done, Function({}, {}))
		local from = get_moving_position(self, selection_mode)
		if not from then
			local _, held = measure_frozen_rows(self)
			activate_line_cell(self, find_line_index_at_height(self, self.scroll_top + held), find_column_at(self, self.scroll_left + (self.column_offsets[count_frozen_columns(self) + 1] or 0)), selection_mode)
			return done()
		end
		local column, by = from.column, columns < 0 and -1 or 1
		-- Skip hidden rows.
		for _ = 1, min(math.abs(columns), #self.table.columns) do
			local following = column + by
			while following >= 1 and following <= #self.table.columns and (self.column_offsets[following + 1] or 0) == (self.column_offsets[following] or 0) do following = following + by end
			if following >= 1 and following <= #self.table.columns then column = following end
		end
		local function arrive(index)
			--: is(index, Number)
			--: returns()
			activate_line_cell(self, index, column, selection_mode)
			done()
		end
		local index = find_line_index(self, from)
		if index then return load_line_at(self, index + rows, arrive, done) end
		load_row_by_key(self, from.key, function(found) load_line_at(self, found + rows, arrive, done) end, done)
	end
	--: is(go, GridCommand)
	-- Don't load rows that this doesn't need.
	local from = get_moving_position(self, selection_mode)
	local index = find_line_index(self, from)
	if index and #self.command_queue == 0 and index + rows >= 1 and index + rows <= #self.lines then
		go(function() end)
		return process_commands(self)
	end
	queue_command(self, go)
end

local function move_to_table_edge(self, is_last, column, selection_mode)
	--: is(self, Grid); is(is_last, Boolean); is(column, Optional(Number)); is(selection_mode, SelectionMode)
	--: returns()
	queue_command(self, function(done)
		local from = get_moving_position(self, selection_mode)
		local wanted = column or from and from.column or 1
		local function arrive()
			--: returns()
			activate_line_cell(self, is_last and #self.lines or 1, wanted, selection_mode)
			done()
		end
		if is_last and self.is_last or not is_last and self.is_first then return arrive() end
		request_lines(self, { discriminator = is_last and "last" or "first" }, compute_request_size(self), function(rows, lines)
			replace_lines(self, rows, lines)
			self.scroll_top = is_last and get_loaded_height(self) or 0
			arrive()
		end, done)
	end)
end

local function is_filled(line, column)
	--: is(line, Optional(GridLine)); is(column, Number)
	--: returns(Boolean)
	local value = line and line.row.values[column - line.first_value_column + 1]
	return value ~= nil and tables.text(value) ~= ""
end

-- Moves like Ctrl+arrow in spreadsheets: to the last filled cell before an empty one, or otherwise to the next filled cell.
local function move_to_data_edge(self, rows, columns, selection_mode)
	--: is(self, Grid); is(rows, Number); is(columns, Number); is(selection_mode, SelectionMode)
	--: returns()
	local from = get_moving_position(self, selection_mode)
	if not from then return move_by_cells(self, 0, 0, selection_mode) end
	queue_command(self, function(done)
		local function go(index)
			--: is(index, Number)
			--: returns()
			local column = from.column
			if columns ~= 0 then
				local line, count = self.lines[index], #self.table.columns
				local at, starts = column + columns, is_filled(self.lines[index], column) and is_filled(self.lines[index], column + columns)
				if at < 1 or at > count then at = column
				elseif starts then while at + columns >= 1 and at + columns <= count and is_filled(line, at + columns) do at = at + columns end
				else while at + columns >= 1 and at + columns <= count and not is_filled(line, at) do at = at + columns end end
				activate_line_cell(self, index, at, selection_mode)
				return done()
			end
			load_line_at(self, index + rows, function(following)
				if following == index then return done() end
				local here = index
				local is_run = is_filled(self.lines[following - rows], column) and is_filled(self.lines[following], column)
				here = following
				local function walk()
					--: returns()
					local line = self.lines[here]
					while line do
						local other_line = self.lines[here + rows]
						if not other_line then break end
						if is_run and not is_filled(other_line, column) or not is_run and is_filled(line, column) then
							activate_line_cell(self, here, column, selection_mode)
							return done()
						end
						here, line = here + rows, other_line
					end
					if rows > 0 and self.is_last or rows < 0 and self.is_first then
						activate_line_cell(self, here, column, selection_mode)
						return done()
					end
					-- Allows the grid to unload the rows that were skipped.
					self.scroll_top = self.line_tops[here] or 0
					load_more_lines(self, rows > 0, function(by)
						here = here + by
						walk()
					end, done)
				end
				walk()
			end, done)
		end
		local index = find_line_index(self, from)
		if index then return go(index) end
		load_row_by_key(self, from.key, go, done)
	end)
end

-- Activates the first visible cell if no cell is active.
function Grid:activate_first_visible_cell()
	--: returns()
	local plain = { should_extend = false, should_add = false } --: is(plain, SelectionMode)
	if not self.active_cell then move_by_cells(self, 0, 0, plain) end
end

-- Selects a cell. row: an index of get_visible_cells(). row 0 selects the whole column, column 0 the whole row, and both the whole table.
function Grid:select_at(row, column, mode)
	--: is(row, Number); is(column, Number); is(mode, SelectionMode)
	--: returns()
	self.hint, self.last_shown_hint = nil, nil
	local count = #self.table.columns
	if row == 0 then
		local first, last = self.lines[1], self.lines[#self.lines]
		if not first or not last then return end
		local index = max(1, column)
		local cell_position, to = cell_position_from_line(first, column == 0 and 1 or index), cell_position_from_line(last, column == 0 and count or index)
		local before = self.selected_ranges[#self.selected_ranges]
		if mode.should_extend and before and before.is_columns then before.end_cell = to
		else
			if not mode.should_add then self.selected_ranges = {} end
			self.selected_ranges[#self.selected_ranges + 1] = create_cell_range(cell_position, to, column == 0, true)
			local top = self.lines[find_line_index_at_height(self, self.scroll_top)] or first
			self.active_cell = cell_position_from_line(top, index)
		end
		return notify_changed(self)
	end
	if column ~= 0 then return activate_line_cell(self, row, column, mode) end
	local line, before = self.lines[row], self.selected_ranges[#self.selected_ranges]
	if not line then return end
	local cell_position = cell_position_from_line(line, count)
	if mode.should_extend and before and before.is_rows then before.end_cell = cell_position
	else
		if not mode.should_add then self.selected_ranges = {} end
		self.selected_ranges[#self.selected_ranges + 1] = create_cell_range(cell_position_from_line(line, 1), cell_position, true, false)
		self.active_cell = cell_position_from_line(line, 1)
	end
	notify_changed(self)
end

-- Extends the last range to a cell, for example while the user drags. row, column: as in select_at().
function Grid:extend_selection_to(row, column)
	--: is(row, Number); is(column, Number)
	--: returns()
	local last = self.selected_ranges[#self.selected_ranges]
	if not last then return end
	if last.is_columns then return self:select_at(0, column, { should_extend = true, should_add = false }) end
	if last.is_rows then return self:select_at(row, 0, { should_extend = true, should_add = false }) end
	activate_line_cell(self, max(1, min(row, #self.lines)), column, { should_extend = true, should_add = false })
end

local function select_whole_rows_or_columns(self, is_rows, is_columns)
	--: is(self, Grid); is(is_rows, Boolean); is(is_columns, Boolean)
	--: returns()
	local active, last = self.active_cell, self.selected_ranges[#self.selected_ranges]
	if not active then return end
	if last then
		if is_rows then last.is_rows, last.start_cell.column, last.end_cell = true, 1, { key = last.end_cell.key, sort_position = last.end_cell.sort_position, row_number = last.end_cell.row_number, column = #self.table.columns } end
		if is_columns then last.is_columns = true end
	end
	notify_changed(self)
end

-- Returns the first and last sort position and the first and last column of a range.
local function compute_range_bounds(self, area)
	--: is(self, Grid); is(area, CellRange)
	--: returns(Number, Number, Number, Number)
	local from, to = min(area.start_cell.sort_position, area.end_cell.sort_position), max(area.start_cell.sort_position, area.end_cell.sort_position)
	if area.is_columns then from, to = -huge, huge end
	local first, last = min(area.start_cell.column, area.end_cell.column), max(area.start_cell.column, area.end_cell.column)
	if area.is_rows then first, last = 1, #self.table.columns end
	return from, to, first, last
end

function Grid:is_cell_selected(line, column)
	--: is(line, GridLine); is(column, Number)
	--: returns(Boolean)
	local sort_position = line.row.sort_position or 0
	for _, area in ipairs(self.selected_ranges) do
		local from, to, first, last = compute_range_bounds(self, area)
		if sort_position >= from and sort_position <= to and column >= first and column <= last then return true end
	end
	return false
end

function Grid:is_row_selected(line)
	--: is(line, GridLine)
	--: returns(Boolean)
	local sort_position = line.row.sort_position or 0
	for _, area in ipairs(self.selected_ranges) do
		local from, to = compute_range_bounds(self, area)
		if sort_position >= from and sort_position <= to then return true end
	end
	return false
end

-- Returns the loaded line with a row number as the user sees it.
function Grid:find_line_by_row_number(number)
	--: is(number, Number)
	--: returns(Optional(GridLine))
	for _, line in ipairs(self.frozen_lines) do if line.row.number == number then return line end end
	local index = self.line_index_by_row_number[number]
	return index and self.lines[index] or nil
end

-- Returns whether handle_key() uses a key, so that it must not trigger anything else.
function Grid:can_handle_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	if key_event.is_alt_pressed or key_event.is_super_pressed then return false end
	local key, is_plain = key_event.key_name or "", not key_event.is_ctrl_pressed and not key_event.is_shift_pressed
	if key == "up" or key == "down" or key == "left" or key == "right" or key == "home" or key == "end" then return true end
	if key == "escape" and (self:get_query_progress() or self.cut_range) then return true end
	if key == "page_up" or key == "page_down" then return not key_event.is_ctrl_pressed end
	if key == "space" or key_event.text == " " then return key_event.is_shift_pressed ~= key_event.is_ctrl_pressed or not key_event.is_ctrl_pressed end
	if key == "enter" then return is_plain and (self.can_change or self.grid_options.open_cell ~= nil and self.active_cell ~= nil) end
	-- In a table, these keys always apply to the cells and never to the file.
	if key == "delete" or key == "backspace" then return true end
	if key == "f2" or key == "insert" then return self.can_change end
	if key_event.is_ctrl_pressed then return key == "a" end
	return key_event.text ~= nil and key ~= "tab" and key ~= "escape"
end

-- Performs the action of a key. Returns whether there was one.
function Grid:handle_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	if key_event.is_alt_pressed or key_event.is_super_pressed then return false end
	self.hint, self.last_shown_hint = nil, nil
	local selection_mode = { should_extend = key_event.is_shift_pressed, should_add = false } --: is(selection_mode, SelectionMode)
	local _, held = measure_frozen_rows(self)
	local key, page = key_event.key_name or "", max(1, find_line_index_at_height(self, self.scroll_top + self.view_height) - find_line_index_at_height(self, self.scroll_top + held) - 1)
	local go = key_event.is_ctrl_pressed and move_to_data_edge or move_by_cells
	if key == "up" then go(self, -1, 0, selection_mode) elseif key == "down" then go(self, 1, 0, selection_mode) elseif key == "left" then go(self, 0, -1, selection_mode) elseif key == "right" then go(self, 0, 1, selection_mode)
	elseif key == "page_up" and not key_event.is_ctrl_pressed then move_by_cells(self, -page, 0, selection_mode) elseif key == "page_down" and not key_event.is_ctrl_pressed then move_by_cells(self, page, 0, selection_mode)
	elseif key == "home" then if key_event.is_ctrl_pressed then move_to_table_edge(self, false, 1, selection_mode) else move_by_cells(self, 0, -huge, selection_mode) end
	elseif key == "end" then if key_event.is_ctrl_pressed then move_to_table_edge(self, true, #self.table.columns, selection_mode) else move_by_cells(self, 0, huge, selection_mode) end
	elseif key_event.is_ctrl_pressed and key == "a" then
		if not self.active_cell then move_by_cells(self, 0, 0, selection_mode) end
		self:select_at(0, 0, { should_extend = false, should_add = false })
	elseif (key == "space" or key_event.text == " ") and key_event.is_shift_pressed ~= key_event.is_ctrl_pressed then select_whole_rows_or_columns(self, key_event.is_shift_pressed, key_event.is_ctrl_pressed)
	elseif key == "escape" and self:get_query_progress() then self:cancel_query()
	elseif key == "escape" and self.cut_range then
		self:end_cut(nil)
		self:show_hint("Cut canceled")
	elseif key == "escape" and #self.selected_ranges > 0 then
		local active = self.active_cell
		self.selected_ranges = active and { create_cell_range(active, active, false, false) } or {}
		notify_changed(self)
		return false
	elseif key == "enter" and not key_event.is_ctrl_pressed and not key_event.is_shift_pressed then
		local open_cell, active = self.grid_options.open_cell, self.active_cell
		if self.can_change then
			if not key_event.is_repeat then self:begin_cell_edit(nil) end
			return true
		end
		if not open_cell or not active then return false end
		if not key_event.is_repeat then open_cell(active.key, active.column) end
	elseif not self.grid_options.table_writer then return false
	elseif key == "f2" then self:begin_cell_edit(nil)
	elseif key == "delete" or key == "backspace" then self:clear_selected_cells("clear cells")
	elseif key == "insert" then self:add_row()
	elseif key_event.text and not key_event.is_ctrl_pressed and key ~= "tab" and key ~= "enter" and key ~= "escape" and not key_event.text:find("[%z\1-\31\127]") then self:begin_cell_edit(key_event.text)
	else return false end
	return true
end

-- Sorting and filters ---------------------------------------------------------------------------------------------------------------

local function requery(self, next_)
	--: is(self, Grid); is(next_, Optional(Function({}, {})))
	--: returns()
	local active = self.active_cell
	-- A range would contain different rows afterwards.
	self.selected_ranges = {}
	restart_query(self, { discriminator = "first" }, next_)
	-- The active row has a new position.
	if active then activate_by_key(self, active.key, active.column) end
end

-- Sorts by a column. Rows with equal values keep the previous sorting. how: nil stops sorting by this column.
function Grid:sort(column, how)
	--: is(column, Number); is(how, Optional(OneOf("up", "down")))
	--: returns()
	local own = self.table.columns[column]
	if not own then return end
	local order = {}
	--: is(order, List(tables.Order))
	if how then order[1] = { column = own.id, is_descending = how == "down" } end
	for _, one in ipairs(self.order) do if one.column ~= own.id then order[#order + 1] = one end end
	-- A range would contain different rows afterwards.
	self.order, self.cut_range = order, nil
	requery(self, nil)
	notify_changed(self)
end

-- Only shows the rows that match all conditions.
function Grid:set_filter_conditions(conditions)
	--: is(conditions, List(properties.Condition))
	--: returns()
	self.conditions, self.row_count, self.cut_range = conditions, nil, nil
	-- Do this last, because it also reads all rows.
	requery(self, function() count_rows(self) end)
	notify_changed(self)
end

-- Returns a text for the user about what is taking long, and its progress in percent if known. Returns nil if nothing is.
function Grid:get_query_progress()
	--: returns(Optional(String), Optional(Number))
	local waits, answered = self.query_progress, self.completed_query
	if not waits or self.grid_options.event_loop.now_ms() - waits.query_started_at_ms < PROGRESS_DELAY_MS then return nil, nil end
	local is_other = answered == nil or answered.conditions ~= self.conditions
	return #self.conditions > 0 and is_other and "Filtering…" or "Sorting…", waits.percent
end

-- Cancels the current sorting or filtering, and returns to the sorting and filters of the rows that are still visible.
function Grid:cancel_query()
	--: returns()
	if not self.query_progress then return end
	self.cut_range = nil
	local answered, line = self.completed_query, self.lines[find_line_index_at_height(self, self.scroll_top)]
	self.order, self.conditions = answered and answered.order or {}, answered and answered.conditions or {}
	restart_query(self, line and { discriminator = "from", key = line.row.key } or { discriminator = "first" }, function() count_rows(self) end)
	notify_changed(self)
end

-- Returns the condition that matches rows with this value in a column, or nil if there is none.
local function condition_from_value(column, value)
	--: is(column, tables.Column); is(value, tables.Value)
	--: returns(Optional(properties.Condition))
	if type(value) == "table" then if value.discriminator == "formula" then value = tables.value_or_nothing(value.cached_value) else value = tables.value_or_nothing(value) end end
	if type(value) == "string" then
		if value == "" then return { discriminator = "not", condition = { discriminator = "has", name = column.id } } end
		return { discriminator = "text is", name = column.id, text = value }
	elseif type(value) == "number" then return { discriminator = "number from to", name = column.id, min_number = value, max_number = value }
	elseif type(value) == "boolean" then return { discriminator = "is so", name = column.id, is_true = value }
	elseif value.discriminator == "nothing" then return { discriminator = "not", condition = { discriminator = "has", name = column.id } }
	elseif value.discriminator == "null" then return { discriminator = "text is", name = column.id, text = "null" }
	elseif value.discriminator == "integer" then return { discriminator = "text is", name = column.id, text = value.digits }
	elseif value.discriminator == "moment" then
		for _, property in ipairs(tables.properties({ column }, { value })) do
			if property.discriminator == "time" then return { discriminator = "time from before", name = column.id, from_unix_seconds = property.unix_seconds, before_unix_seconds = property.unix_seconds + 1 } else continue end
		end
	else return nil end
	return nil
end

local function get_line_value(line, index)
	--: is(line, GridLine); is(index, Number)
	--: returns(tables.Value)
	local fixed = line.frozen_row
	if index < line.first_value_column then return tables.value_or_nothing(fixed and fixed.values[index]) end
	return tables.value_or_nothing(line.row.values[index - line.first_value_column + 1])
end

-- Returns the condition that matches rows with the value of the active cell, or nil if there is none.
function Grid:condition_from_active_cell()
	--: returns(Optional(properties.Condition))
	local active = self.active_cell
	local index, column = find_line_index(self, active), active and self.table.columns[active.column]
	local line = index and self.lines[index]
	if not active or not line or not column then return nil end
	return condition_from_value(column, get_line_value(line, active.column))
end

-- Returns conditions for the most frequent values of a column in the loaded rows, the most frequent one first.
function Grid:list_common_conditions(index, max_count)
	--: is(index, Number); is(max_count, Number)
	--: returns(List(properties.Condition))
	local column, by, all = self.table.columns[index], {}, {}
	--: is(by, Map(String, ValueFrequency)); is(all, List(ValueFrequency))
	local conditions = {} --: is(conditions, List(properties.Condition))
	if not column then return conditions end
	for i, line in ipairs(self.lines) do
		local condition = condition_from_value(column, get_line_value(line, index))
		if condition then
			local key = self:describe_condition(condition)
			local one = by[key]
			if one then one.count = one.count + 1
			else
				local value_frequency = { condition = condition, count = 1, first_line_index = i }
				--: is(value_frequency, ValueFrequency)
				by[key], all[#all + 1] = value_frequency, value_frequency
			end
		end
	end
	table.sort(all, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.first_line_index < b.first_line_index
	end)
	for i = 1, min(max_count, #all) do
		local one = all[i]
		if one then conditions[i] = one.condition end
	end
	return conditions
end

-- Returns the condition that matches cells that contain a text or, if the text is a number, have this value.
function M.create_contains_condition(column, text)
	--: is(column, tables.Column); is(text, String)
	--: returns(properties.Condition)
	local number, has = tonumber(text), { discriminator = "text has", name = column.id, text = text }
	--: is(has, properties.Condition)
	if not number then return has end
	return { discriminator = "any of", conditions = { has, { discriminator = "number from to", name = column.id, min_number = number, max_number = number } } }
end

local function format_date_time(seconds)
	--: is(seconds, Number)
	--: returns(String)
	local year, month, day = tables.date_of(floor(seconds / 86400))
	local rest = seconds % 86400
	local text = ("%04d-%02d-%02d"):format(year, month, day)
	return rest == 0 and text or text .. (" %02d:%02d"):format(floor(rest / 3600), floor(rest / 60) % 60)
end

-- Returns the description of a condition for the user.
function Grid:describe_condition(condition)
	--: is(condition, properties.Condition)
	--: returns(String)
	if condition.discriminator == "not" then return "not: " .. self:describe_condition(condition.condition) end
	if condition.discriminator == "any of" then
		local all = {}
		--: is(all, List(String))
		for i, each in ipairs(condition.conditions) do all[i] = self:describe_condition(each) end
		return table.concat(all, " or ")
	end
	local name = condition.name or "anything"
	for _, column in ipairs(self.table.columns) do if column.id == name then name = get_column_label(column) break end end
	if condition.discriminator == "has" then return name .. " isn't empty"
	elseif condition.discriminator == "text has" then return name .. " contains “" .. condition.text .. "”"
	elseif condition.discriminator == "text is" then return name .. " is “" .. condition.text .. "”"
	elseif condition.discriminator == "is so" then return name .. " is " .. tostring(condition.is_true) end
	local from, to, between = nil, nil, " to "
	--: is(from, Optional(String)); is(to, Optional(String))
	if condition.discriminator == "number from to" then
		local low, max_number = condition.min_number, condition.max_number
		from, to = low and tables.text(low), max_number and tables.text(max_number)
	elseif condition.discriminator == "time from before" then
		local low, before_unix_seconds = condition.from_unix_seconds, condition.before_unix_seconds
		from, to, between = low and format_date_time(low), before_unix_seconds and format_date_time(before_unix_seconds), " to before "
	end
	if from and from == to then return name .. " is " .. from end
	return name .. (from and to and " from " .. from .. between .. to or from and " from " .. from or to and between .. to or "")
end

-- Copying ---------------------------------------------------------------------------------------------------------------------------

-- Returns the rows of a range, or nil if some of them aren't loaded.
local function list_loaded_rows(self, area)
	--: is(self, Grid); is(area, CellRange)
	--: returns(Optional(List(tables.Row)))
	local from, to, first, last = compute_range_bounds(self, area)
	local top, bottom = self.lines[1], self.lines[#self.lines]
	if not top or not bottom or not self.is_first and (top.row.sort_position or 0) > from or not self.is_last and (bottom.row.sort_position or 0) < to then return nil end
	local rows = {}
	--: is(rows, List(tables.Row))
	for _, line in ipairs(self.lines) do
		if line.first_value_column > first or self.last_column < last then return nil end
		local sort_position = line.row.sort_position or 0
		if sort_position >= from and sort_position <= to then rows[#rows + 1] = line.row end
	end
	return rows
end

local function copy_row_values(row, offset, first, last)
	--: is(row, tables.Row); is(offset, Number); is(first, Number); is(last, Number)
	--: returns(List(tables.Value))
	local values = {}
	--: is(values, List(tables.Value))
	for i = first, last do values[i - first + 1] = tables.value_or_nothing(row.values[i - offset + 1]) end
	return values
end

-- Returns the values of the selection, or nil if some of them aren't loaded. If there are several ranges, returns only the last one,
-- because spreadsheets can't paste several ranges either.
local function get_loaded_selected_values(self)
	--: is(self, Grid)
	--: returns(Optional(List(List(tables.Value))))
	local area = self.selected_ranges[#self.selected_ranges]
	local rows = area and list_loaded_rows(self, area)
	if not area or not rows then return nil end
	local _, _, first, last = compute_range_bounds(self, area)
	local out = {}
	--: is(out, List(List(tables.Value)))
	for i, row in ipairs(rows) do out[i] = copy_row_values(row, self.first_column, first, last) end
	return out
end

-- Returns cells as tab-separated text, the format in which spreadsheets exchange them. For a single cell, returns only its text.
local function text_from_values(rows)
	--: is(rows, List(List(tables.Value)))
	--: returns(String)
	local parts, first = {}, rows[1]
	--: is(parts, List(String))
	local only = first and first[1]
	if #rows == 1 and first and #first == 1 and only ~= nil then return tables.text(only) end
	for _, row in ipairs(rows) do
		local cells = {}
		--: is(cells, List(String))
		for i, value in ipairs(row) do cells[i] = tab_separated_cells.quoted(tables.text(value)) end
		parts[#parts + 1] = table.concat(cells, "\t") .. "\r\n"
	end
	return table.concat(parts)
end

-- Passes the values of the last selected range to the callback. If they are loaded, does so before it returns.
function Grid:read_selected_values(callback)
	--: is(callback, results.ResultCallback(List(List(tables.Value))))
	--: returns(results.Operation)
	local loaded_selected_values = get_loaded_selected_values(self)
	if loaded_selected_values then
		callback(results.success(loaded_selected_values))
		return results.create_operation_sequence().operation
	end
	local area = self.selected_ranges[#self.selected_ranges]
	if not area then return results.deliver_later(self.grid_options.event_loop, callback, results.failed("nothing is selected")) end
	local from, to, first, last = compute_range_bounds(self, area)
	local steps, out, size = results.create_operation_sequence(), {}, 0
	--: is(out, List(List(tables.Value)))
	local begins = area.start_cell.sort_position <= area.end_cell.sort_position and area.start_cell or area.end_cell
	local table_, conditions, order = self.table, self.conditions, self.order
	local function go(row_position)
		--: is(row_position, tables.RowPosition)
		--: returns()
		steps.set_current_operation(read_rows(table_, { conditions = conditions, order = order, row_position = row_position, count = 1000, from_column = first, to_column = last }, function(read)
			if read.discriminator ~= "done" then return callback(read) end
			local final = read.value.rows[#read.value.rows]
			for _, row in ipairs(read.value.rows) do
				if (row.sort_position or 0) <= to then
					local values = copy_row_values(row, first, first, last)
					for _, value in ipairs(values) do size = size + (type(value) == "string" and #value or 8) end
					out[#out + 1] = values
				end
			end
			if size > MAX_COPIED_BYTES then return callback(results.failed("the selection is too large to copy")) end
			if read.value.is_last or not final or (final.sort_position or 0) >= to then return callback(results.success(out)) end
			go({ discriminator = "after", key = final.key })
		end))
	end
	go(from == -huge and { discriminator = "first" } or { discriminator = "from", key = begins.key })
	return steps.operation
end

-- Passes the last selected range to the callback as tab-separated text. If it's loaded, does so before it returns.
function Grid:read_selected_text(callback)
	--: is(callback, results.ResultCallback(String))
	--: returns(results.Operation)
	return self:read_selected_values(function(read)
		if read.discriminator ~= "done" then return callback(read) end
		callback(results.success(text_from_values(read.value)))
	end)
end

-- Returns the last selected range as tab-separated text. If it isn't loaded yet, returns nil and later passes the text to the `copy_text`
-- option.
function Grid:copy_selection()
	--: returns(Optional(String))
	local values, copy = get_loaded_selected_values(self), self.grid_options.copy_text
	if values then
		local text = text_from_values(values)
		local copied = { text = text, values = values } --: is(copied, CopiedCells)
		self.last_copied_cells = copied
		return text
	end
	if not copy then return nil end
	self:read_selected_text(function(told)
		if told.discriminator == "done" then return copy(told.value) end
		if told.discriminator == "failed" or told.discriminator == "not now" or told.discriminator == "unclear" then self.error_message = told.error_message else self.error_message = nil end
		notify_changed(self)
	end)
	return nil
end

-- Editing ---------------------------------------------------------------------------------------------------------------------------

-- Shows a message to the user. text: nil removes the current one.
function Grid:show_hint(text)
	--: is(text, Optional(String))
	--: returns()
	self.hint = text
	notify_changed(self)
end
local function show_hint(self, text)
	--: is(self, Grid); is(text, Optional(String))
	--: returns()
	self:show_hint(text)
end

-- Returns the writer of the table, or nil if it can't be edited at the moment. In that case, tells the user why.
local function get_table_editor(self)
	--: is(self, Grid)
	--: returns(Optional(tables.TableEditor))
	local table_writer = self.grid_options.table_writer
	if not table_writer or not self.can_change then
		show_hint(self, table_writer and (self.grid_options.read_only_message or "View only.") or "This table is read-only")
		return nil
	end
	return table_writer
end

-- Turns editing on or off. While it's off, attempts to edit only show why that isn't possible.
function Grid:set_editable(is_editable)
	--: is(is_editable, Boolean)
	--: returns()
	if not is_editable then self.edited_cell, self.cut_range = nil, nil end
	self.can_change, self.hint = is_editable and self.grid_options.table_writer ~= nil, nil
	notify_changed(self)
end

-- Must be called when the table was changed through its writer. what: as in tables.table_edits.
function Grid:handle_table_change(what)
	--: is(what, OneOf("cells", "rows", "table", "said"))
	--: returns()
	local table_writer = self.grid_options.table_writer
	if not table_writer then return end
	if what == "table" then return self:show_table(table_writer.table()) end
	if what == "cells" or what == "rows" then
		-- Pasting would undo what was entered since.
		self.cut_range = nil
		for _, all in ipairs({ self.lines, self.frozen_lines }) do
			for _, line in ipairs(all) do
				local fixed = line.frozen_row
				line.row = table_writer.renew(line.row)
				if fixed then line.frozen_row = table_writer.renew(fixed) end
			end
		end
		self:update_line_heights()
		if what == "rows" then self:reload() end
	end
	notify_changed(self)
end

-- Starts editing the active cell. text: the initial text. nil: the content of the cell.
function Grid:begin_cell_edit(text)
	--: is(text, Optional(String))
	--: returns()
	if not get_table_editor(self) then return end
	local active = self.active_cell
	if not active then return show_hint(self, "No cell is selected") end
	local column = self.table.columns[active.column]
	if not column then return end
	if column.is_fixed then return show_hint(self, "“" .. column.name .. "” is a calculated column") end
	queue_command(self, function(done)
		load_row_by_key(self, active.key, function(index)
			local line = self.lines[index]
			if line and self.active_cell == active then
				local row, first, fixed = line.row, line.first_value_column, line.frozen_row
				if active.column < first and fixed then row, first = fixed, 1 end
				local before = tables.value_or_nothing(row.values[active.column - first + 1])
				local cell_styles = row.cell_styles
				local look = cell_styles and cell_styles[active.column - first + 1]
				local old = look and look.typing or tables.typing(before)
				local open_cell = self.grid_options.open_cell
				if tables.get_value_type(before) == "nested" and open_cell and not text then
					open_cell(active.key, active.column)
					return done()
				end
				if row.unsaved and row.unsaved.discriminator == "removed" then self.hint = "This row will be deleted"
				elseif not old then self.hint = "Not text: can't be edited"
				else
					self.selected_ranges = { create_cell_range(active, active, false, false) }
					local typed = { key = active.key, sort_position = active.sort_position, column_index = active.column, column = column, text = text or old, row = row, first_value_column = first, previous_value = before, is_new_text = text ~= nil, error_message = nil } --: is(typed, CellEditState)
					self.edited_cell = typed
				end
				scroll_cell_into_view(self, index, active.column)
				notify_changed(self)
			end
			done()
		end, done)
	end)
end

-- Discards the entered text.
function Grid:cancel_cell_edit()
	--: returns()
	self.edited_cell, self.is_focus_requested = nil, true
	notify_changed(self)
end

-- Enters the text in the edited cell. If it isn't valid, the cell stays in edit mode and shows why.
-- direction: which cell to activate next. "stay": none. "away": the user has moved the focus elsewhere, so an invalid text is discarded
-- with a message.
function Grid:finish_cell_edit(text, direction)
	--: is(text, String); is(direction, OneOf("up", "down", "left", "right", "stay", "away"))
	--: returns()
	local typed, table_writer = self.edited_cell, self.grid_options.table_writer
	if not typed or not table_writer then return end
	if typed.is_new_text or text ~= typed.text then
		local value, error_message = tables.parse_input(text, typed.column, self.table.kinds, typed.previous_value)
		if value ~= nil then
			local put = { row = typed.row, first_value_column = typed.first_value_column, column = typed.column_index, value = value, text = text } --: is(put, tables.CellEdit)
			local _, problem = table_writer.set("typing", { put }, {})
			error_message = problem
		end
		if error_message then
			-- The user has moved on, so don't take them back to the cell.
			if direction == "away" then self.edited_cell = nil show_hint(self, "“" .. text .. "” wasn't entered: " .. error_message) return end
			typed.error_message = error_message
			return notify_changed(self)
		end
	end
	self.edited_cell, self.is_focus_requested = nil, direction ~= "away"
	local plain = { should_extend = false, should_add = false } --: is(plain, SelectionMode)
	if direction == "down" then move_by_cells(self, 1, 0, plain) elseif direction == "up" then move_by_cells(self, -1, 0, plain) elseif direction == "right" then move_by_cells(self, 0, 1, plain) elseif direction == "left" then move_by_cells(self, 0, -1, plain) end
	notify_changed(self)
end

-- Reads all rows of a range, including those that aren't loaded, and passes them to the callback, together with the key of the row after
-- them.
local function read_range_rows(self, area, from_column, to_column, most, callback)
	--: is(self, Grid); is(area, CellRange); is(from_column, Number); is(to_column, Number); is(most, Number)
	--: is(callback, Function({ List(tables.Row), Optional(String) }, {}))
	--: returns()
	local from, to = compute_range_bounds(self, area)
	local begins, all, table_ = area.start_cell.sort_position <= area.end_cell.sort_position and area.start_cell or area.end_cell, {}, self.table
	--: is(all, List(tables.Row))
	self.pending_change_count = self.pending_change_count + 1
	local function go(row_position)
		--: is(row_position, tables.RowPosition)
		--: returns()
		read_rows(table_, { conditions = self.conditions, order = self.order, row_position = row_position, count = min(1000, most + 1), from_column = from_column, to_column = to_column }, function(read)
			local final, following, is_over = nil, nil, false
			--: is(final, Optional(tables.Row)); is(following, Optional(String))
			if self.table ~= table_ then is_over = true elseif read.discriminator ~= "done" then is_over = true else
				final, is_over = read.value.rows[#read.value.rows], read.value.is_last
				for _, row in ipairs(read.value.rows) do
					if (row.sort_position or 0) <= to then all[#all + 1] = row elseif not following then following, is_over = row.key, true end
				end
			end
			if #all <= most and final and not is_over then return go({ discriminator = "after", key = final.key }) end
			self.pending_change_count = self.pending_change_count - 1
			if read.discriminator ~= "done" then return show_hint(self, "Can't read these rows") end
			if self.table ~= table_ then return show_hint(self, "Not done: the table changed") end
			if #all > most then return show_hint(self, "Too many cells to change at once") end
			callback(all, following)
		end)
	end
	go(from == -huge and { discriminator = "first" } or { discriminator = "from", key = begins.key })
end

-- Passes the edits that clear these ranges to the callback, or why they can't be cleared.
local function collect_clearing_edits(self, areas, callback)
	--: is(self, Grid); is(areas, List(CellRange)); is(callback, Function({ List(tables.CellEdit), Optional(String) }, {}))
	--: returns()
	local puts = {} --: is(puts, List(tables.CellEdit))
	local refused = nil --: is(refused, Optional(String))
	local function go(i)
		--: is(i, Number)
		--: returns()
		local area = areas[i]
		if not area then return callback(puts, refused) end
		local _, _, first, last = compute_range_bounds(self, area)
		read_range_rows(self, area, first, last, floor(MAX_CHANGED_CELL_COUNT / (last - first + 1)), function(rows)
			for _, row in ipairs(rows) do
				for index = first, last do
					local column, before = self.table.columns[index], tables.value_or_nothing(row.values[index - first + 1])
					if column and not column.is_fixed and tables.text(before) ~= "" and not (row.unsaved and row.unsaved.discriminator == "removed") then
						local value, error_message = tables.parse_input("", column, self.table.kinds, before)
						if value == nil then refused = error_message else puts[#puts + 1] = { row = row, first_value_column = first, column = index, value = value } end
					end
				end
			end
			go(i + 1)
		end)
	end
	go(1)
end

-- undo_label: the name of the undo step.
function Grid:clear_selected_cells(undo_label)
	--: is(undo_label, String)
	--: returns()
	local table_editor = get_table_editor(self)
	if not table_editor then return end
	collect_clearing_edits(self, self.selected_ranges, function(puts, refused)
		-- Either clear all of the cells or none, as when pasting.
		if refused then return show_hint(self, "Can't clear these cells: " .. refused) end
		local _, error_message = table_editor.set(undo_label, puts, {})
		show_hint(self, error_message)
	end)
end

-- Marks the last selected range to be moved to where it is pasted (move_cut_cells). Returns false if the cells can't be edited. The mark is
-- removed when they are pasted, and by sorting, filtering and changes of cells.
-- id: identifies this cut for end_cut().
function Grid:begin_cut(id)
	--: is(id, String)
	--: returns(Boolean)
	local area = self.selected_ranges[#self.selected_ranges]
	if not area or not get_table_editor(self) then return false end
	local cut_range = { id = id, range = create_cell_range(area.start_cell, area.end_cell, area.is_rows, area.is_columns) } --: is(cut_range, CutRange)
	self.cut_range = cut_range
	notify_changed(self)
	return true
end
-- Removes the mark of the cells to move. id: only if they were marked with this id. nil: in any case.
function Grid:end_cut(id)
	--: is(id, Optional(String))
	--: returns()
	local cut_range = self.cut_range
	if not cut_range or id and cut_range.id ~= id then return end
	self.cut_range = nil
	notify_changed(self)
end
-- Returns whether a cell is marked to be moved.
function Grid:is_cut(line, column)
	--: is(line, GridLine); is(column, Number)
	--: returns(Boolean)
	local cut_range, sort_position = self.cut_range, line.row.sort_position or 0
	if not cut_range then return false end
	local from, to, first, last = compute_range_bounds(self, cut_range.range)
	return sort_position >= from and sort_position <= to and column >= first and column <= last
end

-- The cells that a move takes away. clearing_edits: the edits that clear them. source_grid: the grid that contains them.
--: MovedCells = { clearing_edits = List(tables.CellEdit), source_grid = Grid }
-- Pastes cells at the active cell or into the selection.
-- given: the texts of the cells. values: their values with types, if known. as_typed: for each row, the columns whose text is parsed as if
-- the user had typed it.
-- moved: what to clear after the cells were pasted.
local function paste_cells(self, given, values, as_typed, moved)
	--: is(moved, Optional(MovedCells)); is(self, Grid); is(given, List(List(String))); is(values, Optional(List(List(tables.Value))))
	--: is(as_typed, List(Map(Number, Boolean)))
	--: returns()
	local table_editor = get_table_editor(self)
	if not table_editor then return end
	local area, columns, kinds = self.selected_ranges[#self.selected_ranges], self.table.columns, self.table.kinds
	local high, width = #given, 0
	for _, row in ipairs(given) do width = max(width, #row) end
	if values then high, width = #values, #(values[1] or {}) end
	if not area then
		if #self.lines > 0 or not self.table.adds then return show_hint(self, "No cell is selected") end
	end
	local _, _, first, last = 0, 0, 1, 1
	if area then _, _, first, last = compute_range_bounds(self, area) end
	-- If the selection is an exact multiple of the pasted cells, repeat them to fill it.
	local across = (last - first + 1) % width == 0 and last - first + 1 or width
	last = first + across - 1
	if last > #columns then return show_hint(self, ("Can't paste here: too few columns (%d)"):format(#columns)) end
	if high * across > MAX_CHANGED_CELL_COUNT then return show_hint(self, "Too many cells to change at once") end
	-- Returns the new value of a cell, or nil and why it can't be pasted.
	local function meant(row, index, before)
		--: is(row, Number); is(index, Number); is(before, tables.Value)
		--: returns(Optional(tables.Value), Optional(String))
		local column, i, k = columns[index], (row - 1) % high + 1, (index - first) % width + 1
		if not column then return nil, nil end
		if values then
			local own = values[i]
			local value = tables.value_or_nothing(own and own[k])
			if column.is_fixed then return nil, "“" .. column.name .. "” is a calculated column" end
			local by_hand = as_typed[i]
			if by_hand and by_hand[k] then return tables.parse_input(tables.text(value), column, kinds, before) end
			-- A formula would refer to other cells here, so paste its result.
			if type(value) == "table" then if value.discriminator == "formula" then value = tables.value_or_nothing(value.cached_value) else value = tables.value_or_nothing(value) end end
			if tables.get_value_type(before) == "nested" then return tables.parse_input("", column, kinds, before) end
			-- The cell only shows a shortened preview of its value.
			if tables.get_value_type(value) == "nested" then return nil, "a nested value can't be pasted into a cell" end
			for _, kind in ipairs(kinds) do if kind == tables.get_value_type(value) then return value, nil end end
			if tables.get_value_type(value) == "null" then return tables.parse_input("", column, kinds, tables.NOTHING) end
			return tables.parse_input(tables.text(value), column, kinds, tables.NOTHING)
		end
		local own = given[i]
		return tables.parse_input(own and own[k] or "", column, kinds, before)
	end
	local function put(rows, count)
		--: is(rows, List(tables.Row)); is(count, Number)
		--: returns()
		local puts, added = {}, {}
		--: is(puts, List(tables.CellEdit)); is(added, List(List(tables.Value)))
		for i = 1, count do
			local row, own = rows[i], {}
			--: is(own, List(tables.Value))
			if not row then for index = 1, first - 1 do own[index] = tables.NOTHING end end
			for index = first, last do
				local value, error_message = meant(i, index, row and tables.value_or_nothing(row.values[index - first + 1]) or tables.NOTHING)
				if value == nil then return show_hint(self, "Can't paste: " .. (error_message or "")) end
				if row then puts[#puts + 1] = { row = row, first_value_column = first, column = index, value = value } else own[index] = value end
			end
			if not row then added[#added + 1] = own end
		end
		if #added > 0 and not self.table.adds then return show_hint(self, ("Can't paste here: too few rows (%d), and rows can't be added"):format(#rows)) end
		if moved and moved.source_grid == self then
			-- Clear and paste in one undo step. The two ranges can overlap.
			local is_target = {} --: is(is_target, Set(String))
			for _, cell_edit in ipairs(puts) do is_target[cell_edit.column .. " " .. cell_edit.row.key] = true end
			for _, cell_edit in ipairs(moved.clearing_edits) do if not is_target[cell_edit.column .. " " .. cell_edit.row.key] then puts[#puts + 1] = cell_edit end end
		end
		local _, error_message = table_editor.set(moved and "move cells" or "paste", puts, added)
		if moved and not error_message then
			local from = moved.source_grid
			local others = from.grid_options.table_writer
			from:end_cut(nil)
			if from ~= self and others then
				local _, problem = others.set("move cells", moved.clearing_edits, {})
				show_hint(from, problem)
			end
		end
		if area and not error_message then
			local begins, final = area.start_cell.sort_position <= area.end_cell.sort_position and area.start_cell or area.end_cell, rows[min(count, #rows)]
			if final then self.selected_ranges = { create_cell_range({ key = begins.key, sort_position = begins.sort_position, row_number = begins.row_number, column = first }, { key = final.key, sort_position = final.sort_position or 0, row_number = final.number, column = last }, false, false) } end
		end
		show_hint(self, error_message)
	end
	if not area then return put({}, high) end
	-- Includes the cells below the selection.
	local function from_here()
		--: returns()
		local begins = area.start_cell.sort_position <= area.end_cell.sort_position and area.start_cell or area.end_cell
		self.pending_change_count = self.pending_change_count + 1
		read_rows(self.table, { conditions = self.conditions, order = self.order, row_position = area.is_columns and { discriminator = "first" } or { discriminator = "from", key = begins.key }, count = high, from_column = first, to_column = last }, function(read)
			self.pending_change_count = self.pending_change_count - 1
			if read.discriminator ~= "done" then return show_hint(self, "Can't read these rows") end
			put(read.value.rows, high)
		end)
	end
	if area.is_columns and high > 1 then return from_here() end
	read_range_rows(self, area, first, last, max(high, floor(MAX_CHANGED_CELL_COUNT / across)), function(chosen)
		if #chosen < high or #chosen % high > 0 then return from_here() end
		put(chosen, #chosen)
	end)
end
-- Pastes tab-separated text.
function Grid:paste(text)
	--: is(text, String)
	--: returns()
	local last_copied_cells = self.last_copied_cells
	paste_cells(self, tab_separated_cells.read(text), last_copied_cells and last_copied_cells.text == text and last_copied_cells.values or nil, {}, nil)
end
-- Pastes values with their types. is_typed_by_row: for each row, the columns whose text is parsed as if the user had typed it.
function Grid:paste_values(rows, is_typed_by_row)
	--: is(rows, List(List(tables.Value))); is(is_typed_by_row, Optional(List(Map(Number, Boolean))))
	--: returns()
	paste_cells(self, {}, rows, is_typed_by_row or {}, nil)
end

-- Pastes the rows and removes them from source_grid. If the cells aren't marked as cut there anymore, only pastes them.
function Grid:move_cut_cells(rows, source_grid)
	--: is(rows, List(List(tables.Value))); is(source_grid, Grid)
	--: returns()
	local cut_range = source_grid.cut_range
	if not cut_range then return paste_cells(self, {}, rows, {}, nil) end
	collect_clearing_edits(source_grid, { cut_range.range }, function(puts, refused)
		if refused then return show_hint(self, "Can't move these cells: " .. refused) end
		-- The cells may have changed while they were read.
		if source_grid.cut_range ~= cut_range then return show_hint(self, "Not moved: the cells changed") end
		paste_cells(self, {}, rows, {}, { clearing_edits = puts, source_grid = source_grid })
	end)
end

-- Activates a cell. key: that of the row, which doesn't have to be loaded.
function Grid:activate_cell(key, column)
	--: is(key, String); is(column, Number)
	--: returns()
	queue_command(self, function(done)
		load_row_by_key(self, key, function(index)
			activate_line_cell(self, index, column, { should_extend = false, should_add = false })
			done()
		end, done)
	end)
end

-- Adds an empty row before the active one, or at the end if the table doesn't support that.
function Grid:add_row()
	--: returns()
	local table_editor, active = get_table_editor(self), self.active_cell
	if not table_editor then return end
	if not self.table.adds then return show_hint(self, "Rows can't be added to this table") end
	local index = find_line_index(self, active)
	local line = index and self.lines[index]
	local keys, error_message = table_editor.insert_rows("add row", line and line.row or nil, { {} })
	local key = keys and keys[1]
	if not key then return show_hint(self, error_message) end
	self:activate_cell(key, 1)
end

-- Removes the rows of the last selected range.
function Grid:remove_rows()
	--: returns()
	local table_editor, area = get_table_editor(self), self.selected_ranges[#self.selected_ranges]
	if not table_editor or not area then return end
	read_range_rows(self, area, 1, #self.table.columns, 10000, function(rows, next_key)
		local _, error_message = table_editor.remove(#rows == 1 and "delete row" or "delete rows", rows, next_key)
		show_hint(self, error_message)
	end)
end

-- Text search (ui.search) -----------------------------------------------------------------------------------------------------------

local function find_search_match(self, by)
	--: is(self, Grid); is(by, Number)
	--: returns()
	local wanted = self.search_text
	if wanted == "" then return end
	local conditions = {}
	--: is(conditions, List(properties.Condition))
	for i, condition in ipairs(self.conditions) do conditions[i] = condition end
	conditions[#conditions + 1] = { discriminator = "text has", name = nil, text = wanted }
	local active = self.active_cell
	local function fits(row, place)
		--: is(row, tables.Row); is(place, Number)
		--: returns(Boolean)
		local column, value = self.table.columns[1], row.values[place]
		return column ~= nil and value ~= nil and tables.fits({ column }, { value }, { { discriminator = "text has", name = nil, text = wanted } })
	end
	queue_command(self, function(done)
		local function ask_for(row_position, is_around)
			--: is(row_position, tables.RowPosition); is(is_around, Boolean)
			--: returns()
			read_rows(self.table, { conditions = conditions, order = self.order, row_position = row_position, count = 1 }, function(told)
				if self.search_text ~= wanted then return done() end
				local rows, from = {}, 0
				--: is(rows, List(tables.Row))
				if told.discriminator == "done" then rows, from = told.value.rows, told.value.start_fraction else self.error_message = "the search failed" end
				local row = rows[by < 0 and #rows or 1]
				if not row then
					if told.discriminator == "done" and not is_around then return ask_for({ discriminator = by < 0 and "last" or "first" }, true) end
					self.current_match_index = nil
					notify_changed(self)
					return done()
				end
				local count, column = max(#row.values, 1), nil
				--: is(column, Optional(Number))
				local is_same = active ~= nil and active.key == row.key and not is_around
				for i = by < 0 and count or 1, by < 0 and 1 or count, by < 0 and -1 or 1 do
					if not column and fits(row, i) and not (is_same and active and (by < 0 and i >= active.column or by > 0 and i <= active.column or by == 0 and i < active.column)) then column = i end
				end
				if not column then return ask_for({ discriminator = by < 0 and "before" or "after", key = row.key }, is_around) end
				local found = column
				local match_count = self.match_count
				if match_count then self.current_match_index = min(match_count, floor(from * match_count + 0.5) + 1) end
				load_row_by_key(self, row.key, function(index)
					activate_line_cell(self, index, found, { should_extend = false, should_add = false })
					done()
				end, done)
			end)
		end
		if not active then return ask_for({ discriminator = by < 0 and "last" or "first" }, false) end
		if by >= 0 then return ask_for({ discriminator = "from", key = active.key }, false) end
		local index = find_line_index(self, active)
		local line = index and self.lines[index]
		for i = active.column - 1, 1, -1 do
			if index and line and i >= line.first_value_column and fits(line.row, i - line.first_value_column + 1) then
				activate_line_cell(self, index, i, { should_extend = false, should_add = false })
				return done()
			end
		end
		ask_for({ discriminator = "before", key = active.key }, false)
	end)
end

function Grid:get_searchable_content()
	--: returns(search_bars.SearchableContent)
	local searchable_content = self.searchable_content
	if searchable_content then return searchable_content end
	local made = { set_search_text = function(text)
		self.search_text, self.match_count, self.current_match_index = text, nil, nil
		notify_changed(self)
		if text == "" then return end
		local conditions = {}
		--: is(conditions, List(properties.Condition))
		for i, condition in ipairs(self.conditions) do conditions[i] = condition end
		conditions[#conditions + 1] = { discriminator = "text has", name = nil, text = text }
		find_search_match(self, 0)
		count_table_rows(self.table, conditions, function(counted)
			if self.search_text ~= text or counted.discriminator ~= "done" then return end
			self.match_count = counted.value
			notify_changed(self)
		end)
	end, move_by_matches = function(by) find_search_match(self, by) end, get_state = function()
		self.changes:read("")
		local match_count = self.match_count
		return { match_count = match_count or 0, current_match_index = self.current_match_index, is_complete = match_count ~= nil, current_match_text = self:get_status().cell_text }
	end } --: is(made, search_bars.SearchableContent)
	self.searchable_content = made
	return made
end

-- Display ---------------------------------------------------------------------------------------------------------------------------

-- Returns the active cell and the numbers of rows, for a status bar.
function Grid:get_status()
	--: returns(GridStatus)
	local active, columns = self.active_cell, self.table.columns
	local index = find_line_index(self, active)
	local line, column = index and self.lines[index], active and columns[active.column]
	local text = line and active and tables.text(tables.value_or_nothing(line.row.values[active.column - line.first_value_column + 1])) or ""
	return { name = self.table.name, column_label = column and get_column_label(column) or "", row_number = active and active.row_number, cell_text = text, row_count = self.row_count, error_message = self.error_message, hint = self.hint, omitted_content_labels = self.layout_details.omitted_content_labels }
end

-- Returns the position of a loaded line among all rows, starting at 1.
function Grid:row_number_from_line_index(index)
	--: is(index, Number)
	--: returns(Number)
	return floor(self.start_fraction * (self.row_count or 0) + 0.5) + index
end
-- Returns the loaded line at a position among all rows, starting at 1.
function Grid:find_line_by_absolute_row(row)
	--: is(row, Number)
	--: returns(Optional(GridLine))
	return self.lines[row - self:row_number_from_line_index(0)]
end
-- Returns the index of the loaded line with this row key.
function Grid:find_line_index_by_key(key)
	--: is(key, String)
	--: returns(Optional(Number))
	local active = self.active_cell
	local index = active and active.key == key and find_line_index(self, active) or nil
	if index then return index end
	for i, line in ipairs(self.lines) do if line.row.key == key then return i end end
	return nil
end

-- Returns the row and column at a point of the visible area, as in select_at(). y: in default row heights. x: in letters.
function Grid:find_cell_at(y, x)
	--: is(y, Number); is(x, Number)
	--: returns(Number, Number)
	local _, held = measure_frozen_rows(self)
	local held_columns = count_frozen_columns(self)
	-- The frozen lines come first.
	local at, row = y < held and y or y + self.scroll_top, 1
	if at >= get_loaded_height(self) then row = #self.lines + 1 else row = find_line_index_at_height(self, at) end
	local fixed = self.column_offsets[held_columns + 1] or 0
	return row, find_column_at(self, x < fixed and x or x + self.scroll_left)
end

-- Returns what to display.
function Grid:get_visible_cells()
	--: returns(VisibleCells)
	self.changes:read("")
	local columns, offsets, lines = self.table.columns, self.column_offsets, self.lines
	local frozen_rows, held_high = measure_frozen_rows(self)
	local held_columns = count_frozen_columns(self)
	local fixed_letters = offsets[held_columns + 1] or 0
	local visible_cells = { columns = {}, rows = {}, frozen_height = held_high, frozen_width = fixed_letters, row_number_digits = 0, active_cell = self.active_cell, merged_ranges = is_in_original_order(self) and self.layout_details.merged or NO_MERGED, error_message = self.error_message, is_empty = #lines == 0 and self.is_first and self.is_last } --: is(visible_cells, VisibleCells)
	local function add(index, x, is_fixed)
		--: is(index, Number); is(x, Number); is(is_fixed, Boolean)
		--: returns()
		local column, width = columns[index], (offsets[index + 1] or 0) - (offsets[index] or 0)
		if not column or width <= 0 then return end
		local order, is_chosen = find_column_order(self, column), false
		for _, area in ipairs(self.selected_ranges) do
			local _, _, first, last = compute_range_bounds(self, area)
			is_chosen = is_chosen or index >= first and index <= last
		end
		visible_cells.columns[#visible_cells.columns + 1] = { index = index, x = x, width = width, is_frozen = is_fixed, column = column, is_selected = is_chosen, sort_order = order }
	end
	for i = 1, held_columns do add(i, offsets[i] or 0, true) end
	for i = max(held_columns + 1, find_column_at(self, self.scroll_left + fixed_letters)), #columns do
		local x = (offsets[i] or 0) - self.scroll_left
		if x >= self.view_width then break end
		add(i, x, false)
	end
	local y = 0
	for i = 1, frozen_rows do
		local line = self.frozen_lines[i]
		if line then
			local height = get_line_height(self, line)
			visible_cells.rows[#visible_cells.rows + 1] = { index = i, y = y, height = height, is_frozen = true, line = line }
			y = y + height
		end
	end
	local most = 0
	for i = find_line_index_at_height(self, self.scroll_top + held_high), min(#lines, find_line_index_at_height(self, self.scroll_top + self.view_height)) do
		local line, from = lines[i], self.line_tops[i] or 0
		if line then
			visible_cells.rows[#visible_cells.rows + 1] = { index = i, y = from - self.scroll_top, height = (self.line_tops[i + 1] or 0) - from, is_frozen = false, line = line }
			most = max(most, line.row.number or 0)
		end
	end
	-- New rows have no number, but the rows around them do.
	local first, last = lines[1], lines[#lines]
	if most == 0 and first and last then most = max(first.row.number or 0, last.row.number or 0) end
	if most > 0 then visible_cells.row_number_digits = max(2, #("%d"):format(most)) end
	return visible_cells
end

M.get_cell_text, M.text_of_values, M.get_column_label, M.Grid = get_cell_text, text_from_values, get_column_label, Grid

return M
