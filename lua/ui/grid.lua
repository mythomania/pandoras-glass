-- Navigation, selection, sorting, filtering and editing for a table of any size. It's independent of the appearance and of the source of the rows (tables.Table), so it's the same in a window and in a page.
-- Only the rows and columns near the visible area are requested. Answers arrive later, and never block anything.
--
--   grids.new({ tools, table, copy, open, writes, is_small }) -> Grid
--     is_small: only the first rows are read and shown
--     copy(text): puts text on the clipboard, if it couldn't be returned immediately
--     open(key, column): Enter or a double click, if they have no other use there; nil: nothing happens
--     writes: receives changes (tables.Writes); nil: read-only. view_only: the message when the user types while grid.can_change is false
--     say(text): shows a hint to the user. saved: a previous out()
--   grid.changes: "" when anything visible changes; "about" when anything returned by about() changes, such as hint, trouble or count
--   grid:out(): sorting, filters, widths, position and active cell, as JSON
--   grid:start(): makes the first cell active if there is no active cell. grid:when_ready(f): calls f once everything requested so far is loaded
--   grid:takes(key): whether key() uses this key, so it must not go to anything else
--   grid:show(table): a different state of the same table, for example after saving. The position is kept
--   grid:again(): the rows of the table have changed
--   grid:heard(what): something was changed (tables.changed.What)
--   grid:let_change(so): turns editing on or off. If it's off, typing, pasting and deleting only show why they aren't possible. grid.can_change
--   grid:begin(text): starts editing the active cell with this text, or with its content if nil. grid.typed: the cell being edited, or nil
--   grid:finish(text, how): ends editing. how: "down", "up", "right", "left": moves on; "stay"; "away": the user pressed elsewhere. grid:give_up(): discards the edit
--   grid:empty(what), grid:paste(text), grid:add_row(), grid:remove_rows(): for the selected cells. what: the label of the undo step
--   grid.changing: more than 0 while rows are being read for a change, which can't be saved until then
--   grid:go_to(key, column): makes this cell active
--   grid:sort(column, how): "up", "down" or nil. The previous sorting applies to equal values. grid:only(conditions): only shows rows that meet all of them. grid:say(condition) -> its description for users
--   grid.count: how many rows meet the conditions, grid.total: how many there are; nil while that isn't known
--   grid:common(column, most) -> conditions for the most frequent values of this column among the loaded rows. grids.name_of(column): as users see it. grids.containing(column, text) -> the condition for cells that contain a text, or have this number
--   grid:begin_cut(id) -> whether the selection can be cut. It stays until it's pasted with other:move_here(rows, grid). grid:end_cut(id): it isn't to be moved any more; nil: whichever it is. grid:is_cut(line, column).
--     Sorting, filtering and changes of cells end it, too
--   grid:about() -> what is active, and the number of rows if known
--   grid:values(told): tells the selected values, immediately if they're loaded. grid:text(told): the same as tab-separated text, as spreadsheets exchange it. grids.text_of_values(rows)
--   grid:paste_values(rows): pastes values with their types
--   For the code that displays it:
--   grid:room(rows, letters): the size of the visible area without the headers and row numbers. Widths are in letters and heights in rows, both can be fractions
--   grid:seen() -> Seen: what to show now
--   grid.high(line): the height of a row relative to the default, which the display can set. Call grid:wide() or a similar function after it changes. nil: all are 1
--   grid:span_high(from_number, to_number): the total height of these rows by number, without the last
--   grid:move(rows, letters): scrolls. grid:go(part), grid:go_across(part): scrolls to this fraction of the whole
--   grid:press(row, column, how), grid:drag(row, column): positions as in Seen. column 0: the whole row; row 0: the whole column
--   grid:key(e) -> whether it handled the key
--   grid:is_chosen(line, column), grid:is_row_chosen(line), grid:line_numbered(number)
--   grid:wide(column, letters): sets a width; nil: fits it to the content
--   The keyboard behavior is what the grid pattern of the ARIA Authoring Practices and spreadsheets have in common. Where they differ, it follows ARIA.
local changes = require("things.changes")
local controls = require("ui.control")
local json = require("web.json")
local pasted = require("tables.pasted")
local property = require("finding.property")
local results = require("results")
local searching = require("ui.search")
local tables = require("tables.table")
local values = require("web.values")

local M = {}

local floor, huge, max, min = math.floor, math.huge, math.max, math.min

--: Options = { tools = results.Tools, table = tables.Table, copy = Optional(Function({ String }, {})), open = Optional(Function({ String, Number }, {})), writes = Optional(tables.Writes), is_small = Optional(Boolean), view_only = Optional(String), say = Optional(Function({ String }, {})), saved = Optional(json.Json) }
-- A loaded row. first: the column that its values begin with. fixed: the values of frozen columns, if they aren't included in these. is_after_hidden: the file hides rows directly before it
--: Line = { row = tables.Row, first = Number, fixed = Optional(tables.Row), is_after_hidden = Boolean }
-- The position of a cell. at: of the row, for comparing the order of rows. column: 0: the whole row
--: Place = { key = String, at = Number, number = Optional(Number), column = Number }
-- A range between two cells. is_rows: whole rows. is_columns: whole columns
--: Area = { from = Place, to = Place, is_rows = Boolean, is_columns = Boolean }
-- A cell that is at least partly visible. x, w: in letters from the left edge of the visible area. y: in rows from its top, below the headers. is_fixed: it doesn't scroll
--: SeenColumn = { index = Number, x = Number, w = Number, is_fixed = Boolean, column = tables.Column, is_chosen = Boolean, order = Optional(tables.Order) }
--: SeenRow = { index = Number, y = Number, h = Number, is_fixed = Boolean, line = Line }
-- fixed_high, fixed_letters: the size of the frozen part. merged: the merged cells of the table, if the rows are in their original order
--: Seen = { columns = List(SeenColumn), rows = List(SeenRow), fixed_high = Number, fixed_letters = Number, digits = Number, active = Optional(Place), merged = List(tables.Merged), trouble = Optional(String), is_empty = Boolean }
--: How = { is_more = Boolean, is_further = Boolean }
--: About = { name = String, column = String, number = Optional(Number), text = String, count = Optional(Number), trouble = Optional(String), hint = Optional(String), left_out = List(String) }
-- The cell being edited. text: the initial text. column_shown: of the table. problem: why the entered value isn't valid
--: Typed = { key = String, at = Number, column = Number, column_shown = tables.Column, text = String, row = tables.Row, first = Number, before = tables.Value, is_new_text = Boolean, problem = Optional(String) }
-- How often a value occurs among the loaded rows, and in which of them first.
--: Frequent = { condition = property.Condition, count = Number, at = Number }
-- The last copied values, so that pasting them here keeps their types.
-- Cells that are to be moved to where they are pasted.
--: Cut = { id = String, area = Area }
--: Copied = { text = String, values = List(List(tables.Value)) }
--: Command = Function({ Function({}, {}) }, {})

-- How many rows are requested at once, unless three times the visible number is more; how many are kept; how many columns beyond the visible ones are requested. Tables with at most that many columns are loaded completely.
local AT_ONCE, MOST, MARGIN, ALL_COLUMNS = 100, 800, 50, 200
-- Letters.
local LEAST_WIDTH, MOST_WIDTH, MOST_SMALL, NARROWEST = 4, 40, 14, 1
-- The maximum size of copied text, in bytes.
local MOST_TEXT = 2 ^ 26
-- The maximum number of cells in one change.
local MOST_CELLS = 100000
-- After this time (ms), the user is told what the grid is waiting for.
local PATIENCE_MS = 400
-- A request for rows that haven't arrived: when it started, and its progress in percent.
--: Answered = { order = List(tables.Order), conditions = List(property.Condition) }
--: Waits = { from_ms = Number, part = Optional(Number) }
local NONE = {} --: is(NONE, List(property.Condition))
local NO_SHAPE = { widths = {}, rows_in_sight = 0, columns_in_sight = 0, hidden = {} } --: is(NO_SHAPE, tables.Shape)
local NO_EXTRAS = { merged = {}, left_out = {} } --: is(NO_EXTRAS, tables.Extras)
local NO_MERGED = {} --: is(NO_MERGED, List(tables.Merged))

local function name_of(column)
	--: is(column, tables.Column)
	return column.name ~= "" and column.name or column.letter or column.id
end
--: is_function(name_of, { tables.Column }, { String })

local Grid = {}
Grid.__index = Grid

-- lines: the loaded rows, without gaps between them. tops: where each begins and the last one ends, in default rows below the first. top: how much of them is above the visible area. is_first, is_last: whether they include the start and end of the table. from, to: which fraction of the whole they are.
-- left: the scroll position in letters. offsets: where each column begins, and the last one ends. first_column, last_column: the requested columns.
-- queue: pending work, processed in order. turn: increased by each new query, so that late answers to previous ones are ignored.
-- saved: the state from an earlier run of the program.
--: Saved = { top = Optional(String), below = Number, active_key = Optional(String), active_column = Number }
local function number_or(value, other)
	--: is(value, Optional(json.Json)); is(other, Number)
	return type(value) == "number" and value or other
end
--: is_function(number_or, { Optional(json.Json), Number }, { Number })
local function condition_to_json(one)
	--: is(one, property.Condition)
	if one.is == "not" then return { is = "object", fields = { is = one.is, condition = condition_to_json(one.condition) } } end
	if one.is == "any of" then
		local all = {}
		--: is(all, List(json.Json))
		for i, each in ipairs(one.conditions) do all[i] = condition_to_json(each) end
		return { is = "object", fields = { is = one.is, conditions = { is = "list", items = all } } }
	end
	local out = { is = one.is }
	--: is(out, Map(String, json.Json))
	local name = one.name
	if name then out.name = name end
	if one.is == "text has" or one.is == "text is" then out.text = one.text
	elseif one.is == "number from to" then
		local from, to = one.from, one.to
		if from then out.from = from end
		if to then out.to = to end
	elseif one.is == "time from before" then
		local from, before = one.from_unix_seconds, one.before_unix_seconds
		if from then out.from = from end
		if before then out.to = before end
	elseif one.is == "is so" then out.is_so = one.is_so else return { is = "object", fields = out } end
	return { is = "object", fields = out }
end
--: is_function(condition_to_json, { property.Condition }, { json.Json })
local function condition_from_json(value)
	--: is(value, Optional(json.Json))
	local f = values.fields(value)
	local is, said_name, said_text, from, to = values.text(f.is), f.name, f.text, f.from, f.to
	local name, text = type(said_name) == "string" and said_name or nil, type(said_text) == "string" and said_text or ""
	if is == "not" then return { is = "not", condition = condition_from_json(f.condition) } end
	if is == "any of" then
		local all = {}
		--: is(all, List(property.Condition))
		for i, each in ipairs(values.items(f.conditions)) do all[i] = condition_from_json(each) end
		return { is = "any of", conditions = all }
	end
	if is == "has" then return { is = "has", name = name or "" }
	elseif is == "text is" then return { is = "text is", name = name, text = text }
	elseif is == "number from to" then return { is = "number from to", name = name, from = type(from) == "number" and from or nil, to = type(to) == "number" and to or nil }
	elseif is == "time from before" then return { is = "time from before", name = name, from_unix_seconds = type(from) == "number" and from or nil, before_unix_seconds = type(to) == "number" and to or nil }
	elseif is == "is so" then return { is = "is so", name = name, is_so = f.is_so == true } end
	return { is = "text has", name = name, text = text }
end
--: is_function(condition_from_json, { Optional(json.Json) }, { property.Condition })

local function take_back(self, saved)
	--: is(self, Grid); is(saved, json.Json)
	attempt(function()
		local f = values.fields(saved)
		local order, conditions = {}, {}
		--: is(order, List(tables.Order)); is(conditions, List(property.Condition))
		for _, one in ipairs(values.items(f.order)) do
			local own = values.fields(one)
			for _, column in ipairs(self.table.columns) do if column.id == own.column then order[#order + 1] = { column = column.id, is_descending = own.is_descending == true } end end
		end
		for i, one in ipairs(values.items(f.conditions)) do conditions[i] = condition_from_json(one) end
		self.order, self.conditions = order, conditions
		for index, wide in pairs(values.fields(f.widths)) do
			local at = tonumber(index)
			if at and type(wide) == "number" and wide >= NARROWEST then self.by_hand[at] = wide end
		end
		self.left = max(0, number_or(f.left, 0))
		local top, active = f.top, f.active
		local from_saved = { top = type(top) == "string" and top or nil, below = number_or(f.below, 0), active_key = type(active) == "string" and active or nil, active_column = max(1, floor(number_or(f.column, 1))) } --: is(from_saved, Saved)
		self.from_saved = from_saved
		return true
	end)
end
--: is_function(take_back, { Grid, json.Json }, {})

function M.new(o)
	--: is(o, Options)
	local self = setmetatable({ o = o, table = o.table, changes = changes.new(), order = {}, conditions = NONE, lines = {}, fixed = {}, top = 0, left = 0, is_first = false, is_last = false, from = 0, to = 1, rows = 20, letters = 80, shape = NO_SHAPE, extras = NO_EXTRAS, by_hand = {}, fitting = {}, offsets = { 0 },
		first_column = 1, last_column = 0, active = nil, areas = {}, queue = {}, is_busy = false, is_begun = false, turn = 0, running = nil, waits = nil, answered = nil, trouble = nil, count = nil, high = nil, tops = { 0 }, by_number = {}, is_dragged = false, can_change = false, typed = nil, copied_last = nil, cut = nil, hint = nil, asks = false, changing = 0, sought = "", hits = nil, hit = nil, searched = nil, said = "", hint_told = nil, from_saved = nil }, Grid)
	--: is(self.table, tables.Table); is(self.order, List(tables.Order)); is(self.conditions, List(property.Condition)); is(self.lines, List(Line)); is(self.fixed, List(Line)); is(self.shape, tables.Shape); is(self.extras, tables.Extras); is(self.by_hand, Map(Number, Number)); is(self.fitting, Map(Number, Number)); is(self.offsets, List(Number))
	--: is(self.active, Optional(Place)); is(self.areas, List(Area)); is(self.queue, List(Command)); is(self.running, Optional(results.Running)); is(self.trouble, Optional(String)); is(self.count, Optional(Number)); is(self.hits, Optional(Number)); is(self.hit, Optional(Number)); is(self.searched, Optional(searching.Searched)); is(self.typed, Optional(Typed)); is(self.copied_last, Optional(Copied)); is(self.cut, Optional(Cut)); is(self.hint, Optional(String)); is(self.high, Optional(Function({ Line }, { Number }))); is(self.tops, List(Number)); is(self.by_number, Map(Number, Number)); is(self.waits, Optional(Waits)); is(self.answered, Optional(Answered))
	--: is(self.from_saved, Optional(Saved)); is(self.hint_told, Optional(String))
	local saved = o.saved
	if saved then take_back(self, saved) end
	self:measure()
	return self
end

local function tell(self)
	--: is(self, Grid)
	self.changes:wrote("")
	local hint, say = self.hint, self.o.say
	if hint ~= self.hint_told then
		self.hint_told = hint
		if hint and say then say(hint) end
	end
	-- Elements around the grid aren't updated for each scrolled row.
	local active = self.active
	local now = ("%s\0%s\0%s\0%s\0%d %d %d"):format(self.hint or "", self.trouble or "", self.count or "", active and active.column or "", #self.extras.left_out, #self.order, #self.conditions)
	if now ~= self.said then
		self.said = now
		self.changes:wrote("about")
	end
end

local function area_of(from, to, is_rows, is_columns)
	--: is(from, Place); is(to, Place); is(is_rows, Boolean); is(is_columns, Boolean)
	return { from = from, to = to, is_rows = is_rows, is_columns = is_columns }
end
--: is_function(area_of, { Place, Place, Boolean, Boolean }, { Area })

local function read_rows(table_, asked, told)
	--: is(table_, tables.Table); is(asked, tables.Asked); is(told, results.Told(tables.Rows))
	return table_.read_rows(asked, told)
end
--: is_function(read_rows, { tables.Table, tables.Asked, results.Told(tables.Rows) }, { results.Running })
local function hear_count(table_, conditions, told)
	--: is(table_, tables.Table); is(conditions, List(property.Condition)); is(told, results.Told(Number))
	return table_.count_rows(conditions, told)
end
--: is_function(hear_count, { tables.Table, List(property.Condition), results.Told(Number) }, { results.Running })

local function place_at(line, column)
	--: is(line, Line); is(column, Number)
	return { key = line.row.key, at = line.row.at or 0, number = line.row.number, column = column }
end
--: is_function(place_at, { Line, Number }, { Place })

-- Widths ----------------------------------------------------------------------------------------------------------------------------

local function count_letters(text)
	--: is(text, String)
	local _, further = text:gsub("[\128-\191]", "")
	return #text - further
end
--: is_function(count_letters, { String }, { Number })

local function text_of(row, index, first)
	--: is(row, tables.Row); is(index, Number); is(first, Number)
	local value, looks = row.values[index - first + 1], row.looks
	if value == nil then return "" end
	local look = looks and looks[index - first + 1]
	if look and look.text then return look.text end
	if type(value) == "table" then
		-- The offsets haven't been calculated since the last change.
		if value.is == "formula" and value.result == nil then return "=" .. value.source end
	end
	return tables.text(value)
end
--: is_function(text_of, { tables.Row, Number, Number }, { String })

function Grid:measure()
	local columns, shape, offsets, most = self.table.columns, self.shape, { 0 }, self.o.is_small and MOST_SMALL or huge
	--: is(offsets, List(Number))
	local at = 0
	for i = 1, #columns do
		local width = min(most, self.by_hand[i] or shape.hidden[i] and 0 or shape.widths[i] or self.fitting[i] or 10)
		at = at + width
		offsets[i + 1] = at
	end
	self.offsets = offsets
	self:stack()
end

-- The line at a height below the first loaded one.
local function index_at(self, y)
	--: is(self, Grid); is(y, Number)
	local tops, low, high = self.tops, 1, max(1, #self.lines)
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (tops[middle] or 0) <= y then low = middle else high = middle - 1 end
	end
	return low
end
--: is_function(index_at, { Grid, Number }, { Number })
local function height_of(self, line)
	--: is(self, Grid); is(line, Line)
	local high = self.high
	return high and high(line) or 1
end
--: is_function(height_of, { Grid, Line }, { Number })
-- Converts a height to a position among all rows, and back.
local function rows_above(self, y)
	--: is(self, Grid); is(y, Number)
	local index = index_at(self, y)
	local from, to = self.tops[index] or 0, self.tops[index + 1] or 0
	return index - 1 + (to > from and min(1, (y - from) / (to - from)) or 0)
end
--: is_function(rows_above, { Grid, Number }, { Number })
local function height_above(self, rows)
	--: is(self, Grid); is(rows, Number)
	local index = max(1, min(floor(rows) + 1, #self.lines))
	local from, to = self.tops[index] or 0, self.tops[index + 1] or 0
	return from + (to - from) * min(1, rows - index + 1)
end
--: is_function(height_above, { Grid, Number }, { Number })

-- Recalculates the heights of the loaded lines. The first visible line stays in place.
function Grid:stack()
	local index = index_at(self, self.top)
	local before, tops, by_number, at = self.tops[index] or 0, { 0 }, {}, 0
	--: is(tops, List(Number)); is(by_number, Map(Number, Number))
	for i, line in ipairs(self.lines) do
		at = at + height_of(self, line)
		tops[i + 1] = at
		local number = line.row.number
		if number then by_number[number] = i end
	end
	self.tops, self.by_number = tops, by_number
	self.top = self.top + (tops[index] or 0) - before
end
--: is_function(Grid.stack, { Grid }, {})

function Grid:span_high(from_number, to_number)
	--: is(from_number, Number); is(to_number, Number)
	local all = 0
	for number = from_number, min(to_number - 1, from_number + 10000) do
		local index = self.by_number[number]
		local line = index and self.lines[index] or nil
		if not line then for _, one in ipairs(self.fixed) do if one.row.number == number then line = one end end end
		-- Hidden rows aren't loaded and take no space.
		if line then all = all + height_of(self, line) end
	end
	return all
end
--: is_function(Grid.span_high, { Grid, Number, Number }, { Number })

local function order_of(self, column)
	--: is(self, Grid); is(column, tables.Column)
	for _, one in ipairs(self.order) do if one.column == column.id then return one end end
	return nil
end
--: is_function(order_of, { Grid, tables.Column }, { Optional(tables.Order) })

-- The width that fits the loaded content. most: nil: no maximum
local function fit(self, index, lines, most)
	--: is(self, Grid); is(index, Number); is(lines, List(Line)); is(most, Optional(Number))
	local column = self.table.columns[index]
	if not column then return nil end
	local width = max(LEAST_WIDTH, count_letters(column.name ~= "" and column.name or column.letter or "") * 1.1 + (order_of(self, column) and 4 or 2))
	for _, line in ipairs(lines) do
		if index >= line.first then width = max(width, count_letters(text_of(line.row, index, line.first):match("^[^\r\n]*") or "") + 2) end
	end
	return min(width, most or huge)
end
--: is_function(fit, { Grid, Number, List(Line), Optional(Number) }, { Optional(Number) })

-- Widens columns for new lines. Columns never get narrower, to avoid movement.
local function widen(self, lines)
	--: is(self, Grid); is(lines, List(Line))
	if #lines == 0 then return end
	local is_other, most = false, self.o.is_small and MOST_SMALL or MOST_WIDTH
	for i = self.first_column, self.last_column do
		local before = self.fitting[i]
		if not self.shape.widths[i] and (before or 0) < most then
			local width = fit(self, i, lines, most)
			if width and (not before or width > before) then self.fitting[i], is_other = width, true end
		end
	end
	if is_other then self:measure() end
end
--: is_function(widen, { Grid, List(Line) }, {})

function Grid:wide(index, letters)
	--: is(index, Number); is(letters, Optional(Number))
	self.by_hand[index] = letters and max(NARROWEST, letters) or fit(self, index, self.lines)
	self:measure()
	tell(self)
end
--: is_function(Grid.wide, { Grid, Number, Optional(Number) }, {})

-- The column at this distance in letters from the start of the first one.
local function column_at(self, x)
	--: is(self, Grid); is(x, Number)
	local offsets, low, high = self.offsets, 1, #self.table.columns
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (offsets[middle] or 0) <= x then low = middle else high = middle - 1 end
	end
	return low
end
--: is_function(column_at, { Grid, Number }, { Number })

-- The number of frozen columns and rows: as set by the table, unless less than half of the visible area would remain.
local function fixed_columns(self)
	--: is(self, Grid)
	local count = min(self.shape.columns_in_sight, #self.table.columns)
	return (self.offsets[count + 1] or 0) <= self.letters / 2 and count or 0
end
--: is_function(fixed_columns, { Grid }, { Number })
local function is_as_there(self)
	--: is(self, Grid)
	return #self.order == 0 and #self.conditions == 0
end
--: is_function(is_as_there, { Grid }, { Boolean })
local function fixed_rows(self)
	--: is(self, Grid)
	if not is_as_there(self) then return 0, 0 end
	local all = 0
	for _, line in ipairs(self.fixed) do all = all + height_of(self, line) end
	if all > self.rows / 2 then return 0, 0 end
	return #self.fixed, all
end
--: is_function(fixed_rows, { Grid }, { Number, Number })
local function height_here(self)
	--: is(self, Grid)
	return self.tops[#self.lines + 1] or 0
end
--: is_function(height_here, { Grid }, { Number })
-- The number of loaded lines below and above the visible area.
local function below(self) return #self.lines - rows_above(self, self.top + self.rows) end
--: is_function(below, { Grid }, { Number })
local function above(self) return rows_above(self, self.top) end
--: is_function(above, { Grid }, { Number })

-- Rows ------------------------------------------------------------------------------------------------------------------------------

local function clamp(self)
	--: is(self, Grid)
	local all = self.offsets[#self.offsets] or 0
	self.left = max(0, min(self.left, all - self.letters))
	if self.is_last then self.top = min(self.top, height_here(self) - self.rows) end
	if self.is_first or self.top < 0 then self.top = max(self.top, 0) end
end
--: is_function(clamp, { Grid }, {})

-- The columns to request.
local function span(self)
	--: is(self, Grid)
	local count = #self.table.columns
	if count <= ALL_COLUMNS then return 1, count end
	return max(1, column_at(self, self.left) - MARGIN), min(count, column_at(self, self.left + self.letters) + MARGIN)
end
--: is_function(span, { Grid }, { Number, Number })

-- next_(the result, as lines without hidden ones). Not called if there has been another query since.
local function ask(self, place, count, next_, done)
	--: is(self, Grid); is(place, tables.Place); is(count, Number); is(next_, Function({ tables.Rows, List(Line) }, {})); is(done, Function({}, {}))
	local turn, first, last, held = self.turn, self.first_column, self.last_column, self.shape.columns_in_sight
	local function fail(result)
		--: is(result, results.Trouble)
		if turn ~= self.turn then return end
		self.trouble = result.is == "stopped" and "it was stopped" or result.is ~= "stopped" and result.why or ""
		self.is_first, self.is_last = true, true
		tell(self)
		done()
	end
	--: is_function(fail, { results.Trouble }, {})
	local function go_on(rows, fixed)
		--: is(rows, tables.Rows); is(fixed, Optional(List(tables.Row)))
		local lines, is_after_hidden = {}, false
		--: is(lines, List(Line))
		for i, row in ipairs(rows.rows) do
			-- Empty rows can match conditions for missing values, but they aren't useful results.
			if row.is_hidden or #self.conditions > 0 and #row.values == 0 and first == 1 then is_after_hidden = row.is_hidden or false
			else
				lines[#lines + 1] = { row = row, first = first, fixed = fixed and fixed[i] or nil, is_after_hidden = is_after_hidden }
				is_after_hidden = false
			end
		end
		next_(rows, lines)
	end
	--: is_function(go_on, { tables.Rows, Optional(List(tables.Row)) }, {})
	local function read(at, how_many, from, to, heard)
		--: is(at, tables.Place); is(how_many, Number); is(from, Number); is(to, Number); is(heard, Function({ tables.Rows }, {}))
		local asked = { conditions = self.conditions, order = self.order, place = at, count = how_many, from_column = from, to_column = to } --: is(asked, tables.Asked)
		self.running = read_rows(self.table, asked, function(result)
			--: is(result, results.Result(tables.Rows))
			if turn ~= self.turn then return end
			self.running = nil
			if result.is ~= "done" then return fail(result) end
			self.trouble = nil
			heard(result.value)
		end)
	end
	--: is_function(read, { tables.Place, Number, Number, Number, Function({ tables.Rows }, {}) }, {})
	read(place, count, first, last, function(rows)
		local top = rows.rows[1]
		if held < first and held > 0 and top then return read({ is = "from", key = top.key }, #rows.rows, 1, held, function(fixed) go_on(rows, fixed.rows) end) end
		go_on(rows, nil)
	end)
end
--: is_function(ask, { Grid, tables.Place, Number, Function({ tables.Rows, List(Line) }, {}), Function({}, {}) }, {})

local function how_many(self) return self.o.is_small and floor(self.rows) + 1 or max(AT_ONCE, 3 * floor(self.rows)) end
--: is_function(how_many, { Grid }, { Number })

-- Replaces all loaded lines.
local function replace(self, rows, lines)
	--: is(self, Grid); is(rows, tables.Rows); is(lines, List(Line))
	self.lines, self.is_first, self.is_last, self.from, self.to = lines, rows.is_first, rows.is_last, rows.from, rows.to
	self:stack()
	widen(self, lines)
end
--: is_function(replace, { Grid, tables.Rows, List(Line) }, {})

-- Loads more lines before or after the loaded ones. next_(by how much the indexes of the lines have changed)
local function more(self, is_after, next_, done)
	--: is(self, Grid); is(is_after, Boolean); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	local function add(rows, lines)
		--: is(rows, tables.Rows); is(lines, List(Line))
		widen(self, lines)
		local before, part = #self.lines, (self.to - self.from) / max(1, #self.lines)
		if is_after then
			for _, line in ipairs(lines) do self.lines[#self.lines + 1] = line end
			self.is_last, self.to = rows.is_last, max(self.to, rows.to)
			local gone = min(#self.lines - MOST, floor(above(self)) - AT_ONCE)
			if gone > 0 then
				local kept = {}
				--: is(kept, List(Line))
				for i = gone + 1, #self.lines do kept[#kept + 1] = self.lines[i] end
				self.lines, self.is_first, self.from = kept, false, self.from + gone * part
				self.top, self.tops = self.top - (self.tops[gone + 1] or 0), { 0 }
			end
			local top = self.top
			self:stack()
			self.top = top
			-- All of them are hidden.
			if #lines == 0 and not self.is_last and #rows.rows > 0 then
				local last = rows.rows[#rows.rows]
				return ask(self, { is = "after", key = last and last.key or "" }, how_many(self), add, done)
			end
			return next_(gone > 0 and -gone or 0)
		end
		for _, line in ipairs(self.lines) do lines[#lines + 1] = line end
		local came = #lines - before
		self.lines, self.is_first, self.from = lines, rows.is_first, min(self.from, rows.from)
		local top = self.top
		self:stack()
		self.top = top + (self.tops[came + 1] or 0)
		if #lines > MOST and below(self) > AT_ONCE then
			self.is_last, self.to = false, self.to - (#lines - MOST) * part
			while #lines > MOST do lines[#lines] = nil end
			self:stack()
		end
		if came == 0 and not self.is_first and #rows.rows > 0 then
			local first = rows.rows[1]
			return ask(self, { is = "before", key = first and first.key or "" }, how_many(self), add, done)
		end
		next_(came)
	end
	--: is_function(add, { tables.Rows, List(Line) }, {})
	local line = self.lines[is_after and #self.lines or 1]
	if not line then return next_(0) end
	ask(self, { is = is_after and "after" or "before", key = line.row.key }, how_many(self), add, done)
end
--: is_function(more, { Grid, Boolean, Function({ Number }, {}), Function({}, {}) }, {})

local run = nil
--: is(run, Optional(Function({ Grid }, {})))

-- Loads what is missing around the visible area.
local function fill(self, done)
	--: is(self, Grid); is(done, Function({}, {}))
	local first, last = span(self)
	if first < self.first_column and column_at(self, self.left) < self.first_column + 1 and self.first_column > 1 or last > self.last_column and column_at(self, self.left + self.letters) > self.last_column - 1 and self.last_column < #self.table.columns then
		self.first_column, self.last_column = first, last
		local line = self.lines[1]
		if line then
			local count = #self.lines
			return ask(self, { is = "from", key = line.row.key }, max(count, how_many(self)), function(rows, lines)
				self.lines, self.is_last, self.to = lines, rows.is_last, rows.to
				self:stack()
				widen(self, lines)
				tell(self)
				done()
			end, done)
		end
	end
	local function heard()
		clamp(self)
		tell(self)
		done()
	end
	--: is_function(heard, {}, {})
	if below(self) < AT_ONCE / 2 and not self.is_last then return more(self, true, heard, done) end
	if above(self) < AT_ONCE / 2 and not self.is_first then return more(self, false, heard, done) end
	done()
end
--: is_function(fill, { Grid, Function({}, {}) }, {})

local function is_missing(self)
	--: is(self, Grid)
	if #self.lines == 0 or self.o.is_small then return false end
	return below(self) < AT_ONCE / 2 and not self.is_last or above(self) < AT_ONCE / 2 and not self.is_first or #self.table.columns > ALL_COLUMNS and
		(column_at(self, self.left + self.letters) > self.last_column - 1 and self.last_column < #self.table.columns or column_at(self, self.left) < self.first_column + 1 and self.first_column > 1)
end
--: is_function(is_missing, { Grid }, { Boolean })

run = function(self)
	--: is(self, Grid)
	if self.is_busy then return end
	local command = table.remove(self.queue, 1)
	if not command then
		if not is_missing(self) then return end
		command = function(done) fill(self, done) end
	end
	self.is_busy = true
	local turn = self.turn
	command(function()
		if turn ~= self.turn then return end
		self.is_busy = false
		if run then run(self) end
	end)
end

local function go_on(self)
	--: is(self, Grid)
	local own = run
	if own then own(self) end
end
--: is_function(go_on, { Grid }, {})

local function later(self, command)
	--: is(self, Grid); is(command, Command)
	self.queue[#self.queue + 1] = command
	go_on(self)
end
--: is_function(later, { Grid, Command }, {})

-- Starts a new query, which makes all previous ones obsolete.
local function begin(self, place, next_)
	--: is(self, Grid); is(place, tables.Place); is(next_, Optional(Function({}, {})))
	local running, order, conditions, now_ms = self.running, self.order, self.conditions, self.o.tools.now_ms
	self.turn, self.running, self.queue, self.is_busy = self.turn + 1, nil, {}, false
	if running then running.stop() end
	self.first_column, self.last_column = span(self)
	local turn, waits = self.turn, { from_ms = now_ms(), part = nil } --: is(waits, Waits)
	self.waits = (#order > 0 or #conditions > 0) and not self.o.is_small and waits or nil
	if self.waits then self.o.tools.wake(function() if self.waits == waits then tell(self) end end, now_ms() + PATIENCE_MS) end
	later(self, function(done)
		ask(self, place, how_many(self), function(rows, lines)
			local answered = { order = order, conditions = conditions } --: is(answered, Answered)
			self.waits, self.answered = nil, answered
			replace(self, rows, lines)
			self.top = 0
			clamp(self)
			if next_ then next_() end
			tell(self)
			done()
		end, function()
			self.waits = nil
			tell(self)
			done()
		end)
		local own = self.running
		if own and own.follow_progress and turn == self.turn then own.follow_progress(function(progress)
			local total = progress.total
			local part = total and total > 0 and floor(progress.done / total * 100) or nil
			if self.waits ~= waits or part == waits.part then return end
			waits.part = part
			if self:waiting() then tell(self) end
		end) end
	end)
end
--: is_function(begin, { Grid, tables.Place, Optional(Function({}, {})) }, {})

local function count_rows(self)
	--: is(self, Grid)
	self.count = nil
	local table_, conditions = self.table, self.conditions
	if #conditions > 0 and not self.total then
		hear_count(table_, {}, function(counted)
			--: is(counted, results.Result(Number))
			if counted.is ~= "done" or self.table ~= table_ then return end
			self.total = counted.value
			tell(self)
		end)
	end
	hear_count(table_, conditions, function(counted)
		--: is(counted, results.Result(Number))
		if counted.is ~= "done" or self.table ~= table_ or self.conditions ~= conditions then return end
		self.count = counted.value
		if #conditions == 0 then self.total = counted.value end
		tell(self)
	end)
end
--: is_function(count_rows, { Grid }, {})

-- Makes a row active, even if it isn't loaded.
local function put_active(self, key, column)
	--: is(self, Grid); is(key, String); is(column, Number)
	later(self, function(done)
		read_rows(self.table, { conditions = self.conditions, order = self.order, place = { is = "from", key = key }, count = 1, from_column = 1, to_column = 1 }, function(told)
			local row = told.is == "done" and told.value.rows[1] or nil
			self.active = row and { key = row.key, at = row.at or 0, number = row.number, column = column } or nil
			local own = self.active
			if own then self.areas = { area_of(own, own, false, false) } end
			tell(self)
			done()
		end)
	end)
end
--: is_function(put_active, { Grid, String, Number }, {})

local function read_extras(self)
	--: is(self, Grid)
	local table_ = self.table
	local read = table_.read_extras
	if not read or self.o.is_small then return end
	read(function(told)
		--: is(told, results.Result(tables.Extras))
		if told.is ~= "done" or self.table ~= table_ then return end
		self.extras = told.value
		self:stack()
		tell(self)
	end)
end
--: is_function(read_extras, { Grid }, {})

-- Calls next_() once the layout and the frozen rows are known, so that the first frame already has the column widths of the file.
local function read_shape(self, next_)
	--: is(self, Grid); is(next_, Function({}, {}))
	local table_ = self.table
	local read = table_.read_shape
	if not read then return next_() end
	read(function(told)
		--: is(told, results.Result(tables.Shape))
		if self.table ~= table_ then return end
		if told.is ~= "done" then return next_() end
		self.shape = told.value
		self:measure()
		local count = told.value.rows_in_sight - (table_.is_first_row_names and 1 or 0)
		if count <= 0 or count > 50 or self.o.is_small then
			self.fixed = {}
			return next_()
		end
		read_rows(table_, { conditions = NONE, order = {}, place = { is = "first" }, count = count, from_column = 1, to_column = min(#table_.columns, ALL_COLUMNS) }, function(rows)
			if self.table ~= table_ then return end
			if rows.is == "done" then
				local fixed = {}
				--: is(fixed, List(Line))
				for i, row in ipairs(rows.value.rows) do if i <= count and not row.is_hidden then fixed[#fixed + 1] = { row = row, first = 1, fixed = nil, is_after_hidden = false } end end
				self.fixed = fixed
				self:stack()
			else self.fixed = {} end
			next_()
		end)
	end)
end
--: is_function(read_shape, { Grid, Function({}, {}) }, {})

-- Starts over once the layout is known. Requests made until then are processed after that.
local function begin_with_shape(self, begin_now)
	--: is(self, Grid); is(begin_now, Function({}, {}))
	local running = self.running
	self.turn, self.running, self.queue, self.is_busy = self.turn + 1, nil, {}, true
	if running then running.stop() end
	local turn = self.turn
	read_shape(self, function()
		-- For example if it was sorted meanwhile.
		if turn ~= self.turn then return end
		local waiting = self.queue
		begin_now()
		for _, command in ipairs(waiting) do later(self, command) end
	end)
	read_extras(self)
end
--: is_function(begin_with_shape, { Grid, Function({}, {}) }, {})

local function begin_all(self)
	--: is(self, Grid)
	self.is_begun = true
	local active = self.active
	if not self.o.is_small and #self.conditions == 0 then count_rows(self) end
	local saved = self.from_saved
	local top, held = saved and saved.top, saved and saved.active_key
	begin_with_shape(self, function()
		begin(self, active and { is = "from", key = active.key } or top and { is = "from", key = top } or { is = "first" }, function() if saved and top and not active then self.top = saved.below end
			if #self.conditions > 0 and not self.o.is_small then count_rows(self) end
		end)
		if saved and held then put_active(self, held, min(saved.active_column, #self.table.columns)) end
	end)
end
--: is_function(begin_all, { Grid }, {})

-- Whether all columns of a condition still exist. Their ids change when the first row is used as their names.
local function fits_columns(one, is_there)
	--: is(one, property.Condition); is(is_there, Set(String))
	if one.is == "not" then return fits_columns(one.condition, is_there) end
	if one.is == "any of" then
		for _, each in ipairs(one.conditions) do if not fits_columns(each, is_there) then return false end end
		return true
	end
	local name = one.name
	return name == nil or is_there[name] == true
end
--: is_function(fits_columns, { property.Condition, Set(String) }, { Boolean })

-- Maps the previous column numbers to the current ones. If an id no longer exists, a new column at the same position counts as the same one, renamed.
local function moved_columns(before, now)
	--: is(before, List(tables.Column)); is(now, List(tables.Column))
	local places, was, out = {}, {}, {}
	--: is(places, Map(String, Number)); is(was, Set(String)); is(out, Map(Number, Number))
	for i, one in ipairs(now) do places[one.id] = i end
	for _, one in ipairs(before) do was[one.id] = true end
	for i, one in ipairs(before) do
		local same = now[i]
		out[i] = places[one.id] or same and not was[same.id] and i or nil
	end
	return out
end
--: is_function(moved_columns, { List(tables.Column), List(tables.Column) }, { Map(Number, Number) })

function Grid:show(table_)
	--: is(table_, tables.Table)
	local before, active, top, turned = self.table, self.active, self.lines[index_at(self, self.top)], self.top - (self.tops[index_at(self, self.top)] or 0)
	self.table, self.active, self.areas, self.typed, self.cut = table_, nil, {}, nil, nil
	local is_same_shape = #before.columns == #table_.columns and before.name == table_.name
	if not is_same_shape then self.shape, self.extras, self.fixed = NO_SHAPE, NO_EXTRAS, {} end
	-- Widths and the active cell move with their columns.
	local at, by_hand, fitting = moved_columns(before.columns, table_.columns), {}, {}
	--: is(by_hand, Map(Number, Number)); is(fitting, Map(Number, Number))
	if before.name == table_.name then
		for from, to in pairs(at) do by_hand[to], fitting[to] = self.by_hand[from], self.fitting[from] end
	end
	self.by_hand, self.fitting = by_hand, fitting
	local active_column = active and (at[active.column] or max(1, min(active.column, #table_.columns))) or 1
	local order, is_there = {}, {}
	--: is(order, List(tables.Order)); is(is_there, Set(String))
	for _, column in ipairs(table_.columns) do is_there[column.id] = true end
	for _, one in ipairs(self.order) do if is_there[one.column] then order[#order + 1] = one end end
	self.order = order
	local conditions = {}
	--: is(conditions, List(property.Condition))
	for _, one in ipairs(self.conditions) do if fits_columns(one, is_there) then conditions[#conditions + 1] = one end end
	if #conditions ~= #self.conditions then self.conditions = conditions end
	self:measure()
	local writes = self.o.writes
	local function now_called(key)
		--: is(key, Optional(String))
		if key and writes then return writes.called(key) end
		return key
	end
	--: is_function(now_called, { Optional(String) }, { Optional(String) })
	self.is_begun = true
	if not self.o.is_small then count_rows(self) end
	local first, key = now_called(top and top.row.key), now_called(active and active.key)
	-- The previous rows stay visible until the new ones are loaded, and so does the active cell, if it's the same in both.
	if active and key == active.key and is_same_shape and active_column == active.column then self.active, self.areas = active, { area_of(active, active, false, false) } end
	begin_with_shape(self, function()
		begin(self, first and { is = "from", key = first } or { is = "first" }, function() if first then self.top = turned end end)
		if active and key then put_active(self, key, active_column) end
	end)
	tell(self)
end
--: is_function(Grid.show, { Grid, tables.Table }, {})

function Grid:again()
	local index = index_at(self, self.top)
	local line, top = self.lines[index], self.top - (self.tops[index] or 0)
	count_rows(self)
	begin(self, line and { is = "from", key = line.row.key } or { is = "first" }, function()
		self.top = top
		local active = self.active
		if not active then return end
		local lines, index = self.lines, 1
		for i, one in ipairs(lines) do if (one.row.at or 0) <= active.at then index = i end end
		-- If the row no longer exists, use the closest one.
		local now = lines[index]
		if now and now.row.key ~= active.key and (index > 1 and index < #lines or self.is_first and self.is_last) then
			local own = place_at(now, active.column)
			self.active, self.areas = own, { area_of(own, own, false, false) }
		end
	end)
end
--: is_function(Grid.again, { Grid }, {})

function Grid:when_ready(f)
	--: is(f, Function({}, {}))
	later(self, function(done)
		f()
		done()
	end)
end
--: is_function(Grid.when_ready, { Grid, Function({}, {}) }, {})

function Grid:out()
	local order, conditions, widths, active, top = {}, {}, {}, self.active, self.lines[index_at(self, self.top)]
	--: is(order, List(json.Json)); is(conditions, List(json.Json)); is(widths, Map(String, json.Json))
	for i, one in ipairs(self.order) do order[i] = { is = "object", fields = { column = one.column, is_descending = one.is_descending } } end
	for i, one in ipairs(self.conditions) do conditions[i] = condition_to_json(one) end
	for index, wide in pairs(self.by_hand) do widths[("%d"):format(index)] = wide end
	local out = { order = { is = "list", items = order }, conditions = { is = "list", items = conditions }, widths = { is = "object", fields = widths }, left = self.left }
	--: is(out, Map(String, json.Json))
	if top then out.top, out.below = top.row.key, self.top - (self.tops[index_at(self, self.top)] or 0) end
	if active then out.active, out.column = active.key, active.column end
	return { is = "object", fields = out }
end
--: is_function(Grid.out, { Grid }, { json.Json })

function Grid:room(rows, letters)
	--: is(rows, Number); is(letters, Number)
	rows, letters = max(1, rows), max(1, letters)
	if rows == self.rows and letters == self.letters and self.is_begun then return end
	self.rows, self.letters = rows, letters
	if not self.is_begun then return begin_all(self) end
	clamp(self)
	tell(self)
	go_on(self)
end
--: is_function(Grid.room, { Grid, Number, Number }, {})

-- Scrolling -------------------------------------------------------------------------------------------------------------------------

function Grid:move(rows, letters)
	--: is(rows, Number); is(letters, Number)
	local top, left = self.top, self.left
	self.top, self.left = top + rows, left + letters
	-- Rows that aren't loaded can't be scrolled to yet, but are being loaded.
	self.top = max(0, min(self.top, max(0, height_here(self) - self.rows)))
	clamp(self)
	go_on(self)
	if self.top == top and self.left == left then return false end
	tell(self)
	return true
end
--: is_function(Grid.move, { Grid, Number, Number }, { Boolean })

function Grid:shows()
	local count = max(1, #self.lines)
	local part = (self.to - self.from) / count
	local _, held = fixed_rows(self)
	local from = self.from + above(self) * part
	return from, self.is_first and self.is_last and height_here(self) <= self.rows and 1 or min(1, self.from + rows_above(self, self.top + max(0, self.rows - held)) * part)
end
--: is_function(Grid.shows, { Grid }, { Number, Number })
function Grid:shows_across()
	local all, held = max(1, self.offsets[#self.offsets] or 1), 0
	return (self.left + held) / all, min(1, (self.left + self.letters) / all)
end
--: is_function(Grid.shows_across, { Grid }, { Number, Number })

function Grid:go(part)
	--: is(part, Number)
	if self.from <= part and part <= self.to and self.to > self.from then
		local top = height_above(self, (part - self.from) / (self.to - self.from) * #self.lines)
		if (self.is_first or top > 1) and (self.is_last or top + self.rows < height_here(self)) then
			self:move(top - self.top, 0)
			return
		end
	end
	begin(self, { is = "about", part = part }, function()
		if self.to > self.from then self.top = height_above(self, max(0, (part - self.from) / (self.to - self.from) * #self.lines)) end
		clamp(self)
	end)
end
--: is_function(Grid.go, { Grid, Number }, {})
function Grid:go_across(part)
	--: is(part, Number)
	self:move(0, part * (self.offsets[#self.offsets] or 0) - self.left)
end
--: is_function(Grid.go_across, { Grid, Number }, {})

-- Active cell and selection ---------------------------------------------------------------------------------------------------------

local function index_of(self, place)
	--: is(self, Grid); is(place, Optional(Place))
	if not place then return nil end
	local lines, low, high = self.lines, 1, #self.lines + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local line = lines[middle]
		if line and (line.row.at or 0) < place.at then low = middle + 1 else high = middle end
	end
	local line = lines[low]
	return line and line.row.key == place.key and low or nil
end
--: is_function(index_of, { Grid, Optional(Place) }, { Optional(Number) })


local function bring_into_sight(self, index, column)
	--: is(self, Grid); is(index, Number); is(column, Number)
	local held, held_high = fixed_rows(self)
	local held_columns = fixed_columns(self)
	if index > held or not self.is_first then
		local from, to = self.tops[index] or 0, self.tops[index + 1] or 0
		if to - self.top > self.rows then self.top = to - self.rows end
		if from - held_high < self.top then self.top = from - held_high end
	end
	if column > held_columns then
		local from, to, fixed = self.offsets[column] or 0, self.offsets[column + 1] or 0, self.offsets[held_columns + 1] or 0
		if to - self.left > self.letters then self.left = to - self.letters end
		if from - self.left < fixed then self.left = from - fixed end
	end
	clamp(self)
end
--: is_function(bring_into_sight, { Grid, Number, Number }, {})

-- how: is_more: extends the last range to this cell. is_further: adds to the selection.
local function activate(self, index, column, how)
	--: is(self, Grid); is(index, Number); is(column, Number); is(how, How)
	local line = self.lines[index]
	if not line then return end
	column = max(1, min(column, #self.table.columns))
	local place, last = place_at(line, column), self.areas[#self.areas]
	if how.is_more and last then last.to = place
	else
		if not how.is_further then self.areas = {} end
		self.areas[#self.areas + 1] = area_of(place, place, false, false)
		self.active = place
	end
	bring_into_sight(self, index, column)
	tell(self)
end
--: is_function(activate, { Grid, Number, Number, How }, {})

-- The starting point for the next key: the end of the range that is being extended, or the active cell.
local function stands(self, how)
	--: is(self, Grid); is(how, How)
	local last = self.areas[#self.areas]
	return how.is_more and last and last.to or self.active
end
--: is_function(stands, { Grid, How }, { Optional(Place) })

-- Calls next_(index) once this line, or the closest existing one, is loaded.
local function reach(self, index, next_, done)
	--: is(self, Grid); is(index, Number); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	local count = #self.lines
	if index < 1 and not self.is_first and count > 0 then return more(self, false, function(by) reach(self, index + by, next_, done) end, done) end
	if index > count and not self.is_last and count > 0 then return more(self, true, function(by) reach(self, index + by, next_, done) end, done) end
	next_(max(1, min(index, count)))
end
--: is_function(reach, { Grid, Number, Function({ Number }, {}), Function({}, {}) }, {})

-- Calls next_(index) for the row with this key, once it and the rows around it are loaded.
local function find_row(self, key, next_, done)
	--: is(self, Grid); is(key, String); is(next_, Function({ Number }, {})); is(done, Function({}, {}))
	for i, line in ipairs(self.lines) do if line.row.key == key then return next_(i) end end
	ask(self, { is = "from", key = key }, how_many(self), function(rows, lines)
		local first = lines[1]
		if rows.is_first or not first then
			replace(self, rows, lines)
			self.top = 0
			return next_(1)
		end
		-- Don't show anything until both are loaded.
		ask(self, { is = "before", key = first.row.key }, how_many(self), function(before, all)
			local count = #all
			for _, line in ipairs(lines) do all[#all + 1] = line end
			replace(self, { rows = {}, from = before.from, to = rows.to, is_first = before.is_first, is_last = rows.is_last }, all)
			self.top = max(0, (self.tops[count + 1] or 0) - floor(self.rows / 2))
			next_(count + 1)
		end, done)
	end, done)
end
--: is_function(find_row, { Grid, String, Function({ Number }, {}), Function({}, {}) }, {})

local function step(self, rows, columns, how)
	--: is(self, Grid); is(rows, Number); is(columns, Number); is(how, How)
	local function go(done)
		--: is(done, Function({}, {}))
		local from = stands(self, how)
		if not from then
			local _, held = fixed_rows(self)
			activate(self, index_at(self, self.top + held), column_at(self, self.left + (self.offsets[fixed_columns(self) + 1] or 0)), how)
			return done()
		end
		local column, by = from.column, columns < 0 and -1 or 1
		-- Skip hidden rows.
		for _ = 1, min(math.abs(columns), #self.table.columns) do
			local following = column + by
			while following >= 1 and following <= #self.table.columns and (self.offsets[following + 1] or 0) == (self.offsets[following] or 0) do following = following + by end
			if following >= 1 and following <= #self.table.columns then column = following end
		end
		local function arrive(index)
			--: is(index, Number)
			activate(self, index, column, how)
			done()
		end
		--: is_function(arrive, { Number }, {})
		local index = index_of(self, from)
		if index then return reach(self, index + rows, arrive, done) end
		find_row(self, from.key, function(found) reach(self, found + rows, arrive, done) end, done)
	end
	--: is(go, Command)
	-- Don't load rows that aren't needed for this.
	local from = stands(self, how)
	local index = index_of(self, from)
	if index and #self.queue == 0 and index + rows >= 1 and index + rows <= #self.lines then
		go(function() end)
		return go_on(self)
	end
	later(self, go)
end
--: is_function(step, { Grid, Number, Number, How }, {})

local function to_end(self, is_last, column, how)
	--: is(self, Grid); is(is_last, Boolean); is(column, Optional(Number)); is(how, How)
	later(self, function(done)
		local from = stands(self, how)
		local wanted = column or from and from.column or 1
		local function arrive()
			activate(self, is_last and #self.lines or 1, wanted, how)
			done()
		end
		--: is_function(arrive, {}, {})
		if is_last and self.is_last or not is_last and self.is_first then return arrive() end
		ask(self, { is = is_last and "last" or "first" }, how_many(self), function(rows, lines)
			replace(self, rows, lines)
			self.top = is_last and height_here(self) or 0
			arrive()
		end, done)
	end)
end
--: is_function(to_end, { Grid, Boolean, Optional(Number), How }, {})

local function is_filled(line, column)
	--: is(line, Optional(Line)); is(column, Number)
	local value = line and line.row.values[column - line.first + 1]
	return value ~= nil and tables.text(value) ~= ""
end
--: is_function(is_filled, { Optional(Line), Number }, { Boolean })

-- To the last filled cell before an empty one, or else to the next filled one, as in spreadsheets.
local function leap(self, rows, columns, how)
	--: is(self, Grid); is(rows, Number); is(columns, Number); is(how, How)
	local from = stands(self, how)
	if not from then return step(self, 0, 0, how) end
	later(self, function(done)
		local function go(index)
			--: is(index, Number)
			local column = from.column
			if columns ~= 0 then
				local line, count = self.lines[index], #self.table.columns
				local at, starts = column + columns, is_filled(self.lines[index], column) and is_filled(self.lines[index], column + columns)
				if at < 1 or at > count then at = column
				elseif starts then while at + columns >= 1 and at + columns <= count and is_filled(line, at + columns) do at = at + columns end
				else while at + columns >= 1 and at + columns <= count and not is_filled(line, at) do at = at + columns end end
				activate(self, index, at, how)
				return done()
			end
			reach(self, index + rows, function(following)
				if following == index then return done() end
				local here = index
				local is_run = is_filled(self.lines[following - rows], column) and is_filled(self.lines[following], column)
				here = following
				local function walk()
					local line = self.lines[here]
					while line do
						local other = self.lines[here + rows]
						if not other then break end
						if is_run and not is_filled(other, column) or not is_run and is_filled(line, column) then
							activate(self, here, column, how)
							return done()
						end
						here, line = here + rows, other
					end
					if rows > 0 and self.is_last or rows < 0 and self.is_first then
						activate(self, here, column, how)
						return done()
					end
					-- Allows the skipped rows to be unloaded.
					self.top = self.tops[here] or 0
					more(self, rows > 0, function(by)
						here = here + by
						walk()
					end, done)
				end
				--: is_function(walk, {}, {})
				walk()
			end, done)
		end
		--: is_function(go, { Number }, {})
		local index = index_of(self, from)
		if index then return go(index) end
		find_row(self, from.key, go, done)
	end)
end
--: is_function(leap, { Grid, Number, Number, How }, {})

-- Makes the first visible cell active if there is no active cell.
function Grid:start()
	local plain = { is_more = false, is_further = false } --: is(plain, How)
	if not self.active then step(self, 0, 0, plain) end
end
--: is_function(Grid.start, { Grid }, {})

function Grid:press(row, column, how)
	--: is(row, Number); is(column, Number); is(how, How)
	self.hint, self.hint_told = nil, nil
	local count = #self.table.columns
	if row == 0 then
		local first, last = self.lines[1], self.lines[#self.lines]
		if not first or not last then return end
		local index = max(1, column)
		local from, to = place_at(first, column == 0 and 1 or index), place_at(last, column == 0 and count or index)
		local before = self.areas[#self.areas]
		if how.is_more and before and before.is_columns then before.to = to
		else
			if not how.is_further then self.areas = {} end
			self.areas[#self.areas + 1] = area_of(from, to, column == 0, true)
			local top = self.lines[index_at(self, self.top)] or first
			self.active = place_at(top, index)
		end
		return tell(self)
	end
	if column ~= 0 then return activate(self, row, column, how) end
	local line, before = self.lines[row], self.areas[#self.areas]
	if not line then return end
	local to = place_at(line, count)
	if how.is_more and before and before.is_rows then before.to = to
	else
		if not how.is_further then self.areas = {} end
		self.areas[#self.areas + 1] = area_of(place_at(line, 1), to, true, false)
		self.active = place_at(line, 1)
	end
	tell(self)
end
--: is_function(Grid.press, { Grid, Number, Number, How }, {})

function Grid:drag(row, column)
	--: is(row, Number); is(column, Number)
	local last = self.areas[#self.areas]
	if not last then return end
	if last.is_columns then return self:press(0, column, { is_more = true, is_further = false }) end
	if last.is_rows then return self:press(row, 0, { is_more = true, is_further = false }) end
	activate(self, max(1, min(row, #self.lines)), column, { is_more = true, is_further = false })
end
--: is_function(Grid.drag, { Grid, Number, Number }, {})

local function whole(self, is_rows, is_columns)
	--: is(self, Grid); is(is_rows, Boolean); is(is_columns, Boolean)
	local active, last = self.active, self.areas[#self.areas]
	if not active then return end
	if last then
		if is_rows then last.is_rows, last.from.column, last.to = true, 1, { key = last.to.key, at = last.to.at, number = last.to.number, column = #self.table.columns } end
		if is_columns then last.is_columns = true end
	end
	tell(self)
end
--: is_function(whole, { Grid, Boolean, Boolean }, {})

-- from_at, to_at, from_column, to_column
local function bounds(self, area)
	--: is(self, Grid); is(area, Area)
	local from, to = min(area.from.at, area.to.at), max(area.from.at, area.to.at)
	if area.is_columns then from, to = -huge, huge end
	local first, last = min(area.from.column, area.to.column), max(area.from.column, area.to.column)
	if area.is_rows then first, last = 1, #self.table.columns end
	return from, to, first, last
end
--: is_function(bounds, { Grid, Area }, { Number, Number, Number, Number })

function Grid:is_chosen(line, column)
	--: is(line, Line); is(column, Number)
	local at = line.row.at or 0
	for _, area in ipairs(self.areas) do
		local from, to, first, last = bounds(self, area)
		if at >= from and at <= to and column >= first and column <= last then return true end
	end
	return false
end
--: is_function(Grid.is_chosen, { Grid, Line, Number }, { Boolean })

function Grid:is_row_chosen(line)
	--: is(line, Line)
	local at = line.row.at or 0
	for _, area in ipairs(self.areas) do
		local from, to = bounds(self, area)
		if at >= from and at <= to then return true end
	end
	return false
end
--: is_function(Grid.is_row_chosen, { Grid, Line }, { Boolean })

-- The loaded line with this row number, as shown to users.
function Grid:line_numbered(number)
	--: is(number, Number)
	for _, line in ipairs(self.fixed) do if line.row.number == number then return line end end
	local index = self.by_number[number]
	return index and self.lines[index] or nil
end
--: is_function(Grid.line_numbered, { Grid, Number }, { Optional(Line) })

function Grid:takes(e)
	--: is(e, controls.Key)
	if e.alt or e.super then return false end
	local key, is_plain = e.key or "", not e.ctrl and not e.shift
	if key == "up" or key == "down" or key == "left" or key == "right" or key == "home" or key == "end" then return true end
	if key == "escape" and (self:waiting() or self.cut) then return true end
	if key == "page_up" or key == "page_down" then return not e.ctrl end
	if key == "space" or e.text == " " then return e.shift ~= e.ctrl or not e.ctrl end
	if key == "enter" then return is_plain and (self.can_change or self.o.open ~= nil and self.active ~= nil) end
	-- In a table, these keys apply to its cells and never to the file.
	if key == "delete" or key == "backspace" then return true end
	if key == "f2" or key == "insert" then return self.can_change end
	if e.ctrl then return key == "a" end
	return e.text ~= nil and key ~= "tab" and key ~= "escape"
end
--: is_function(Grid.takes, { Grid, controls.Key }, { Boolean })

function Grid:key(e)
	--: is(e, controls.Key)
	if e.alt or e.super then return false end
	self.hint, self.hint_told = nil, nil
	local how = { is_more = e.shift, is_further = false } --: is(how, How)
	local _, held = fixed_rows(self)
	local key, page = e.key or "", max(1, index_at(self, self.top + self.rows) - index_at(self, self.top + held) - 1)
	local go = e.ctrl and leap or step
	if key == "up" then go(self, -1, 0, how) elseif key == "down" then go(self, 1, 0, how) elseif key == "left" then go(self, 0, -1, how) elseif key == "right" then go(self, 0, 1, how)
	elseif key == "page_up" and not e.ctrl then step(self, -page, 0, how) elseif key == "page_down" and not e.ctrl then step(self, page, 0, how)
	elseif key == "home" then if e.ctrl then to_end(self, false, 1, how) else step(self, 0, -huge, how) end
	elseif key == "end" then if e.ctrl then to_end(self, true, #self.table.columns, how) else step(self, 0, huge, how) end
	elseif e.ctrl and key == "a" then
		if not self.active then step(self, 0, 0, how) end
		self:press(0, 0, { is_more = false, is_further = false })
	elseif (key == "space" or e.text == " ") and e.shift ~= e.ctrl then whole(self, e.shift, e.ctrl)
	elseif key == "escape" and self:waiting() then self:cancel()
	elseif key == "escape" and self.cut then
		self:end_cut(nil)
		self:tell_hint("Cut canceled")
	elseif key == "escape" and #self.areas > 0 then
		local active = self.active
		self.areas = active and { area_of(active, active, false, false) } or {}
		tell(self)
		return false
	elseif key == "enter" and not e.ctrl and not e.shift then
		local open, active = self.o.open, self.active
		if self.can_change then
			if not e.again then self:begin(nil) end
			return true
		end
		if not open or not active then return false end
		if not e.again then open(active.key, active.column) end
	elseif not self.o.writes then return false
	elseif key == "f2" then self:begin(nil)
	elseif key == "delete" or key == "backspace" then self:empty("clear cells")
	elseif key == "insert" then self:add_row()
	elseif e.text and not e.ctrl and key ~= "tab" and key ~= "enter" and key ~= "escape" and not e.text:find("[%z\1-\31\127]") then self:begin(e.text)
	else return false end
	return true
end
--: is_function(Grid.key, { Grid, controls.Key }, { Boolean })

-- Sorting and filters ---------------------------------------------------------------------------------------------------------------

local function ask_anew(self, next_)
	--: is(self, Grid); is(next_, Optional(Function({}, {})))
	local active = self.active
	-- A range would contain different rows afterwards.
	self.areas = {}
	begin(self, { is = "first" }, next_)
	-- The new position of the active row.
	if active then put_active(self, active.key, active.column) end
end
--: is_function(ask_anew, { Grid, Optional(Function({}, {})) }, {})

function Grid:sort(column, how)
	--: is(column, Number); is(how, Optional(OneOf("up", "down")))
	local own = self.table.columns[column]
	if not own then return end
	local order = {}
	--: is(order, List(tables.Order))
	if how then order[1] = { column = own.id, is_descending = how == "down" } end
	for _, one in ipairs(self.order) do if one.column ~= own.id then order[#order + 1] = one end end
	-- An area consists of other rows afterwards.
	self.order, self.cut = order, nil
	ask_anew(self, nil)
	tell(self)
end
--: is_function(Grid.sort, { Grid, Number, Optional(OneOf("up", "down")) }, {})

function Grid:only(conditions)
	--: is(conditions, List(property.Condition))
	self.conditions, self.count, self.cut = conditions, nil, nil
	-- Do this last, because it goes through all rows as well.
	ask_anew(self, function() count_rows(self) end)
	tell(self)
end
--: is_function(Grid.only, { Grid, List(property.Condition) }, {})

-- What currently takes long, and its progress in percent if known; nil: nothing.
function Grid:waiting()
	local waits, answered = self.waits, self.answered
	if not waits or self.o.tools.now_ms() - waits.from_ms < PATIENCE_MS then return nil, nil end
	local is_other = answered == nil or answered.conditions ~= self.conditions
	return #self.conditions > 0 and is_other and "Filtering…" or "Sorting…", waits.part
end
--: is_function(Grid.waiting, { Grid }, { Optional(String), Optional(Number) })

-- Restores the sorting and filters of the rows that are still visible.
function Grid:cancel()
	if not self.waits then return end
	self.cut = nil
	local answered, line = self.answered, self.lines[index_at(self, self.top)]
	self.order, self.conditions = answered and answered.order or {}, answered and answered.conditions or {}
	begin(self, line and { is = "from", key = line.row.key } or { is = "first" }, function() count_rows(self) end)
	tell(self)
end
--: is_function(Grid.cancel, { Grid }, {})

-- The condition for rows with this value in this column, or nil if it can't be searched for.
local function condition_of(column, value)
	--: is(column, tables.Column); is(value, tables.Value)
	if type(value) == "table" then if value.is == "formula" then value = tables.given(value.result) else value = tables.given(value) end end
	if type(value) == "string" then
		if value == "" then return { is = "not", condition = { is = "has", name = column.id } } end
		return { is = "text is", name = column.id, text = value }
	elseif type(value) == "number" then return { is = "number from to", name = column.id, from = value, to = value }
	elseif type(value) == "boolean" then return { is = "is so", name = column.id, is_so = value }
	elseif value.is == "nothing" then return { is = "not", condition = { is = "has", name = column.id } }
	elseif value.is == "null" then return { is = "text is", name = column.id, text = "null" }
	elseif value.is == "integer" then return { is = "text is", name = column.id, text = value.digits }
	elseif value.is == "moment" then
		for _, one in ipairs(tables.properties({ column }, { value })) do
			if one.is == "time" then return { is = "time from before", name = column.id, from_unix_seconds = one.unix_seconds, before_unix_seconds = one.unix_seconds + 1 } else continue end
		end
	else return nil end
	return nil
end
--: is_function(condition_of, { tables.Column, tables.Value }, { Optional(property.Condition) })

local function value_in(line, index)
	--: is(line, Line); is(index, Number)
	local fixed = line.fixed
	if index < line.first then return tables.given(fixed and fixed.values[index]) end
	return tables.given(line.row.values[index - line.first + 1])
end
--: is_function(value_in, { Line, Number }, { tables.Value })

-- The same for the active cell, or nil without one.
function Grid:same()
	local active = self.active
	local index, column = index_of(self, active), active and self.table.columns[active.column]
	local line = index and self.lines[index]
	if not active or not line or not column then return nil end
	return condition_of(column, value_in(line, active.column))
end
--: is_function(Grid.same, { Grid }, { Optional(property.Condition) })

function Grid:common(index, most)
	--: is(index, Number); is(most, Number)
	local column, by, all = self.table.columns[index], {}, {}
	--: is(by, Map(String, Frequent)); is(all, List(Frequent))
	local out = {} --: is(out, List(property.Condition))
	if not column then return out end
	for i, line in ipairs(self.lines) do
		local condition = condition_of(column, value_in(line, index))
		if condition then
			local key = self:say(condition)
			local one = by[key]
			if one then one.count = one.count + 1
			else
				local new = { condition = condition, count = 1, at = i }
				--: is(new, Frequent)
				by[key], all[#all + 1] = new, new
			end
		end
	end
	table.sort(all, function(a, b)
		if a.count ~= b.count then return a.count > b.count end
		return a.at < b.at
	end)
	for i = 1, min(most, #all) do
		local one = all[i]
		if one then out[i] = one.condition end
	end
	return out
end
--: is_function(Grid.common, { Grid, Number, Number }, { List(property.Condition) })

function M.containing(column, text)
	--: is(column, tables.Column); is(text, String)
	local number, has = tonumber(text), { is = "text has", name = column.id, text = text }
	--: is(has, property.Condition)
	if not number then return has end
	return { is = "any of", conditions = { has, { is = "number from to", name = column.id, from = number, to = number } } }
end
--: is_function(M.containing, { tables.Column, String }, { property.Condition })

local function day_of(seconds)
	--: is(seconds, Number)
	local year, month, day = tables.date_of(floor(seconds / 86400))
	local rest = seconds % 86400
	local text = ("%04d-%02d-%02d"):format(year, month, day)
	return rest == 0 and text or text .. (" %02d:%02d"):format(floor(rest / 3600), floor(rest / 60) % 60)
end
--: is_function(day_of, { Number }, { String })

function Grid:say(one)
	--: is(one, property.Condition)
	if one.is == "not" then return "not: " .. self:say(one.condition) end
	if one.is == "any of" then
		local all = {}
		--: is(all, List(String))
		for i, each in ipairs(one.conditions) do all[i] = self:say(each) end
		return table.concat(all, " or ")
	end
	local name = one.name or "anything"
	for _, column in ipairs(self.table.columns) do if column.id == name then name = name_of(column) break end end
	if one.is == "has" then return name .. " isn't empty"
	elseif one.is == "text has" then return name .. " contains “" .. one.text .. "”"
	elseif one.is == "text is" then return name .. " is “" .. one.text .. "”"
	elseif one.is == "is so" then return name .. " is " .. tostring(one.is_so) end
	local from, to, between = nil, nil, " to "
	--: is(from, Optional(String)); is(to, Optional(String))
	if one.is == "number from to" then
		local low, high = one.from, one.to
		from, to = low and tables.text(low), high and tables.text(high)
	elseif one.is == "time from before" then
		local low, high = one.from_unix_seconds, one.before_unix_seconds
		from, to, between = low and day_of(low), high and day_of(high), " to before "
	end
	if from and from == to then return name .. " is " .. from end
	return name .. (from and to and " from " .. from .. between .. to or from and " from " .. from or to and between .. to or "")
end
--: is_function(Grid.say, { Grid, property.Condition }, { String })

-- Copying ---------------------------------------------------------------------------------------------------------------------------

-- The lines of a range, or nil if some aren't loaded.
local function here(self, area)
	--: is(self, Grid); is(area, Area)
	local from, to, first, last = bounds(self, area)
	local top, bottom = self.lines[1], self.lines[#self.lines]
	if not top or not bottom or not self.is_first and (top.row.at or 0) > from or not self.is_last and (bottom.row.at or 0) < to then return nil end
	local rows = {}
	--: is(rows, List(tables.Row))
	for _, line in ipairs(self.lines) do
		if line.first > first or self.last_column < last then return nil end
		local at = line.row.at or 0
		if at >= from and at <= to then rows[#rows + 1] = line.row end
	end
	return rows
end
--: is_function(here, { Grid, Area }, { Optional(List(tables.Row)) })

local function values_of(row, offset, first, last)
	--: is(row, tables.Row); is(offset, Number); is(first, Number); is(last, Number)
	local out = {}
	--: is(out, List(tables.Value))
	for i = first, last do out[i - first + 1] = tables.given(row.values[i - offset + 1]) end
	return out
end
--: is_function(values_of, { tables.Row, Number, Number, Number }, { List(tables.Value) })

-- The selection, if all of it is loaded. If there are several ranges, only the last one, because spreadsheets can't paste several either.
local function values_here(self)
	--: is(self, Grid)
	local area = self.areas[#self.areas]
	local rows = area and here(self, area)
	if not area or not rows then return nil end
	local _, _, first, last = bounds(self, area)
	local out = {}
	--: is(out, List(List(tables.Value)))
	for i, row in ipairs(rows) do out[i] = values_of(row, self.first_column, first, last) end
	return out
end
--: is_function(values_here, { Grid }, { Optional(List(List(tables.Value))) })

-- These cells as tab-separated text, as spreadsheets exchange it. For a single cell, only its text.
local function text_of_values(rows)
	--: is(rows, List(List(tables.Value)))
	local out, first = {}, rows[1]
	--: is(out, List(String))
	local only = first and first[1]
	if #rows == 1 and first and #first == 1 and only ~= nil then return tables.text(only) end
	for _, row in ipairs(rows) do
		local cells = {}
		--: is(cells, List(String))
		for i, value in ipairs(row) do cells[i] = pasted.quoted(tables.text(value)) end
		out[#out + 1] = table.concat(cells, "\t") .. "\r\n"
	end
	return table.concat(out)
end
--: is_function(text_of_values, { List(List(tables.Value)) }, { String })

function Grid:values(told)
	--: is(told, results.Told(List(List(tables.Value))))
	local known = values_here(self)
	if known then
		told(results.done(known))
		return results.steps().running
	end
	local area = self.areas[#self.areas]
	if not area then return results.later(self.o.tools, told, results.failed("nothing is selected")) end
	local from, to, first, last = bounds(self, area)
	local steps, out, size = results.steps(), {}, 0
	--: is(out, List(List(tables.Value)))
	local begins = area.from.at <= area.to.at and area.from or area.to
	local table_, conditions, order = self.table, self.conditions, self.order
	local function go(place)
		--: is(place, tables.Place)
		steps.now(read_rows(table_, { conditions = conditions, order = order, place = place, count = 1000, from_column = first, to_column = last }, function(read)
			if read.is ~= "done" then return told(read) end
			local final = read.value.rows[#read.value.rows]
			for _, row in ipairs(read.value.rows) do
				if (row.at or 0) <= to then
					local own = values_of(row, first, first, last)
					for _, value in ipairs(own) do size = size + (type(value) == "string" and #value or 8) end
					out[#out + 1] = own
				end
			end
			if size > MOST_TEXT then return told(results.failed("the selection is too large to copy")) end
			if read.value.is_last or not final or (final.at or 0) >= to then return told(results.done(out)) end
			go({ is = "after", key = final.key })
		end))
	end
	--: is_function(go, { tables.Place }, {})
	go(from == -huge and { is = "first" } or { is = "from", key = begins.key })
	return steps.running
end
--: is_function(Grid.values, { Grid, results.Told(List(List(tables.Value))) }, { results.Running })

function Grid:text(told)
	--: is(told, results.Told(String))
	return self:values(function(read)
		if read.is ~= "done" then return told(read) end
		told(results.done(text_of_values(read.value)))
	end)
end
--: is_function(Grid.text, { Grid, results.Told(String) }, { results.Running })

function Grid:copied()
	local values, copy = values_here(self), self.o.copy
	if values then
		local text = text_of_values(values)
		local copied = { text = text, values = values } --: is(copied, Copied)
		self.copied_last = copied
		return text
	end
	if not copy then return nil end
	self:text(function(told)
		if told.is == "done" then return copy(told.value) end
		if told.is == "failed" or told.is == "not now" or told.is == "unclear" then self.trouble = told.why else self.trouble = nil end
		tell(self)
	end)
	return nil
end
--: is_function(Grid.copied, { Grid }, { Optional(String) })

-- Editing ---------------------------------------------------------------------------------------------------------------------------

function Grid:tell_hint(text)
	--: is(text, Optional(String))
	self.hint = text
	tell(self)
end
--: is_function(Grid.tell_hint, { Grid, Optional(String) }, {})
local function hint(self, text)
	--: is(self, Grid); is(text, Optional(String))
	self:tell_hint(text)
end
--: is_function(hint, { Grid, Optional(String) }, {})

-- What accepts changes at the moment, or nil, in which case the user is told why.
local function writer(self)
	--: is(self, Grid)
	local writes = self.o.writes
	if not writes or not self.can_change then
		hint(self, writes and (self.o.view_only or "View only.") or "This table is read-only")
		return nil
	end
	return writes
end
--: is_function(writer, { Grid }, { Optional(tables.Writes) })

function Grid:let_change(so)
	--: is(so, Boolean)
	if not so then self.typed, self.cut = nil, nil end
	self.can_change, self.hint = so and self.o.writes ~= nil, nil
	tell(self)
end
--: is_function(Grid.let_change, { Grid, Boolean }, {})

function Grid:heard(what)
	--: is(what, OneOf("cells", "rows", "table", "said"))
	local writes = self.o.writes
	if not writes then return end
	if what == "table" then return self:show(writes.table()) end
	if what == "cells" or what == "rows" then
		-- Pasting would remove what was typed since.
		self.cut = nil
		for _, all in ipairs({ self.lines, self.fixed }) do
			for _, line in ipairs(all) do
				local fixed = line.fixed
				line.row = writes.renew(line.row)
				if fixed then line.fixed = writes.renew(fixed) end
			end
		end
		self:stack()
		if what == "rows" then self:again() end
	end
	tell(self)
end
--: is_function(Grid.heard, { Grid, OneOf("cells", "rows", "table", "said") }, {})

function Grid:begin(text)
	--: is(text, Optional(String))
	if not writer(self) then return end
	local active = self.active
	if not active then return hint(self, "No cell is selected") end
	local column = self.table.columns[active.column]
	if not column then return end
	if column.is_fixed then return hint(self, column.name .. " is calculated and can't be changed") end
	later(self, function(done)
		find_row(self, active.key, function(index)
			local line = self.lines[index]
			if line and self.active == active then
				local row, first, fixed = line.row, line.first, line.fixed
				if active.column < first and fixed then row, first = fixed, 1 end
				local before = tables.given(row.values[active.column - first + 1])
				local looks = row.looks
				local look = looks and looks[active.column - first + 1]
				local old = look and look.typing or tables.typing(before)
				local open = self.o.open
				if tables.kind(before) == "nested" and open and not text then
					open(active.key, active.column)
					return done()
				end
				if row.unsaved and row.unsaved.is == "removed" then self.hint = "This row will be deleted"
				elseif not old then self.hint = "This value isn't text and can't be edited"
				else
					self.areas = { area_of(active, active, false, false) }
					local typed = { key = active.key, at = active.at, column = active.column, column_shown = column, text = text or old, row = row, first = first, before = before, is_new_text = text ~= nil, problem = nil } --: is(typed, Typed)
					self.typed = typed
				end
				bring_into_sight(self, index, active.column)
				tell(self)
			end
			done()
		end, done)
	end)
end
--: is_function(Grid.begin, { Grid, Optional(String) }, {})

function Grid:give_up()
	self.typed, self.asks = nil, true
	tell(self)
end
--: is_function(Grid.give_up, { Grid }, {})

function Grid:finish(text, how)
	--: is(text, String); is(how, String)
	local typed, writes = self.typed, self.o.writes
	if not typed or not writes then return end
	if typed.is_new_text or text ~= typed.text then
		local value, why = tables.typed(text, typed.column_shown, self.table.kinds, typed.before)
		if value ~= nil then
			local put = { row = typed.row, first = typed.first, column = typed.column, value = value, text = text } --: is(put, tables.Put)
			local _, problem = writes.set("typing", { put }, {})
			why = problem
		end
		if why then
			-- If the user has moved on, don't take them back to the cell, only show the message.
			if how == "away" then self.typed = nil hint(self, "“" .. text .. "” wasn't entered: " .. why) return end
			typed.problem = why
			return tell(self)
		end
	end
	self.typed, self.asks = nil, how ~= "away"
	local plain = { is_more = false, is_further = false } --: is(plain, How)
	if how == "down" then step(self, 1, 0, plain) elseif how == "up" then step(self, -1, 0, plain) elseif how == "right" then step(self, 0, 1, plain) elseif how == "left" then step(self, 0, -1, plain) end
	tell(self)
end
--: is_function(Grid.finish, { Grid, String, String }, {})

-- told(rows, first, next_key): all rows of a range, including those that aren't loaded. first: the column that their values begin with
local function gather(self, area, from_column, to_column, most, told)
	--: is(self, Grid); is(area, Area); is(from_column, Number); is(to_column, Number); is(most, Number); is(told, Function({ List(tables.Row), Optional(String) }, {}))
	local from, to = bounds(self, area)
	local begins, all, table_ = area.from.at <= area.to.at and area.from or area.to, {}, self.table
	--: is(all, List(tables.Row))
	self.changing = self.changing + 1
	local function go(place)
		--: is(place, tables.Place)
		read_rows(table_, { conditions = self.conditions, order = self.order, place = place, count = min(1000, most + 1), from_column = from_column, to_column = to_column }, function(read)
			local final, following, is_over = nil, nil, false
			--: is(final, Optional(tables.Row)); is(following, Optional(String))
			if self.table ~= table_ then is_over = true elseif read.is ~= "done" then is_over = true else
				final, is_over = read.value.rows[#read.value.rows], read.value.is_last
				for _, row in ipairs(read.value.rows) do
					if (row.at or 0) <= to then all[#all + 1] = row elseif not following then following, is_over = row.key, true end
				end
			end
			if #all <= most and final and not is_over then return go({ is = "after", key = final.key }) end
			self.changing = self.changing - 1
			if read.is ~= "done" then return hint(self, "Can't read these rows") end
			if self.table ~= table_ then return hint(self, "The table changed in the meantime, so nothing was done") end
			if #all > most then return hint(self, "Too many cells to change at once") end
			told(all, following)
		end)
	end
	--: is_function(go, { tables.Place }, {})
	go(from == -huge and { is = "first" } or { is = "from", key = begins.key })
end
--: is_function(gather, { Grid, Area, Number, Number, Number, Function({ List(tables.Row), Optional(String) }, {}) }, {})

-- told(puts, refused): what empties these areas, or why that isn't possible.
local function emptied(self, areas, told)
	--: is(self, Grid); is(areas, List(Area)); is(told, Function({ List(tables.Put), Optional(String) }, {}))
	local puts = {} --: is(puts, List(tables.Put))
	local refused = nil --: is(refused, Optional(String))
	local function go(i)
		--: is(i, Number)
		local area = areas[i]
		if not area then return told(puts, refused) end
		local _, _, first, last = bounds(self, area)
		gather(self, area, first, last, floor(MOST_CELLS / (last - first + 1)), function(rows)
			for _, row in ipairs(rows) do
				for index = first, last do
					local column, before = self.table.columns[index], tables.given(row.values[index - first + 1])
					if column and not column.is_fixed and tables.text(before) ~= "" and not (row.unsaved and row.unsaved.is == "removed") then
						local value, why = tables.typed("", column, self.table.kinds, before)
						if value == nil then refused = why else puts[#puts + 1] = { row = row, first = first, column = index, value = value } end
					end
				end
			end
			go(i + 1)
		end)
	end
	--: is_function(go, { Number }, {})
	go(1)
end
--: is_function(emptied, { Grid, List(Area), Function({ List(tables.Put), Optional(String) }, {}) }, {})

function Grid:empty(what)
	--: is(what, String)
	local writes = writer(self)
	if not writes then return end
	emptied(self, self.areas, function(puts, refused)
		-- All or nothing, as with pasting.
		if refused then return hint(self, "Can't clear these cells: " .. refused) end
		local _, why = writes.set(what, puts, {})
		hint(self, why)
	end)
end
--: is_function(Grid.empty, { Grid, String }, {})

function Grid:begin_cut(id)
	--: is(id, String)
	local area = self.areas[#self.areas]
	if not area or not writer(self) then return false end
	local cut = { id = id, area = area_of(area.from, area.to, area.is_rows, area.is_columns) } --: is(cut, Cut)
	self.cut = cut
	tell(self)
	return true
end
--: is_function(Grid.begin_cut, { Grid, String }, { Boolean })
function Grid:end_cut(id)
	--: is(id, Optional(String))
	local cut = self.cut
	if not cut or id and cut.id ~= id then return end
	self.cut = nil
	tell(self)
end
--: is_function(Grid.end_cut, { Grid, Optional(String) }, {})
function Grid:is_cut(line, column)
	--: is(line, Line); is(column, Number)
	local cut, at = self.cut, line.row.at or 0
	if not cut then return false end
	local from, to, first, last = bounds(self, cut.area)
	return at >= from and at <= to and column >= first and column <= last
end
--: is_function(Grid.is_cut, { Grid, Line, Number }, { Boolean })

-- values: the same with types, if known. as_typed: the cells whose text is interpreted as if it had been typed, by row and column.
-- puts: what empties the cells that are being moved. from: the grid that they are in
--: Moved = { puts = List(tables.Put), from = Grid }
-- moved: what is to be emptied once that has worked.
local function paste(self, given, values, as_typed, moved)
	--: is(moved, Optional(Moved)); is(self, Grid); is(given, List(List(String))); is(values, Optional(List(List(tables.Value)))); is(as_typed, List(Map(Number, Boolean)))
	local writes = writer(self)
	if not writes then return end
	local area, columns, kinds = self.areas[#self.areas], self.table.columns, self.table.kinds
	local high, wide = #given, 0
	for _, row in ipairs(given) do wide = max(wide, #row) end
	if values then high, wide = #values, #(values[1] or {}) end
	if not area then
		if #self.lines > 0 or not self.table.adds then return hint(self, "No cell is selected") end
	end
	local _, _, first, last = 0, 0, 1, 1
	if area then _, _, first, last = bounds(self, area) end
	-- If the pasted cells fit evenly into the selection, repeat them to fill it.
	local across = (last - first + 1) % wide == 0 and last - first + 1 or wide
	last = first + across - 1
	if last > #columns then return hint(self, ("Can't paste here: the table has only %d columns"):format(#columns)) end
	if high * across > MOST_CELLS then return hint(self, "Too many cells to change at once") end
	-- Determines the new value of each cell, or why pasting isn't possible.
	local function meant(row, index, before)
		--: is(row, Number); is(index, Number); is(before, tables.Value)
		local column, i, k = columns[index], (row - 1) % high + 1, (index - first) % wide + 1
		if not column then return nil, nil end
		if values then
			local own = values[i]
			local value = tables.given(own and own[k])
			if column.is_fixed then return nil, column.name .. " is calculated and can't be changed" end
			local by_hand = as_typed[i]
			if by_hand and by_hand[k] then return tables.typed(tables.text(value), column, kinds, before) end
			-- A formula would refer to other cells there, so its result is pasted.
			if type(value) == "table" then if value.is == "formula" then value = tables.given(value.result) else value = tables.given(value) end end
			if tables.kind(before) == "nested" then return tables.typed("", column, kinds, before) end
			-- The displayed content is only a shortened preview.
			if tables.kind(value) == "nested" then return nil, "a nested value can't be copied as a cell" end
			for _, kind in ipairs(kinds) do if kind == tables.kind(value) then return value, nil end end
			if tables.kind(value) == "null" then return tables.typed("", column, kinds, tables.NOTHING) end
			return tables.typed(tables.text(value), column, kinds, tables.NOTHING)
		end
		local own = given[i]
		return tables.typed(own and own[k] or "", column, kinds, before)
	end
	--: is_function(meant, { Number, Number, tables.Value }, { Optional(tables.Value), Optional(String) })
	local function put(rows, count)
		--: is(rows, List(tables.Row)); is(count, Number)
		local puts, added = {}, {}
		--: is(puts, List(tables.Put)); is(added, List(List(tables.Value)))
		for i = 1, count do
			local row, own = rows[i], {}
			--: is(own, List(tables.Value))
			if not row then for index = 1, first - 1 do own[index] = tables.NOTHING end end
			for index = first, last do
				local value, why = meant(i, index, row and tables.given(row.values[index - first + 1]) or tables.NOTHING)
				if value == nil then return hint(self, "Can't paste: " .. (why or "")) end
				if row then puts[#puts + 1] = { row = row, first = first, column = index, value = value } else own[index] = value end
			end
			if not row then added[#added + 1] = own end
		end
		if #added > 0 and not self.table.adds then return hint(self, ("Can't paste here: only %d rows are left, and rows can't be added"):format(#rows)) end
		if moved and moved.from == self then
			-- One step to undo. The two areas can overlap.
			local is_target = {} --: is(is_target, Set(String))
			for _, one in ipairs(puts) do is_target[one.column .. " " .. one.row.key] = true end
			for _, one in ipairs(moved.puts) do if not is_target[one.column .. " " .. one.row.key] then puts[#puts + 1] = one end end
		end
		local _, why = writes.set(moved and "move cells" or "paste", puts, added)
		if moved and not why then
			local from = moved.from
			local others = from.o.writes
			from:end_cut(nil)
			if from ~= self and others then
				local _, problem = others.set("move cells", moved.puts, {})
				hint(from, problem)
			end
		end
		if area and not why then
			local begins, final = area.from.at <= area.to.at and area.from or area.to, rows[min(count, #rows)]
			if final then self.areas = { area_of({ key = begins.key, at = begins.at, number = begins.number, column = first }, { key = final.key, at = final.at or 0, number = final.number, column = last }, false, false) } end
		end
		hint(self, why)
	end
	--: is_function(put, { List(tables.Row), Number }, {})
	if not area then return put({}, high) end
	-- This includes cells below the selection.
	local function from_here()
		local begins = area.from.at <= area.to.at and area.from or area.to
		self.changing = self.changing + 1
		read_rows(self.table, { conditions = self.conditions, order = self.order, place = area.is_columns and { is = "first" } or { is = "from", key = begins.key }, count = high, from_column = first, to_column = last }, function(read)
			self.changing = self.changing - 1
			if read.is ~= "done" then return hint(self, "Can't read these rows") end
			put(read.value.rows, high)
		end)
	end
	--: is_function(from_here, {}, {})
	if area.is_columns and high > 1 then return from_here() end
	gather(self, area, first, last, max(high, floor(MOST_CELLS / across)), function(chosen)
		if #chosen < high or #chosen % high > 0 then return from_here() end
		put(chosen, #chosen)
	end)
end
--: is_function(paste, { Grid, List(List(String)), Optional(List(List(tables.Value))), List(Map(Number, Boolean)), Optional(Moved) }, {})
function Grid:paste(text)
	--: is(text, String)
	local known = self.copied_last
	paste(self, pasted.read(text), known and known.text == text and known.values or nil, {}, nil)
end
--: is_function(Grid.paste, { Grid, String }, {})
function Grid:paste_values(rows, as_typed)
	--: is(rows, List(List(tables.Value))); is(as_typed, Optional(List(Map(Number, Boolean))))
	paste(self, {}, rows, as_typed or {}, nil)
end
--: is_function(Grid.paste_values, { Grid, List(List(tables.Value)), Optional(List(Map(Number, Boolean))) }, {})

function Grid:move_here(rows, from)
	--: is(rows, List(List(tables.Value))); is(from, Grid)
	local cut = from.cut
	if not cut then return paste(self, {}, rows, {}, nil) end
	emptied(from, { cut.area }, function(puts, refused)
		if refused then return hint(self, "Can't move these cells: " .. refused) end
		-- It can have been changed while its rows were read.
		if from.cut ~= cut then return hint(self, "The cells were changed in the meantime, so nothing was moved") end
		paste(self, {}, rows, {}, { puts = puts, from = from })
	end)
end
--: is_function(Grid.move_here, { Grid, List(List(tables.Value)), Grid }, {})

function Grid:go_to(key, column)
	--: is(key, String); is(column, Number)
	later(self, function(done)
		find_row(self, key, function(index)
			activate(self, index, column, { is_more = false, is_further = false })
			done()
		end, done)
	end)
end
--: is_function(Grid.go_to, { Grid, String, Number }, {})

-- Before the active row if the table supports that, otherwise at the end.
function Grid:add_row()
	local writes, active = writer(self), self.active
	if not writes then return end
	if not self.table.adds then return hint(self, "Rows can't be added to this table") end
	local index = index_of(self, active)
	local line = index and self.lines[index]
	local keys, why = writes.add("add row", line and line.row or nil, { {} })
	local key = keys and keys[1]
	if not key then return hint(self, why) end
	self:go_to(key, 1)
end
--: is_function(Grid.add_row, { Grid }, {})

function Grid:remove_rows()
	local writes, area = writer(self), self.areas[#self.areas]
	if not writes or not area then return end
	gather(self, area, 1, #self.table.columns, 10000, function(rows, next_key)
		local _, why = writes.remove(#rows == 1 and "delete row" or "delete rows", rows, next_key)
		hint(self, why)
	end)
end
--: is_function(Grid.remove_rows, { Grid }, {})

-- Text search (ui.search) -----------------------------------------------------------------------------------------------------------

local function seek(self, by)
	--: is(self, Grid); is(by, Number)
	local wanted = self.sought
	if wanted == "" then return end
	local conditions = {}
	--: is(conditions, List(property.Condition))
	for i, one in ipairs(self.conditions) do conditions[i] = one end
	conditions[#conditions + 1] = { is = "text has", name = nil, text = wanted }
	local active = self.active
	local function fits(row, place)
		--: is(row, tables.Row); is(place, Number)
		local own, value = self.table.columns[1], row.values[place]
		return own ~= nil and value ~= nil and tables.fits({ own }, { value }, { { is = "text has", name = nil, text = wanted } })
	end
	--: is_function(fits, { tables.Row, Number }, { Boolean })
	later(self, function(done)
		local function ask_for(place, is_around)
			--: is(place, tables.Place); is(is_around, Boolean)
			read_rows(self.table, { conditions = conditions, order = self.order, place = place, count = 1 }, function(told)
				if self.sought ~= wanted then return done() end
				local rows, from = {}, 0
				--: is(rows, List(tables.Row))
				if told.is == "done" then rows, from = told.value.rows, told.value.from else self.trouble = "the search failed" end
				local row = rows[by < 0 and #rows or 1]
				if not row then
					if told.is == "done" and not is_around then return ask_for({ is = by < 0 and "last" or "first" }, true) end
					self.hit = nil
					tell(self)
					return done()
				end
				local count, column = max(#row.values, 1), nil
				--: is(column, Optional(Number))
				local is_same = active ~= nil and active.key == row.key and not is_around
				for i = by < 0 and count or 1, by < 0 and 1 or count, by < 0 and -1 or 1 do
					if not column and fits(row, i) and not (is_same and active and (by < 0 and i >= active.column or by > 0 and i <= active.column or by == 0 and i < active.column)) then column = i end
				end
				if not column then return ask_for({ is = by < 0 and "before" or "after", key = row.key }, is_around) end
				local found = column
				local hits = self.hits
				if hits then self.hit = min(hits, floor(from * hits + 0.5) + 1) end
				find_row(self, row.key, function(index)
					activate(self, index, found, { is_more = false, is_further = false })
					done()
				end, done)
			end)
		end
		--: is_function(ask_for, { tables.Place, Boolean }, {})
		if not active then return ask_for({ is = by < 0 and "last" or "first" }, false) end
		if by >= 0 then return ask_for({ is = "from", key = active.key }, false) end
		local index = index_of(self, active)
		local line = index and self.lines[index]
		for i = active.column - 1, 1, -1 do
			if index and line and i >= line.first and fits(line.row, i - line.first + 1) then
				activate(self, index, i, { is_more = false, is_further = false })
				return done()
			end
		end
		ask_for({ is = "before", key = active.key }, false)
	end)
end
--: is_function(seek, { Grid, Number }, {})

function Grid:search()
	local known = self.searched
	if known then return known end
	local made = { find = function(text)
		self.sought, self.hits, self.hit = text, nil, nil
		tell(self)
		if text == "" then return end
		local conditions = {}
		--: is(conditions, List(property.Condition))
		for i, one in ipairs(self.conditions) do conditions[i] = one end
		conditions[#conditions + 1] = { is = "text has", name = nil, text = text }
		seek(self, 0)
		hear_count(self.table, conditions, function(counted)
			if self.sought ~= text or counted.is ~= "done" then return end
			self.hits = counted.value
			tell(self)
		end)
	end, go = function(by) seek(self, by) end, state = function()
		self.changes:read("")
		local hits = self.hits
		return { count = hits or 0, at = self.hit, is_done = hits ~= nil, said = self:about().text }
	end } --: is(made, searching.Searched)
	self.searched = made
	return made
end
--: is_function(Grid.search, { Grid }, { searching.Searched })

-- Display ---------------------------------------------------------------------------------------------------------------------------

function Grid:about()
	local active, columns = self.active, self.table.columns
	local index = index_of(self, active)
	local line, column = index and self.lines[index], active and columns[active.column]
	local text = line and active and tables.text(tables.given(line.row.values[active.column - line.first + 1])) or ""
	return { name = self.table.name, column = column and name_of(column) or "", number = active and active.number, text = text, count = self.count, trouble = self.trouble, hint = self.hint, left_out = self.extras.left_out }
end
--: is_function(Grid.about, { Grid }, { About })

-- Converts between a loaded line and its number among all rows, from 1.
function Grid:row_of(index) return floor(self.from * (self.count or 0) + 0.5) + index end
--: is_function(Grid.row_of, { Grid, Number }, { Number })
function Grid:line_of(row) return self.lines[row - self:row_of(0)] end
--: is_function(Grid.line_of, { Grid, Number }, { Optional(Line) })
function Grid:index_called(key)
	--: is(key, String)
	local active = self.active
	local index = active and active.key == key and index_of(self, active) or nil
	if index then return index end
	for i, line in ipairs(self.lines) do if line.row.key == key then return i end end
	return nil
end
--: is_function(Grid.index_called, { Grid, String }, { Optional(Number) })

-- The row and column at a point of the visible area, for press() and drag().
function Grid:at(y, x)
	--: is(y, Number); is(x, Number)
	local _, held = fixed_rows(self)
	local held_columns = fixed_columns(self)
	-- The first lines are the frozen ones.
	local at, row = y < held and y or y + self.top, 1
	if at >= height_here(self) then row = #self.lines + 1 else row = index_at(self, at) end
	local fixed = self.offsets[held_columns + 1] or 0
	return row, column_at(self, x < fixed and x or x + self.left)
end
--: is_function(Grid.at, { Grid, Number, Number }, { Number, Number })

function Grid:seen()
	self.changes:read("")
	local columns, offsets, lines = self.table.columns, self.offsets, self.lines
	local held, held_high = fixed_rows(self)
	local held_columns = fixed_columns(self)
	local fixed_letters = offsets[held_columns + 1] or 0
	local seen = { columns = {}, rows = {}, fixed_high = held_high, fixed_letters = fixed_letters, digits = 0, active = self.active, merged = is_as_there(self) and self.extras.merged or NO_MERGED, trouble = self.trouble, is_empty = #lines == 0 and self.is_first and self.is_last } --: is(seen, Seen)
	local function add(index, x, is_fixed)
		--: is(index, Number); is(x, Number); is(is_fixed, Boolean)
		local column, w = columns[index], (offsets[index + 1] or 0) - (offsets[index] or 0)
		if not column or w <= 0 then return end
		local order, is_chosen = order_of(self, column), false
		for _, area in ipairs(self.areas) do
			local _, _, first, last = bounds(self, area)
			is_chosen = is_chosen or index >= first and index <= last
		end
		seen.columns[#seen.columns + 1] = { index = index, x = x, w = w, is_fixed = is_fixed, column = column, is_chosen = is_chosen, order = order }
	end
	--: is_function(add, { Number, Number, Boolean }, {})
	for i = 1, held_columns do add(i, offsets[i] or 0, true) end
	for i = max(held_columns + 1, column_at(self, self.left + fixed_letters)), #columns do
		local x = (offsets[i] or 0) - self.left
		if x >= self.letters then break end
		add(i, x, false)
	end
	local y = 0
	for i = 1, held do
		local line = self.fixed[i]
		if line then
			local h = height_of(self, line)
			seen.rows[#seen.rows + 1] = { index = i, y = y, h = h, is_fixed = true, line = line }
			y = y + h
		end
	end
	local most = 0
	for i = index_at(self, self.top + held_high), min(#lines, index_at(self, self.top + self.rows)) do
		local line, from = lines[i], self.tops[i] or 0
		if line then
			seen.rows[#seen.rows + 1] = { index = i, y = from - self.top, h = (self.tops[i + 1] or 0) - from, is_fixed = false, line = line }
			most = max(most, line.row.number or 0)
		end
	end
	-- New rows have no number, but the rows around them do.
	local first, last = lines[1], lines[#lines]
	if most == 0 and first and last then most = max(first.row.number or 0, last.row.number or 0) end
	if most > 0 then seen.digits = max(2, #("%d"):format(most)) end
	return seen
end
--: is_function(Grid.seen, { Grid }, { Seen })

M.text_of, M.text_of_values, M.name_of, M.Grid = text_of, text_of_values, name_of, Grid

return M
