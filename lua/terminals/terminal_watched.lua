-- From lua/terminals/terminal.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local terminal = require("terminals.terminal")
local results = require("results")
local watching = require("watching")

--: Place = OneOf("Look.link", "Notified.text", "Notified.title", "Paste.text", "PictureData.bytes", "Screen.directory", "Screen.title", "Stretch.text", "WantsToCopy.text")
--: Look = { is_bold = Boolean, is_faint = Boolean, is_italic = Boolean, underline = terminal.Underline, is_blinking = Boolean, is_inverse = Boolean, is_hidden = Boolean, is_struck = Boolean, is_overlined = Boolean, text_color = Optional(terminal.Color), back_color = Optional(terminal.Color), underline_color = Optional(terminal.Color), link = Optional(watching.Content) }
--: Stretch = { text = watching.Content, column = Number, cells_per_character = Number, is_one_character = Boolean, look = Look }
--: Character = { discriminator = "character" }
--: Key = OneOf(Character, terminal.Named)
--: Press = { key = Key, has_shift = Boolean, has_ctrl = Boolean, has_alt = Boolean, has_super = Boolean }
--: PictureData = { kind = terminal.PictureKind, width = Number, height = Number, bytes = watching.Content }
--: Picture = { column = Number, columns = Number, rows = Number, part = terminal.Part, shift_x_pixels = Number, shift_y_pixels = Number, is_below_text = Boolean, data = PictureData }
--: Row = { stretches = List(Stretch), shown_columns = Number, goes_on = Boolean, marks = List(terminal.Mark), pictures = List(Picture) }
--: Line = { stretches = List(Stretch), columns = Number, marks = List(terminal.Mark) }
--: Screen = { columns = Number, rows = List(Row), cursor = Optional(terminal.Cursor), title = watching.Content, directory = watching.Content, is_whole_page = Boolean, takes_pointer = Boolean, takes_wheel = Boolean, knows_pasting = Boolean, colors = terminal.ChangedColors, waits_for = Optional(terminal.Awaited), progress = Optional(terminal.Progress), ending = Optional(terminal.ExitStatus) }
--: Seen = { discriminator = "seen", screen = Screen }
--: Notified = { discriminator = "notified", title = watching.Content, text = watching.Content }
--: WantsToCopy = { discriminator = "wants to copy", text = watching.Content }
--: Happening = OneOf(Seen, terminal.Rang, Notified, terminal.CommandEnded, WantsToCopy)
--: Typed = {  }
--: Paste = { text = watching.Content, may_run_lines = Boolean }
--: Variable = { name = String }
--: NewTerminal = { name = String, program_and_arguments = List(String), directory = String, environment = List(Variable), size = terminal.Size, unclear_codes = List(terminal.UnclearCode) }
--: History_list_lines = { does = "terminal.History.list_lines", on = terminal.History, part = Number, result = Optional(results.Result(watching.ObservedListPage(Line))) }
--: History_forget = { does = "terminal.History.forget", on = terminal.History, result = Optional(results.Result(results.NoValue)) }
--: Terminal_follow = { does = "terminal.Terminal.follow", on = terminal.Terminal, heard = Optional(watching.SubscriptionEvent(Happening)) }
--: Terminal_read_screen = { does = "terminal.Terminal.read_screen", on = terminal.Terminal, result = Optional(results.Result(Screen)) }
--: Terminal_type_text = { does = "terminal.Terminal.type_text", on = terminal.Terminal, given = Typed, result = Optional(results.Result(results.NoValue)) }
--: Terminal_press = { does = "terminal.Terminal.press", on = terminal.Terminal, given = Press, result = Optional(results.Result(results.NoValue)) }
--: Terminal_paste = { does = "terminal.Terminal.paste", on = terminal.Terminal, given = Paste, result = Optional(results.Result(results.NoValue)) }
--: Terminal_tell_focus = { does = "terminal.Terminal.tell_focus", on = terminal.Terminal, given = terminal.Focus, result = Optional(results.Result(results.NoValue)) }
--: Terminal_point = { does = "terminal.Terminal.point", on = terminal.Terminal, given = terminal.Point, result = Optional(results.Result(results.NoValue)) }
--: Terminal_resize = { does = "terminal.Terminal.resize", on = terminal.Terminal, given = terminal.Size, result = Optional(results.Result(results.NoValue)) }
--: Terminal_rename = { does = "terminal.Terminal.rename", on = terminal.Terminal, given = String, result = Optional(results.Result(results.NoValue)) }
--: Terminal_ask_to_end = { does = "terminal.Terminal.ask_to_end", on = terminal.Terminal, result = Optional(results.Result(results.NoValue)) }
--: Terminal_kill_process = { does = "terminal.Terminal.kill_process", on = terminal.Terminal, result = Optional(results.Result(results.NoValue)) }
--: Terminal_remove = { does = "terminal.Terminal.remove", on = terminal.Terminal, result = Optional(results.Result(results.NoValue)) }
--: Terminals_list = { does = "terminal.Terminals.list", on = terminal.Terminals, result = Optional(results.Result(List(terminal.Terminal))) }
--: Terminals_start = { does = "terminal.Terminals.start", on = terminal.Terminals, given = NewTerminal, result = Optional(results.Result(terminal.Terminal)) }
--: Terminals_follow_list = { does = "terminal.Terminals.follow_list", on = terminal.Terminals, heard = Optional(watching.SubscriptionEvent(List(terminal.Terminal))) }
--: Call = OneOf(History_list_lines, History_forget, Terminal_follow, Terminal_read_screen, Terminal_type_text, Terminal_press, Terminal_paste, Terminal_tell_focus, Terminal_point, Terminal_resize, Terminal_rename, Terminal_ask_to_end, Terminal_kill_process, Terminal_remove, Terminals_list, Terminals_start, Terminals_follow_list)
--: Watcher = { began = watching.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { History = Optional(Function({ terminal.History }, {})), Terminal = Optional(Function({ terminal.Terminal }, {})), Terminals = Optional(Function({ terminal.Terminals }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local History_originals = weak_map() --: is(History_originals, Map(terminal.History, terminal.History))
local Terminal_originals = weak_map() --: is(Terminal_originals, Map(terminal.Terminal, terminal.Terminal))
local Terminals_originals = weak_map() --: is(Terminals_originals, Map(terminal.Terminals, terminal.Terminals))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Numbered(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Numbered, terminal.Numbered))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Numbered(value)
	--: is(value, terminal.Numbered)
	--: returns(String)
	return watching.fields("Numbered", watching.field("number", watching.number_text(value.number)))
end

function kinds.Exact(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Exact, terminal.Exact))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Exact(value)
	--: is(value, terminal.Exact)
	--: returns(String)
	return watching.fields("Exact", watching.field("red", watching.number_text(value.red)) .. watching.field("green", watching.number_text(value.green)) .. watching.field("blue", watching.number_text(value.blue)))
end

function kinds.Color(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Color, terminal.Color))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Color(value)
	--: is(value, terminal.Color)
	--: returns(String)
		if value.discriminator == "numbered" then return texts.Numbered(value)
		else return texts.Exact(value) end
end

function kinds.Underline(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Underline, terminal.Underline))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Underline(value)
	--: is(value, terminal.Underline)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Look(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Look, Look))
	local function create_observed_value(value)
		--: is(value, terminal.Look)
		--: returns(Look)
		local own = { is_bold = value.is_bold, is_faint = value.is_faint, is_italic = value.is_italic, underline = value.underline, is_blinking = value.is_blinking, is_inverse = value.is_inverse, is_hidden = value.is_hidden, is_struck = value.is_struck, is_overlined = value.is_overlined, text_color = value.text_color, back_color = value.back_color, underline_color = value.underline_color, link = watching.optional(watching.content(keeps(watcher, "Look.link"))).create_observed_value(value.link) } --: is(own, Look)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Look(value)
	--: is(value, Look)
	--: returns(String)
	return watching.fields("Look", watching.field("is_bold", watching.boolean_text(value.is_bold)) .. watching.field("is_faint", watching.boolean_text(value.is_faint)) .. watching.field("is_italic", watching.boolean_text(value.is_italic)) .. watching.field("underline", texts.Underline(value.underline)) .. watching.field("is_blinking", watching.boolean_text(value.is_blinking)) .. watching.field("is_inverse", watching.boolean_text(value.is_inverse)) .. watching.field("is_hidden", watching.boolean_text(value.is_hidden)) .. watching.field("is_struck", watching.boolean_text(value.is_struck)) .. watching.field("is_overlined", watching.boolean_text(value.is_overlined)) .. watching.field("text_color", watching.optional_text(texts.Color)(value.text_color)) .. watching.field("back_color", watching.optional_text(texts.Color)(value.back_color)) .. watching.field("underline_color", watching.optional_text(texts.Color)(value.underline_color)) .. watching.field("link", watching.optional_text(watching.content_text)(value.link)))
end

function kinds.MarkKind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.MarkKind, terminal.MarkKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MarkKind(value)
	--: is(value, terminal.MarkKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Mark(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Mark, terminal.Mark))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Mark(value)
	--: is(value, terminal.Mark)
	--: returns(String)
	return watching.fields("Mark", watching.field("discriminator", texts.MarkKind(value.discriminator)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("exit_code", watching.optional_text(watching.number_text)(value.exit_code)))
end

function kinds.Part(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Part, terminal.Part))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Part(value)
	--: is(value, terminal.Part)
	--: returns(String)
	return watching.fields("Part", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)))
end

function kinds.Stretch(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Stretch, Stretch))
	local function create_observed_value(value)
		--: is(value, terminal.Stretch)
		--: returns(Stretch)
		local own = { text = watching.content(keeps(watcher, "Stretch.text")).create_observed_value(value.text), column = value.column, cells_per_character = value.cells_per_character, is_one_character = value.is_one_character, look = kinds.Look(watcher).create_observed_value(value.look) } --: is(own, Stretch)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Stretch(value)
	--: is(value, Stretch)
	--: returns(String)
	return watching.fields("Stretch", watching.field("text", watching.content_text(value.text)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("cells_per_character", watching.number_text(value.cells_per_character)) .. watching.field("is_one_character", watching.boolean_text(value.is_one_character)) .. watching.field("look", texts.Look(value.look)))
end

function kinds.KeyName(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.KeyName, terminal.KeyName))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.KeyName(value)
	--: is(value, terminal.KeyName)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Character(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Character, Character))
	local function create_observed_value(value)
		--: is(value, terminal.Character)
		--: returns(Character)
		local own = { discriminator = "character" } --: is(own, Character)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Character(_)
	--: is(_, Character)
	--: returns(String)
	return "Character"
end

function kinds.Named(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Named, terminal.Named))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Named(value)
	--: is(value, terminal.Named)
	--: returns(String)
	return watching.fields("Named", watching.field("name", texts.KeyName(value.name)))
end

function kinds.Key(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Key, Key))
	local function create_observed_value(value)
		--: is(value, terminal.Key)
		--: returns(Key)
		if value.discriminator == "character" then return kinds.Character(watcher).create_observed_value(value)
		else return kinds.Named(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Key(value)
	--: is(value, Key)
	--: returns(String)
		if value.discriminator == "character" then return texts.Character(value)
		else return texts.Named(value) end
end

function kinds.Press(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Press, Press))
	local function create_observed_value(value)
		--: is(value, terminal.Press)
		--: returns(Press)
		local own = { key = kinds.Key(watcher).create_observed_value(value.key), has_shift = value.has_shift, has_ctrl = value.has_ctrl, has_alt = value.has_alt, has_super = value.has_super } --: is(own, Press)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Press(value)
	--: is(value, Press)
	--: returns(String)
	return watching.fields("Press", watching.field("key", texts.Key(value.key)) .. watching.field("has_shift", watching.boolean_text(value.has_shift)) .. watching.field("has_ctrl", watching.boolean_text(value.has_ctrl)) .. watching.field("has_alt", watching.boolean_text(value.has_alt)) .. watching.field("has_super", watching.boolean_text(value.has_super)))
end

function kinds.Button(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Button, terminal.Button))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Button(value)
	--: is(value, terminal.Button)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.PointKind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.PointKind, terminal.PointKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PointKind(value)
	--: is(value, terminal.PointKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Point(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Point, terminal.Point))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Point(value)
	--: is(value, terminal.Point)
	--: returns(String)
	return watching.fields("Point", watching.field("discriminator", texts.PointKind(value.discriminator)) .. watching.field("button", watching.optional_text(texts.Button)(value.button)) .. watching.field("column", watching.number_text(value.column)) .. watching.field("row", watching.number_text(value.row)) .. watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("has_shift", watching.boolean_text(value.has_shift)) .. watching.field("has_ctrl", watching.boolean_text(value.has_ctrl)) .. watching.field("has_alt", watching.boolean_text(value.has_alt)))
end

function kinds.Size(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Size, terminal.Size))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Size(value)
	--: is(value, terminal.Size)
	--: returns(String)
	return watching.fields("Size", watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.number_text(value.rows)) .. watching.field("cell_width_pixels", watching.optional_text(watching.number_text)(value.cell_width_pixels)) .. watching.field("cell_height_pixels", watching.optional_text(watching.number_text)(value.cell_height_pixels)))
end

function kinds.PictureKind(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.PictureKind, terminal.PictureKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureKind(value)
	--: is(value, terminal.PictureKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.PictureData(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.PictureData, PictureData))
	local function create_observed_value(value)
		--: is(value, terminal.PictureData)
		--: returns(PictureData)
		local own = { kind = value.kind, width = value.width, height = value.height, bytes = watching.content(keeps(watcher, "PictureData.bytes")).create_observed_value(value.bytes) } --: is(own, PictureData)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureData(value)
	--: is(value, PictureData)
	--: returns(String)
	return watching.fields("PictureData", watching.field("kind", texts.PictureKind(value.kind)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("bytes", watching.content_text(value.bytes)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, terminal.Picture)
		--: returns(Picture)
		local own = { column = value.column, columns = value.columns, rows = value.rows, part = value.part, shift_x_pixels = value.shift_x_pixels, shift_y_pixels = value.shift_y_pixels, is_below_text = value.is_below_text, data = kinds.PictureData(watcher).create_observed_value(value.data) } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return watching.fields("Picture", watching.field("column", watching.number_text(value.column)) .. watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.number_text(value.rows)) .. watching.field("part", texts.Part(value.part)) .. watching.field("shift_x_pixels", watching.number_text(value.shift_x_pixels)) .. watching.field("shift_y_pixels", watching.number_text(value.shift_y_pixels)) .. watching.field("is_below_text", watching.boolean_text(value.is_below_text)) .. watching.field("data", texts.PictureData(value.data)))
end

function kinds.Row(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Row, Row))
	local function create_observed_value(value)
		--: is(value, terminal.Row)
		--: returns(Row)
		local own = { stretches = watching.list(kinds.Stretch(watcher)).create_observed_value(value.stretches), shown_columns = value.shown_columns, goes_on = value.goes_on, marks = value.marks, pictures = watching.list(kinds.Picture(watcher)).create_observed_value(value.pictures) } --: is(own, Row)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Row(value)
	--: is(value, Row)
	--: returns(String)
	return watching.fields("Row", watching.field("stretches", watching.list_text(texts.Stretch)(value.stretches)) .. watching.field("shown_columns", watching.number_text(value.shown_columns)) .. watching.field("goes_on", watching.boolean_text(value.goes_on)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)) .. watching.field("pictures", watching.list_text(texts.Picture)(value.pictures)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Line, Line))
	local function create_observed_value(value)
		--: is(value, terminal.Line)
		--: returns(Line)
		local own = { stretches = watching.list(kinds.Stretch(watcher)).create_observed_value(value.stretches), columns = value.columns, marks = value.marks } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return watching.fields("Line", watching.field("stretches", watching.list_text(texts.Stretch)(value.stretches)) .. watching.field("columns", watching.number_text(value.columns)) .. watching.field("marks", watching.list_text(texts.Mark)(value.marks)))
end

function kinds.CursorShape(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.CursorShape, terminal.CursorShape))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CursorShape(value)
	--: is(value, terminal.CursorShape)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Cursor(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Cursor, terminal.Cursor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Cursor(value)
	--: is(value, terminal.Cursor)
	--: returns(String)
	return watching.fields("Cursor", watching.field("column", watching.number_text(value.column)) .. watching.field("row", watching.number_text(value.row)) .. watching.field("shape", texts.CursorShape(value.shape)) .. watching.field("blinks", watching.boolean_text(value.blinks)))
end

function kinds.Returned(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Returned, terminal.Returned))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Returned(value)
	--: is(value, terminal.Returned)
	--: returns(String)
	return watching.fields("Returned", watching.field("exit_code", watching.number_text(value.exit_code)))
end

function kinds.WasEnded(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.WasEnded, terminal.WasEnded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.WasEnded(value)
	--: is(value, terminal.WasEnded)
	--: returns(String)
	return watching.fields("WasEnded", watching.field("signal", watching.number_text(value.signal)))
end

function kinds.EndUnclear(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.EndUnclear, terminal.EndUnclear))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.EndUnclear(value)
	--: is(value, terminal.EndUnclear)
	--: returns(String)
	return watching.fields("EndUnclear", watching.field("error_message", watching.quoted(value.error_message)))
end

function kinds.ExitStatus(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.ExitStatus, terminal.ExitStatus))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ExitStatus(value)
	--: is(value, terminal.ExitStatus)
	--: returns(String)
		if value.discriminator == "returned" then return texts.Returned(value)
		elseif value.discriminator == "was ended" then return texts.WasEnded(value)
		else return texts.EndUnclear(value) end
end

function kinds.PaletteColor(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.PaletteColor, terminal.PaletteColor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PaletteColor(value)
	--: is(value, terminal.PaletteColor)
	--: returns(String)
	return watching.fields("PaletteColor", watching.field("number", watching.number_text(value.number)) .. watching.field("red_green_blue", watching.number_text(value.red_green_blue)))
end

function kinds.ChangedColors(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.ChangedColors, terminal.ChangedColors))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangedColors(value)
	--: is(value, terminal.ChangedColors)
	--: returns(String)
	return watching.fields("ChangedColors", watching.field("text", watching.optional_text(watching.number_text)(value.text)) .. watching.field("back", watching.optional_text(watching.number_text)(value.back)) .. watching.field("cursor", watching.optional_text(watching.number_text)(value.cursor)) .. watching.field("palette", watching.list_text(texts.PaletteColor)(value.palette)))
end

function kinds.Awaited(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Awaited, terminal.Awaited))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Awaited(value)
	--: is(value, terminal.Awaited)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.WayState(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.WayState, terminal.WayState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.WayState(value)
	--: is(value, terminal.WayState)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Progress(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Progress, terminal.Progress))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Progress(value)
	--: is(value, terminal.Progress)
	--: returns(String)
	return watching.fields("Progress", watching.field("state", texts.WayState(value.state)) .. watching.field("percent", watching.optional_text(watching.number_text)(value.percent)))
end

function kinds.Screen(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Screen, Screen))
	local function create_observed_value(value)
		--: is(value, terminal.Screen)
		--: returns(Screen)
		local own = { columns = value.columns, rows = watching.list(kinds.Row(watcher)).create_observed_value(value.rows), cursor = value.cursor, title = watching.content(keeps(watcher, "Screen.title")).create_observed_value(value.title), directory = watching.content(keeps(watcher, "Screen.directory")).create_observed_value(value.directory), is_whole_page = value.is_whole_page, takes_pointer = value.takes_pointer, takes_wheel = value.takes_wheel, knows_pasting = value.knows_pasting, colors = value.colors, waits_for = value.waits_for, progress = value.progress, ending = value.ending } --: is(own, Screen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Screen(value)
	--: is(value, Screen)
	--: returns(String)
	return watching.fields("Screen", watching.field("columns", watching.number_text(value.columns)) .. watching.field("rows", watching.list_text(texts.Row)(value.rows)) .. watching.field("cursor", watching.optional_text(texts.Cursor)(value.cursor)) .. watching.field("title", watching.content_text(value.title)) .. watching.field("directory", watching.content_text(value.directory)) .. watching.field("is_whole_page", watching.boolean_text(value.is_whole_page)) .. watching.field("takes_pointer", watching.boolean_text(value.takes_pointer)) .. watching.field("takes_wheel", watching.boolean_text(value.takes_wheel)) .. watching.field("knows_pasting", watching.boolean_text(value.knows_pasting)) .. watching.field("colors", texts.ChangedColors(value.colors)) .. watching.field("waits_for", watching.optional_text(texts.Awaited)(value.waits_for)) .. watching.field("progress", watching.optional_text(texts.Progress)(value.progress)) .. watching.field("ending", watching.optional_text(texts.ExitStatus)(value.ending)))
end

function kinds.Seen(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Seen, Seen))
	local function create_observed_value(value)
		--: is(value, terminal.Seen)
		--: returns(Seen)
		local own = { discriminator = "seen", screen = kinds.Screen(watcher).create_observed_value(value.screen) } --: is(own, Seen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Seen(value)
	--: is(value, Seen)
	--: returns(String)
	return watching.fields("Seen", watching.field("screen", texts.Screen(value.screen)))
end

function kinds.Rang(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Rang, terminal.Rang))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Rang(_)
	--: is(_, terminal.Rang)
	--: returns(String)
	return "Rang"
end

function kinds.Notified(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Notified, Notified))
	local function create_observed_value(value)
		--: is(value, terminal.Notified)
		--: returns(Notified)
		local own = { discriminator = "notified", title = watching.content(keeps(watcher, "Notified.title")).create_observed_value(value.title), text = watching.content(keeps(watcher, "Notified.text")).create_observed_value(value.text) } --: is(own, Notified)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Notified(value)
	--: is(value, Notified)
	--: returns(String)
	return watching.fields("Notified", watching.field("title", watching.content_text(value.title)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.CommandEnded(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.CommandEnded, terminal.CommandEnded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CommandEnded(value)
	--: is(value, terminal.CommandEnded)
	--: returns(String)
	return watching.fields("CommandEnded", watching.field("exit_code", watching.optional_text(watching.number_text)(value.exit_code)))
end

function kinds.WantsToCopy(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.WantsToCopy, WantsToCopy))
	local function create_observed_value(value)
		--: is(value, terminal.WantsToCopy)
		--: returns(WantsToCopy)
		local own = { discriminator = "wants to copy", text = watching.content(keeps(watcher, "WantsToCopy.text")).create_observed_value(value.text) } --: is(own, WantsToCopy)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.WantsToCopy(value)
	--: is(value, WantsToCopy)
	--: returns(String)
	return watching.fields("WantsToCopy", watching.field("text", watching.content_text(value.text)))
end

function kinds.Focus(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.Focus, terminal.Focus))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Focus(value)
	--: is(value, terminal.Focus)
	--: returns(String)
	return watching.fields("Focus", watching.field("is_in_front", watching.boolean_text(value.is_in_front)))
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Happening, Happening))
	local function create_observed_value(value)
		--: is(value, terminal.Happening)
		--: returns(Happening)
		if value.discriminator == "seen" then return kinds.Seen(watcher).create_observed_value(value)
		elseif value.discriminator == "rang" then return kinds.Rang(watcher).create_observed_value(value)
		elseif value.discriminator == "notified" then return kinds.Notified(watcher).create_observed_value(value)
		elseif value.discriminator == "command ended" then return kinds.CommandEnded(watcher).create_observed_value(value)
		else return kinds.WantsToCopy(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Happening(value)
	--: is(value, Happening)
	--: returns(String)
		if value.discriminator == "seen" then return texts.Seen(value)
		elseif value.discriminator == "rang" then return texts.Rang(value)
		elseif value.discriminator == "notified" then return texts.Notified(value)
		elseif value.discriminator == "command ended" then return texts.CommandEnded(value)
		else return texts.WantsToCopy(value) end
end

function kinds.Typed(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Typed, Typed))
	local function create_observed_value(value)
		--: is(value, terminal.Typed)
		--: returns(Typed)
		local own = {  } --: is(own, Typed)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Typed(_)
	--: is(_, Typed)
	--: returns(String)
	return "Typed"
end

function kinds.Paste(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Paste, Paste))
	local function create_observed_value(value)
		--: is(value, terminal.Paste)
		--: returns(Paste)
		local own = { text = watching.content(keeps(watcher, "Paste.text")).create_observed_value(value.text), may_run_lines = value.may_run_lines } --: is(own, Paste)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Paste(value)
	--: is(value, Paste)
	--: returns(String)
	return watching.fields("Paste", watching.field("text", watching.content_text(value.text)) .. watching.field("may_run_lines", watching.boolean_text(value.may_run_lines)))
end

function kinds.History(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.History, terminal.History))
	local function unwrap(value)
		--: is(value, terminal.History)
		--: returns(terminal.History)
		return History_originals[value] or value
	end
	local function wrap(value)
		--: is(value, terminal.History)
		--: returns(terminal.History)
		local own_list_lines = value.list_lines
		local own_forget = value.forget
		local kept = {} --: is(kept, List(terminal.History))
		local function on() return kept[1] or value end
		local wrapped = {
			list_lines = watching.wrap_list_function(own_list_lines, kinds.Line(watcher), watcher.began, function(part, result)
				local call = { does = "terminal.History.list_lines", on = on(), part = part, result = result } --: is(call, History_list_lines)
				return call
			end, 1),
			forget = own_forget and watching.wrap_async_function(own_forget, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.History.forget", on = on(), result = result } --: is(call, History_forget)
				return call
			end) or nil,
		} --: is(wrapped, terminal.History)
		kept[1] = wrapped
		History_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.History(_)
	--: is(_, terminal.History)
	--: returns(String)
	return "History"
end
function walks.History(value, visitor)
	--: is(value, terminal.History)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.History
	if take then take(value) end
end

function kinds.Terminal(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Terminal, terminal.Terminal))
	local function unwrap(value)
		--: is(value, terminal.Terminal)
		--: returns(terminal.Terminal)
		return Terminal_originals[value] or value
	end
	local function wrap(value)
		--: is(value, terminal.Terminal)
		--: returns(terminal.Terminal)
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
		local own_kill_process = value.kill_process
		local own_remove = value.remove
		local kept = {} --: is(kept, List(terminal.Terminal))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_same_as = watching.compared(value.is_same_as, kinds.Terminal(watcher)),
			follow = watching.observe_subscription(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "terminal.Terminal.follow", on = on(), heard = heard } --: is(call, Terminal_follow)
				return call
			end),
			read_screen = watching.wrap_async_function(own_read_screen, kinds.Screen(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminal.read_screen", on = on(), result = result } --: is(call, Terminal_read_screen)
				return call
			end),
			type_text = function(given, told)
			local given_noted = kinds.Typed(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_type_text(kinds.Typed(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.type_text", on = on(), given = given_noted, result = result } --: is(call, Terminal_type_text)
				return call
			end)(told)
		end,
			press = function(given, told)
			local given_noted = kinds.Press(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_press(kinds.Press(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.press", on = on(), given = given_noted, result = result } --: is(call, Terminal_press)
				return call
			end)(told)
		end,
			paste = function(given, told)
			local given_noted = kinds.Paste(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_paste(kinds.Paste(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.paste", on = on(), given = given_noted, result = result } --: is(call, Terminal_paste)
				return call
			end)(told)
		end,
			tell_focus = own_tell_focus and function(given, told)
			local given_noted = kinds.Focus(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_tell_focus(kinds.Focus(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.tell_focus", on = on(), given = given_noted, result = result } --: is(call, Terminal_tell_focus)
				return call
			end)(told)
		end or nil,
			point = own_point and function(given, told)
			local given_noted = kinds.Point(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_point(kinds.Point(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.point", on = on(), given = given_noted, result = result } --: is(call, Terminal_point)
				return call
			end)(told)
		end or nil,
			resize = own_resize and function(given, told)
			local given_noted = kinds.Size(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_resize(kinds.Size(watcher).unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.resize", on = on(), given = given_noted, result = result } --: is(call, Terminal_resize)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = watching.text.create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_rename(watching.text.unwrap(given), own_told) end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.rename", on = on(), given = given_noted, result = result } --: is(call, Terminal_rename)
				return call
			end)(told)
		end or nil,
			ask_to_end = watching.wrap_async_function(own_ask_to_end, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.ask_to_end", on = on(), result = result } --: is(call, Terminal_ask_to_end)
				return call
			end),
			kill_process = watching.wrap_async_function(own_kill_process, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.kill_process", on = on(), result = result } --: is(call, Terminal_kill_process)
				return call
			end),
			remove = watching.wrap_async_function(own_remove, watching.no_value, watcher.began, function(result)
				local call = { does = "terminal.Terminal.remove", on = on(), result = result } --: is(call, Terminal_remove)
				return call
			end),
			history = watching.optional(kinds.History(watcher)).wrap(value.history),
		} --: is(wrapped, terminal.Terminal)
		kept[1] = wrapped
		Terminal_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Terminal(value)
	--: is(value, terminal.Terminal)
	--: returns(String)
	return watching.fields("Terminal", watching.field("name", watching.quoted(value.name)) .. watching.field("history", watching.optional_text(texts.History)(value.history)))
end
function walks.Terminal(value, visitor)
	--: is(value, terminal.Terminal)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Terminal
	if take then take(value) end
	watching.walk_optional(walks.History)(value.history, visitor)
end

function kinds.Variable(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Variable, Variable))
	local function create_observed_value(value)
		--: is(value, terminal.Variable)
		--: returns(Variable)
		local own = { name = value.name } --: is(own, Variable)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Variable(value)
	--: is(value, Variable)
	--: returns(String)
	return watching.fields("Variable", watching.field("name", watching.quoted(value.name)))
end

function kinds.UnclearCode(_)
	--: is(_, Watcher)
	--: returns(watching.ValueWrapper(terminal.UnclearCode, terminal.UnclearCode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.UnclearCode(value)
	--: is(value, terminal.UnclearCode)
	--: returns(String)
	return watching.fields("UnclearCode", watching.field("exit_code", watching.number_text(value.exit_code)) .. watching.field("why", watching.quoted(value.why)))
end

function kinds.NewTerminal(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.NewTerminal, NewTerminal))
	local function create_observed_value(value)
		--: is(value, terminal.NewTerminal)
		--: returns(NewTerminal)
		local own = { name = value.name, program_and_arguments = value.program_and_arguments, directory = value.directory, environment = watching.list(kinds.Variable(watcher)).create_observed_value(value.environment), size = value.size, unclear_codes = value.unclear_codes } --: is(own, NewTerminal)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewTerminal(value)
	--: is(value, NewTerminal)
	--: returns(String)
	return watching.fields("NewTerminal", watching.field("name", watching.quoted(value.name)) .. watching.field("program_and_arguments", watching.list_text(watching.quoted)(value.program_and_arguments)) .. watching.field("directory", watching.quoted(value.directory)) .. watching.field("environment", watching.list_text(texts.Variable)(value.environment)) .. watching.field("size", texts.Size(value.size)) .. watching.field("unclear_codes", watching.list_text(texts.UnclearCode)(value.unclear_codes)))
end

function kinds.Terminals(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.ValueWrapper(terminal.Terminals, terminal.Terminals))
	local function unwrap(value)
		--: is(value, terminal.Terminals)
		--: returns(terminal.Terminals)
		return Terminals_originals[value] or value
	end
	local function wrap(value)
		--: is(value, terminal.Terminals)
		--: returns(terminal.Terminals)
		local own_list = value.list
		local own_start = value.start
		local own_follow_list = value.follow_list
		local kept = {} --: is(kept, List(terminal.Terminals))
		local function on() return kept[1] or value end
		local wrapped = {
			list = watching.wrap_async_function(own_list, watching.list(kinds.Terminal(watcher)), watcher.began, function(result)
				local call = { does = "terminal.Terminals.list", on = on(), result = result } --: is(call, Terminals_list)
				return call
			end),
			start = function(given, told)
			local given_noted = kinds.NewTerminal(watcher).create_observed_value(given)
			return watching.wrap_async_function(function(own_told) return own_start(kinds.NewTerminal(watcher).unwrap(given), own_told) end, kinds.Terminal(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminals.start", on = on(), given = given_noted, result = result } --: is(call, Terminals_start)
				return call
			end)(told)
		end,
			follow_list = watching.observe_subscription(own_follow_list, watching.list(kinds.Terminal(watcher)), watcher.began, function(heard)
				local call = { does = "terminal.Terminals.follow_list", on = on(), heard = heard } --: is(call, Terminals_follow_list)
				return call
			end),
		} --: is(wrapped, terminal.Terminals)
		kept[1] = wrapped
		Terminals_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Terminals(_)
	--: is(_, terminal.Terminals)
	--: returns(String)
	return "Terminals"
end
function walks.Terminals(value, visitor)
	--: is(value, terminal.Terminals)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Terminals
	if take then take(value) end
end

function M.History(value, watcher)
	--: is(value, terminal.History)
	--: is(watcher, Watcher)
	--: returns(terminal.History)
	return kinds.History(watcher).wrap(value)
end

function M.Terminal(value, watcher)
	--: is(value, terminal.Terminal)
	--: is(watcher, Watcher)
	--: returns(terminal.Terminal)
	return kinds.Terminal(watcher).wrap(value)
end

function M.Terminals(value, watcher)
	--: is(value, terminal.Terminals)
	--: is(watcher, Watcher)
	--: returns(terminal.Terminals)
	return kinds.Terminals(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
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
	elseif call.does == "terminal.Terminal.kill_process" then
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
	--: returns(String)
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
	elseif call.does == "terminal.Terminal.kill_process" then
		return texts.Terminal(call.on) .. ": kill_process()" .. watching.result_text(watching.nothing_text)(call.result)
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

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
