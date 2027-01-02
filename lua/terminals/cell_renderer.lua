-- Draws rows of a terminal (terminals.terminal) into cells of one size.
--
--   drawn.new(style, colors) -> Drawn. style(weight): of a font whose letters are all as wide; colors: a Colors
--   drawn.cell_width, drawn.cell_height: logical pixels
--   drawn:row(list, row, Shown): Shown: columns: how many there are. changed: the Screen's colors. from, to: which columns are selected; none if from > to. cursor: in this row, or nil.
--     found: what somebody has looked for. is_used: whether it has the focus
--   drawn:place_of(row, column) -> where a column is seen, and drawn:column_at(row, place): they differ where something is written from right to left. Both from 1
--   drawn.back(colors, changed), drawn.colors(is_dark) -> xterm's colors
--   Colors: 0xRRGGBB. sixteen: those that programs only know by number
-- The order in a row follows UAX #9 with every row from left to right, as most programs that write from right to left expect of a terminal. A program that turns the order around by itself
-- is seen the wrong way around, as it doesn't say so.
local bidi = require("unicode.bidi")
local bit = require("bit")
local display = require("draw.display_list")
local layouts = require("text.layout")
local rows = require("terminals.cell_rows")
local terminal = require("terminals.terminal")
local utf8 = require("unicode.utf8")

local M = {}

local band, bor, floor, lshift, max, min = bit.band, bit.bor, math.floor, bit.lshift, math.max, math.min

--: local Row = terminal.Row
--: local Look = terminal.Look
--: local Cursor = terminal.Cursor
--: local ChangedColors = terminal.ChangedColors
--: Colors = { text = Number, back = Number, cursor = Number, selection = Number, found = Number, sixteen = List(Number) }
--: Style = Function({ Number }, { layouts.TextStyle })
-- found: what is marked
--: Span = { from = Number, to = Number }
--: Shown = { found = List(Span), columns = Number, changed = ChangedColors, from = Number, to = Number, cursor = Optional(Cursor), is_used = Boolean }
--: extends(layouts.TextLayout, display.RecordableTextLayout)
-- place: of its first cell from the left. by: how much narrower or wider it is drawn, to be as wide as its cells. shift: from there, logical pixels
--: Piece = { layout = layouts.TextLayout, place = Number, cells = Number, by = Number, shift = Number, top = Number, look = Look }
--: Stripe = { place = Number, cells = Number, look = Look }
-- places: by column, columns: by place; nil where they are the same
--: Laid = { pieces = List(Piece), stripes = List(Stripe), places = Optional(List(Number)), columns = Optional(List(Number)) }
--: Character = { text = String, cells = Number, column = Number, look = Look }

-- How far it may be from as wide as its cells and still be drawn as it is, logical pixels.
local NEAR = 0.25
local FAINT, SLANT = 0x99, 0.2

local Drawn = {}
Drawn.__index = Drawn

function M.new(style, colors)
	--: is(style, Style)
	--: is(colors, Colors)
	--: returns(Drawn)
	local plain = style(400)
	local ascent, descent = layouts.get_line_metrics(plain.fonts, plain.size)
	local laid = weak_map()
	--: is(laid, Map(Row, Laid))
	return setmetatable({ style = style, colors = colors, laid = laid, ascent = math.ceil(ascent), cell_width = layouts.create_layout(("0"):rep(100), plain).width / 100,
		cell_height = math.ceil(ascent) + math.ceil(descent) }, Drawn)
end

function M.colors(is_dark)
	--: is(is_dark, Boolean)
	--: returns(Colors)
	local sixteen = { 0x000000, 0xCD0000, 0x00CD00, 0xCDCD00, 0x0000EE, 0xCD00CD, 0x00CDCD, 0xE5E5E5, 0x7F7F7F, 0xFF0000, 0x00FF00, 0xFFFF00, 0x5C5CFF, 0xFF00FF, 0x00FFFF, 0xFFFFFF }
	--: is(sixteen, List(Number))
	return { text = is_dark and 0xE5E5E5 or 0x000000, back = is_dark and 0x000000 or 0xFFFFFF, cursor = is_dark and 0xE5E5E5 or 0x000000, selection = is_dark and 0x335577 or 0xB4D5FE, found = is_dark and 0x665500 or 0xFFE680, sixteen = sixteen }
end

local function solid(rgb)
	--: is(rgb, Number)
	--: returns(Number)
	return 0xFF000000 + rgb
end

local function back_of(colors, changed)
	--: is(colors, Colors)
	--: is(changed, ChangedColors)
	--: returns(Number)
	return solid(changed.back or colors.back)
end
M.get_background_color = back_of

local function rgb_of(colors, changed, color)
	--: is(colors, Colors)
	--: is(changed, ChangedColors)
	--: is(color, terminal.Color)
	--: returns(Number)
	if color.discriminator == "exact" then return color.red * 65536 + color.green * 256 + color.blue end
	local n = color.number
	for _, one in ipairs(changed.palette) do if one.number == n then return one.red_green_blue end end
	if n < 16 then return colors.sixteen[n + 1] or colors.text end
	if n >= 232 then return (8 + (n - 232) * 10) * 0x10101 end
	local function level(v) return v == 0 and 0 or 55 + v * 40 end
	n = n - 16
	return level(floor(n / 36)) * 65536 + level(floor(n / 6) % 6) * 256 + level(n % 6)
end

-- Of the letters, and behind them; nil: what is behind all.
local function colors_of(self, changed, look)
	--: is(self, Drawn)
	--: is(changed, ChangedColors)
	--: is(look, Look)
	--: returns(Number, Optional(Number))
	local text = look.text_color and rgb_of(self.colors, changed, look.text_color) or changed.text or self.colors.text
	local back = look.back_color and rgb_of(self.colors, changed, look.back_color) or nil
	if look.is_inverse then text, back = back or changed.back or self.colors.back, text end
	return text, back
end

local function add(self, pieces, text, place, cells, look, direction)
	--: is(self, Drawn); is(pieces, List(Piece)); is(text, String); is(place, Number); is(cells, Number); is(look, Look); is(direction, bidi.BaseDirection)
	--: returns(Boolean)
	local plain = self.style(look.is_bold and 700 or 400)
	local style = { fonts = plain.fonts, size = plain.size, direction = direction, language = plain.language }
	--: is(style, layouts.TextStyle)
	local layout, wide = layouts.create_layout(text, style), cells * self.cell_width
	local line, own = layout.lines[1], layout.width
	if not line then return true end
	local is_as_wide = math.abs(own - wide) <= NEAR
	-- A single character that is narrower stands in the middle; several are as wide as their cells in any case.
	local is_alone = cells <= 2
	local by = is_as_wide and 1 or is_alone and min(1, wide / max(own, 0.01)) or wide / max(own, 0.01)
	pieces[#pieces + 1] = { layout = layout, place = place, cells = cells, by = by, shift = max(0, (wide - own * by) / 2), top = self.ascent - line.baseline, look = look }
	return is_as_wide
end

-- From left to right, by character unless all of them are as wide as a cell.
local function add_all(self, pieces, all, text, place, cells)
	--: is(self, Drawn); is(pieces, List(Piece)); is(all, List(Character)); is(text, String); is(place, Number); is(cells, Number)
	--: returns()
	local first = all[1]
	if not first or not text:find("[^ ]") then return end
	if add(self, pieces, text, place, cells, first.look, "ltr") or #all == 1 then return end
	pieces[#pieces] = nil
	for _, one in ipairs(all) do
		if one.text ~= " " then add(self, pieces, one.text, place, one.cells, one.look, "ltr") end
		place = place + one.cells
	end
end

local function lay(self, row)
	--: is(self, Drawn)
	--: is(row, Row)
	--: returns(Laid)
	local all_laid = self.laid
	local known = all_laid[row]
	if known then return known end
	local new = { pieces = {}, stripes = {}, places = nil, columns = nil }
	--: is(new, Laid)
	all_laid[row] = new
	local laid = all_laid[row]
	local turns, all, codes, till = false, {}, {}, 1
	--: is(turns, Boolean); is(all, List(Character)); is(codes, List(Number))
	-- The first letters from right to left are those of Hebrew, from U+0590 on.
	for _, stretch in ipairs(row.stretches) do turns = turns or stretch.text:find("[\214-\255]") ~= nil end
	for _, stretch in ipairs(row.stretches) do
		local column, own = stretch.column, {}
		--: is(own, List(Character))
		for i, text in ipairs(rows.characters(stretch)) do own[i] = { text = text, cells = stretch.cells_per_character, column = column + (i - 1) * stretch.cells_per_character, look = stretch.look } end
		if turns then
			-- What nobody has written is a space there.
			for at = till, column - 1 do
				all[#all + 1] = { text = " ", cells = 1, column = at, look = stretch.look }
				codes[#codes + 1] = 32
			end
			for _, one in ipairs(own) do
				all[#all + 1] = one
				codes[#codes + 1] = utf8.decode_lossy(one.text)[1] or 32
			end
			till = column + #own * stretch.cells_per_character
		else add_all(self, laid.pieces, own, stretch.text, column, #own * stretch.cells_per_character) end
		if not turns then laid.stripes[#laid.stripes + 1] = { place = column, cells = #own * stretch.cells_per_character, look = stretch.look } end
	end
	if not turns then return laid end
	local places, columns, place = {}, {}, 1
	--: is(places, List(Number)); is(columns, List(Number))
	for _, run in ipairs(bidi.list_visual_runs_of_line(bidi.resolve_paragraph(codes, "ltr"), 1, #codes)) do
		local is_back = run.embedding_level % 2 == 1
		local from, to, by = run.first_code_point_index, run.last_code_point_index, 1
		if is_back then from, to, by = run.last_code_point_index, run.first_code_point_index, -1 end
		local group, text, begin, cells = {}, "", place, 0
		--: is(group, List(Character))
		local function finish()
			local first = group[1]
			if not first then return end
			laid.stripes[#laid.stripes + 1] = { place = begin, cells = cells, look = first.look }
			if not is_back then add_all(self, laid.pieces, group, text, begin, cells)
			elseif text:find("[^ ]") then add(self, laid.pieces, text, begin, cells, first.look, "rtl") end
			group, text, begin, cells = {}, "", place, 0
		end
		for i = from, to, by do
			local one = all[i]
			if one then
				if group[1] and group[1].look ~= one.look then finish() end
				group[#group + 1] = one
				-- The layout turns them around again.
				text = is_back and one.text .. text or text .. one.text
				for k = 0, one.cells - 1 do places[one.column + k], columns[place + k] = place + k, one.column + k end
				place, cells = place + one.cells, cells + one.cells
			end
		end
		finish()
	end
	laid.places, laid.columns = places, columns
	return laid
end

function Drawn:place_of(row, column)
	--: is(row, Row)
	--: is(column, Number)
	--: returns(Number)
	local places = lay(self, row).places
	return places and places[column] or column
end

function Drawn:column_at(row, place)
	--: is(row, Row)
	--: is(place, Number)
	--: returns(Number)
	local columns = lay(self, row).columns
	return columns and columns[place] or place
end

local function line_under(list, how, x, y, w, color)
	--: is(list, display.DisplayList); is(how, terminal.Underline); is(x, Number); is(y, Number); is(w, Number); is(color, Number)
	--: returns()
	if how == "none" then return
	elseif how == "single" then list:fill(x, y, w, 1, color)
	elseif how == "double" then
		list:fill(x, y - 1, w, 1, color)
		list:fill(x, y + 1, w, 1, color)
	elseif how == "curly" then
		local points = {}
		--: is(points, List(Number))
		for at = 0, floor(w / 2) do points[#points + 1], points[#points + 2] = x + at * 2, y + (at % 2 == 0 and 1 or -1) end
		if #points >= 4 then list:stroke(points, 1, color) end
	else
		local long = how == "dashed" and 4 or 1
		for at = 0, w - 1, long * 2 do list:fill(x + at, y, min(long, w - at), 1, color) end
	end
end

function Drawn:row(list, row, shown)
	--: is(list, display.DisplayList)
	--: is(row, Row)
	--: is(shown, Shown)
	--: returns()
	local laid, wide, high, changed = lay(self, row), self.cell_width, self.cell_height, shown.changed
	for _, one in ipairs(laid.stripes) do
		local _, back = colors_of(self, changed, one.look)
		if back then list:fill((one.place - 1) * wide, 0, one.cells * wide, high, solid(back)) end
	end
	local places = laid.places
	local function mark(from, to, color)
		--: is(from, Number); is(to, Number); is(color, Number)
		--: returns()
		for column = from, places and to or from do
			local place = places and places[column] or column
			if column <= to then list:fill((place - 1) * wide, 0, places and wide or (to - from + 1) * wide, high, solid(color)) end
		end
	end
	for _, one in ipairs(shown.found) do mark(one.from, one.to, self.colors.found) end
	mark(shown.from, shown.to, self.colors.selection)
	local cursor, over = shown.cursor, nil
	--: is(over, Optional(display.LogicalRect))
	if cursor then
		local cells = 1
		for _, one in ipairs(row.stretches) do
			local last = one.column + (one.is_one_character and 1 or #rows.characters(one)) * one.cells_per_character
			if cursor.column >= one.column and cursor.column < last then cells = one.cells_per_character end
		end
		local x, w, color = (self:place_of(row, cursor.column) - 1) * wide, cells * wide, solid(changed.cursor or self.colors.cursor)
		if not shown.is_used then
			list:fill(x, 0, w, 1, color)
			list:fill(x, high - 1, w, 1, color)
			list:fill(x, 1, 1, high - 2, color)
			list:fill(x + w - 1, 1, 1, high - 2, color)
		elseif cursor.shape == "block" then
			list:fill(x, 0, w, high, color)
			over = { x = x, y = 0, width = w, height = high }
		elseif cursor.shape == "underline" then list:fill(x, high - 2, w, 2, color)
		else list:fill(x, 0, 2, high, color) end
	end
	for _, one in ipairs(laid.pieces) do
		local look, x = one.look, (one.place - 1) * wide
		local text = colors_of(self, changed, look)
		local color = look.is_faint and bor(lshift(FAINT, 24), band(text, 0xFFFFFF)) or solid(text)
		if color < 0 then color = color + 4294967296 end
		if not look.is_hidden then
			local is_covered = over and over.x < x + one.cells * wide and over.x + over.width > x
			if one.by == 1 and not look.is_italic then
				local turned = nil
				--: is(turned, Optional(display.TextColorOverride))
				if over and is_covered then turned = { color = back_of(self.colors, changed), recolored_rects = { { x = over.x - x - one.shift, y = -one.top, width = over.width, height = high } } } end
				list:text(one.layout, x + one.shift, one.top, color, turned)
			else
				local own, slant = display.new(), look.is_italic and SLANT or 0
				own:text(one.layout, 0, one.top, color)
				list:group(own, { transform = { a = one.by, b = 0, c = -slant, d = 1, e = x + one.shift + slant * self.ascent, f = 0 }, opacity = nil, blend_mode = nil, clip_shape = nil })
				if over and is_covered then
					local again = display.new()
					again:text(one.layout, 0, one.top, back_of(self.colors, changed))
					local cut = display.new()
					cut:group(again, { transform = { a = one.by, b = 0, c = -slant, d = 1, e = x + one.shift + slant * self.ascent, f = 0 }, opacity = nil, blend_mode = nil, clip_shape = nil })
					list:group(cut, { transform = nil, opacity = nil, blend_mode = nil, clip_shape = { x = over.x, y = over.y, width = over.width, height = over.height } })
				end
			end
		end
	end
	for _, one in ipairs(laid.stripes) do
		local look, x, w = one.look, (one.place - 1) * wide, one.cells * wide
		local text = colors_of(self, changed, look)
		if not look.is_hidden then
			local under = look.underline_color and rgb_of(self.colors, changed, look.underline_color) or text
			-- Where a link leads is only what the program says; that there is one has to be seen.
			line_under(list, look.underline == "none" and look.link and "dotted" or look.underline, x, self.ascent + 2, w, solid(under))
			if look.is_struck then list:fill(x, floor(self.ascent * 0.7), w, 1, solid(text)) end
			if look.is_overlined then list:fill(x, 0, w, 1, solid(text)) end
		end
	end
end

M.Drawn = Drawn

return M
