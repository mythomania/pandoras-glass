-- The cells of a terminal by rows, and what becomes of them outside of it: stretches of text with one look, and lines, which are as long as what was
-- written, however wide the terminal was.
--
--   rows.blank(width, style) -> a Row of which nothing is used; style: a looks.Style
--   rows.erase(row, from, to, style): columns from 1, both included. rows.fit(row, width): cut, or longer
--   rows.stretches(row) -> what is seen of it. Asked again without a change, it's the same table
--   rows.line_of(list, number) -> the Line that these rows are, each of which goes on in the next
--   rows.rows_of(line, width, style) -> the rows that it takes at this width
--   rows.join(line, more) -> one Line of both
--   Row: text: what each cell shows: "" for the right half of a wide character, " " for none. used: the last column where something was written; what is
--       blank after it isn't copied. goes_on: it was full, and the next row is still the same line. version: another number after each change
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
--: Row = { text = List(String), styles = List(Style), used = Number, goes_on = Boolean, version = Number, marks = List(Mark), pictures = List(Placed), seen = Optional(List(Stretch)), seen_version = Number, number = Number }
--: Line = { number = Number, stretches = List(Stretch), columns = Number, marks = List(Mark), pictures = List(Placed) }

local byte, concat, max, min = string.byte, table.concat, math.max, math.min

local last_number = 0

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
	local row = { text = text, styles = styles, used = 0, goes_on = false, version = 0, marks = {}, pictures = {}, seen = nil, seen_version = -1, number = last_number }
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
	local plain, last = looks.plain(), #row.styles
	while last > row.used and row.styles[last] == plain do last = last - 1 end
	-- Styles are forgotten and made again when there are many, so there can be another plain one.
	while last > row.used do
		local style = row.styles[last]
		if not style or style.look.back_color or style.look.is_inverse then break end
		last = last - 1
	end
	return max(last, row.used)
end
--: is_function(end_of, { Row }, { Number })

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

-- Two that touch and look the same are one again.
local function add(out, stretch)
	--: is(out, List(Stretch))
	--: is(stretch, Stretch)
	local last = out[#out]
	if last and last.look == stretch.look and last.cells_per_character == stretch.cells_per_character and not last.is_one_character and not stretch.is_one_character then
		out[#out] = { text = last.text .. stretch.text, column = last.column, cells_per_character = last.cells_per_character, is_one_character = false, look = last.look }
	else
		out[#out + 1] = stretch
	end
end

function M.line_of(list, number)
	--: is(list, List(Row))
	--: is(number, Number)
	local out, marks, pictures, shift = {}, {}, {}, 0
	--: is(out, List(Stretch)); is(marks, List(Mark)); is(pictures, List(Placed))
	for i, row in ipairs(list) do
		-- A wide character that didn't fit has left the last cell empty, which isn't a part of the line.
		local last = i < #list and max(row.used, 1) or end_of(row)
		local own = {}
		--: is(own, List(Stretch))
		add_stretches(own, row, last, shift)
		for _, one in ipairs(own) do add(out, one) end
		for _, mark in ipairs(row.marks) do marks[#marks + 1] = moved(mark, shift) end
		for _, one in ipairs(row.pictures) do pictures[#pictures + 1] = moved_picture(one, shift) end
		shift = shift + last
	end
	return { number = number, stretches = out, columns = shift, marks = marks, pictures = pictures }
end
--: is_function(M.line_of, { List(Row), Number }, { Line })

function M.join(line, more)
	--: is(line, Line)
	--: is(more, Line)
	local out, marks, pictures = {}, {}, {}
	--: is(out, List(Stretch)); is(marks, List(Mark)); is(pictures, List(Placed))
	for _, one in ipairs(line.stretches) do out[#out + 1] = one end
	for _, one in ipairs(line.marks) do marks[#marks + 1] = one end
	for _, one in ipairs(line.pictures) do pictures[#pictures + 1] = one end
	for _, one in ipairs(more.stretches) do
		add(out, { text = one.text, column = one.column + line.columns, cells_per_character = one.cells_per_character, is_one_character = one.is_one_character, look = one.look })
	end
	for _, one in ipairs(more.marks) do marks[#marks + 1] = moved(one, line.columns) end
	for _, one in ipairs(more.pictures) do pictures[#pictures + 1] = moved_picture(one, line.columns) end
	return { number = line.number, stretches = out, columns = line.columns + more.columns, marks = marks, pictures = pictures }
end
--: is_function(M.join, { Line, Line }, { Line })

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
