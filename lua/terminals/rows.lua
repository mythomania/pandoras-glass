-- The cells of a terminal by rows, and what becomes of them outside of it: stretches of text with one look, and lines, which are as long as what was
-- written, however wide the terminal was.
--
--   rows.blank(width, style) -> a Row of which nothing is used; style: a looks.Style
--   rows.reuse(row, style): makes a blank one of one that isn't used any more
--   rows.erase(row, from, to, style): columns from 1, both included. rows.fit(row, width): cut, or longer
--   rows.stretches(row) -> what is seen of it. Asked again without a change, it's the same table
--   rows.line_of(list, number) -> the Line that these rows are, each of which goes on in the next
--   rows.rows_of(line, width, style) -> the rows that it takes at this width
--   rows.join(list) -> many Lines as one
--   rows.columns_of(row) -> how many of them are a part of its line. rows.packer(): pack(row, columns) -> a string, or nil: only as a Line; line(packed, number) -> its Line
--   Row: text: what each cell shows: "" for the right half of a wide character, " " for none. used: the last column where something was written; what is
--       blank after it isn't copied. goes_on: it was full, and the next row is still the same line. version: another number after each change
--       is_filled: whether anything may be seen after `used`, such as a color behind it
--   Stretch: text whose characters take cells_per_character each. is_one_character: all of it is a single one of several code points (UAX #29), which are
--       always a stretch of their own. In all others each code point is a character. column: from 1; in a Line it goes on where a row ended
--   Mark: what a shell said of this place: its prompt begins, what is typed begins, what the command writes begins, or the command has ended
--   Placed: a picture whose upper left corner is in this row. shift_x, shift_y: in pixels, within the cell. order: below the text if it's less than 0
local looks = require("terminals.looks")

local M = {}

--: local Style = looks.Style
--: Mark = { is = OneOf("prompt", "typed", "output", "ended"), column = Number, exit_code = Optional(Number) }
--: Part = { x = Number, y = Number, width = Number, height = Number }
--: Placed = { picture = Number, column = Number, columns = Number, rows = Number, part = Part, shift_x = Number, shift_y = Number, order = Number, name = Number }
--: Stretch = { text = String, column = Number, cells_per_character = Number, is_one_character = Boolean, look = looks.Look }
--: Row = { text = List(String), styles = List(Style), used = Number, goes_on = Boolean, version = Number, marks = List(Mark), pictures = List(Placed), seen = Optional(List(Stretch)), seen_version = Number, number = Number, is_filled = Boolean }
--: Line = { number = Number, stretches = List(Stretch), columns = Number, marks = List(Mark), pictures = List(Placed) }

local byte, concat, max, min = string.byte, table.concat, math.max, math.min

local last_number = 0

-- Whether something is seen where nothing is written.
local function shows_blank(style)
	--: is(style, Style)
	return style.look.back_color ~= nil or style.look.is_inverse
end

function M.blank(width, style)
	--: is(width, Number)
	--: is(style, Style)
	local text, styles = {}, {}
	--: is(text, List(String))
	--: is(styles, List(Style))
	for column = 1, width do
		text[column] = " "
		styles[column] = style
	end
	last_number = last_number + 1
	local row = { text = text, styles = styles, used = 0, goes_on = false, version = 0, marks = {}, pictures = {}, seen = nil, seen_version = -1, number = last_number, is_filled = shows_blank(style) }
	--: is(row, Row)
	return row
end

-- Whether this is one code point.
local function is_simple(text)
	--: is(text, String)
	local b = byte(text, 1) or 0
	return #text == (b < 0x80 and 1 or b < 0xE0 and 2 or b < 0xF0 and 3 or 4)
end

-- Before cells from..to are written: what is cut in half at their edges is no character any more.
function M.part(row, from, to)
	--: is(row, Row)
	--: is(from, Number)
	--: is(to, Number)
	local text = row.text
	if from > 1 and text[from] == "" then
		text[from - 1] = " "
	end
	if text[to + 1] == "" then text[to + 1] = " " end
end

function M.erase(row, from, to, style)
	--: is(row, Row)
	--: is(from, Number)
	--: is(to, Number)
	--: is(style, Style)
	if from > to then return end
	M.part(row, from, to)
	local text, styles = row.text, row.styles
	for column = from, to do
		text[column] = " "
		styles[column] = style
	end
	if row.used <= to and row.used >= from then row.used = from - 1 end
	if shows_blank(style) then row.is_filled = true end
	row.version = row.version + 1
end

function M.fit(row, width)
	--: is(row, Row)
	--: is(width, Number)
	local text, styles, has = row.text, row.styles, #row.text
	if width == has then return end
	if width < has then
		if text[width + 1] == "" then text[width] = " " end
		for column = has, width + 1, -1 do
			text[column], styles[column] = nil, nil
		end
		row.used = min(row.used, width)
	else
		local plain = looks.plain()
		for column = has + 1, width do text[column], styles[column] = " ", plain end
	end
	row.version = row.version + 1
end

-- What is in cells 1..last, with columns that begin at `shift` + 1, appended to out.
local function add_stretches(out, row, last, shift)
	--: is(out, List(Stretch))
	--: is(row, Row)
	--: is(last, Number)
	--: is(shift, Number)
	local text, styles = row.text, row.styles
	local column = 1
	while column <= last do
		local own, style = text[column] or " ", styles[column] or looks.plain()
		local cells = text[column + 1] == "" and 2 or 1
		local from, parts = column, { own }
		column = column + cells
		local is_one = not is_simple(own)
		if not is_one then
			while column <= last do
				local next_one = text[column] or " "
				if not (styles[column] == style and is_simple(next_one) and (text[column + 1] == "") == (cells == 2)) then break end
				parts[#parts + 1] = next_one
				column = column + cells
			end
		end
		out[#out + 1] = { text = concat(parts), column = from + shift, cells_per_character = cells, is_one_character = is_one, look = style.look }
	end
end

-- The last column where there's anything to see.
local function end_of(row)
	--: is(row, Row)
	if not row.is_filled then return row.used end
	local last = #row.styles
	while last > row.used do
		local style = row.styles[last]
		if style and shows_blank(style) then return last end
		last = last - 1
	end
	return last
end
--: is_function(end_of, { Row }, { Number })

-- Makes a row that nobody uses any more a blank one, which is a lot faster than a new one.
function M.reuse(row, style)
	--: is(row, Row)
	--: is(style, Style)
	local text, styles = row.text, row.styles
	local is_filled = shows_blank(style)
	for column = 1, (is_filled or row.is_filled) and #text or row.used do
		text[column] = " "
		styles[column] = style
	end
	last_number = last_number + 1
	row.used, row.goes_on, row.version, row.number, row.is_filled, row.seen = 0, false, 0, last_number, is_filled, nil
	if #row.marks > 0 then row.marks = {} end
	if #row.pictures > 0 then row.pictures = {} end
end

function M.stretches(row)
	--: is(row, Row)
	local seen = row.seen
	if seen and row.seen_version == row.version then return seen end
	local out = {}
	--: is(out, List(Stretch))
	add_stretches(out, row, end_of(row), 0)
	row.seen, row.seen_version = out, row.version
	return out
end

local function moved(mark, by)
	--: is(mark, Mark)
	--: is(by, Number)
	return { is = mark.is, column = mark.column + by, exit_code = mark.exit_code }
end
--: is_function(moved, { Mark, Number }, { Mark })
local function moved_picture(one, by)
	--: is(one, Placed)
	--: is(by, Number)
	return { picture = one.picture, column = one.column + by, columns = one.columns, rows = one.rows, part = one.part, shift_x = one.shift_x, shift_y = one.shift_y,
		order = one.order, name = one.name }
end
--: is_function(moved_picture, { Placed, Number }, { Placed })

-- Many Stretches as few: two that touch and look the same are one again. Each text is put together once, so that a line of any length takes no longer than what is in it.
local function gathered(list)
	--: is(list, List(Stretch))
	local out, at = {}, 1
	--: is(out, List(Stretch))
	while true do
		local first = list[at]
		if not first then return out end
		at = at + 1
		local next_one = list[at]
		if first.is_one_character or not next_one or next_one.look ~= first.look then
			out[#out + 1] = first
		else
			local parts = { first.text }
			while next_one and next_one.look == first.look and next_one.cells_per_character == first.cells_per_character and not next_one.is_one_character do
				parts[#parts + 1] = next_one.text
				at = at + 1
				next_one = list[at]
			end
			out[#out + 1] = #parts == 1 and first or { text = concat(parts), column = first.column, cells_per_character = first.cells_per_character, is_one_character = false, look = first.look }
		end
	end
end
--: is_function(gathered, { List(Stretch) }, { List(Stretch) })


function M.line_of(list, number)
	--: is(list, List(Row))
	--: is(number, Number)
	local out, marks, pictures, shift = {}, {}, {}, 0
	--: is(out, List(Stretch)); is(marks, List(Mark)); is(pictures, List(Placed))
	for i, row in ipairs(list) do
		-- A wide character that didn't fit has left the last cell empty, which isn't a part of the line.
		local last = i < #list and max(row.used, 1) or end_of(row)
		add_stretches(out, row, last, shift)
		for _, mark in ipairs(row.marks) do marks[#marks + 1] = moved(mark, shift) end
		for _, one in ipairs(row.pictures) do pictures[#pictures + 1] = moved_picture(one, shift) end
		shift = shift + last
	end
	return { number = number, stretches = gathered(out), columns = shift, marks = marks, pictures = pictures }
end
--: is_function(M.line_of, { List(Row), Number }, { Line })

-- The Lines of a list, which has one at least, as one that has the number of the first.
function M.join(list)
	--: is(list, List(Line))
	local out, marks, pictures, shift = {}, {}, {}, 0
	--: is(out, List(Stretch)); is(marks, List(Mark)); is(pictures, List(Placed))
	for _, line in ipairs(list) do
		for _, one in ipairs(line.stretches) do
			out[#out + 1] = shift == 0 and one or { text = one.text, column = one.column + shift, cells_per_character = one.cells_per_character, is_one_character = one.is_one_character, look = one.look }
		end
		for _, one in ipairs(line.marks) do marks[#marks + 1] = moved(one, shift) end
		for _, one in ipairs(line.pictures) do pictures[#pictures + 1] = moved_picture(one, shift) end
		shift = shift + line.columns
	end
	local first = list[1]
	return { number = first and first.number or 0, stretches = gathered(out), columns = shift, marks = marks, pictures = pictures }
end
--: is_function(M.join, { List(Line) }, { Line })

-- Rows as one string each: how it looks, a line feed, and the text. Tables would take four times as long, nearly all of it for collecting them again.
local Packer = {}
Packer.__index = Packer

-- So many looks have a number. A row with others isn't packed.
local MOST_LOOKS = 20000

function M.packer()
	local self = setmetatable({ numbers = {}, looks = {}, buffer = {} }, Packer)
	--: is(self.numbers, Map(looks.Look, Number)); is(self.looks, List(looks.Look)); is(self.buffer, List(Number))
	return self
end

function Packer:number_of(look)
	--: is(look, looks.Look)
	local number = self.numbers[look]
	if not number and #self.looks < MOST_LOOKS then
		number = #self.looks + 1
		self.looks[number], self.numbers[look] = look, number
	end
	return number
end

-- Or nil: it has marks, pictures, or something else that needs a Line.
function Packer:pack(row, last)
	--: is(row, Row)
	--: is(last, Number)
	if #row.marks > 0 or #row.pictures > 0 then return nil end
	local text, styles, buffer, count, column = row.text, row.styles, self.buffer, 0, 1
	while column <= last do
		local own, style = text[column] or " ", styles[column]
		local number = style and self:number_of(style.look)
		if not number then return nil end
		local cells = text[column + 1] == "" and 2 or 1
		local bytes, from, kind = #own, column, cells
		column = column + cells
		if not is_simple(own) then
			kind = cells + 2
		else
			while column <= last do
				local next_one = text[column] or " "
				if not (styles[column] == style and is_simple(next_one) and (text[column + 1] == "") == (cells == 2)) then break end
				bytes = bytes + #next_one
				column = column + cells
			end
		end
		buffer[count + 1], buffer[count + 2], buffer[count + 3], buffer[count + 4] = kind, number, column - from, bytes
		count = count + 4
	end
	return concat(buffer, " ", 1, count) .. "\n" .. concat(text, "", 1, last)
end
--: is_function(Packer.pack, { Packer, Row, Number }, { Optional(String) })

function Packer:line(packed, number)
	--: is(packed, String)
	--: is(number, Number)
	local out, column, at = {}, 1, (packed:find("\n", 1, true) or 0) + 1
	--: is(out, List(Stretch))
	for kind, look, cells, bytes in packed:sub(1, at - 2):gmatch("(%d+) (%d+) (%d+) (%d+)") do
		local size, how = tonumber(bytes) or 0, tonumber(kind) or 1
		out[#out + 1] = { text = packed:sub(at, at + size - 1), column = column, cells_per_character = (how - 1) % 2 + 1, is_one_character = how > 2, look = self.looks[tonumber(look) or 0] or looks.PLAIN }
		at, column = at + size, column + (tonumber(cells) or 0)
	end
	return { number = number, stretches = out, columns = column - 1, marks = {}, pictures = {} }
end
--: is_function(Packer.line, { Packer, String, Number }, { Line })

-- How many columns of a row are a part of its line.
function M.columns_of(row)
	--: is(row, Row)
	return row.goes_on and max(row.used, 1) or end_of(row)
end

-- What is in the cells of a Stretch, without the empty right halves.
function M.characters(stretch)
	--: is(stretch, Stretch)
	if stretch.is_one_character then return { stretch.text } end
	local all = {}
	--: is(all, List(String))
	for one in stretch.text:gmatch("[%z\1-\127\192-\255][\128-\191]*") do all[#all + 1] = one end
	return all
end
--: is_function(M.characters, { Stretch }, { List(String) })

-- place(column) -> the row and the column where that of the line is now.
function M.rows_of(line, width, style)
	--: is(line, Line)
	--: is(width, Number)
	--: is(style, Style)
	local row = M.blank(width, style)
	local list, froms, at, total = { row }, { 0 }, 1, 0
	--: is(list, List(Row)); is(froms, List(Number))
	local function begin()
		row.goes_on = true
		row = M.blank(width, style)
		list[#list + 1], froms[#froms + 1], at = row, total, 1
	end
	for _, stretch in ipairs(line.stretches) do
		-- Only what is erased lies between two stretches.
		while total < stretch.column - 1 do
			if at > width then begin() end
			at, total = at + 1, total + 1
		end
		local cells = min(stretch.cells_per_character, width)
		local own = looks.style(stretch.look)
		for _, one in ipairs(M.characters(stretch)) do
			if at + cells - 1 > width then begin() end
			row.text[at], row.styles[at] = one, own
			if cells == 2 then row.text[at + 1], row.styles[at + 1] = "", own end
			at, total = at + cells, total + cells
			row.used = at - 1
		end
	end
	local function place(column)
		--: is(column, Number)
		local index = #froms
		while index > 1 and (froms[index] or 0) >= column do index = index - 1 end
		return index, column - (froms[index] or 0)
	end
	--: is_function(place, { Number }, { Number, Number })
	for _, mark in ipairs(line.marks) do
		local index, column = place(mark.column)
		local own = list[index]
		if own then own.marks[#own.marks + 1] = { is = mark.is, column = column, exit_code = mark.exit_code } end
	end
	for _, one in ipairs(line.pictures) do
		local index, column = place(one.column)
		local own = list[index]
		if own then own.pictures[#own.pictures + 1] = moved_picture(one, column - one.column) end
	end
	return list, place
end
--: is_function(M.rows_of, { Line, Number, Style }, { List(Row), Function({ Number }, { Number, Number }) })

-- What a Line says, as text.
function M.text(line)
	--: is(line, Line)
	return M.text_of(line.stretches)
end
--: is_function(M.text, { Line }, { String })

function M.text_of(stretches)
	--: is(stretches, List(Stretch))
	local parts, at = {}, 1
	--: is(parts, List(String))
	for _, one in ipairs(stretches) do
		if one.column > at then parts[#parts + 1] = (" "):rep(one.column - at) end
		parts[#parts + 1] = one.text
		at = one.column + #M.characters(one) * one.cells_per_character
	end
	return concat(parts)
end
--: is_function(M.text_of, { List(Stretch) }, { String })

return M
