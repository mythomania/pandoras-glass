-- What terminals.terminal has as bytes, for terminals that are in another process: terminals.serving and terminals.reaching. Fields one after the other, each a text with
-- its length before it, as anything can be in them. Both sides are of the same program, which their first message says (VERSION), so nothing says which field is which.
--
--   wire.out() -> an Out: text(s), number(n), flag(b); bytes(): all of it. wire.from(bytes) -> a From: text(), number(), flag(): the next one, or an error if it isn't that
--   put_NAME(out, value, ...), take_NAME(from, ...) -> value, for each type
--   wire.sent(), wire.got(): what one side knows that the other has, so that a Screen goes with only the rows that are different: for one follower each
local results = require("results")
local terminal = require("terminals.terminal")

local M = {}

-- To be counted up whenever something here is different.
M.VERSION = "everything terminals 1"

--: Sent = { rows = Map(terminal.Row, Number), pictures = Map(terminal.PictureData, Number), last = Number }
--: Got = { rows = Map(Number, terminal.Row), pictures = Map(Number, terminal.PictureData) }

local concat = table.concat

local Out = {}
Out.__index = Out

function M.out()
	local self = setmetatable({ parts = {} }, Out)
	--: is(self.parts, List(String))
	return self
end
--: is_function(M.out, {}, { Out })

function Out:text(text)
	--: is(text, String)
	local parts = self.parts
	parts[#parts + 1] = #text .. ":"
	parts[#parts + 1] = text
end
function Out:number(number)
	--: is(number, Number)
	self:text(("%.17g"):format(number))
end
function Out:flag(is_so)
	--: is(is_so, Boolean)
	self:text(is_so and "1" or "0")
end
function Out:bytes() return concat(self.parts) end
--: is_function(Out.bytes, { Out }, { String })

-- "" for nil, as no number is that.
function Out:maybe(number)
	--: is(number, Optional(Number))
	self:text(number and ("%.17g"):format(number) or "")
end

local From = {}
From.__index = From

function M.from(bytes)
	--: is(bytes, String)
	return setmetatable({ all = bytes, at = 1 }, From)
end
--: is_function(M.from, { String }, { From })

function From:text()
	local count, after = self.all:match("^(%d+):()", self.at)
	local size, from = tonumber(count), tonumber(after)
	if not size or not from or from + size - 1 > #self.all then error("this isn't what was expected", 0) end
	self.at = from + size
	return self.all:sub(from, from + size - 1)
end
--: is_function(From.text, { From }, { String })
function From:number() return tonumber(self:text()) or error("this isn't a number", 0) end
--: is_function(From.number, { From }, { Number })
function From:maybe()
	local text = self:text()
	if text == "" then return nil end
	return tonumber(text) or error("this isn't a number", 0)
end
--: is_function(From.maybe, { From }, { Optional(Number) })
function From:flag() return self:text() == "1" end
--: is_function(From.flag, { From }, { Boolean })
function From:one_of(all)
	--: is(all, Map(String, T))
	return all[self:text()] or error("this isn't one of those there are", 0)
end
--: is_function(From.one_of, { From, Map(String, T) }, { T })
function From:is_at_end() return self.at > #self.all end

--: is(M.out, Function({}, { Out })); is(M.from, Function({ String }, { From }))

local UNDERLINES = { none = "none", single = "single", double = "double", curly = "curly", dotted = "dotted", dashed = "dashed" }
--: is(UNDERLINES, Map(String, terminal.Underline))
local MARKS = { prompt = "prompt", typed = "typed", output = "output", ended = "ended" }
--: is(MARKS, Map(String, terminal.MarkKind))
local PICTURES = { png = "png", rgb = "rgb", rgba = "rgba" }
--: is(PICTURES, Map(String, terminal.PictureKind))
local SHAPES = { block = "block", underline = "underline", bar = "bar" }
--: is(SHAPES, Map(String, terminal.CursorShape))
local AWAITED = { ["a command"] = "a command", ["a password"] = "a password" }
--: is(AWAITED, Map(String, terminal.Awaited))
local STATES = { going = "going", failed = "failed", paused = "paused" }
--: is(STATES, Map(String, terminal.WayState))
local BUTTONS = { left = "left", middle = "middle", right = "right" }
--: is(BUTTONS, Map(String, terminal.Button))
local POINTS = { press = "press", release = "release", move = "move", wheel_up = "wheel_up", wheel_down = "wheel_down", wheel_left = "wheel_left", wheel_right = "wheel_right" }
--: is(POINTS, Map(String, terminal.PointKind))
local NAMES = { enter = "enter", tab = "tab", escape = "escape", backspace = "backspace", delete = "delete", insert = "insert", left = "left", right = "right", up = "up", down = "down",
	page_up = "page_up", page_down = "page_down", home = "home", ["end"] = "end", menu = "menu", f1 = "f1", f2 = "f2", f3 = "f3", f4 = "f4", f5 = "f5", f6 = "f6", f7 = "f7", f8 = "f8", f9 = "f9",
	f10 = "f10", f11 = "f11", f12 = "f12" }
--: is(NAMES, Map(String, terminal.KeyName))

function M.put_list(out, list, put)
	--: is(out, Out)
	--: is(list, List(T))
	--: is(put, Function({ Out, T }, {}))
	out:number(#list)
	for _, one in ipairs(list) do put(out, one) end
end
--: is_function(M.put_list, { Out, List(T), Function({ Out, T }, {}) }, {})
local put_list = M.put_list
function M.take_list(from, take)
	--: is(from, From)
	--: is(take, Function({ From }, { T }))
	local list = {}
	--: is(list, List(T))
	for i = 1, from:number() do list[i] = take(from) end
	return list
end
--: is_function(M.take_list, { From, Function({ From }, { T }) }, { List(T) })
local take_list = M.take_list

local function put_color(out, color)
	--: is(out, Out)
	--: is(color, Optional(terminal.Color))
	if not color then out:text("")
	elseif color.is == "numbered" then out:text(("%d"):format(color.number))
	else out:text(("#%02x%02x%02x"):format(color.red, color.green, color.blue)) end
end
local function take_color(from)
	--: is(from, From)
	local text = from:text()
	if text == "" then return nil end
	local red, green, blue = text:match("^#(%x%x)(%x%x)(%x%x)$")
	if red then return { is = "exact", red = tonumber(red, 16) or 0, green = tonumber(green or "", 16) or 0, blue = tonumber(blue or "", 16) or 0 } end
	return { is = "numbered", number = tonumber(text) or 0 }
end
--: is_function(take_color, { From }, { Optional(terminal.Color) })

local function put_look(out, look)
	--: is(out, Out)
	--: is(look, terminal.Look)
	local function sign(is_so, letter)
		--: is(is_so, Boolean)
		--: is(letter, String)
		return is_so and letter or ""
	end
	out:text(sign(look.is_bold, "b") .. sign(look.is_faint, "f") .. sign(look.is_italic, "i") .. sign(look.is_blinking, "k") .. sign(look.is_inverse, "v") .. sign(look.is_hidden, "h")
		.. sign(look.is_struck, "s") .. sign(look.is_overlined, "o"))
	out:text(look.underline)
	put_color(out, look.text_color)
	put_color(out, look.back_color)
	put_color(out, look.underline_color)
	out:text(look.link or "")
end
local function take_look(from)
	--: is(from, From)
	local signs = from:text()
	local function has(letter)
		--: is(letter, String)
		return signs:find(letter, 1, true) ~= nil
	end
	local underline, text_color, back_color, underline_color, link = from:one_of(UNDERLINES), take_color(from), take_color(from), take_color(from), from:text()
	return { is_bold = has("b"), is_faint = has("f"), is_italic = has("i"), is_blinking = has("k"), is_inverse = has("v"), is_hidden = has("h"), is_struck = has("s"), is_overlined = has("o"),
		underline = underline, text_color = text_color, back_color = back_color, underline_color = underline_color, link = link ~= "" and link or nil }
end
--: is_function(take_look, { From }, { terminal.Look })

local function put_stretch(out, one)
	--: is(out, Out)
	--: is(one, terminal.Stretch)
	out:text(one.text)
	out:number(one.column)
	out:number(one.cells_per_character)
	out:flag(one.is_one_character)
	put_look(out, one.look)
end
local function take_stretch(from)
	--: is(from, From)
	local text, column, cells, is_one, look = from:text(), from:number(), from:number(), from:flag(), take_look(from)
	return { text = text, column = column, cells_per_character = cells, is_one_character = is_one, look = look }
end
--: is_function(take_stretch, { From }, { terminal.Stretch })

local function put_mark(out, mark)
	--: is(out, Out)
	--: is(mark, terminal.Mark)
	out:text(mark.is)
	out:number(mark.column)
	out:maybe(mark.exit_code)
end
local function take_mark(from)
	--: is(from, From)
	local is, column, code = from:one_of(MARKS), from:number(), from:maybe()
	return { is = is, column = column, exit_code = code }
end
--: is_function(take_mark, { From }, { terminal.Mark })

function M.put_line(out, line)
	--: is(out, Out)
	--: is(line, terminal.Line)
	put_list(out, line.stretches, put_stretch)
	out:number(line.columns)
	put_list(out, line.marks, put_mark)
end
function M.take_line(from)
	--: is(from, From)
	local stretches, columns, marks = take_list(from, take_stretch), from:number(), take_list(from, take_mark)
	return { stretches = stretches, columns = columns, marks = marks }
end
--: is_function(M.take_line, { From }, { terminal.Line })

function M.sent()
	return { rows = {}, pictures = {}, last = 0 }
end
--: is_function(M.sent, {}, { Sent })
function M.got() return { rows = {}, pictures = {} } end
--: is_function(M.got, {}, { Got })

local function put_ending(out, ending)
	--: is(out, Out)
	--: is(ending, Optional(terminal.Ending))
	if not ending then return out:text("") end
	out:text(ending.is)
	if ending.is == "returned" then out:number(ending.exit_code) elseif ending.is == "was ended" then out:number(ending.signal) else out:text(ending.why) end
end
local function take_ending(from)
	--: is(from, From)
	local is = from:text()
	if is == "" then return nil end
	if is == "returned" then return { is = "returned", exit_code = from:number() } end
	if is == "was ended" then return { is = "was ended", signal = from:number() } end
	return { is = "unclear", why = from:text() }
end
--: is_function(take_ending, { From }, { Optional(terminal.Ending) })

function M.put_screen(out, screen, sent)
	--: is(out, Out)
	--: is(screen, terminal.Screen)
	--: is(sent, Sent)
	local rows, pictures = {}, {}
	--: is(rows, Map(terminal.Row, Number)); is(pictures, Map(terminal.PictureData, Number))
	out:number(screen.columns)
	out:number(#screen.rows)
	for _, row in ipairs(screen.rows) do
		local known = sent.rows[row]
		if known then
			rows[row] = known
			for _, one in ipairs(row.pictures) do pictures[one.data] = sent.pictures[one.data] end
			out:number(known)
		else
			sent.last = sent.last + 1
			rows[row] = sent.last
			-- One that is new: its number is below 0.
			out:number(-sent.last)
			put_list(out, row.stretches, put_stretch)
			out:number(row.shown_columns)
			out:flag(row.goes_on)
			put_list(out, row.marks, put_mark)
			put_list(out, row.pictures, function(_, one)
				out:number(one.column) out:number(one.columns) out:number(one.rows)
				out:number(one.part.x) out:number(one.part.y) out:number(one.part.width) out:number(one.part.height)
				out:number(one.shift_x_pixels) out:number(one.shift_y_pixels) out:flag(one.is_below_text)
				local data = one.data
				local own = pictures[data] or sent.pictures[data]
				if own then out:number(own) else
					sent.last = sent.last + 1
					own = sent.last
					out:number(-own)
					out:text(data.kind) out:number(data.width) out:number(data.height) out:text(data.bytes)
				end
				pictures[data] = own
			end)
		end
	end
	sent.rows, sent.pictures = rows, pictures
	local cursor, progress = screen.cursor, screen.progress
	out:flag(cursor ~= nil)
	if cursor then out:number(cursor.column) out:number(cursor.row) out:text(cursor.shape) out:flag(cursor.blinks) end
	out:text(screen.title)
	out:text(screen.directory)
	out:flag(screen.is_whole_page)
	out:flag(screen.takes_pointer)
	out:flag(screen.takes_wheel)
	out:flag(screen.knows_pasting)
	out:maybe(screen.colors.text)
	out:maybe(screen.colors.back)
	out:maybe(screen.colors.cursor)
	put_list(out, screen.colors.palette, function(_, one) out:number(one.number) out:number(one.red_green_blue) end)
	out:text(screen.waits_for or "")
	out:flag(progress ~= nil)
	if progress then out:text(progress.state) out:maybe(progress.percent) end
	put_ending(out, screen.ending)
end

function M.take_screen(from, got)
	--: is(from, From)
	--: is(got, Got)
	local list, rows, pictures = {}, {}, {}
	--: is(list, List(terminal.Row)); is(rows, Map(Number, terminal.Row)); is(pictures, Map(Number, terminal.PictureData))
	-- What a row that stays has in it stays, too.
	local numbers = {}
	--: is(numbers, Map(terminal.PictureData, Number))
	for number, data in pairs(got.pictures) do numbers[data] = number end
	local function take_picture()
		local column, columns, count = from:number(), from:number(), from:number()
		local x, y, width, height = from:number(), from:number(), from:number(), from:number()
		local shift_x, shift_y, is_below, number = from:number(), from:number(), from:flag(), from:number()
		local data = pictures[number] or got.pictures[number]
		if number < 0 then
			local kind, own_width, own_height, bytes = from:one_of(PICTURES), from:number(), from:number(), from:text()
			local new_one = { kind = kind, width = own_width, height = own_height, bytes = bytes } --: is(new_one, terminal.PictureData)
			data, number = new_one, -number
		end
		if not data then error("this picture isn't here", 0) end
		pictures[number] = data
		return { column = column, columns = columns, rows = count, part = { x = x, y = y, width = width, height = height }, shift_x_pixels = shift_x, shift_y_pixels = shift_y, is_below_text = is_below, data = data }
	end
	--: is_function(take_picture, {}, { terminal.Picture })
	local columns = from:number()
	for y = 1, from:number() do
		local number = from:number()
		local row = rows[number] or got.rows[number]
		if number < 0 then
			local stretches, shown, goes_on, marks, placed = take_list(from, take_stretch), from:number(), from:flag(), take_list(from, take_mark), take_list(from, take_picture)
			local new_one = { stretches = stretches, shown_columns = shown, goes_on = goes_on, marks = marks, pictures = placed } --: is(new_one, terminal.Row)
			row, number = new_one, -number
		elseif row then
			for _, one in ipairs(row.pictures) do
				local own = numbers[one.data]
				if own then pictures[own] = one.data end
			end
		end
		if not row then error("this row isn't here", 0) end
		list[y], rows[number] = row, row
	end
	got.rows, got.pictures = rows, pictures
	local cursor, progress = nil, nil
	--: is(cursor, Optional(terminal.Cursor)); is(progress, Optional(terminal.Progress))
	if from:flag() then
		local column, row, shape, blinks = from:number(), from:number(), from:one_of(SHAPES), from:flag()
		cursor = { column = column, row = row, shape = shape, blinks = blinks }
	end
	local title, directory, is_whole_page, takes_pointer, takes_wheel, knows_pasting = from:text(), from:text(), from:flag(), from:flag(), from:flag(), from:flag()
	local text, back, of_cursor = from:maybe(), from:maybe(), from:maybe()
	local palette = take_list(from, function()
		local number, color = from:number(), from:number()
		local one = { number = number, red_green_blue = color } --: is(one, terminal.PaletteColor)
		return one
	end)
	local waits_for = AWAITED[from:text()]
	if from:flag() then
		local state, percent = from:one_of(STATES), from:maybe()
		progress = { state = state, percent = percent }
	end
	return { columns = columns, rows = list, cursor = cursor, title = title, directory = directory, is_whole_page = is_whole_page, takes_pointer = takes_pointer, takes_wheel = takes_wheel,
		knows_pasting = knows_pasting, colors = { text = text, back = back, cursor = of_cursor, palette = palette }, waits_for = waits_for, progress = progress, ending = take_ending(from) }
end
--: is_function(M.take_screen, { From, Got }, { terminal.Screen })

function M.put_happening(out, one, sent)
	--: is(out, Out)
	--: is(one, terminal.Happening)
	--: is(sent, Sent)
	out:text(one.is)
	if one.is == "seen" then M.put_screen(out, one.screen, sent)
	elseif one.is == "notified" then
		out:text(one.title)
		out:text(one.text)
	elseif one.is == "command ended" then out:maybe(one.exit_code)
	elseif one.is == "wants to copy" then out:text(one.text)
	else return end
end
function M.take_happening(from, got)
	--: is(from, From)
	--: is(got, Got)
	local is = from:text()
	if is == "seen" then return { is = "seen", screen = M.take_screen(from, got) } end
	if is == "notified" then
		local title, text = from:text(), from:text()
		return { is = "notified", title = title, text = text }
	end
	if is == "command ended" then return { is = "command ended", exit_code = from:maybe() } end
	if is == "wants to copy" then return { is = "wants to copy", text = from:text() } end
	return { is = "rang" }
end
--: is_function(M.take_happening, { From, Got }, { terminal.Happening })

function M.put_press(out, press)
	--: is(out, Out)
	--: is(press, terminal.Press)
	local key = press.key
	out:text(key.is)
	if key.is == "named" then out:text(key.name) else out:text(key.text) end
	out:flag(press.has_shift) out:flag(press.has_ctrl) out:flag(press.has_alt) out:flag(press.has_super)
end
function M.take_press(from)
	--: is(from, From)
	local key = nil --: is(key, Optional(terminal.Key))
	if from:text() == "named" then key = { is = "named", name = from:one_of(NAMES) } else key = { is = "character", text = from:text() } end
	local has_shift, has_ctrl, has_alt, has_super = from:flag(), from:flag(), from:flag(), from:flag()
	return { key = key, has_shift = has_shift, has_ctrl = has_ctrl, has_alt = has_alt, has_super = has_super }
end
--: is_function(M.take_press, { From }, { terminal.Press })

function M.put_point(out, point)
	--: is(out, Out)
	--: is(point, terminal.Point)
	out:text(point.is)
	out:text(point.button or "")
	out:number(point.column) out:number(point.row) out:number(point.x) out:number(point.y)
	out:flag(point.has_shift) out:flag(point.has_ctrl) out:flag(point.has_alt)
end
function M.take_point(from)
	--: is(from, From)
	local is, button, column, row, x, y = from:one_of(POINTS), BUTTONS[from:text()], from:number(), from:number(), from:number(), from:number()
	local has_shift, has_ctrl, has_alt = from:flag(), from:flag(), from:flag()
	return { is = is, button = button, column = column, row = row, x = x, y = y, has_shift = has_shift, has_ctrl = has_ctrl, has_alt = has_alt }
end
--: is_function(M.take_point, { From }, { terminal.Point })

function M.put_size(out, size)
	--: is(out, Out)
	--: is(size, terminal.Size)
	out:number(size.columns) out:number(size.rows) out:maybe(size.cell_width_pixels) out:maybe(size.cell_height_pixels)
end
function M.take_size(from)
	--: is(from, From)
	local columns, rows, width, height = from:number(), from:number(), from:maybe(), from:maybe()
	return { columns = columns, rows = rows, cell_width_pixels = width, cell_height_pixels = height }
end
--: is_function(M.take_size, { From }, { terminal.Size })

function M.put_new(out, new)
	--: is(out, Out)
	--: is(new, terminal.NewTerminal)
	out:text(new.name)
	put_list(out, new.words, function(_, word) out:text(word) end)
	out:text(new.directory)
	put_list(out, new.environment, function(_, one) out:text(one.name) out:text(one.value) end)
	M.put_size(out, new.size)
	put_list(out, new.unclear_codes, function(_, one) out:number(one.exit_code) out:text(one.why) end)
end
function M.take_new(from)
	--: is(from, From)
	local name, words, directory = from:text(), take_list(from, function() return from:text() end), from:text()
	local environment = take_list(from, function()
		local own, value = from:text(), from:text()
		local one = { name = own, value = value } --: is(one, terminal.Variable)
		return one
	end)
	local size = M.take_size(from)
	local codes = take_list(from, function()
		local code, why = from:number(), from:text()
		local one = { exit_code = code, why = why } --: is(one, terminal.UnclearCode)
		return one
	end)
	return { name = name, words = words, directory = directory, environment = environment, size = size, unclear_codes = codes }
end
--: is_function(M.take_new, { From }, { terminal.NewTerminal })

-- What became of something, except for the value, which comes after it if it is "done".
function M.put_trouble(out, trouble)
	--: is(out, Out)
	--: is(trouble, results.Trouble)
	out:text(trouble.is)
	if trouble.is == "not now" then
		out:text(trouble.why)
		out:maybe(trouble.again_in_ms)
	elseif trouble.is == "stopped" then return
	else out:text(trouble.why) end
end
-- nil: it's done.
function M.take_trouble(from)
	--: is(from, From)
	local is = from:text()
	if is == "done" then return nil end
	if is == "failed" then return { is = "failed", why = from:text() } end
	if is == "unclear" then return { is = "unclear", why = from:text() } end
	if is == "stopped" then return { is = "stopped" } end
	local why, again = from:text(), from:maybe()
	return { is = "not now", why = why, again_in_ms = again }
end
--: is_function(M.take_trouble, { From }, { Optional(results.Trouble) })

return M
