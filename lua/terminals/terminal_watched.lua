-- From lua/terminals/terminal.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local terminal = require("terminals.terminal")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Look.link", "Notified.text", "Notified.title", "Paste.text", "PictureData.bytes", "Screen.directory", "Screen.title", "Stretch.text", "WantsToCopy.text")
--: Look = { is_bold = Boolean, is_faint = Boolean, is_italic = Boolean, underline = terminal.Underline, is_blinking = Boolean, is_inverse = Boolean, is_hidden = Boolean, is_struck = Boolean, is_overlined = Boolean, text_color = Optional(terminal.Color), back_color = Optional(terminal.Color), underline_color = Optional(terminal.Color), link = Optional(watching.Content) }
--: Stretch = { text = watching.Content, column = Number, cells_per_character = Number, is_one_character = Boolean, look = Look }
--: Character = { is = "character" }
--: Key = OneOf(Character, terminal.Named)
--: Press = { key = Key, has_shift = Boolean, has_ctrl = Boolean, has_alt = Boolean, has_super = Boolean }
--: PictureData = { kind = terminal.PictureKind, width = Number, height = Number, bytes = watching.Content }
--: Picture = { column = Number, columns = Number, rows = Number, part = terminal.Part, shift_x_pixels = Number, shift_y_pixels = Number, is_below_text = Boolean, data = PictureData }
--: Row = { stretches = List(Stretch), shown_columns = Number, goes_on = Boolean, marks = List(terminal.Mark), pictures = List(Picture) }
--: Line = { stretches = List(Stretch), columns = Number, marks = List(terminal.Mark) }
--: Screen = { columns = Number, rows = List(Row), cursor = Optional(terminal.Cursor), title = watching.Content, directory = watching.Content, is_whole_page = Boolean, takes_pointer = Boolean, takes_wheel = Boolean, knows_pasting = Boolean, colors = terminal.ChangedColors, waits_for = Optional(terminal.Awaited), progress = Optional(terminal.Progress), ending = Optional(terminal.Ending) }
--: Seen = { is = "seen", screen = Screen }
--: Notified = { is = "notified", title = watching.Content, text = watching.Content }
--: WantsToCopy = { is = "wants to copy", text = watching.Content }
--: Happening = OneOf(Seen, terminal.Rang, Notified, terminal.CommandEnded, WantsToCopy)
--: Typed = {  }
--: Paste = { text = watching.Content, may_run_lines = Boolean }
--: Variable = { name = String }
--: NewTerminal = { name = String, words = List(String), directory = String, environment = List(Variable), size = terminal.Size, unclear_codes = List(terminal.UnclearCode) }
--: History_list_lines = { does = "terminal.History.list_lines", on = terminal.History, part = Number, result = Optional(results.Result(watching.SomeOf(Line))) }
--: History_forget = { does = "terminal.History.forget", on = terminal.History, result = Optional(results.Result(results.Nothing)) }
--: Terminal_follow = { does = "terminal.Terminal.follow", on = terminal.Terminal, heard = Optional(watching.Heard(Happening)) }
--: Terminal_read_screen = { does = "terminal.Terminal.read_screen", on = terminal.Terminal, result = Optional(results.Result(Screen)) }
--: Terminal_type_text = { does = "terminal.Terminal.type_text", on = terminal.Terminal, given = Typed, result = Optional(results.Result(results.Nothing)) }
--: Terminal_press = { does = "terminal.Terminal.press", on = terminal.Terminal, given = Press, result = Optional(results.Result(results.Nothing)) }
--: Terminal_paste = { does = "terminal.Terminal.paste", on = terminal.Terminal, given = Paste, result = Optional(results.Result(results.Nothing)) }
--: Terminal_tell_focus = { does = "terminal.Terminal.tell_focus", on = terminal.Terminal, given = terminal.Focus, result = Optional(results.Result(results.Nothing)) }
--: Terminal_point = { does = "terminal.Terminal.point", on = terminal.Terminal, given = terminal.Point, result = Optional(results.Result(results.Nothing)) }
--: Terminal_resize = { does = "terminal.Terminal.resize", on = terminal.Terminal, given = terminal.Size, result = Optional(results.Result(results.Nothing)) }
--: Terminal_rename = { does = "terminal.Terminal.rename", on = terminal.Terminal, given = String, result = Optional(results.Result(results.Nothing)) }
--: Terminal_ask_to_end = { does = "terminal.Terminal.ask_to_end", on = terminal.Terminal, result = Optional(results.Result(results.Nothing)) }
--: Terminal_end_now = { does = "terminal.Terminal.end_now", on = terminal.Terminal, result = Optional(results.Result(results.Nothing)) }
--: Terminal_remove = { does = "terminal.Terminal.remove", on = terminal.Terminal, result = Optional(results.Result(results.Nothing)) }
--: Terminals_list = { does = "terminal.Terminals.list", on = terminal.Terminals, result = Optional(results.Result(List(terminal.Terminal))) }
--: Terminals_start = { does = "terminal.Terminals.start", on = terminal.Terminals, given = NewTerminal, result = Optional(results.Result(terminal.Terminal)) }
--: Terminals_follow_list = { does = "terminal.Terminals.follow_list", on = terminal.Terminals, heard = Optional(watching.Heard(List(terminal.Terminal))) }
--: Call = OneOf(History_list_lines, History_forget, Terminal_follow, Terminal_read_screen, Terminal_type_text, Terminal_press, Terminal_paste, Terminal_tell_focus, Terminal_point, Terminal_resize, Terminal_rename, Terminal_ask_to_end, Terminal_end_now, Terminal_remove, Terminals_list, Terminals_start, Terminals_follow_list)
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { History = Optional(Function({ terminal.History }, {})), Terminal = Optional(Function({ terminal.Terminal }, {})), Terminals = Optional(Function({ terminal.Terminals }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local History_originals = weak_map() --: is(History_originals, Map(terminal.History, terminal.History))
local Terminal_originals = weak_map() --: is(Terminal_originals, Map(terminal.Terminal, terminal.Terminal))
local Terminals_originals = weak_map() --: is(Terminals_originals, Map(terminal.Terminals, terminal.Terminals))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Numbered(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Numbered, { Watcher }, { watching.Kind(terminal.Numbered, terminal.Numbered) })
function texts.Numbered(value)
	--: is(value, terminal.Numbered)
	return watching.fields("Numbered", watching.field("number", watching.number_text(value.number)))
end

function kinds.Exact(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Exact, { Watcher }, { watching.Kind(terminal.Exact, terminal.Exact) })
function texts.Exact(value)
	--: is(value, terminal.Exact)
	return watching.fields("Exact", watching.field("red", watching.number_text(value.red)) .. watching.field("green", watching.number_text(value.green)) .. watching.field("blue", watching.number_text(value.blue)))
end

function kinds.Color(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Color, { Watcher }, { watching.Kind(terminal.Color, terminal.Color) })
function texts.Color(value)
	--: is(value, terminal.Color)
		if value.is == "numbered" then return texts.Numbered(value)
		else return texts.Exact(value) end
end

function kinds.Underline(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Underline, { Watcher }, { watching.Kind(terminal.Underline, terminal.Underline) })
function texts.Underline(value)
	--: is(value, terminal.Underline)
	return watching.quoted(value)
end

function kinds.Look(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Look)
		local own = { is_bold = value.is_bold, is_faint = value.is_faint, is_italic = value.is_italic, underline = value.underline, is_blinking = value.is_blinking, is_inverse = value.is_inverse, is_hidden = value.is_hidden, is_struck = value.is_struck, is_overlined = value.is_overlined, text_color = value.text_color, back_color = value.back_color, underline_color = value.underline_color, link = watching.optional(watching.content(keeps(watcher, "Look.link"))).note(value.link) } --: is(own, Look)
		return own
	end
	--: is_function(note, { terminal.Look }, { Look })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Look, { Watcher }, { watching.Kind(terminal.Look, Look) })
function texts.Look(value)
	--: is(value, Look)
	return watching.fields("Look", watching.field("is_bold", watching.boolean_text(value.is_bold)) .. watching.field("is_faint", watching.boolean_text(value.is_faint)) .. watching.field("is_italic", watching.boolean_text(value.is_italic)) .. watching.field("underline", texts.Underline(value.underline)) .. watching.field("is_blinking", watching.boolean_text(value.is_blinking)) .. watching.field("is_inverse", watching.boolean_text(value.is_inverse)) .. watching.field("is_hidden", watching.boolean_text(value.is_hidden)) .. watching.field("is_struck", watching.boolean_text(value.is_struck)) .. watching.field("is_overlined", watching.boolean_text(value.is_overlined)) .. watching.field("text_color", watching.optional_text(texts.Color)(value.text_color)) .. watching.field("back_color", watching.optional_text(texts.Color)(value.back_color)) .. watching.field("underline_color", watching.optional_text(texts.Color)(value.underline_color)) .. watching.field("link", watching.optional_text(watching.content_text)(value.link)))
end

function kinds.MarkKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.MarkKind, { Watcher }, { watching.Kind(terminal.MarkKind, terminal.MarkKind) })
function texts.MarkKind(value)
	--: is(value, terminal.MarkKind)
	return watching.quoted(value)
end

function kinds.Mark(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Mark, { Watcher }, { watching.Kind(terminal.Mark, terminal.Mark) })
function texts.Mark(value)
	--: is(value, terminal.Mark)
	return watching.fields("Mark", watching.field("is", texts.MarkKind(value.is)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("exit_code", watching.optional_text(watching.number_text)(value.exit_code)))
end

function kinds.Part(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Part, { Watcher }, { watching.Kind(terminal.Part, terminal.Part) })
function texts.Part(value)
	--: is(value, terminal.Part)
	return watching.fields("Part", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)))
end

function kinds.Stretch(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Stretch)
		local own = { text = watching.content(keeps(watcher, "Stretch.text")).note(value.text), column = value.column, cells_per_character = value.cells_per_character, is_one_character = value.is_one_character, look = kinds.Look(watcher).note(value.look) } --: is(own, Stretch)
		return own
	end
	--: is_function(note, { terminal.Stretch }, { Stretch })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Stretch, { Watcher }, { watching.Kind(terminal.Stretch, Stretch) })
function texts.Stretch(value)
	--: is(value, Stretch)
	return watching.fields("Stretch", watching.field("text", watching.content_text(value.text)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("cells_per_character", watching.number_text(value.cells_per_character)) .. watching.field("is_one_character", watching.boolean_text(value.is_one_character)) .. watching.field("look", texts.Look(value.look)))
end

function kinds.KeyName(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.KeyName, { Watcher }, { watching.Kind(terminal.KeyName, terminal.KeyName) })
function texts.KeyName(value)
	--: is(value, terminal.KeyName)
	return watching.quoted(value)
end

function kinds.Character(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Character)
		local own = { is = "character" } --: is(own, Character)
		return own
	end
	--: is_function(note, { terminal.Character }, { Character })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Character, { Watcher }, { watching.Kind(terminal.Character, Character) })
function texts.Character(_)
	--: is(_, Character)
	return "Character"
end

function kinds.Named(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Named, { Watcher }, { watching.Kind(terminal.Named, terminal.Named) })
function texts.Named(value)
	--: is(value, terminal.Named)
	return watching.fields("Named", watching.field("name", texts.KeyName(value.name)))
end

function kinds.Key(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Key)
		if value.is == "character" then return kinds.Character(watcher).note(value)
		else return kinds.Named(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Key, { Watcher }, { watching.Kind(terminal.Key, Key) })
function texts.Key(value)
	--: is(value, Key)
		if value.is == "character" then return texts.Character(value)
		else return texts.Named(value) end
end

function kinds.Press(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Press)
		local own = { key = kinds.Key(watcher).note(value.key), has_shift = value.has_shift, has_ctrl = value.has_ctrl, has_alt = value.has_alt, has_super = value.has_super } --: is(own, Press)
		return own
	end
	--: is_function(note, { terminal.Press }, { Press })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Press, { Watcher }, { watching.Kind(terminal.Press, Press) })
function texts.Press(value)
	--: is(value, Press)
	return watching.fields("Press", watching.field("key", texts.Key(value.key)) .. watching.field("has_shift", watching.boolean_text(value.has_shift)) .. watching.field("has_ctrl", watching.boolean_text(value.has_ctrl)) .. watching.field("has_alt", watching.boolean_text(value.has_alt)) .. watching.field("has_super", watching.boolean_text(value.has_super)))
end

function kinds.Button(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Button, { Watcher }, { watching.Kind(terminal.Button, terminal.Button) })
function texts.Button(value)
	--: is(value, terminal.Button)
	return watching.quoted(value)
end

function kinds.PointKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PointKind, { Watcher }, { watching.Kind(terminal.PointKind, terminal.PointKind) })
function texts.PointKind(value)
	--: is(value, terminal.PointKind)
	return watching.quoted(value)
end

function kinds.Point(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Point, { Watcher }, { watching.Kind(terminal.Point, terminal.Point) })
function texts.Point(value)
	--: is(value, terminal.Point)
	return watching.fields("Point", watching.field("is", texts.PointKind(value.is)) .. watching.field("button", watching.optional_text(texts.Button)(value.button)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("row", watching.number_text(value.row)) .. watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("has_shift", watching.boolean_text(value.has_shift)) .. watching.field("has_ctrl", watching.boolean_text(value.has_ctrl)) .. watching.field("has_alt", watching.boolean_text(value.has_alt)))
end

function kinds.Size(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Size, { Watcher }, { watching.Kind(terminal.Size, terminal.Size) })
function texts.Size(value)
	--: is(value, terminal.Size)
	return watching.fields("Size", watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.number_text(value.rows)) .. watching.field("cell_width_pixels", watching.optional_text(watching.number_text)(value.cell_width_pixels)) .. watching.field("cell_height_pixels", watching.optional_text(watching.number_text)(value.cell_height_pixels)))
end

function kinds.PictureKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PictureKind, { Watcher }, { watching.Kind(terminal.PictureKind, terminal.PictureKind) })
function texts.PictureKind(value)
	--: is(value, terminal.PictureKind)
	return watching.quoted(value)
end

function kinds.PictureData(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.PictureData)
		local own = { kind = value.kind, width = value.width, height = value.height, bytes = watching.content(keeps(watcher, "PictureData.bytes")).note(value.bytes) } --: is(own, PictureData)
		return own
	end
	--: is_function(note, { terminal.PictureData }, { PictureData })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.PictureData, { Watcher }, { watching.Kind(terminal.PictureData, PictureData) })
function texts.PictureData(value)
	--: is(value, PictureData)
	return watching.fields("PictureData", watching.field("kind", texts.PictureKind(value.kind)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("bytes", watching.content_text(value.bytes)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Picture)
		local own = { column = value.column, columns = value.columns, rows = value.rows, part = value.part, shift_x_pixels = value.shift_x_pixels, shift_y_pixels = value.shift_y_pixels, is_below_text = value.is_below_text, data = kinds.PictureData(watcher).note(value.data) } --: is(own, Picture)
		return own
	end
	--: is_function(note, { terminal.Picture }, { Picture })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Picture, { Watcher }, { watching.Kind(terminal.Picture, Picture) })
function texts.Picture(value)
	--: is(value, Picture)
	return watching.fields("Picture", watching.field("column", watching.number_text(value.column)) .. watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.number_text(value.rows)) .. watching.field("part", texts.Part(value.part)) .. watching.field("shift_x_pixels", watching.number_text(value.shift_x_pixels)) .. watching.field("shift_y_pixels", watching.number_text(value.shift_y_pixels)) .. watching.field("is_below_text", watching.boolean_text(value.is_below_text)) .. watching.field("data", texts.PictureData(value.data)))
end

function kinds.Row(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Row)
		local own = { stretches = watching.list(kinds.Stretch(watcher)).note(value.stretches), shown_columns = value.shown_columns, goes_on = value.goes_on, marks = value.marks, pictures = watching.list(kinds.Picture(watcher)).note(value.pictures) } --: is(own, Row)
		return own
	end
	--: is_function(note, { terminal.Row }, { Row })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Row, { Watcher }, { watching.Kind(terminal.Row, Row) })
function texts.Row(value)
	--: is(value, Row)
	return watching.fields("Row", watching.field("stretches", watching.list_text(texts.Stretch)(value.stretches)) .. watching.field("shown_columns", watching.number_text(value.shown_columns)) .. watching.field("goes_on", watching.boolean_text(value.goes_on)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)) .. watching.field("pictures", watching.list_text(texts.Picture)(value.pictures)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Line)
		local own = { stretches = watching.list(kinds.Stretch(watcher)).note(value.stretches), columns = value.columns, marks = value.marks } --: is(own, Line)
		return own
	end
	--: is_function(note, { terminal.Line }, { Line })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(terminal.Line, Line) })
function texts.Line(value)
	--: is(value, Line)
	return watching.fields("Line", watching.field("stretches", watching.list_text(texts.Stretch)(value.stretches)) .. watching.field("columns", watching.number_text(value.columns)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)))
end

function kinds.CursorShape(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.CursorShape, { Watcher }, { watching.Kind(terminal.CursorShape, terminal.CursorShape) })
function texts.CursorShape(value)
	--: is(value, terminal.CursorShape)
	return watching.quoted(value)
end

function kinds.Cursor(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Cursor, { Watcher }, { watching.Kind(terminal.Cursor, terminal.Cursor) })
function texts.Cursor(value)
	--: is(value, terminal.Cursor)
	return watching.fields("Cursor", watching.field("column", watching.number_text(value.column)) .. watching.field("row", watching.number_text(value.row)) .. watching.field("shape", texts.CursorShape(value.shape)) .. watching.field("blinks", watching.boolean_text(value.blinks)))
end

function kinds.Returned(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Returned, { Watcher }, { watching.Kind(terminal.Returned, terminal.Returned) })
function texts.Returned(value)
	--: is(value, terminal.Returned)
	return watching.fields("Returned", watching.field("exit_code", watching.number_text(value.exit_code)))
end

function kinds.WasEnded(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.WasEnded, { Watcher }, { watching.Kind(terminal.WasEnded, terminal.WasEnded) })
function texts.WasEnded(value)
	--: is(value, terminal.WasEnded)
	return watching.fields("WasEnded", watching.field("signal", watching.number_text(value.signal)))
end

function kinds.EndUnclear(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.EndUnclear, { Watcher }, { watching.Kind(terminal.EndUnclear, terminal.EndUnclear) })
function texts.EndUnclear(value)
	--: is(value, terminal.EndUnclear)
	return watching.fields("EndUnclear", watching.field("why", watching.quoted(value.why)))
end

function kinds.Ending(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Ending, { Watcher }, { watching.Kind(terminal.Ending, terminal.Ending) })
function texts.Ending(value)
	--: is(value, terminal.Ending)
		if value.is == "returned" then return texts.Returned(value)
		elseif value.is == "was ended" then return texts.WasEnded(value)
		else return texts.EndUnclear(value) end
end

function kinds.PaletteColor(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.PaletteColor, { Watcher }, { watching.Kind(terminal.PaletteColor, terminal.PaletteColor) })
function texts.PaletteColor(value)
	--: is(value, terminal.PaletteColor)
	return watching.fields("PaletteColor", watching.field("number", watching.number_text(value.number)) .. watching.field("red_green_blue", watching.number_text(value.red_green_blue)))
end

function kinds.ChangedColors(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ChangedColors, { Watcher }, { watching.Kind(terminal.ChangedColors, terminal.ChangedColors) })
function texts.ChangedColors(value)
	--: is(value, terminal.ChangedColors)
	return watching.fields("ChangedColors", watching.field("text", watching.optional_text(watching.number_text)(value.text)) .. watching.field("back", watching.optional_text(watching.number_text)(value.back)) .. watching.field("cursor", watching.optional_text(watching.number_text)(value.cursor)) .. watching.field("palette", watching.list_text(texts.PaletteColor)(value.palette)))
end

function kinds.Awaited(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Awaited, { Watcher }, { watching.Kind(terminal.Awaited, terminal.Awaited) })
function texts.Awaited(value)
	--: is(value, terminal.Awaited)
	return watching.quoted(value)
end

function kinds.WayState(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.WayState, { Watcher }, { watching.Kind(terminal.WayState, terminal.WayState) })
function texts.WayState(value)
	--: is(value, terminal.WayState)
	return watching.quoted(value)
end

function kinds.Progress(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Progress, { Watcher }, { watching.Kind(terminal.Progress, terminal.Progress) })
function texts.Progress(value)
	--: is(value, terminal.Progress)
	return watching.fields("Progress", watching.field("state", texts.WayState(value.state)) .. watching.field("percent", watching.optional_text(watching.number_text)(value.percent)))
end

function kinds.Screen(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Screen)
		local own = { columns = value.columns, rows = watching.list(kinds.Row(watcher)).note(value.rows), cursor = value.cursor, title = watching.content(keeps(watcher, "Screen.title")).note(value.title), directory = watching.content(keeps(watcher, "Screen.directory")).note(value.directory), is_whole_page = value.is_whole_page, takes_pointer = value.takes_pointer, takes_wheel = value.takes_wheel, knows_pasting = value.knows_pasting, colors = value.colors, waits_for = value.waits_for, progress = value.progress, ending = value.ending } --: is(own, Screen)
		return own
	end
	--: is_function(note, { terminal.Screen }, { Screen })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Screen, { Watcher }, { watching.Kind(terminal.Screen, Screen) })
function texts.Screen(value)
	--: is(value, Screen)
	return watching.fields("Screen", watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.list_text(texts.Row)(value.rows)) .. watching.field("cursor", watching.optional_text(texts.Cursor)(value.cursor)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("directory", watching.content_text(value.directory)) .. watching.field("is_whole_page", watching.boolean_text(value.is_whole_page)) .. watching.field("takes_pointer", watching.boolean_text(value.takes_pointer)) .. watching.field("takes_wheel", watching.boolean_text(value.takes_wheel)) .. watching.field("knows_pasting", watching.boolean_text(value.knows_pasting)) .. watching.field("colors", texts.ChangedColors(value.colors)) .. watching.field("waits_for", watching.optional_text(texts.Awaited)(value.waits_for)) .. watching.field("progress", watching.optional_text(texts.Progress)(value.progress)) .. watching.field("ending", watching.optional_text(texts.Ending)(value.ending)))
end

function kinds.Seen(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Seen)
		local own = { is = "seen", screen = kinds.Screen(watcher).note(value.screen) } --: is(own, Seen)
		return own
	end
	--: is_function(note, { terminal.Seen }, { Seen })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Seen, { Watcher }, { watching.Kind(terminal.Seen, Seen) })
function texts.Seen(value)
	--: is(value, Seen)
	return watching.fields("Seen", watching.field("screen", texts.Screen(value.screen)))
end

function kinds.Rang(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Rang, { Watcher }, { watching.Kind(terminal.Rang, terminal.Rang) })
function texts.Rang(_)
	--: is(_, terminal.Rang)
	return "Rang"
end

function kinds.Notified(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Notified)
		local own = { is = "notified", title = watching.content(keeps(watcher, "Notified.title")).note(value.title), text = watching.content(keeps(watcher, "Notified.text")).note(value.text) } --: is(own, Notified)
		return own
	end
	--: is_function(note, { terminal.Notified }, { Notified })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Notified, { Watcher }, { watching.Kind(terminal.Notified, Notified) })
function texts.Notified(value)
	--: is(value, Notified)
	return watching.fields("Notified", watching.field("title", watching.content_text(value.title)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.CommandEnded(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.CommandEnded, { Watcher }, { watching.Kind(terminal.CommandEnded, terminal.CommandEnded) })
function texts.CommandEnded(value)
	--: is(value, terminal.CommandEnded)
	return watching.fields("CommandEnded", watching.field("exit_code", watching.optional_text(watching.number_text)(value.exit_code)))
end

function kinds.WantsToCopy(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.WantsToCopy)
		local own = { is = "wants to copy", text = watching.content(keeps(watcher, "WantsToCopy.text")).note(value.text) } --: is(own, WantsToCopy)
		return own
	end
	--: is_function(note, { terminal.WantsToCopy }, { WantsToCopy })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.WantsToCopy, { Watcher }, { watching.Kind(terminal.WantsToCopy, WantsToCopy) })
function texts.WantsToCopy(value)
	--: is(value, WantsToCopy)
	return watching.fields("WantsToCopy", watching.field("text", watching.content_text(value.text)))
end

function kinds.Focus(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Focus, { Watcher }, { watching.Kind(terminal.Focus, terminal.Focus) })
function texts.Focus(value)
	--: is(value, terminal.Focus)
	return watching.fields("Focus", watching.field("is_in_front", watching.boolean_text(value.is_in_front)))
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Happening)
		if value.is == "seen" then return kinds.Seen(watcher).note(value)
		elseif value.is == "rang" then return kinds.Rang(watcher).note(value)
		elseif value.is == "notified" then return kinds.Notified(watcher).note(value)
		elseif value.is == "command ended" then return kinds.CommandEnded(watcher).note(value)
		else return kinds.WantsToCopy(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Happening, { Watcher }, { watching.Kind(terminal.Happening, Happening) })
function texts.Happening(value)
	--: is(value, Happening)
		if value.is == "seen" then return texts.Seen(value)
		elseif value.is == "rang" then return texts.Rang(value)
		elseif value.is == "notified" then return texts.Notified(value)
		elseif value.is == "command ended" then return texts.CommandEnded(value)
		else return texts.WantsToCopy(value) end
end

function kinds.Typed(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Typed)
		local own = {  } --: is(own, Typed)
		return own
	end
	--: is_function(note, { terminal.Typed }, { Typed })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Typed, { Watcher }, { watching.Kind(terminal.Typed, Typed) })
function texts.Typed(_)
	--: is(_, Typed)
	return "Typed"
end

function kinds.Paste(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Paste)
		local own = { text = watching.content(keeps(watcher, "Paste.text")).note(value.text), may_run_lines = value.may_run_lines } --: is(own, Paste)
		return own
	end
	--: is_function(note, { terminal.Paste }, { Paste })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Paste, { Watcher }, { watching.Kind(terminal.Paste, Paste) })
function texts.Paste(value)
	--: is(value, Paste)
	return watching.fields("Paste", watching.field("text", watching.content_text(value.text)) .. watching.field("may_run_lines", watching.boolean_text(value.may_run_lines)))
end

function kinds.History(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, terminal.History)
		return History_originals[value] or value
	end
	--: is_function(unwrap, { terminal.History }, { terminal.History })
	local function wrap(value)
		--: is(value, terminal.History)
		local own_list_lines = value.list_lines
		local own_forget = value.forget
		local kept = {} --: is(kept, List(terminal.History))
		local function on() return kept[1] or value end
		local wrapped = {
			list_lines = watching.listed(own_list_lines, kinds.Line(watcher), watcher.began, function(part, result)
				local call = { does = "terminal.History.list_lines", on = on(), part = part, result = result } --: is(call, History_list_lines)
				return call
			end, 1),
			forget = own_forget and watching.called(own_forget, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.History.forget", on = on(), result = result } --: is(call, History_forget)
				return call
			end) or nil,
		} --: is(wrapped, terminal.History)
		kept[1] = wrapped
		History_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { terminal.History }, { terminal.History })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.History, { Watcher }, { watching.Kind(terminal.History, terminal.History) })
function texts.History(_)
	--: is(_, terminal.History)
	return "History"
end
function walks.History(value, visitor)
	--: is(value, terminal.History)
	--: is(visitor, Visitor)
	local take = visitor.History
	if take then take(value) end
end

function kinds.Terminal(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, terminal.Terminal)
		return Terminal_originals[value] or value
	end
	--: is_function(unwrap, { terminal.Terminal }, { terminal.Terminal })
	local function wrap(value)
		--: is(value, terminal.Terminal)
		local own_follow = value.follow
		local own_read_screen = value.read_screen
		local own_type_text = value.type_text
		local own_press = value.press
		local own_paste = value.paste
		local own_tell_focus = value.tell_focus
		local own_point = value.point
		local own_resize = value.resize
		local own_rename = value.rename
		local own_ask_to_end = value.ask_to_end
		local own_end_now = value.end_now
		local own_remove = value.remove
		local kept = {} --: is(kept, List(terminal.Terminal))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.Terminal(watcher)),
			follow = watching.followed(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "terminal.Terminal.follow", on = on(), heard = heard } --: is(call, Terminal_follow)
				return call
			end),
			read_screen = watching.called(own_read_screen, kinds.Screen(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminal.read_screen", on = on(), result = result } --: is(call, Terminal_read_screen)
				return call
			end),
			type_text = function(given, told)
			local given_noted = kinds.Typed(watcher).note(given)
			return watching.called(function(own_told) return own_type_text(kinds.Typed(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.type_text", on = on(), given = given_noted, result = result } --: is(call, Terminal_type_text)
				return call
			end)(told)
		end,
			press = function(given, told)
			local given_noted = kinds.Press(watcher).note(given)
			return watching.called(function(own_told) return own_press(kinds.Press(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.press", on = on(), given = given_noted, result = result } --: is(call, Terminal_press)
				return call
			end)(told)
		end,
			paste = function(given, told)
			local given_noted = kinds.Paste(watcher).note(given)
			return watching.called(function(own_told) return own_paste(kinds.Paste(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.paste", on = on(), given = given_noted, result = result } --: is(call, Terminal_paste)
				return call
			end)(told)
		end,
			tell_focus = own_tell_focus and function(given, told)
			local given_noted = kinds.Focus(watcher).note(given)
			return watching.called(function(own_told) return own_tell_focus(kinds.Focus(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.tell_focus", on = on(), given = given_noted, result = result } --: is(call, Terminal_tell_focus)
				return call
			end)(told)
		end or nil,
			point = own_point and function(given, told)
			local given_noted = kinds.Point(watcher).note(given)
			return watching.called(function(own_told) return own_point(kinds.Point(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.point", on = on(), given = given_noted, result = result } --: is(call, Terminal_point)
				return call
			end)(told)
		end or nil,
			resize = own_resize and function(given, told)
			local given_noted = kinds.Size(watcher).note(given)
			return watching.called(function(own_told) return own_resize(kinds.Size(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.resize", on = on(), given = given_noted, result = result } --: is(call, Terminal_resize)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = watching.text.note(given)
			return watching.called(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.rename", on = on(), given = given_noted, result = result } --: is(call, Terminal_rename)
				return call
			end)(told)
		end or nil,
			ask_to_end = watching.called(own_ask_to_end, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.ask_to_end", on = on(), result = result } --: is(call, Terminal_ask_to_end)
				return call
			end),
			end_now = watching.called(own_end_now, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.end_now", on = on(), result = result } --: is(call, Terminal_end_now)
				return call
			end),
			remove = watching.called(own_remove, watching.nothing, watcher.began, function(result)
				local call = { does = "terminal.Terminal.remove", on = on(), result = result } --: is(call, Terminal_remove)
				return call
			end),
			history = watching.optional(kinds.History(watcher)).wrap(value.history),
		} --: is(wrapped, terminal.Terminal)
		kept[1] = wrapped
		Terminal_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { terminal.Terminal }, { terminal.Terminal })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Terminal, { Watcher }, { watching.Kind(terminal.Terminal, terminal.Terminal) })
function texts.Terminal(value)
	--: is(value, terminal.Terminal)
	return watching.fields("Terminal", watching.field("name", watching.quoted(value.name)) .. watching.field("history", watching.optional_text(texts.History)(value.history)))
end
function walks.Terminal(value, visitor)
	--: is(value, terminal.Terminal)
	--: is(visitor, Visitor)
	local take = visitor.Terminal
	if take then take(value) end
	watching.walk_optional(walks.History)(value.history, visitor)
end

function kinds.Variable(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.Variable)
		local own = { name = value.name } --: is(own, Variable)
		return own
	end
	--: is_function(note, { terminal.Variable }, { Variable })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Variable, { Watcher }, { watching.Kind(terminal.Variable, Variable) })
function texts.Variable(value)
	--: is(value, Variable)
	return watching.fields("Variable", watching.field("name", watching.quoted(value.name)))
end

function kinds.UnclearCode(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.UnclearCode, { Watcher }, { watching.Kind(terminal.UnclearCode, terminal.UnclearCode) })
function texts.UnclearCode(value)
	--: is(value, terminal.UnclearCode)
	return watching.fields("UnclearCode", watching.field("exit_code", watching.number_text(value.exit_code)) .. watching.field("why", watching.quoted(value.why)))
end

function kinds.NewTerminal(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, terminal.NewTerminal)
		local own = { name = value.name, words = value.words, directory = value.directory, environment = watching.list(kinds.Variable(watcher)).note(value.environment), size = value.size, unclear_codes = value.unclear_codes } --: is(own, NewTerminal)
		return own
	end
	--: is_function(note, { terminal.NewTerminal }, { NewTerminal })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewTerminal, { Watcher }, { watching.Kind(terminal.NewTerminal, NewTerminal) })
function texts.NewTerminal(value)
	--: is(value, NewTerminal)
	return watching.fields("NewTerminal", watching.field("name", watching.quoted(value.name)) .. watching.field("words", watching.list_text(watching.quoted)(value.words)) .. watching.field("directory", watching.quoted(value.directory)) .. watching.field("environment", watching.list_text(texts.Variable)(value.environment)) .. watching.field("size", texts.Size(value.size)) .. watching.field("unclear_codes", watching.list_text(texts.UnclearCode)(value.unclear_codes)))
end

function kinds.Terminals(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, terminal.Terminals)
		return Terminals_originals[value] or value
	end
	--: is_function(unwrap, { terminal.Terminals }, { terminal.Terminals })
	local function wrap(value)
		--: is(value, terminal.Terminals)
		local own_list = value.list
		local own_start = value.start
		local own_follow_list = value.follow_list
		local kept = {} --: is(kept, List(terminal.Terminals))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.called(own_list, watching.list(kinds.Terminal(watcher)), watcher.began, function(result)
				local call = { does = "terminal.Terminals.list", on = on(), result = result } --: is(call, Terminals_list)
				return call
			end),
			start = function(given, told)
			local given_noted = kinds.NewTerminal(watcher).note(given)
			return watching.called(function(own_told) return own_start(kinds.NewTerminal(watcher).unwrap(given), own_told) end, kinds.Terminal(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminals.start", on = on(), given = given_noted, result = result } --: is(call, Terminals_start)
				return call
			end)(told)
		end,
			follow_list = watching.followed(own_follow_list, watching.list(kinds.Terminal(watcher)), watcher.began, function(heard)
				local call = { does = "terminal.Terminals.follow_list", on = on(), heard = heard } --: is(call, Terminals_follow_list)
				return call
			end),
		} --: is(wrapped, terminal.Terminals)
		kept[1] = wrapped
		Terminals_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { terminal.Terminals }, { terminal.Terminals })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Terminals, { Watcher }, { watching.Kind(terminal.Terminals, terminal.Terminals) })
function texts.Terminals(_)
	--: is(_, terminal.Terminals)
	return "Terminals"
end
function walks.Terminals(value, visitor)
	--: is(value, terminal.Terminals)
	--: is(visitor, Visitor)
	local take = visitor.Terminals
	if take then take(value) end
end

function M.History(value, watcher)
	--: is(value, terminal.History)
	--: is(watcher, Watcher)
	return kinds.History(watcher).wrap(value)
end
--: is_function(M.History, { terminal.History, Watcher }, { terminal.History })

function M.Terminal(value, watcher)
	--: is(value, terminal.Terminal)
	--: is(watcher, Watcher)
	return kinds.Terminal(watcher).wrap(value)
end
--: is_function(M.Terminal, { terminal.Terminal, Watcher }, { terminal.Terminal })

function M.Terminals(value, watcher)
	--: is(value, terminal.Terminals)
	--: is(watcher, Watcher)
	return kinds.Terminals(watcher).wrap(value)
end
--: is_function(M.Terminals, { terminal.Terminals, Watcher }, { terminal.Terminals })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "terminal.History.list_lines" then
		walks.History(call.on, visitor)
	elseif call.does == "terminal.History.forget" then
		walks.History(call.on, visitor)
	elseif call.does == "terminal.Terminal.follow" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.read_screen" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.type_text" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.press" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.paste" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.tell_focus" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.point" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.resize" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.rename" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.ask_to_end" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.end_now" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminal.remove" then
		walks.Terminal(call.on, visitor)
	elseif call.does == "terminal.Terminals.list" then
		walks.Terminals(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Terminal))(call.result, visitor)
	elseif call.does == "terminal.Terminals.start" then
		walks.Terminals(call.on, visitor)
		watching.walk_result(walks.Terminal)(call.result, visitor)
	else
		walks.Terminals(call.on, visitor)
		watching.walk_heard(watching.walk_list(walks.Terminal))(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "terminal.History.list_lines" then
		return texts.History(call.on) .. ": list_lines(part " .. call.part .. ")" .. watching.result_text(watching.some_text(texts.Line))(call.result)
	elseif call.does == "terminal.History.forget" then
		return texts.History(call.on) .. ": forget()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.follow" then
		return texts.Terminal(call.on) .. ": follow()" .. watching.heard_text(texts.Happening)(call.heard)
	elseif call.does == "terminal.Terminal.read_screen" then
		return texts.Terminal(call.on) .. ": read_screen()" .. watching.result_text(texts.Screen)(call.result)
	elseif call.does == "terminal.Terminal.type_text" then
		return texts.Terminal(call.on) .. ": type_text(" .. texts.Typed(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.press" then
		return texts.Terminal(call.on) .. ": press(" .. texts.Press(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.paste" then
		return texts.Terminal(call.on) .. ": paste(" .. texts.Paste(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.tell_focus" then
		return texts.Terminal(call.on) .. ": tell_focus(" .. texts.Focus(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.point" then
		return texts.Terminal(call.on) .. ": point(" .. texts.Point(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.resize" then
		return texts.Terminal(call.on) .. ": resize(" .. texts.Size(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.rename" then
		return texts.Terminal(call.on) .. ": rename(" .. watching.quoted(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.ask_to_end" then
		return texts.Terminal(call.on) .. ": ask_to_end()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.end_now" then
		return texts.Terminal(call.on) .. ": end_now()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminal.remove" then
		return texts.Terminal(call.on) .. ": remove()" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "terminal.Terminals.list" then
		return texts.Terminals(call.on) .. ": list()" .. watching.result_text(watching.list_text(texts.Terminal))(call.result)
	elseif call.does == "terminal.Terminals.start" then
		return texts.Terminals(call.on) .. ": start(" .. texts.NewTerminal(call.given) .. ")" .. watching.result_text(texts.Terminal)(call.result)
	else
		return texts.Terminals(call.on) .. ": follow_list()" .. watching.heard_text(watching.list_text(texts.Terminal))(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
