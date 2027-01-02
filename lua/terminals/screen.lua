-- What a program writes to its terminal, as what is seen. Nothing here knows where the program is nor who looks. docs/terminals.md says which standards it
-- follows, and what becomes of each thing that a program can ask for.
--
--   screens.new(options) -> a Screen. options:
--     columns, rows; history_bytes: how much of what has scrolled away is kept
--     answer(bytes): for the program. Only what it asked, in a form that is fixed: nothing that was ever shown or named is in it
--     tell(event): an Event: what else happens. A program can say any of it, also one that only shows a stranger's file
--     decompress: for terminals.kitty_graphics, or nil: no pictures
--     has_screen_reading: answers DECRQCRA, by which a program can read what is shown. For tests alone
--   Screen:
--     write(bytes): from the program
--     resize(columns, rows, cell_width, cell_height): in cells, and how large one of them is, in pixels, 0 if nobody knows
--     colors(given): what its own colors are, for programs that ask: a Colors, each as 0xRRGGBB
--     rows(): those that are seen. cursor(): or nil if it's hidden. input(): how the program wants to be told of keys and the pointer
--     history: terminals.history's. pictures: terminals.kitty_graphics'
--     version: another number after each change. is_drawing(): the program has said that what is there isn't whole yet
--     title, directory: what the program says of itself, without control characters
local hash = require("web.hash")
local histories = require("terminals.history")
local looks = require("terminals.looks")
local parser = require("terminals.parser")
local pictures = require("terminals.kitty_graphics")
local rows_of = require("terminals.cell_rows")
local segment = require("unicode.segmentation")
local terminal = require("terminals.terminal")
local utf8 = require("unicode.utf8")
local widths = require("unicode.cell_width")

local M = {}

local byte, char, floor, max, min = string.byte, string.char, math.floor, math.max, math.min

--: local Row = rows_of.Row
--: local Style = looks.Style
--: Event = OneOf({ discriminator = "rang" }, { discriminator = "wants to copy", text = String, is_selection = Boolean }, { discriminator = "notifies", title = String, text = String }, { discriminator = "progress", state = OneOf("none", "going", "failed", "unknown", "paused"), percent = Number }, { discriminator = "waits for a command" }, { discriminator = "command begins" }, { discriminator = "command ended", exit_code = Optional(Number) })
--: Colors = { text = Number, back = Number, cursor = Number, palette = Map(Number, Number), is_dark = Boolean }
--: Options = { columns = Number, rows = Number, history_bytes = Number, answer = Function({ String }, {}), tell = Function({ Event }, {}), decompress = Optional(Function({ String }, { Optional(String) })), has_screen_reading = Optional(Boolean) }
--: is_data_type(Options)
--: local CursorShape = terminal.CursorShape
--: local Cursor = terminal.Cursor
--: PointerWish = OneOf("none", "presses", "presses and releases", "drags", "moves")
-- has_application_keys: DECCKM; has_application_keypad: DECKPAM; kitty_flags: of the Kitty keyboard protocol, 0 for none; other_keys: xterm's
-- modifyOtherKeys; pointer_form: how places are written; wheel_is_arrows: where nothing scrolls; marks_pasted: bracketed paste
--: Input = { has_application_keys = Boolean, has_application_keypad = Boolean, kitty_flags = Number, other_keys = Number, pointer = PointerWish, pointer_form = OneOf("old", "utf8", "sgr", "pixels"), wheel_is_arrows = Boolean, marks_pasted = Boolean, wants_focus = Boolean, backspace_is_bs = Boolean, return_has_line_feed = Boolean }
--: Saved = { x = Number, y = Number, pen = looks.Pen, is_origin = Boolean, sets = List(String), left_set = Number, is_past = Boolean }
-- One of the two screens: what is on it, and what Kitty's keyboard protocol keeps for each of them.
--: Side = { rows = List(Row), saved = Optional(Saved), keyboard = List(Number) }

local CHARS = {}
--: is(CHARS, Map(Number, String))
for b = 0, 127 do CHARS[b] = char(b) end

-- DEC Special Graphics, for 0x5F to 0x7E.
local LINES = {}
--: is(LINES, Map(Number, String))
do
	local all = { 0xA0, 0x25C6, 0x2592, 0x2409, 0x240C, 0x240D, 0x240A, 0xB0, 0xB1, 0x2424, 0x240B, 0x2518, 0x2510, 0x250C, 0x2514, 0x253C, 0x23BA, 0x23BB, 0x2500,
		0x23BC, 0x23BD, 0x251C, 0x2524, 0x2534, 0x252C, 0x2502, 0x2264, 0x2265, 0x3C0, 0x2260, 0xA3, 0xB7 }
	for i, cp in ipairs(all) do LINES[0x5E + i] = utf8.encode_code_point(cp) end
end

-- Of the modes that can be set: whether they are at first. All others are unknown, and a program that asks is told so.
local DEC_MODES = { [1] = false, [5] = false, [6] = false, [7] = true, [9] = false, [12] = false, [25] = true, [41] = false, [45] = false, [47] = false, [66] = false, [67] = false, [69] = false,
	[1000] = false, [1002] = false, [1003] = false, [1004] = false, [1005] = false, [1006] = false, [1007] = true, [1016] = false, [1045] = false, [1047] = false, [1048] = false, [1049] = false,
	[2004] = false, [2026] = false, [2027] = true, [2031] = false, [2048] = false }
--: is(DEC_MODES, Map(Number, Boolean))
local ANSI_MODES = { [4] = false, [20] = false }
--: is(ANSI_MODES, Map(Number, Boolean))
-- Those that can only be off: a program that asks knows then that it needn't try.
local NEVER = { [3] = true, [4] = true, [8] = true, [18] = true, [19] = true, [40] = true, [42] = true, [60] = true, [80] = true, [1001] = true, [1015] = true, [1070] = true }
--: is(NEVER, Map(Number, Boolean))
local POINTERS = { [9] = true, [1000] = true, [1002] = true, [1003] = true }
--: is(POINTERS, Map(Number, Boolean))

local MOST_POINTS, MOST_TITLES, MOST_KEYBOARDS = 32, 10, 16
local LONGEST_TITLE = 500

-- Text from a program for other places than its own rows: on one line, without control characters and without what changes the order of the text around it.
function M.harmless(text, longest)
	--: is(text, String)
	--: is(longest, Number)
	--: returns(String)
	local parts, count = {}, 0
	--: is(parts, List(String))
	for _, cp in ipairs(utf8.decode_lossy(text)) do
		local is_bad = cp < 32 or cp >= 127 and cp < 160 or cp >= 0x200E and cp <= 0x200F or cp >= 0x2028 and cp <= 0x202E or cp >= 0x2066 and cp <= 0x2069 or cp == 0x061C or cp == 0xFFFD
			or cp >= 0xE0000 and cp <= 0xE0FFF
		if count == longest then break end
		if not is_bad then
			parts[#parts + 1] = utf8.encode_code_point(cp)
			count = count + 1
		end
	end
	return table.concat(parts)
end

local Screen = {}
Screen.__index = Screen

local function side(columns, count, style)
	--: is(columns, Number)
	--: is(count, Number)
	--: is(style, Style)
	--: returns(Side)
	local list = {}
	--: is(list, List(Row))
	for i = 1, count do list[i] = rows_of.blank(columns, style) end
	return { rows = list, saved = nil, keyboard = { 0 } }
end

local function modes(from)
	--: is(from, Map(Number, Boolean))
	--: returns(Map(Number, Boolean))
	local all = {}
	--: is(all, Map(Number, Boolean))
	for number, is_on in pairs(from) do all[number] = is_on end
	return all
end

function M.new(options)
	--: is(options, Options)
	--: returns(Screen)
	local columns, count = max(2, options.columns), max(1, options.rows)
	local main = side(columns, count, looks.plain())
	local colors = { text = 0xE5E5E5, back = 0, cursor = 0xE5E5E5, palette = {}, is_dark = true }
	--: is(colors, Colors)
	local self = setmetatable({ options = options, columns = columns, count = count, cell_width = 0, cell_height = 0, main = main, other = nil, shown = main,
		history = histories.new(options.history_bytes), pictures = pictures.new({ decompress = options.decompress or function() return nil end, most_bytes = 32 * 1048576 }),
		x = 1, y = 1, is_past = false, top = 1, bottom = count, left = 1, right = columns, pen = looks.pen(), sets = { "B", "B", "B", "B" }, left_set = 1, single_set = nil,
		dec = modes(DEC_MODES), ansi = modes(ANSI_MODES), kept_modes = {}, tabs = {}, version = 0, title = "", titles = {}, directory = "", shape = "block",
		blinks = true, shape_number = 1, own_colors = colors, changed_colors = {}, level = 64, stays_by_iso = false, is_rectangle = false, has_keypad = false, other_keys = 0, repeated = nil, read = nil }, Screen)
	--: is(self.other, Optional(Side)); is(self.shown, Side); is(self.sets, List(String)); is(self.single_set, Optional(Number)); is(self.kept_modes, Map(Number, Boolean))
	--: is(self.tabs, Map(Number, Boolean)); is(self.titles, List(String)); is(self.shape, CursorShape); is(self.changed_colors, Map(Number, Number))
	--: is(self.repeated, Optional(String)); is(self.read, Optional(Function({ String }, {}))); is(self.is_past, Boolean); is(self.stays_by_iso, Boolean); is(self.is_rectangle, Boolean)
	--: is(self.blinks, Boolean); is(self.has_keypad, Boolean)
	for column = 9, 1000, 8 do self.tabs[column] = true end
	self.read = parser.new({
		text = function(bytes, from, to) self:text(bytes, from, to) end,
		control = function(b) self:control(b) end,
		escape = function(final) self:escape(final) end,
		sequence = function(kind, numbers) self:sequence(kind, numbers) end,
		string = function(is, content)
			if is == "system" then self:system(content)
			elseif is == "device" then self:device(content)
			elseif is == "program" and content:sub(1, 1) == "G" and options.decompress then self:picture(content:sub(2)) end
		end,
	})
	return self
end

function Screen:write(bytes)
	--: is(bytes, String)
	--: returns()
	local read = self.read
	if read then read(bytes) end
end

function Screen:rows()
	--: returns(List(Row))
	return self.shown.rows
end
function Screen:is_alternate() return self.shown ~= self.main end
function Screen:is_drawing() return self.dec[2026] == true end
-- For who looks when a program has said for too long that it is still drawing.
function Screen:end_drawing() self.dec[2026] = false end

function Screen:cursor()
	--: returns(Optional(Cursor))
	if not self.dec[25] then return nil end
	return { column = self.x, row = self.y, shape = self.shape, blinks = self.blinks }
end

function Screen:input()
	--: returns(Input)
	local dec, keyboard = self.dec, self.shown.keyboard
	return { has_application_keys = dec[1] == true, has_application_keypad = self.has_keypad, kitty_flags = keyboard[#keyboard] or 0, other_keys = self.other_keys,
		pointer = dec[1003] and "moves" or dec[1002] and "drags" or dec[1000] and "presses and releases" or dec[9] and "presses" or "none",
		pointer_form = dec[1016] and "pixels" or dec[1006] and "sgr" or dec[1005] and "utf8" or "old", wheel_is_arrows = dec[1007] == true and self:is_alternate(),
		marks_pasted = dec[2004] == true, wants_focus = dec[1004] == true, backspace_is_bs = dec[67] == true, return_has_line_feed = self.ansi[20] == true }
end

function Screen:tell(event)
	--: is(event, Event)
	--: returns()
	self.options.tell(event)
end

function Screen:answer(text)
	--: is(text, String)
	--: returns()
	self.options.answer(text)
end

-- Rows ------------------------------------------------------------------------------------------------------------------------------------------------------

function Screen:row(y)
	--: is(y, Number)
	--: returns(Row)
	local row = self.shown.rows[y]
	if row then return row end
	error("there is no row " .. y)
end

function Screen:touch()
	self.version = self.version + 1
end

-- The first row of the main screen goes to the history.
function Screen:keep(row)
	--: is(row, Row)
	--: returns()
	self.history:add_row(row)
end

function Screen:cleared(row, style)
	--: is(row, Optional(Row))
	--: is(style, Style)
	--: returns(Row)
	if not row then return rows_of.blank(self.columns, style) end
	rows_of.reuse(row, style)
	return row
end

-- Moves what is between the margins up by n rows.
function Screen:scroll_up(top, bottom, n)
	--: is(top, Number)
	--: is(bottom, Number)
	--: is(n, Number)
	--: returns()
	n = min(n, bottom - top + 1)
	if n < 1 then return end
	local list, style = self.shown.rows, self.pen:erased()
	if self.left == 1 and self.right == self.columns then
		local is_kept = top == 1 and self.shown == self.main
		for _ = 1, n do
			local row = table.remove(list, top)
			if row and is_kept then self:keep(row) end
			table.insert(list, bottom, self:cleared(row, style))
		end
	else
		for y = top, bottom - n do self:copy_cells(self:row(y + n), self:row(y), self.left, self.right, self.left) end
		for y = bottom - n + 1, bottom do rows_of.erase(self:row(y), self.left, self.right, style) end
	end
	self:touch()
end

function Screen:scroll_down(top, bottom, n)
	--: is(top, Number)
	--: is(bottom, Number)
	--: is(n, Number)
	--: returns()
	n = min(n, bottom - top + 1)
	if n < 1 then return end
	local list, style = self.shown.rows, self.pen:erased()
	if self.left == 1 and self.right == self.columns then
		for _ = 1, n do
			local row = table.remove(list, bottom)
			table.insert(list, top, self:cleared(row, style))
		end
	else
		for y = bottom, top + n, -1 do self:copy_cells(self:row(y - n), self:row(y), self.left, self.right, self.left) end
		for y = top, top + n - 1 do rows_of.erase(self:row(y), self.left, self.right, style) end
	end
	self:touch()
end

-- Cells from..to of one row to another, or elsewhere in the same one.
function Screen:copy_cells(source, target, from, to, at)
	--: is(source, Row)
	--: is(target, Row)
	--: is(from, Number)
	--: is(to, Number)
	--: is(at, Number)
	--: returns()
	if to < from then return end
	local text, styles = {}, {}
	--: is(text, List(String))
	--: is(styles, List(Style))
	for column = from, to do
		text[#text + 1] = source.text[column] or " "
		styles[#styles + 1] = source.styles[column] or looks.plain()
	end
	if text[1] == "" then text[1] = " " end
	if source.text[to + 1] == "" then text[#text] = " " end
	rows_of.clear_split_characters(target, at, at + to - from)
	for i, own in ipairs(text) do
		target.text[at + i - 1] = own
		target.styles[at + i - 1] = styles[i] or looks.plain()
	end
	local used = min(source.used, to)
	if used >= from then target.used = max(target.used, at + used - from) end
	if source.is_filled then target.is_filled = true end
	target.version = target.version + 1
end

function Screen:index()
	if self.y == self.bottom then
		if self.x >= self.left and self.x <= self.right then self:scroll_up(self.top, self.bottom, 1) end
	elseif self.y < self.count then
		self.y = self.y + 1
	end
end

-- Text ------------------------------------------------------------------------------------------------------------------------------------------------------

function Screen:wrap()
	self:row(self.y).goes_on = true
	self.is_past = false
	self.x = self.left
	self:index()
end

-- One character of so many cells at the cursor, which moves behind it.
function Screen:put(text, cells)
	--: is(text, String)
	--: is(cells, Number)
	--: returns()
	local limit = self.x <= self.right and self.right or self.columns
	if self.is_past then
		if self.dec[7] then self:wrap() else self.is_past = false end
		limit = self.x <= self.right and self.right or self.columns
	end
	if cells == 2 and self.x == limit then
		-- It doesn't fit into the last cell.
		if limit < 2 then return end
		if self.dec[7] then
			self:wrap()
			limit = self.x <= self.right and self.right or self.columns
		else
			text, cells = " ", 1
		end
	end
	local row, x, style = self:row(self.y), self.x, self.pen:style()
	if self.ansi[4] and x >= self.left and x <= self.right and x + cells <= limit then self:copy_cells(row, row, x, limit - cells, x + cells) end
	rows_of.clear_split_characters(row, x, x + cells - 1)
	row.text[x], row.styles[x] = text, style
	if cells == 2 then row.text[x + 1], row.styles[x + 1] = "", style end
	if x + cells - 1 > row.used then row.used = x + cells - 1 end
	row.version = row.version + 1
	if x + cells > limit then
		self.x, self.is_past = limit, true
	else
		self.x = x + cells
	end
	self.repeated = text
end

function Screen:set_of(final)
	--: is(final, String)
	--: returns(Optional(Map(Number, String)))
	return final == "0" and LINES or nil
end

function Screen:text(bytes, from, to)
	--: is(bytes, String)
	--: is(from, Number)
	--: is(to, Number)
	--: returns()
	self.version = self.version + 1
	local at = from
	while at <= to do
		local b = byte(bytes, at) or 0
		if b < 128 then
			local set = self:set_of(self.sets[self.single_set or self.left_set] or "B")
			if set or self.single_set or self.ansi[4] then
				self:put(set and set[b] or CHARS[b] or " ", 1)
				self.single_set = nil
				at = at + 1
			else
				-- What most output is: as many as fit into the row, at once.
				if self.is_past and self.dec[7] then self:wrap() end
				self.is_past = false
				local limit = self.x <= self.right and self.right or self.columns
				local row, x, style = self:row(self.y), self.x, self.pen:style()
				local text, styles, first = row.text, row.styles, x
				if text[x] == "" then text[x - 1] = " " end
				while x <= limit and at <= to do
					b = byte(bytes, at) or 0
					if b >= 128 then break end
					text[x], styles[x] = CHARS[b] or " ", style
					x, at = x + 1, at + 1
				end
				if text[x] == "" then text[x] = " " end
				if x - 1 > row.used then row.used = x - 1 end
				row.version = row.version + 1
				if x > limit then
					self.x, self.is_past = limit, true
				else
					self.x = x
				end
				if x > first then self.repeated = text[x - 1] end
			end
		else
			-- The letters before the next ASCII, decoded together.
			local last = at
			while last < to and (byte(bytes, last + 1) or 0) >= 128 do last = last + 1 end
			local points, starts = utf8.decode_lossy(bytes:sub(at, last))
			for i, cp in ipairs(points) do self:point(cp, cp == 0xFFFD and "\239\191\189" or bytes:sub(at + (starts[i] or 0), at + (starts[i + 1] or 0) - 1)) end
			at = last + 1
		end
	end
end

function Screen:point(cp, text)
	--: is(cp, Number)
	--: is(text, String)
	--: returns()
	if cp < 160 then return end
	local cells, can_join = widths.get_cell_width(cp)
	if (can_join or cells == 0) and self:join(cp, text, cells) or cells == 0 then return end
	self:put(text, cells)
	self.single_set = nil
end

-- Whether it belongs to the character before the cursor, and is there now.
function Screen:join(cp, text, cells)
	--: is(cp, Number)
	--: is(text, String)
	--: is(cells, Number)
	--: returns(Boolean)
	local column, row = self.is_past and self.x or self.x - 1, self:row(self.y)
	if column > 1 and row.text[column] == "" then column = column - 1 end
	local before = row.text[column]
	if not before or before == " " and cells > 0 then return false end
	local points = utf8.decode_lossy(before)
	local count = #points
	if count >= MOST_POINTS then return cells == 0 end
	if self.dec[2027] then
		points[count + 1] = cp
		if segment.find_grapheme_cluster_boundaries(points)[count] then return cells == 0 end
	elseif cells > 0 then
		return false
	end
	local was = row.text[column + 1] == "" and 2 or 1
	row.text[column] = before .. text
	row.used, row.version = max(row.used, column + was - 1), row.version + 1
	-- An emoji that would be shown as text otherwise takes two cells as an emoji.
	if cp == 0xFE0F and was == 1 and self.dec[2027] and not self.is_past and self.x == column + 1 and self.x <= self.right and (points[1] or 0) > 0xA8 then
		rows_of.clear_split_characters(row, self.x, self.x)
		row.text[self.x], row.styles[self.x] = "", row.styles[column] or looks.plain()
		row.used = max(row.used, self.x)
		if self.x == self.right then self.is_past = true else self.x = self.x + 1 end
	end
	return true
end

-- Moving ----------------------------------------------------------------------------------------------------------------------------------------------------

function Screen:go(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.x, self.y, self.is_past = max(1, min(self.columns, x)), max(1, min(self.count, y)), false
end

-- To a place as a program says it, which counts from the margins in origin mode.
function Screen:go_said(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	if self.dec[6] then
		self:go(min(self.right, self.left + x - 1), min(self.bottom, self.top + y - 1))
	else
		self:go(x, y)
	end
end

function Screen:up(n)
	--: is(n, Number)
	--: returns()
	self:go(self.x, max(self.y >= self.top and self.top or 1, self.y - n))
end
function Screen:down(n)
	--: is(n, Number)
	--: returns()
	self:go(self.x, min(self.y <= self.bottom and self.bottom or self.count, self.y + n))
end
function Screen:forward(n)
	--: is(n, Number)
	--: returns()
	self:go(min(self.x <= self.right and self.right or self.columns, self.x + n), self.y)
end
function Screen:back(n)
	--: is(n, Number)
	--: returns()
	local wraps = self.dec[7] and (self.dec[45] or self.dec[1045])
	if not wraps then return self:go(max(self.x >= self.left and self.left or 1, self.x - n), self.y) end
	local x, y = self.x, self.y
	-- The place behind the last column is one of its own then.
	if self.is_past then n = n - 1 end
	n = min(n, self.columns * self.count)
	while n > 0 do
		local first = x >= self.left and self.left or 1
		local step = min(n, x - first)
		x, n = x - step, n - step
		if n > 0 then
			if not self.dec[1045] then
				-- Only back to where the text came from.
				local above = y > 1 and y ~= self.top and self:row(y - 1) or nil
				if not above or not above.goes_on then break end
			end
			x, n = self.right, n - 1
			y = y == self.top and self.bottom or y > 1 and y - 1 or self.count
		end
	end
	self:go(x, y)
end

function Screen:tab(n)
	--: is(n, Number)
	--: returns()
	-- As in xterm, the place behind the last column stays, except with a mode for curses.
	if self.is_past and not self.dec[41] then return end
	if self.is_past and self.dec[7] then self:wrap() end
	local limit, x = self.x <= self.right and self.right or self.columns, self.x
	for _ = 1, min(n, self.columns) do
		repeat x = x + 1 until x >= limit or self.tabs[x]
	end
	self:go(min(x, limit), self.y)
end
function Screen:tab_back(n)
	--: is(n, Number)
	--: returns()
	local first, x = self.dec[6] and self.left or 1, self.x
	for _ = 1, min(n, self.columns) do
		repeat x = x - 1 until x <= first or self.tabs[x]
	end
	self:go(max(x, first), self.y)
end

function Screen:line_feed()
	self:index()
	self.is_past = false
	if self.ansi[20] then self:go(self.x >= self.left and self.left or 1, self.y) end
end

function Screen:control(b)
	--: is(b, Number)
	--: returns()
	self.repeated = nil
	if b == 7 then self:tell({ discriminator = "rang" })
	elseif b == 8 then self:back(1)
	elseif b == 9 then self:tab(1)
	elseif b == 10 or b == 11 or b == 12 then self:line_feed()
	elseif b == 13 then self:go((self.x >= self.left or self.dec[6]) and self.left or 1, self.y)
	elseif b == 14 then self.left_set = 2
	elseif b == 15 then self.left_set = 1 end
	self:touch()
end

-- Erasing ---------------------------------------------------------------------------------------------------------------------------------------------------

-- is_selective: what was written as staying stays (DECSED and the like).
function Screen:erase(y, from, to, is_selective)
	--: is(y, Number)
	--: is(from, Number)
	--: is(to, Number)
	--: is(is_selective, Boolean)
	--: returns()
	local row, style = self:row(y), self.pen:erased()
	if is_selective then
		for column = from, to do
			local own = row.styles[column]
			if own and not own.may_stay then rows_of.erase(row, column, column, style) end
		end
	else
		rows_of.erase(row, from, to, style)
		if to == self.columns then row.goes_on = false end
	end
	if #row.pictures > 0 and from == 1 and to == self.columns then row.pictures = {} end
end

function Screen:erase_display(kind, is_selective)
	--: is(kind, Number)
	--: is(is_selective, Boolean)
	--: returns()
	self:touch()
	self.is_past = false
	if kind == 3 then
		self.history:clear()
		return
	end
	if kind == 2 and self.shown == self.main and not is_selective then self:keep_all() end
	if kind == 0 then self:erase(self.y, self.x, self.columns, is_selective) end
	if kind == 1 then self:erase(self.y, 1, self.x, is_selective) end
	for y = kind == 0 and self.y + 1 or 1, kind == 1 and self.y - 1 or kind <= 2 and self.count or 0 do self:erase(y, 1, self.columns, is_selective) end
end

-- What a program clears was still shown to somebody.
function Screen:keep_all()
	local list, last = self.main.rows, 0
	for y, row in ipairs(list) do if row.used > 0 then last = y end end
	for y = 1, last do
		local row = list[y]
		if row then self:keep(row) end
	end
	if last > 0 then self.history.is_open = false end
end

function Screen:erase_line(kind, is_selective)
	--: is(kind, Number)
	--: is(is_selective, Boolean)
	--: returns()
	self:touch()
	self.is_past = false
	if kind > 2 then return end
	self:erase(self.y, kind == 0 and self.x or 1, kind == 1 and self.x or self.columns, is_selective)
end

-- Whether the cursor is between all margins, where what is there can be moved.
function Screen:is_inside()
	return self.x >= self.left and self.x <= self.right and self.y >= self.top and self.y <= self.bottom
end

function Screen:insert_cells(row, x, n)
	--: is(row, Row)
	--: is(x, Number)
	--: is(n, Number)
	--: returns()
	n = min(n, self.right - x + 1)
	self:copy_cells(row, row, x, self.right - n, x + n)
	rows_of.erase(row, x, x + n - 1, self.pen:erased())
end
function Screen:delete_cells(row, x, n)
	--: is(row, Row)
	--: is(x, Number)
	--: is(n, Number)
	--: returns()
	n = min(n, self.right - x + 1)
	local used = row.used
	self:copy_cells(row, row, x + n, self.right, x)
	rows_of.erase(row, self.right - n + 1, self.right, self.pen:erased())
	if used <= self.right and used >= x then row.used = max(x - 1, used - n) end
end

-- A rectangle as programs say it: top, left, bottom, right, from the numbers at `at` on. Nil if there's nothing in it.
function Screen:rectangle(all, at)
	--: is(all, looks.Numbers)
	--: is(at, Number)
	local function number(i, usual)
		--: is(i, Number)
		--: is(usual, Number)
		--: returns(Number)
		local own = all[at + i]
		local n = own and own[1] or -1
		return n > 0 and n or usual
	end
	local dx, dy, columns, count = 0, 0, self.columns, self.count
	if self.dec[6] then dx, dy, columns, count = self.left - 1, self.top - 1, self.right - self.left + 1, self.bottom - self.top + 1 end
	local top, left, bottom, right = number(0, 1), number(1, 1), number(2, count), number(3, columns)
	if top > bottom or left > right then return nil end
	if self.dec[6] then top, left = min(top, count), min(left, columns) end
	bottom, right = min(bottom, count), min(right, columns)
	if top > bottom or left > right then return nil end
	return { top = top + dy, left = left + dx, bottom = bottom + dy, right = right + dx }
end

function Screen:alter(all, turns)
	--: is(all, looks.Numbers)
	--: is(turns, Boolean)
	--: returns()
	local area = self:rectangle(all, 1)
	if not area then return end
	local given = {}
	--: is(given, looks.Numbers)
	for i = 5, #all do given[#given + 1] = all[i] end
	if #given == 0 then given[1] = { 0 } end
	for y = area.top, area.bottom do
		local row = self:row(y)
		local from, to = area.left, area.right
		-- As a stream, it goes on from one row to the next.
		if not self.is_rectangle then
			from = y == area.top and area.left or 1
			to = y == area.bottom and area.right or self.columns
		end
		for column = from, to do
			local own = row.styles[column]
			if own then row.styles[column] = looks.altered(own, given, turns) end
		end
		row.is_filled, row.version = true, row.version + 1
	end
	self:touch()
end

-- Sequences -------------------------------------------------------------------------------------------------------------------------------------------------

function Screen:save()
	local sets = {}
	--: is(sets, List(String))
	for i, one in ipairs(self.sets) do sets[i] = one end
	local saved = { x = self.x, y = self.y, pen = self.pen:copy(), is_origin = self.dec[6] == true, sets = sets, left_set = self.left_set, is_past = self.is_past }
	--: is(saved, Saved)
	self.shown.saved = saved
end

function Screen:restore()
	local saved = self.shown.saved
	if not saved then
		self.dec[6] = false
		self.pen, self.sets, self.left_set = looks.pen(), { "B", "B", "B", "B" }, 1
		return self:go(1, 1)
	end
	self.pen, self.left_set = saved.pen:copy(), saved.left_set
	for i, one in ipairs(saved.sets) do self.sets[i] = one end
	self.dec[6] = saved.is_origin
	self:go(saved.x, saved.y)
	if saved.is_past and self.x == saved.x then self.is_past = true end
end

function Screen:soft_reset()
	self.dec[25], self.dec[6], self.dec[7], self.dec[1], self.dec[69], self.dec[45], self.dec[1045], self.dec[66], self.ansi[4] = true, false, true, false, false, false, false, false, false
	self.top, self.bottom, self.left, self.right = 1, self.count, 1, self.columns
	self.pen, self.sets, self.left_set, self.single_set, self.has_keypad = looks.pen(), { "B", "B", "B", "B" }, 1, nil, false
	self.shown.saved, self.stays_by_iso, self.is_past, self.is_rectangle = nil, false, false, false
end

function Screen:reset()
	self:show_other(false)
	self.other = nil
	self:keep_all()
	self.main.rows = side(self.columns, self.count, looks.plain()).rows
	self.main.keyboard = { 0 }
	self.dec, self.ansi, self.other_keys = modes(DEC_MODES), modes(ANSI_MODES), 0
	self:soft_reset()
	self.shape, self.blinks, self.shape_number, self.changed_colors, self.title, self.titles = "block", true, 1, {}, "", {}
	self.tabs = {}
	for column = 9, 1000, 8 do self.tabs[column] = true end
	self:go(1, 1)
	self:touch()
end

function Screen:show_other(is_other)
	--: is(is_other, Boolean)
	--: returns()
	if is_other == self:is_alternate() then return end
	self.other = self.other or side(self.columns, self.count, looks.plain())
	local other = self.other
	if other then self.shown = is_other and other or self.main end
	self.is_past = false
	for _, row in ipairs(self.shown.rows) do row.version = row.version + 1 end
	self:touch()
end

function Screen:clear_other()
	local other = self.other
	if other then other.rows = side(self.columns, self.count, self.pen:erased()).rows end
	self:touch()
end

function Screen:set_mode(number, is_on)
	--: is(number, Number)
	--: is(is_on, Boolean)
	--: returns()
	if self.dec[number] == nil then return end
	if number == 1048 then
		if is_on then self:save() else self:restore() end
		return
	end
	if number == 69 and self.level < 64 then return end
	self.dec[number] = is_on
	if POINTERS[number] and is_on then
		for other in pairs(POINTERS) do if other ~= number then self.dec[other] = false end end
	elseif number == 6 then self:go_said(1, 1)
	elseif number == 66 then self.has_keypad = is_on
	elseif number == 69 and not is_on then self.left, self.right = 1, self.columns
	elseif number == 12 then self.blinks = is_on
	elseif number == 47 then self:show_other(is_on)
	elseif number == 1047 then
		if not is_on and self:is_alternate() then self:clear_other() end
		self:show_other(is_on)
	elseif number == 1049 then
		if is_on then
			if not self:is_alternate() then self:save() end
			self:show_other(true)
			self:clear_other()
		else
			self:show_other(false)
			self:restore()
		end
	elseif number == 2048 and is_on then self:tell_size() end
	self:touch()
end

function Screen:tell_size()
	self:answer(("\27[48;%d;%d;%d;%dt"):format(self.count, self.columns, self.count * self.cell_height, self.columns * self.cell_width))
end

function Screen:set_ansi(all, is_on)
	--: is(all, looks.Numbers)
	--: is(is_on, Boolean)
	--: returns()
	for _, own in ipairs(all) do
		local number = own[1] or 0
		if self.ansi[number] ~= nil then self.ansi[number] = is_on end
	end
end

-- Where the cursor is, as programs are told it.
function Screen:place()
	if self.dec[6] then return self.x - self.left + 1, self.y - self.top + 1 end
	return self.x, self.y
end

function Screen:tell_state(what, number)
	--: is(what, Number)
	--: is(number, Number)
	--: returns()
	if what == 6 then
		local x, y = self:place()
		self:answer(("\27[?%d;%d;1R"):format(y, x))
	elseif what == 15 then self:answer("\27[?13n")
	elseif what == 25 then self:answer("\27[?21n")
	elseif what == 26 then self:answer("\27[?27;1;0;0n")
	elseif what == 53 or what == 55 then self:answer("\27[?50n")
	elseif what == 56 then self:answer("\27[?57;0n")
	elseif what == 62 then self:answer("\27[0*{")
	elseif what == 63 then self:answer(("\27P%d!~0000\27\\"):format(number))
	elseif what == 75 then self:answer("\27[?70n")
	elseif what == 85 then self:answer("\27[?83n")
	elseif what == 996 then self:answer(("\27[?997;%dn"):format(self.own_colors.is_dark and 1 or 2)) end
end

function Screen:escape(final)
	--: is(final, String)
	--: returns()
	local between, last = final:sub(1, -2), final:sub(-1)
	self.repeated = nil
	self:touch()
	if between == "" then
		if last == "7" then self:save()
		elseif last == "8" then self:restore()
		elseif last == "D" then
			self:index()
			self.is_past = false
		elseif last == "E" then
			self:index()
			self:go(self.x >= self.left and self.left or 1, self.y)
		elseif last == "H" then self.tabs[self.x] = true
		elseif last == "M" then
			if self.y == self.top then
				if self.x >= self.left and self.x <= self.right then self:scroll_down(self.top, self.bottom, 1) end
				self.is_past = false
			else
				self:go(self.x, self.y - 1)
			end
		elseif last == "N" then self.single_set = 3
		elseif last == "O" then self.single_set = 4
		elseif last == "V" then
			self.pen:set_may_stay(true)
			self.stays_by_iso = true
		elseif last == "W" then self.pen:set_may_stay(false)
		elseif last == "Z" then self:answer("\27[?64;6;21;22;28c")
		elseif last == "c" then self:reset()
		elseif last == "=" then self.has_keypad = true
		elseif last == ">" then self.has_keypad = false
		elseif last == "n" then self.left_set = 3
		elseif last == "o" then self.left_set = 4
		elseif last == "6" then
			if self.x == self.left and self.y >= self.top and self.y <= self.bottom then
				for y = self.top, self.bottom do self:insert_cells(self:row(y), self.left, 1) end
			else
				self:go(max(1, self.x - 1), self.y)
			end
		elseif last == "9" then
			if self.x == self.right and self.y >= self.top and self.y <= self.bottom then
				for y = self.top, self.bottom do self:delete_cells(self:row(y), self.left, 1) end
			else
				self:go(self.x + 1, self.y)
			end
		end
	elseif between == "#" and last == "8" then
		self.top, self.bottom, self.left, self.right = 1, self.count, 1, self.columns
		for y = 1, self.count do
			local row = self:row(y)
			for column = 1, self.columns do row.text[column], row.styles[column] = "E", looks.plain() end
			row.used, row.version, row.goes_on = self.columns, row.version + 1, false
		end
		self:go(1, 1)
	else
		local set = ({ ["("] = 1, [")"] = 2, ["*"] = 3, ["+"] = 4 })[between]
		if set then self.sets[set] = last end
	end
end

-- Strings ---------------------------------------------------------------------------------------------------------------------------------------------------

-- "#rgb", "#rrggbb" and "rgb:r/g/b" with 1 to 4 digits each, as 0xRRGGBB, or nil.
local function color_of(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local r, g, b = text:match("^rgb:(%x%x?%x?%x?)/(%x%x?%x?%x?)/(%x%x?%x?%x?)$")
	if r and g and b then
		local out = 0
		for _, one in ipairs({ r, g, b }) do out = out * 256 + floor((tonumber(one, 16) or 0) * 255 / (16 ^ #one - 1) + 0.5) end
		return out
	end
	local digits = text:match("^#(%x+)$")
	if not digits or #digits % 3 ~= 0 or #digits > 12 then return nil end
	local size, out = #digits / 3, 0
	-- Fewer digits are the upper ones here (XParseColor).
	for i = 0, 2 do out = out * 256 + floor((tonumber(digits:sub(i * size + 1, i * size + size), 16) or 0) * 256 / 16 ^ size) end
	return out
end

local function written(color)
	--: is(color, Number)
	--: returns(String)
	local r, g, b = floor(color / 65536), floor(color / 256) % 256, color % 256
	return ("rgb:%04x/%04x/%04x"):format(r * 257, g * 257, b * 257)
end

-- The usual 256 colors of xterm.
function M.usual_color(number)
	--: is(number, Number)
	--: returns(Number)
	if number < 16 then
		local value = ({ [0] = 0x000000, 0xCD0000, 0x00CD00, 0xCDCD00, 0x0000EE, 0xCD00CD, 0x00CDCD, 0xE5E5E5, 0x7F7F7F, 0xFF0000, 0x00FF00, 0xFFFF00, 0x5C5CFF, 0xFF00FF, 0x00FFFF, 0xFFFFFF })[number]
		return value or 0
	end
	if number >= 232 then return (8 + (number - 232) * 10) * 65793 end
	local n, out = number - 16, 0
	for _, step in ipairs({ floor(n / 36), floor(n / 6) % 6, n % 6 }) do out = out * 256 + (step > 0 and 55 + step * 40 or 0) end
	return out
end

-- Which of its own colors a program sees changed: 0 to 255, 256 the text, 257 behind it, 258 the cursor.
function Screen:color(which)
	--: is(which, Number)
	--: returns(Number)
	local own = self.own_colors
	return self.changed_colors[which] or which == 256 and own.text or which == 257 and own.back or which == 258 and own.cursor or own.palette[which] or M.usual_color(which)
end

function Screen:colors(given)
	--: is(given, Colors)
	--: returns()
	local was = self.own_colors.is_dark
	self.own_colors = given
	if self.dec[2031] and was ~= given.is_dark then self:tell_state(996, 0) end
	self:touch()
end

function Screen:system(content)
	--: is(content, String)
	--: returns()
	local number, rest = content:match("^(%d+);?(.*)$")
	number, rest = number or "", rest or ""
	self:touch()
	if number == "0" or number == "2" then
		self.title = M.harmless(rest, LONGEST_TITLE)
	elseif number == "4" then
		for index, spec in rest:gmatch("(%d+);([^;]*)") do
			local which, color = tonumber(index) or 999, color_of(spec)
			if which <= 255 then
				if spec == "?" then self:answer(("\27]4;%d;%s\27\\"):format(which, written(self:color(which))))
				elseif color then self.changed_colors[which] = color end
			end
		end
	elseif number == "10" or number == "11" or number == "12" then
		local which = tonumber(number) or 10
		for spec in (rest .. ";"):gmatch("([^;]*);") do
			local color = color_of(spec)
			if which <= 12 then
				if spec == "?" then self:answer(("\27]%d;%s\27\\"):format(which, written(self:color(which + 246))))
				elseif color then self.changed_colors[which + 246] = color end
			end
			which = which + 1
		end
	elseif number == "104" then
		if rest == "" then for which = 0, 255 do self.changed_colors[which] = nil end end
		for index in rest:gmatch("%d+") do if (tonumber(index) or 999) <= 255 then self.changed_colors[tonumber(index) or 0] = nil end end
	elseif number == "110" or number == "111" or number == "112" then
		self.changed_colors[(tonumber(number) or 110) + 146] = nil
	elseif number == "7" then
		-- file://computer/path. Which computer it means is up to whoever wants to know.
		local path = rest:match("^file://[^/]*(/.*)$")
		if path then self.directory = M.harmless(path:gsub("%%(%x%x)", function(digits) return char(tonumber(digits, 16) or 32) end), 4096) end
	elseif number == "8" then
		local to = rest:match("^[^;]*;(.*)$") or ""
		local is_known = to:find("^[Hh][Tt][Tt][Pp][Ss]?://[%w%[]") or to:find("^[Mm][Aa][Ii][Ll][Tt][Oo]:")
		self.pen:set_link(is_known and #to <= 2083 and not to:find("[^\33-\126]") and to or nil)
	elseif number == "9" then
		local state, percent = rest:match("^4;(%d);?(%d*)$")
		if state then
			local names = { ["0"] = "none", ["1"] = "going", ["2"] = "failed", ["3"] = "unknown", ["4"] = "paused" }
			--: is(names, Map(String, OneOf("none", "going", "failed", "unknown", "paused")))
			self:tell({ discriminator = "progress", state = names[state] or "none", percent = max(0, min(100, tonumber(percent or "") or 0)) })
		elseif not rest:find("^%d+;") then
			self:tell({ discriminator = "notifies", title = "", text = M.harmless(rest, 1000) })
		end
	elseif number == "777" then
		local title, text = rest:match("^notify;([^;]*);(.*)$")
		if title and text then self:tell({ discriminator = "notifies", title = M.harmless(title, 200), text = M.harmless(text, 1000) }) end
	elseif number == "52" then
		local where, data = rest:match("^([^;]*);(.*)$")
		-- Who asks what is in the clipboard gets no answer at all.
		if where and data and data ~= "?" then
			self:tell({ discriminator = "wants to copy", text = hash.bytes_from_base64(data), is_selection = where:find("^[ps]") ~= nil })
		end
	elseif number == "133" then
		self:mark(rest)
	end
end

local MARKS = { A = "prompt", B = "typed", C = "output", D = "ended" }
--: is(MARKS, Map(String, OneOf("prompt", "typed", "output", "ended")))

-- What a shell says of where its prompt is and where a command begins and ends (FinalTerm's marks, OSC 133).
function Screen:mark(rest)
	--: is(rest, String)
	--: returns()
	local is = MARKS[rest:sub(1, 1)]
	if not is or self:is_alternate() then return end
	local row, code = self:row(self.y), tonumber(rest:match("^D;(%d+)"))
	if #row.marks < 16 then row.marks[#row.marks + 1] = { discriminator = is, column = self.is_past and self.x + 1 or self.x, exit_code = code } end
	row.version = row.version + 1
	if is == "typed" then self:tell({ discriminator = "waits for a command" }) elseif is == "output" or is == "prompt" then self:tell({ discriminator = "command begins" }) end
	if is == "ended" then self:tell({ discriminator = "command ended", exit_code = code }) end
end

function Screen:device(content)
	--: is(content, String)
	--: returns()
	local asked = content:match("^%$q(.*)$")
	if asked then
		local out = nil --: is(out, Optional(String))
		if asked == "m" then out = self.pen:describe() .. "m"
		elseif asked == "r" then out = ("%d;%dr"):format(self.top, self.bottom)
		elseif asked == "s" then out = ("%d;%ds"):format(self.left, self.right)
		elseif asked == " q" then out = ("%d q"):format(self.shape_number)
		elseif asked == '"q' then out = (self.pen.may_stay and 1 or 0) .. '"q'
		elseif asked == '"p' then out = ('%d;1"p'):format(self.level)
		elseif asked == "*x" then out = (self.is_rectangle and 2 or 0) .. "*x"
		-- There's no status line.
		elseif asked == "$}" or asked == "$~" then out = "0" .. asked
		elseif asked == "t" then out = ("%dt"):format(max(24, self.count))
		elseif asked == "$|" then out = ("%d$|"):format(self.columns)
		elseif asked == "*|" then out = ("%d*|"):format(self.count) end
		return self:answer(out and "\27P1$r" .. out .. "\27\\" or "\27P0$r\27\\")
	end
	local names = content:match("^%+q([%x;]+)$")
	if names and #names <= 1000 then
		local known = { TN = "xterm-256color", name = "xterm-256color", Co = "256", colors = "256", RGB = "8" }
		--: is(known, Map(String, String))
		for name in names:gmatch("%x+") do
			local value = known[(name:gsub("%x%x", function(digits) return char(tonumber(digits, 16) or 32) end))]
			self:answer(value and ("\27P1+r%s=%s\27\\"):format(name, (value:gsub(".", function(c) return ("%02X"):format(byte(c) or 0) end))) or "\27P0+r" .. name .. "\27\\")
		end
	end
end

function Screen:picture(content)
	--: is(content, String)
	--: returns()
	local done = self.pictures:read(content)
	local text, place, removal = done.answer, done.place, done.removal
	if text then self:answer(text) end
	local list = self.shown.rows
	if place then
		-- Without anybody who looks, a cell is as large as most are.
		local width, height = self.cell_width > 0 and self.cell_width or 8, self.cell_height > 0 and self.cell_height or 16
		local columns, count, part = pictures.cells(place, width, height)
		local row = self:row(self.y)
		if place.name ~= 0 then
			for _, own in ipairs(list) do self:remove_pictures(own, function(one) return one.picture == place.picture.number and one.name == place.name end) end
		end
		if #row.pictures < 256 then
			row.pictures[#row.pictures + 1] = { picture = place.picture.number, column = self.x, columns = min(columns, 1000), rows = min(count, 1000), part = part, shift_x = min(place.shift_x, width),
				shift_y = min(place.shift_y, height), order = place.order, name = place.name }
		end
		row.version = row.version + 1
		if place.moves then
			local x = self.x
			for _ = 1, min(count, self.count * 4) - 1 do self:index() end
			self:go(min(self.columns, x + columns), self.y)
		end
		self:let_go()
	elseif removal then
		for y, own in ipairs(list) do
			self:remove_pictures(own, function(one)
				if removal.which == "all" then return true end
				if removal.which == "picture" then return one.picture == removal.number and (removal.name == 0 or removal.name == one.name) end
				return self.y >= y and self.y < y + one.rows and self.x >= one.column and self.x < one.column + one.columns
			end)
		end
		if removal.forgets and removal.which == "picture" and removal.name == 0 then self.pictures:forget(removal.number) end
	end
	self:touch()
end

function Screen:remove_pictures(row, is_meant)
	--: is(row, Row)
	--: is(is_meant, Function({ rows_of.Placed }, { Boolean }))
	--: returns()
	if #row.pictures == 0 then return end
	local left = {}
	--: is(left, List(rows_of.Placed))
	for _, one in ipairs(row.pictures) do if not is_meant(one) then left[#left + 1] = one end end
	row.pictures, row.version = left, row.version + 1
end

function Screen:let_go()
	local used = {}
	--: is(used, Map(Number, Boolean))
	for _, own in ipairs({ self.main, self.other or self.main }) do
		for _, row in ipairs(own.rows) do for _, one in ipairs(row.pictures) do used[one.picture] = true end end
	end
	self.pictures:let_go(function(number) return used[number] == true end)
end

-- Size ------------------------------------------------------------------------------------------------------------------------------------------------------

-- The main screen for another width: what was one line is broken anew. x, y: of its cursor -> where that is then.
function Screen:lay_again(columns, count, x, y)
	--: is(columns, Number)
	--: is(count, Number)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	local old, plain, history = self.main.rows, looks.plain(), self.history
	local last = y
	for i, row in ipairs(old) do if row.used > 0 or #row.pictures > 0 then last = max(last, i) end end
	local was_full = last == #old
	local new, new_x, new_y = {}, 1, 1
	--: is(new, List(Row))
	if columns == self.columns then
		for i = 1, last do
			local row = old[i]
			if row then new[i] = row end
		end
		new_x, new_y = x, y
	else
		local open = history:has_open() and history:take_back() or nil
		local at = 1
		while at <= last do
			local list, before = {}, 0
			--: is(list, List(Row))
			local column = nil --: is(column, Optional(Number))
			repeat
				local row = old[at]
				if not row then break end
				list[#list + 1] = row
				if at == y then column = before + x end
				before = before + max(row.used, 1)
				at = at + 1
			until not row.goes_on or at > last
			local line = rows_of.line_of(list, 0)
			if open then
				if column then column = column + open.columns end
				line, open = rows_of.join({ open, line }), nil
			end
			local laid, place = rows_of.rows_of(line, columns, plain)
			if column then
				local index, inside = place(column)
				new_x, new_y = inside, #new + index
				-- Behind the end of what was written.
				if new_x > columns then
					new_x, new_y = (new_x - 1) % columns + 1, new_y + floor((new_x - 1) / columns)
					while #laid < new_y - #new do laid[#laid + 1] = rows_of.blank(columns, plain) end
				end
			end
			for _, row in ipairs(laid) do new[#new + 1] = row end
		end
	end
	while #new > count do
		-- What is below the cursor and empty is no loss.
		local row = new[#new]
		if #new > new_y and row and row.used == 0 then
			table.remove(new)
		else
			local first = table.remove(new, 1)
			if first then self:keep(first) end
			new_y = new_y - 1
		end
	end
	while was_full and #new < count and history.last >= history.first do
		local was_open = history:has_open()
		local line = history:take_back()
		if not line then break end
		local laid = rows_of.rows_of(line, columns, plain)
		local lowest = laid[#laid]
		if lowest then lowest.goes_on = was_open end
		while #laid > 0 and #new < count do
			local row = table.remove(laid)
			if row then
				table.insert(new, 1, row)
				new_y = new_y + 1
			end
		end
		if #laid > 0 then
			local rest = rows_of.line_of(laid, 0)
			history:add(rest, true)
			break
		end
	end
	while #new < count do new[#new + 1] = rows_of.blank(columns, plain) end
	self.main.rows = new
	return max(1, min(columns, new_x)), max(1, min(count, new_y))
end

function Screen:resize(columns, count, cell_width, cell_height)
	--: is(columns, Number)
	--: is(count, Number)
	--: is(cell_width, Number)
	--: is(cell_height, Number)
	--: returns()
	columns, count = max(2, min(1000, floor(columns))), max(1, min(1000, floor(count)))
	self.cell_width, self.cell_height = floor(cell_width), floor(cell_height)
	if columns ~= self.columns or count ~= self.count then
		local saved, is_other = self.main.saved, self:is_alternate()
		local x, y = self.x, self.y
		if is_other then x, y = saved and saved.x or 1, saved and saved.y or 1 end
		x, y = self:lay_again(columns, count, x, y)
		if is_other then
			if saved then saved.x, saved.y = x, y end
		end
		local other = self.other
		if other then
			for _, row in ipairs(other.rows) do rows_of.fit(row, columns) end
			while #other.rows > count do table.remove(other.rows, is_other and self.y > count and 1 or #other.rows) end
			while #other.rows < count do other.rows[#other.rows + 1] = rows_of.blank(columns, looks.plain()) end
		end
		if is_other then x, y = self.x, self.y end
		self.columns, self.count = columns, count
		self.top, self.bottom, self.left, self.right = 1, count, 1, columns
		self:go(x, y)
	end
	if self.dec[2048] then self:tell_size() end
	self:touch()
end

-- What each sequence does --------------------------------------------------------------------------------------------------------------------------------------

-- Those of Kitty's keyboard protocol that terminals.key_encoding does something with. A program that asks is told the others are off.
local function known_flags(flags)
	--: is(flags, Number)
	--: returns(Number)
	return flags % 2 + floor(flags / 8) % 4 * 8
end

local SHAPES = { "block", "block", "underline", "underline", "bar", "bar" }
--: is(SHAPES, List(CursorShape))

--: Act = Function({ Screen, Function({ Number, Number }, { Number }), looks.Numbers, String, Optional(String) }, {})
local ACTS = {
	["@"] = function(s, n)
		if s.x >= s.left and s.x <= s.right then s:insert_cells(s:row(s.y), s.x, n(1, 1)) end
		s.is_past = false
	end,
	A = function(s, n) s:up(n(1, 1)) end,
	B = function(s, n) s:down(n(1, 1)) end,
	C = function(s, n) s:forward(n(1, 1)) end,
	D = function(s, n) s:back(n(1, 1)) end,
	E = function(s, n)
		s:down(n(1, 1))
		s:go(s.x >= s.left and s.left or 1, s.y)
	end,
	F = function(s, n)
		s:up(n(1, 1))
		s:go(s.x >= s.left and s.left or 1, s.y)
	end,
	G = function(s, n) s:go_said(n(1, 1), s.dec[6] and s.y - s.top + 1 or s.y) end,
	H = function(s, n) s:go_said(n(2, 1), n(1, 1)) end,
	I = function(s, n) s:tab(n(1, 1)) end,
	J = function(s, n) s:erase_display(n(1, 0), s.stays_by_iso) end,
	["?J"] = function(s, n) s:erase_display(n(1, 0), true) end,
	K = function(s, n) s:erase_line(n(1, 0), s.stays_by_iso) end,
	["?K"] = function(s, n) s:erase_line(n(1, 0), true) end,
	L = function(s, n)
		if not s:is_inside() then return end
		s:scroll_down(s.y, s.bottom, n(1, 1))
		s:go(s.left, s.y)
	end,
	M = function(s, n)
		if not s:is_inside() then return end
		local kept = s.shown == s.main and s.y == 1 and s.left == 1 and s.right == s.columns
		-- What is deleted hasn't scrolled away.
		if kept then
			local list, style = s.shown.rows, s.pen:erased()
			for _ = 1, min(n(1, 1), s.bottom) do
				table.remove(list, 1)
				table.insert(list, s.bottom, rows_of.blank(s.columns, style))
			end
		else
			s:scroll_up(s.y, s.bottom, n(1, 1))
		end
		s:go(s.left, s.y)
	end,
	P = function(s, n)
		if s.x >= s.left and s.x <= s.right then s:delete_cells(s:row(s.y), s.x, n(1, 1)) end
		s.is_past = false
	end,
	S = function(s, n) s:scroll_up(s.top, s.bottom, n(1, 1)) end,
	T = function(s, n, all) if #all < 2 then s:scroll_down(s.top, s.bottom, n(1, 1)) end end,
	["^"] = function(s, n) s:scroll_down(s.top, s.bottom, n(1, 1)) end,
	X = function(s, n)
		s:erase(s.y, s.x, min(s.columns, s.x + n(1, 1) - 1), s.stays_by_iso)
		s.is_past = false
	end,
	Z = function(s, n) s:tab_back(n(1, 1)) end,
	a = function(s, n) s:go(s.x + n(1, 1), s.y) end,
	b = function(s, n, _, _, text)
		if not text then return end
		local cells = widths.get_cell_width(utf8.decode_lossy(text)[1] or 32)
		for _ = 1, min(n(1, 1), s.columns * s.count) do s:put(text, max(1, cells)) end
		s.repeated = nil
	end,
	c = function(s, n) if n(1, 0) == 0 then s:answer("\27[?64;6;21;22;28c") end end,
	[">c"] = function(s, n) if n(1, 0) == 0 then s:answer("\27[>41;400;0c") end end,
	["=c"] = function(s, n) if n(1, 0) == 0 then s:answer("\27P!|00000000\27\\") end end,
	d = function(s, n) s:go_said(s.dec[6] and s.x - s.left + 1 or s.x, n(1, 1)) end,
	e = function(s, n) s:go(s.x, min(s.count, s.y + n(1, 1))) end,
	g = function(s, n)
		if n(1, 0) == 0 then s.tabs[s.x] = nil elseif n(1, 0) == 3 then s.tabs = {} end
	end,
	h = function(s, _, all) s:set_ansi(all, true) end,
	l = function(s, _, all) s:set_ansi(all, false) end,
	["?h"] = function(s, _, all) for _, own in ipairs(all) do s:set_mode(own[1] or 0, true) end end,
	["?l"] = function(s, _, all) for _, own in ipairs(all) do s:set_mode(own[1] or 0, false) end end,
	["?s"] = function(s, _, all)
		for _, own in ipairs(all) do
			local number = own[1] or 0
			local is_on = s.dec[number]
			if number == 47 or number == 1047 or number == 1049 then is_on = s:is_alternate() end
			if is_on ~= nil then s.kept_modes[number] = is_on end
		end
	end,
	["?r"] = function(s, _, all)
		for _, own in ipairs(all) do
			local is_on = s.kept_modes[own[1] or 0]
			if is_on ~= nil then s:set_mode(own[1] or 0, is_on) end
		end
	end,
	["$p"] = function(s, n)
		if s.level < 63 then return end
		local is_on = s.ansi[n(1, 0)]
		s:answer(("\27[%d;%d$y"):format(n(1, 0), is_on == nil and (n(1, 0) >= 1 and n(1, 0) <= 19 and 4 or 0) or is_on and 1 or 2))
	end,
	["?$p"] = function(s, n)
		if s.level < 63 then return end
		local is_on = s.dec[n(1, 0)]
		if n(1, 0) == 47 or n(1, 0) == 1047 or n(1, 0) == 1049 then is_on = s:is_alternate() end
		s:answer(("\27[?%d;%d$y"):format(n(1, 0), is_on == nil and (NEVER[n(1, 0)] and 4 or 0) or is_on and 1 or 2))
	end,
	m = function(s, _, all, text) s.pen:set_written(text, all) end,
	[">m"] = function(s, n) if n(1, 0) == 4 or n(1, 0) == 0 then s.other_keys = min(2, n(2, 0)) end end,
	[">n"] = function(s, n) if n(1, 0) == 4 then s.other_keys = 0 end end,
	["?m"] = function(s, n) if n(1, 0) == 4 then s:answer(("\27[>4;%dm"):format(s.other_keys)) end end,
	n = function(s, n)
		if n(1, 0) == 5 then s:answer("\27[0n")
		elseif n(1, 0) == 6 then
			local x, y = s:place()
			s:answer(("\27[%d;%dR"):format(y, x))
		end
	end,
	["?n"] = function(s, n) s:tell_state(n(1, 0), n(2, 0)) end,
	["!p"] = function(s)
		s:soft_reset()
	end,
	['"p'] = function(s, n)
		s:soft_reset()
		s.level = max(61, min(64, n(1, 64)))
	end,
	['"q'] = function(s, n)
		s.pen:set_may_stay(n(1, 0) == 1)
		s.stays_by_iso = false
	end,
	[" q"] = function(s, n)
		local number = n(1, 1)
		s.shape, s.blinks, s.shape_number = SHAPES[number] or "block", number % 2 == 1, number <= 6 and number or 1
	end,
	r = function(s, n)
		local top, bottom = n(1, 1), min(s.count, n(2, s.count))
		if top >= bottom then return end
		s.top, s.bottom = top, bottom
		s:go_said(1, 1)
	end,
	s = function(s, n)
		if not s.dec[69] then return s:save() end
		local left, right = n(1, 1), min(s.columns, n(2, s.columns))
		if left >= right then return end
		s.left, s.right = left, right
		s:go_said(1, 1)
	end,
	u = function(s) s:restore() end,
	["?u"] = function(s) s:answer(("\27[?%du"):format(s:input().kitty_flags)) end,
	[">u"] = function(s, n)
		local list = s.shown.keyboard
		if #list >= MOST_KEYBOARDS then table.remove(list, 1) end
		list[#list + 1] = known_flags(n(1, 0))
	end,
	["<u"] = function(s, n)
		local list = s.shown.keyboard
		for _ = 1, min(#list, n(1, 1)) do table.remove(list) end
		if #list == 0 then list[1] = 0 end
	end,
	["=u"] = function(s, n)
		local list, flags, how = s.shown.keyboard, known_flags(n(1, 0)), n(2, 1)
		local now, out = list[#list] or 0, 0
		for bit = 0, 4 do
			local value = 2 ^ bit
			local has, given = floor(now / value) % 2 == 1, floor(flags / value) % 2 == 1
			local is_on = given
			if how == 2 then is_on = has or given elseif how == 3 then is_on = has and not given end
			if is_on then out = out + value end
		end
		list[max(1, #list)] = out
	end,
	t = function(s, n)
		local what = n(1, 0)
		if what == 14 and s.cell_height > 0 then s:answer(("\27[4;%d;%dt"):format(s.count * s.cell_height, s.columns * s.cell_width))
		elseif what == 16 and s.cell_height > 0 then s:answer(("\27[6;%d;%dt"):format(s.cell_height, s.cell_width))
		elseif what == 18 then s:answer(("\27[8;%d;%dt"):format(s.count, s.columns))
		elseif what == 22 and n(2, 0) ~= 1 then
			if #s.titles >= MOST_TITLES then table.remove(s.titles, 1) end
			s.titles[#s.titles + 1] = s.title
		elseif what == 23 and n(2, 0) ~= 1 then
			s.title = table.remove(s.titles) or s.title
		end
	end,
	["`"] = function(s, n) s:go_said(n(1, 1), s.dec[6] and s.y - s.top + 1 or s.y) end,
	["'}"] = function(s, n) if s:is_inside() then for y = s.top, s.bottom do s:insert_cells(s:row(y), s.x, n(1, 1)) end end end,
	["'~"] = function(s, n) if s:is_inside() then for y = s.top, s.bottom do s:delete_cells(s:row(y), s.x, n(1, 1)) end end end,
	[" @"] = function(s, n) if s:is_inside() then for y = s.top, s.bottom do s:delete_cells(s:row(y), s.left, n(1, 1)) end end end,
	[" A"] = function(s, n) if s:is_inside() then for y = s.top, s.bottom do s:insert_cells(s:row(y), s.left, n(1, 1)) end end end,
	["*x"] = function(s, n) s.is_rectangle = n(1, 0) == 2 end,
	["$r"] = function(s, _, all) s:alter(all, false) end,
	["$t"] = function(s, _, all) s:alter(all, true) end,
	["$x"] = function(s, n, all)
		local cp, area = n(1, 32), s:rectangle(all, 2)
		if not area or cp < 32 or cp > 126 and cp < 160 or cp > 255 then return end
		local text, style = utf8.encode_code_point(cp), s.pen:style()
		for y = area.top, area.bottom do
			local row = s:row(y)
			rows_of.clear_split_characters(row, area.left, area.right)
			for column = area.left, area.right do row.text[column], row.styles[column] = text, style end
			row.used, row.version = max(row.used, area.right), row.version + 1
		end
	end,
	["$z"] = function(s, _, all)
		local area = s:rectangle(all, 1)
		if area then for y = area.top, area.bottom do s:erase(y, area.left, area.right, false) end end
	end,
	["${"] = function(s, _, all)
		local area = s:rectangle(all, 1)
		if area then for y = area.top, area.bottom do s:erase(y, area.left, area.right, not s.stays_by_iso) end end
	end,
	["$v"] = function(s, n, all)
		local area = s:rectangle(all, 1)
		if not area then return end
		local dx, dy = s.dec[6] and s.left - 1 or 0, s.dec[6] and s.top - 1 or 0
		local top, left = min(n(6, 1), s.dec[6] and s.bottom - dy or s.count) + dy, min(n(7, 1), s.dec[6] and s.right - dx or s.columns) + dx
		local height, right = area.bottom - area.top, min(area.right, area.left + s.columns - left)
		local from, to, step = 0, height, 1
		-- So that nothing is overwritten before it's copied.
		if top > area.top then from, to, step = height, 0, -1 end
		for i = from, to, step do
			if top + i <= s.count then s:copy_cells(s:row(area.top + i), s:row(top + i), area.left, right, left) end
		end
	end,
	["*y"] = function(s, n, all)
		if not s.options.has_screen_reading then return end
		local area, sum = s:rectangle(all, 3), 0
		if area then
			for y = area.top, area.bottom do
				for column = area.left, area.right do
					for _, cp in ipairs(utf8.decode_lossy(s:row(y).text[column] or " ")) do sum = sum + cp end
				end
			end
		end
		s:answer(("\27P%d!~%04X\27\\"):format(n(1, 0), (65536 - sum % 65536) % 65536))
	end,
	-- XTREPORTSGR: what all cells of a rectangle have in common.
	["#|"] = function(s, _, all)
		local area = s:rectangle(all, 1)
		if not area then return end
		local common, last = nil, nil
		--: is(common, Optional(List(String))); is(last, Optional(Style))
		for y = area.top, area.bottom do
			for column = area.left, area.right do
				local own = s:row(y).styles[column]
				if own and own ~= last then
					last = own
					local has, left = {}, {}
					--: is(has, Map(String, Boolean)); is(left, List(String))
					for one in looks.described(own.look):gmatch("[^;]+") do
						has[one] = true
						if not common then left[#left + 1] = one end
					end
					for _, one in ipairs(common or {}) do if has[one] then left[#left + 1] = one end end
					common = left
				end
			end
		end
		s:answer("\27[" .. table.concat(common or { "0" }, ";") .. "m")
	end,
	[">q"] = function(s, n) if n(1, 0) == 0 then s:answer("\27P>|pdog\27\\") end end,
}
--: is(ACTS, Map(String, Act))
ACTS.f = ACTS.H

-- The numbers of sequences are the same again and again.
--: Known = { all = looks.Numbers, number = Function({ Number, Number }, { Number }) }
local MOST_KNOWN = 2000
local known, known_count = {}, 0
--: is(known, Map(String, Known))

function Screen:sequence(kind, text)
	--: is(kind, String)
	--: is(text, String)
	--: returns()
	local act = ACTS[kind]
	if not act then return end
	local one = known[text]
	if not one then
		local all = looks.numbers(text)
		local new = { all = all, number = function(i, usual)
			local own = all[i]
			local n = own and own[1] or -1
			return n > 0 and n or usual
		end }
		--: is(new, Known)
		if known_count >= MOST_KNOWN then known, known_count = {}, 0 end
		known[text], known_count = new, known_count + 1
		one = new
	end
	self.version = self.version + 1
	-- Only what was written just before can be repeated.
	local repeated = self.repeated
	self.repeated = nil
	act(self, one.number, one.all, text, repeated)
end

return M
