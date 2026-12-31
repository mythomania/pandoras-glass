-- From lua/terminals/terminal.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local terminal = require("terminals.terminal")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Look.link", "Notified.text", "Notified.title", "Paste.text", "PictureData.bytes", "Screen.directory", "Screen.title", "Stretch.text", "WantsToCopy.text")
--: Look = { is_bold = Boolean, is_faint = Boolean, is_italic = Boolean, underline = terminal.Underline, is_blinking = Boolean, is_inverse = Boolean, is_hidden = Boolean, is_struck = Boolean, is_overlined = Boolean, text_color = Optional(terminal.Color), back_color = Optional(terminal.Color), underline_color = Optional(terminal.Color), link = Optional(call_observer.ObservedContent) }
--: Stretch = { text = call_observer.ObservedContent, column = Number, cells_per_character = Number, is_one_character = Boolean, look = Look }
--: Character = { discriminator = "character" }
--: Key = OneOf(Character, terminal.Named)
--: Press = { key = Key, has_shift = Boolean, has_ctrl = Boolean, has_alt = Boolean, has_super = Boolean }
--: PictureData = { kind = terminal.PictureKind, width = Number, height = Number, bytes = call_observer.ObservedContent }
--: Picture = { column = Number, columns = Number, rows = Number, part = terminal.Part, shift_x_pixels = Number, shift_y_pixels = Number, is_below_text = Boolean, data = PictureData }
--: Row = { stretches = List(Stretch), shown_columns = Number, goes_on = Boolean, marks = List(terminal.Mark), pictures = List(Picture) }
--: Line = { stretches = List(Stretch), columns = Number, marks = List(terminal.Mark) }
--: Screen = { columns = Number, rows = List(Row), cursor = Optional(terminal.Cursor), title = call_observer.ObservedContent, directory = call_observer.ObservedContent, is_whole_page = Boolean, takes_pointer = Boolean, takes_wheel = Boolean, knows_pasting = Boolean, colors = terminal.ChangedColors, waits_for = Optional(terminal.Awaited), progress = Optional(terminal.Progress), ending = Optional(terminal.ExitStatus) }
--: Seen = { discriminator = "seen", screen = Screen }
--: Notified = { discriminator = "notified", title = call_observer.ObservedContent, text = call_observer.ObservedContent }
--: WantsToCopy = { discriminator = "wants to copy", text = call_observer.ObservedContent }
--: Happening = OneOf(Seen, terminal.Rang, Notified, terminal.CommandEnded, WantsToCopy)
--: Typed = {  }
--: Paste = { text = call_observer.ObservedContent, may_run_lines = Boolean }
--: Variable = { name = String }
--: NewTerminal = { name = String, program_and_arguments = List(String), directory = String, environment = List(Variable), size = terminal.Size, unclear_codes = List(terminal.UnclearCode) }
--: History_list_lines = { does = "terminal.History.list_lines", on = terminal.History, part = Number, result = Optional(results.Result(call_observer.ObservedListPage(Line))) }
--: History_forget = { does = "terminal.History.forget", on = terminal.History, result = Optional(results.Result(results.NoValue)) }
--: Terminal_follow = { does = "terminal.Terminal.follow", on = terminal.Terminal, heard = Optional(call_observer.SubscriptionEvent(Happening)) }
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
--: Terminals_follow_list = { does = "terminal.Terminals.follow_list", on = terminal.Terminals, heard = Optional(call_observer.SubscriptionEvent(List(terminal.Terminal))) }
--: Call = OneOf(History_list_lines, History_forget, Terminal_follow, Terminal_read_screen, Terminal_type_text, Terminal_press, Terminal_paste, Terminal_tell_focus, Terminal_point, Terminal_resize, Terminal_rename, Terminal_ask_to_end, Terminal_kill_process, Terminal_remove, Terminals_list, Terminals_start, Terminals_follow_list)
--: Watcher = { began = call_observer.CallStartedCallback(Call), keeps_content = Optional(Function({ Place }, { Boolean })) }
--: Visitor = { History = Optional(Function({ terminal.History }, {})), Terminal = Optional(Function({ terminal.Terminal }, {})), Terminals = Optional(Function({ terminal.Terminals }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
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
	--: returns(call_observer.ValueWrapper(terminal.Numbered, terminal.Numbered))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Numbered(value)
	--: is(value, terminal.Numbered)
	--: returns(String)
	return call_observer.format_record("Numbered", call_observer.format_field("number", call_observer.text_from_number(value.number)))
end

function kinds.Exact(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Exact, terminal.Exact))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Exact(value)
	--: is(value, terminal.Exact)
	--: returns(String)
	return call_observer.format_record("Exact", call_observer.format_field("red", call_observer.text_from_number(value.red)) .. call_observer.format_field("green", call_observer.text_from_number(value.green)) .. call_observer.format_field("blue", call_observer.text_from_number(value.blue)))
end

function kinds.Color(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Color, terminal.Color))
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
	--: returns(call_observer.ValueWrapper(terminal.Underline, terminal.Underline))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Underline(value)
	--: is(value, terminal.Underline)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Look(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Look, Look))
	local function create_observed_value(value)
		--: is(value, terminal.Look)
		--: returns(Look)
		local own = { is_bold = value.is_bold, is_faint = value.is_faint, is_italic = value.is_italic, underline = value.underline, is_blinking = value.is_blinking, is_inverse = value.is_inverse, is_hidden = value.is_hidden, is_struck = value.is_struck, is_overlined = value.is_overlined, text_color = value.text_color, back_color = value.back_color, underline_color = value.underline_color, link = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Look.link"))).create_observed_value(value.link) } --: is(own, Look)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Look(value)
	--: is(value, Look)
	--: returns(String)
	return call_observer.format_record("Look", call_observer.format_field("is_bold", call_observer.text_from_boolean(value.is_bold)) .. call_observer.format_field("is_faint", call_observer.text_from_boolean(value.is_faint)) .. call_observer.format_field("is_italic", call_observer.text_from_boolean(value.is_italic)) .. call_observer.format_field("underline", texts.Underline(value.underline)) .. call_observer.format_field("is_blinking", call_observer.text_from_boolean(value.is_blinking)) .. call_observer.format_field("is_inverse", call_observer.text_from_boolean(value.is_inverse)) .. call_observer.format_field("is_hidden", call_observer.text_from_boolean(value.is_hidden)) .. call_observer.format_field("is_struck", call_observer.text_from_boolean(value.is_struck)) .. call_observer.format_field("is_overlined", call_observer.text_from_boolean(value.is_overlined)) .. call_observer.format_field("text_color", call_observer.create_optional_formatter(texts.Color)(value.text_color)) .. call_observer.format_field("back_color", call_observer.create_optional_formatter(texts.Color)(value.back_color)) .. call_observer.format_field("underline_color", call_observer.create_optional_formatter(texts.Color)(value.underline_color)) .. call_observer.format_field("link", call_observer.create_optional_formatter(call_observer.text_from_content)(value.link)))
end

function kinds.MarkKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.MarkKind, terminal.MarkKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.MarkKind(value)
	--: is(value, terminal.MarkKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Mark(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Mark, terminal.Mark))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Mark(value)
	--: is(value, terminal.Mark)
	--: returns(String)
	return call_observer.format_record("Mark", call_observer.format_field("discriminator", texts.MarkKind(value.discriminator)) .. call_observer.format_field("column", call_observer.text_from_number(value.column)) .. call_observer.format_field("exit_code", call_observer.create_optional_formatter(call_observer.text_from_number)(value.exit_code)))
end

function kinds.Part(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Part, terminal.Part))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Part(value)
	--: is(value, terminal.Part)
	--: returns(String)
	return call_observer.format_record("Part", call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("width", call_observer.text_from_number(value.width)) .. call_observer.format_field("height", call_observer.text_from_number(value.height)))
end

function kinds.Stretch(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Stretch, Stretch))
	local function create_observed_value(value)
		--: is(value, terminal.Stretch)
		--: returns(Stretch)
		local own = { text = call_observer.create_content_wrapper(keeps(watcher, "Stretch.text")).create_observed_value(value.text), column = value.column, cells_per_character = value.cells_per_character, is_one_character = value.is_one_character, look = kinds.Look(watcher).create_observed_value(value.look) } --: is(own, Stretch)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Stretch(value)
	--: is(value, Stretch)
	--: returns(String)
	return call_observer.format_record("Stretch", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("column", call_observer.text_from_number(value.column)) .. call_observer.format_field("cells_per_character", call_observer.text_from_number(value.cells_per_character)) .. call_observer.format_field("is_one_character", call_observer.text_from_boolean(value.is_one_character)) .. call_observer.format_field("look", texts.Look(value.look)))
end

function kinds.KeyName(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.KeyName, terminal.KeyName))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.KeyName(value)
	--: is(value, terminal.KeyName)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Character(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Character, Character))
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
	--: returns(call_observer.ValueWrapper(terminal.Named, terminal.Named))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Named(value)
	--: is(value, terminal.Named)
	--: returns(String)
	return call_observer.format_record("Named", call_observer.format_field("name", texts.KeyName(value.name)))
end

function kinds.Key(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Key, Key))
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
	--: returns(call_observer.ValueWrapper(terminal.Press, Press))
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
	return call_observer.format_record("Press", call_observer.format_field("key", texts.Key(value.key)) .. call_observer.format_field("has_shift", call_observer.text_from_boolean(value.has_shift)) .. call_observer.format_field("has_ctrl", call_observer.text_from_boolean(value.has_ctrl)) .. call_observer.format_field("has_alt", call_observer.text_from_boolean(value.has_alt)) .. call_observer.format_field("has_super", call_observer.text_from_boolean(value.has_super)))
end

function kinds.Button(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Button, terminal.Button))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Button(value)
	--: is(value, terminal.Button)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PointKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.PointKind, terminal.PointKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PointKind(value)
	--: is(value, terminal.PointKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Point(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Point, terminal.Point))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Point(value)
	--: is(value, terminal.Point)
	--: returns(String)
	return call_observer.format_record("Point", call_observer.format_field("discriminator", texts.PointKind(value.discriminator)) .. call_observer.format_field("button", call_observer.create_optional_formatter(texts.Button)(value.button)) .. call_observer.format_field("column", call_observer.text_from_number(value.column)) .. call_observer.format_field("row", call_observer.text_from_number(value.row)) .. call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("has_shift", call_observer.text_from_boolean(value.has_shift)) .. call_observer.format_field("has_ctrl", call_observer.text_from_boolean(value.has_ctrl)) .. call_observer.format_field("has_alt", call_observer.text_from_boolean(value.has_alt)))
end

function kinds.Size(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Size, terminal.Size))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Size(value)
	--: is(value, terminal.Size)
	--: returns(String)
	return call_observer.format_record("Size", call_observer.format_field("columns", call_observer.text_from_number(value.columns)) .. call_observer.format_field("rows", call_observer.text_from_number(value.rows)) .. call_observer.format_field("cell_width_pixels", call_observer.create_optional_formatter(call_observer.text_from_number)(value.cell_width_pixels)) .. call_observer.format_field("cell_height_pixels", call_observer.create_optional_formatter(call_observer.text_from_number)(value.cell_height_pixels)))
end

function kinds.PictureKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.PictureKind, terminal.PictureKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PictureKind(value)
	--: is(value, terminal.PictureKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PictureData(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.PictureData, PictureData))
	local function create_observed_value(value)
		--: is(value, terminal.PictureData)
		--: returns(PictureData)
		local own = { kind = value.kind, width = value.width, height = value.height, bytes = call_observer.create_content_wrapper(keeps(watcher, "PictureData.bytes")).create_observed_value(value.bytes) } --: is(own, PictureData)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.PictureData(value)
	--: is(value, PictureData)
	--: returns(String)
	return call_observer.format_record("PictureData", call_observer.format_field("kind", texts.PictureKind(value.kind)) .. call_observer.format_field("width", call_observer.text_from_number(value.width)) .. call_observer.format_field("height", call_observer.text_from_number(value.height)) .. call_observer.format_field("bytes", call_observer.text_from_content(value.bytes)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Picture, Picture))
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
	return call_observer.format_record("Picture", call_observer.format_field("column", call_observer.text_from_number(value.column)) .. call_observer.format_field("columns", call_observer.text_from_number(value.columns)) .. call_observer.format_field("rows", call_observer.text_from_number(value.rows)) .. call_observer.format_field("part", texts.Part(value.part)) .. call_observer.format_field("shift_x_pixels", call_observer.text_from_number(value.shift_x_pixels)) .. call_observer.format_field("shift_y_pixels", call_observer.text_from_number(value.shift_y_pixels)) .. call_observer.format_field("is_below_text", call_observer.text_from_boolean(value.is_below_text)) .. call_observer.format_field("data", texts.PictureData(value.data)))
end

function kinds.Row(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Row, Row))
	local function create_observed_value(value)
		--: is(value, terminal.Row)
		--: returns(Row)
		local own = { stretches = call_observer.create_list_wrapper(kinds.Stretch(watcher)).create_observed_value(value.stretches), shown_columns = value.shown_columns, goes_on = value.goes_on, marks = value.marks, pictures = call_observer.create_list_wrapper(kinds.Picture(watcher)).create_observed_value(value.pictures) } --: is(own, Row)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Row(value)
	--: is(value, Row)
	--: returns(String)
	return call_observer.format_record("Row", call_observer.format_field("stretches", call_observer.create_list_formatter(texts.Stretch)(value.stretches)) .. call_observer.format_field("shown_columns", call_observer.text_from_number(value.shown_columns)) .. call_observer.format_field("goes_on", call_observer.text_from_boolean(value.goes_on)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.Mark)(value.marks)) .. call_observer.format_field("pictures", call_observer.create_list_formatter(texts.Picture)(value.pictures)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Line, Line))
	local function create_observed_value(value)
		--: is(value, terminal.Line)
		--: returns(Line)
		local own = { stretches = call_observer.create_list_wrapper(kinds.Stretch(watcher)).create_observed_value(value.stretches), columns = value.columns, marks = value.marks } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return call_observer.format_record("Line", call_observer.format_field("stretches", call_observer.create_list_formatter(texts.Stretch)(value.stretches)) .. call_observer.format_field("columns", call_observer.text_from_number(value.columns)) .. call_observer.format_field("marks", call_observer.create_list_formatter(texts.Mark)(value.marks)))
end

function kinds.CursorShape(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.CursorShape, terminal.CursorShape))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CursorShape(value)
	--: is(value, terminal.CursorShape)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Cursor(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Cursor, terminal.Cursor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Cursor(value)
	--: is(value, terminal.Cursor)
	--: returns(String)
	return call_observer.format_record("Cursor", call_observer.format_field("column", call_observer.text_from_number(value.column)) .. call_observer.format_field("row", call_observer.text_from_number(value.row)) .. call_observer.format_field("shape", texts.CursorShape(value.shape)) .. call_observer.format_field("blinks", call_observer.text_from_boolean(value.blinks)))
end

function kinds.Returned(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Returned, terminal.Returned))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Returned(value)
	--: is(value, terminal.Returned)
	--: returns(String)
	return call_observer.format_record("Returned", call_observer.format_field("exit_code", call_observer.text_from_number(value.exit_code)))
end

function kinds.WasEnded(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.WasEnded, terminal.WasEnded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.WasEnded(value)
	--: is(value, terminal.WasEnded)
	--: returns(String)
	return call_observer.format_record("WasEnded", call_observer.format_field("signal", call_observer.text_from_number(value.signal)))
end

function kinds.EndUnclear(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.EndUnclear, terminal.EndUnclear))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.EndUnclear(value)
	--: is(value, terminal.EndUnclear)
	--: returns(String)
	return call_observer.format_record("EndUnclear", call_observer.format_field("error_message", call_observer.quote_text(value.error_message)))
end

function kinds.ExitStatus(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.ExitStatus, terminal.ExitStatus))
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
	--: returns(call_observer.ValueWrapper(terminal.PaletteColor, terminal.PaletteColor))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PaletteColor(value)
	--: is(value, terminal.PaletteColor)
	--: returns(String)
	return call_observer.format_record("PaletteColor", call_observer.format_field("number", call_observer.text_from_number(value.number)) .. call_observer.format_field("red_green_blue", call_observer.text_from_number(value.red_green_blue)))
end

function kinds.ChangedColors(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.ChangedColors, terminal.ChangedColors))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ChangedColors(value)
	--: is(value, terminal.ChangedColors)
	--: returns(String)
	return call_observer.format_record("ChangedColors", call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_number)(value.text)) .. call_observer.format_field("back", call_observer.create_optional_formatter(call_observer.text_from_number)(value.back)) .. call_observer.format_field("cursor", call_observer.create_optional_formatter(call_observer.text_from_number)(value.cursor)) .. call_observer.format_field("palette", call_observer.create_list_formatter(texts.PaletteColor)(value.palette)))
end

function kinds.Awaited(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Awaited, terminal.Awaited))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Awaited(value)
	--: is(value, terminal.Awaited)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.WayState(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.WayState, terminal.WayState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.WayState(value)
	--: is(value, terminal.WayState)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Progress(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Progress, terminal.Progress))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Progress(value)
	--: is(value, terminal.Progress)
	--: returns(String)
	return call_observer.format_record("Progress", call_observer.format_field("state", texts.WayState(value.state)) .. call_observer.format_field("percent", call_observer.create_optional_formatter(call_observer.text_from_number)(value.percent)))
end

function kinds.Screen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Screen, Screen))
	local function create_observed_value(value)
		--: is(value, terminal.Screen)
		--: returns(Screen)
		local own = { columns = value.columns, rows = call_observer.create_list_wrapper(kinds.Row(watcher)).create_observed_value(value.rows), cursor = value.cursor, title = call_observer.create_content_wrapper(keeps(watcher, "Screen.title")).create_observed_value(value.title), directory = call_observer.create_content_wrapper(keeps(watcher, "Screen.directory")).create_observed_value(value.directory), is_whole_page = value.is_whole_page, takes_pointer = value.takes_pointer, takes_wheel = value.takes_wheel, knows_pasting = value.knows_pasting, colors = value.colors, waits_for = value.waits_for, progress = value.progress, ending = value.ending } --: is(own, Screen)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Screen(value)
	--: is(value, Screen)
	--: returns(String)
	return call_observer.format_record("Screen", call_observer.format_field("columns", call_observer.text_from_number(value.columns)) .. call_observer.format_field("rows", call_observer.create_list_formatter(texts.Row)(value.rows)) .. call_observer.format_field("cursor", call_observer.create_optional_formatter(texts.Cursor)(value.cursor)) .. call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("directory", call_observer.text_from_content(value.directory)) .. call_observer.format_field("is_whole_page", call_observer.text_from_boolean(value.is_whole_page)) .. call_observer.format_field("takes_pointer", call_observer.text_from_boolean(value.takes_pointer)) .. call_observer.format_field("takes_wheel", call_observer.text_from_boolean(value.takes_wheel)) .. call_observer.format_field("knows_pasting", call_observer.text_from_boolean(value.knows_pasting)) .. call_observer.format_field("colors", texts.ChangedColors(value.colors)) .. call_observer.format_field("waits_for", call_observer.create_optional_formatter(texts.Awaited)(value.waits_for)) .. call_observer.format_field("progress", call_observer.create_optional_formatter(texts.Progress)(value.progress)) .. call_observer.format_field("ending", call_observer.create_optional_formatter(texts.ExitStatus)(value.ending)))
end

function kinds.Seen(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Seen, Seen))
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
	return call_observer.format_record("Seen", call_observer.format_field("screen", texts.Screen(value.screen)))
end

function kinds.Rang(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Rang, terminal.Rang))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Rang(_)
	--: is(_, terminal.Rang)
	--: returns(String)
	return "Rang"
end

function kinds.Notified(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Notified, Notified))
	local function create_observed_value(value)
		--: is(value, terminal.Notified)
		--: returns(Notified)
		local own = { discriminator = "notified", title = call_observer.create_content_wrapper(keeps(watcher, "Notified.title")).create_observed_value(value.title), text = call_observer.create_content_wrapper(keeps(watcher, "Notified.text")).create_observed_value(value.text) } --: is(own, Notified)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Notified(value)
	--: is(value, Notified)
	--: returns(String)
	return call_observer.format_record("Notified", call_observer.format_field("title", call_observer.text_from_content(value.title)) .. call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.CommandEnded(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.CommandEnded, terminal.CommandEnded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CommandEnded(value)
	--: is(value, terminal.CommandEnded)
	--: returns(String)
	return call_observer.format_record("CommandEnded", call_observer.format_field("exit_code", call_observer.create_optional_formatter(call_observer.text_from_number)(value.exit_code)))
end

function kinds.WantsToCopy(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.WantsToCopy, WantsToCopy))
	local function create_observed_value(value)
		--: is(value, terminal.WantsToCopy)
		--: returns(WantsToCopy)
		local own = { discriminator = "wants to copy", text = call_observer.create_content_wrapper(keeps(watcher, "WantsToCopy.text")).create_observed_value(value.text) } --: is(own, WantsToCopy)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.WantsToCopy(value)
	--: is(value, WantsToCopy)
	--: returns(String)
	return call_observer.format_record("WantsToCopy", call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.Focus(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Focus, terminal.Focus))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Focus(value)
	--: is(value, terminal.Focus)
	--: returns(String)
	return call_observer.format_record("Focus", call_observer.format_field("is_in_front", call_observer.text_from_boolean(value.is_in_front)))
end

function kinds.Happening(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Happening, Happening))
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
	--: returns(call_observer.ValueWrapper(terminal.Typed, Typed))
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
	--: returns(call_observer.ValueWrapper(terminal.Paste, Paste))
	local function create_observed_value(value)
		--: is(value, terminal.Paste)
		--: returns(Paste)
		local own = { text = call_observer.create_content_wrapper(keeps(watcher, "Paste.text")).create_observed_value(value.text), may_run_lines = value.may_run_lines } --: is(own, Paste)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Paste(value)
	--: is(value, Paste)
	--: returns(String)
	return call_observer.format_record("Paste", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("may_run_lines", call_observer.text_from_boolean(value.may_run_lines)))
end

function kinds.History(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.History, terminal.History))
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
			list_lines = call_observer.wrap_list_function(own_list_lines, kinds.Line(watcher), watcher.began, function(part, result)
				local call = { does = "terminal.History.list_lines", on = on(), part = part, result = result } --: is(call, History_list_lines)
				return call
			end, 1),
			forget = own_forget and call_observer.wrap_async_function(own_forget, call_observer.no_value_wrapper, watcher.began, function(result)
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
	--: returns(call_observer.ValueWrapper(terminal.Terminal, terminal.Terminal))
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
			is_same_as = call_observer.wrap_comparison(value.is_same_as, kinds.Terminal(watcher)),
			follow = call_observer.observe_subscription(own_follow, kinds.Happening(watcher), watcher.began, function(heard)
				local call = { does = "terminal.Terminal.follow", on = on(), heard = heard } --: is(call, Terminal_follow)
				return call
			end),
			read_screen = call_observer.wrap_async_function(own_read_screen, kinds.Screen(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminal.read_screen", on = on(), result = result } --: is(call, Terminal_read_screen)
				return call
			end),
			type_text = function(given, told)
			local given_noted = kinds.Typed(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_type_text(kinds.Typed(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.type_text", on = on(), given = given_noted, result = result } --: is(call, Terminal_type_text)
				return call
			end)(told)
		end,
			press = function(given, told)
			local given_noted = kinds.Press(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_press(kinds.Press(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.press", on = on(), given = given_noted, result = result } --: is(call, Terminal_press)
				return call
			end)(told)
		end,
			paste = function(given, told)
			local given_noted = kinds.Paste(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_paste(kinds.Paste(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.paste", on = on(), given = given_noted, result = result } --: is(call, Terminal_paste)
				return call
			end)(told)
		end,
			tell_focus = own_tell_focus and function(given, told)
			local given_noted = kinds.Focus(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_tell_focus(kinds.Focus(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.tell_focus", on = on(), given = given_noted, result = result } --: is(call, Terminal_tell_focus)
				return call
			end)(told)
		end or nil,
			point = own_point and function(given, told)
			local given_noted = kinds.Point(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_point(kinds.Point(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.point", on = on(), given = given_noted, result = result } --: is(call, Terminal_point)
				return call
			end)(told)
		end or nil,
			resize = own_resize and function(given, told)
			local given_noted = kinds.Size(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_resize(kinds.Size(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.resize", on = on(), given = given_noted, result = result } --: is(call, Terminal_resize)
				return call
			end)(told)
		end or nil,
			rename = own_rename and function(given, told)
			local given_noted = call_observer.text_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_rename(call_observer.text_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.rename", on = on(), given = given_noted, result = result } --: is(call, Terminal_rename)
				return call
			end)(told)
		end or nil,
			ask_to_end = call_observer.wrap_async_function(own_ask_to_end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.ask_to_end", on = on(), result = result } --: is(call, Terminal_ask_to_end)
				return call
			end),
			kill_process = call_observer.wrap_async_function(own_kill_process, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.kill_process", on = on(), result = result } --: is(call, Terminal_kill_process)
				return call
			end),
			remove = call_observer.wrap_async_function(own_remove, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "terminal.Terminal.remove", on = on(), result = result } --: is(call, Terminal_remove)
				return call
			end),
			history = call_observer.create_optional_wrapper(kinds.History(watcher)).wrap(value.history),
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
	return call_observer.format_record("Terminal", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("history", call_observer.create_optional_formatter(texts.History)(value.history)))
end
function walks.Terminal(value, visitor)
	--: is(value, terminal.Terminal)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Terminal
	if take then take(value) end
	call_observer.walk_optional(walks.History)(value.history, visitor)
end

function kinds.Variable(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Variable, Variable))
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
	return call_observer.format_record("Variable", call_observer.format_field("name", call_observer.quote_text(value.name)))
end

function kinds.UnclearCode(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.UnclearCode, terminal.UnclearCode))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.UnclearCode(value)
	--: is(value, terminal.UnclearCode)
	--: returns(String)
	return call_observer.format_record("UnclearCode", call_observer.format_field("exit_code", call_observer.text_from_number(value.exit_code)) .. call_observer.format_field("why", call_observer.quote_text(value.why)))
end

function kinds.NewTerminal(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.NewTerminal, NewTerminal))
	local function create_observed_value(value)
		--: is(value, terminal.NewTerminal)
		--: returns(NewTerminal)
		local own = { name = value.name, program_and_arguments = value.program_and_arguments, directory = value.directory, environment = call_observer.create_list_wrapper(kinds.Variable(watcher)).create_observed_value(value.environment), size = value.size, unclear_codes = value.unclear_codes } --: is(own, NewTerminal)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.NewTerminal(value)
	--: is(value, NewTerminal)
	--: returns(String)
	return call_observer.format_record("NewTerminal", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("program_and_arguments", call_observer.create_list_formatter(call_observer.quote_text)(value.program_and_arguments)) .. call_observer.format_field("directory", call_observer.quote_text(value.directory)) .. call_observer.format_field("environment", call_observer.create_list_formatter(texts.Variable)(value.environment)) .. call_observer.format_field("size", texts.Size(value.size)) .. call_observer.format_field("unclear_codes", call_observer.create_list_formatter(texts.UnclearCode)(value.unclear_codes)))
end

function kinds.Terminals(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(terminal.Terminals, terminal.Terminals))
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
			list = call_observer.wrap_async_function(own_list, call_observer.create_list_wrapper(kinds.Terminal(watcher)), watcher.began, function(result)
				local call = { does = "terminal.Terminals.list", on = on(), result = result } --: is(call, Terminals_list)
				return call
			end),
			start = function(given, told)
			local given_noted = kinds.NewTerminal(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_start(kinds.NewTerminal(watcher).unwrap(given), own_told) end, kinds.Terminal(watcher), watcher.began, function(result)
				local call = { does = "terminal.Terminals.start", on = on(), given = given_noted, result = result } --: is(call, Terminals_start)
				return call
			end)(told)
		end,
			follow_list = call_observer.observe_subscription(own_follow_list, call_observer.create_list_wrapper(kinds.Terminal(watcher)), watcher.began, function(heard)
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
		call_observer.walk_result(call_observer.walk_list(walks.Terminal))(call.result, visitor)
	elseif call.does == "terminal.Terminals.start" then
		walks.Terminals(call.on, visitor)
		call_observer.walk_result(walks.Terminal)(call.result, visitor)
	else
		walks.Terminals(call.on, visitor)
		call_observer.walk_subscription_event(call_observer.walk_list(walks.Terminal))(call.heard, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "terminal.History.list_lines" then
		return texts.History(call.on) .. ": list_lines(part " .. call.part .. ")" .. call_observer.create_result_formatter(call_observer.create_list_page_formatter(texts.Line))(call.result)
	elseif call.does == "terminal.History.forget" then
		return texts.History(call.on) .. ": forget()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.follow" then
		return texts.Terminal(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.Happening)(call.heard)
	elseif call.does == "terminal.Terminal.read_screen" then
		return texts.Terminal(call.on) .. ": read_screen()" .. call_observer.create_result_formatter(texts.Screen)(call.result)
	elseif call.does == "terminal.Terminal.type_text" then
		return texts.Terminal(call.on) .. ": type_text(" .. texts.Typed(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.press" then
		return texts.Terminal(call.on) .. ": press(" .. texts.Press(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.paste" then
		return texts.Terminal(call.on) .. ": paste(" .. texts.Paste(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.tell_focus" then
		return texts.Terminal(call.on) .. ": tell_focus(" .. texts.Focus(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.point" then
		return texts.Terminal(call.on) .. ": point(" .. texts.Point(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.resize" then
		return texts.Terminal(call.on) .. ": resize(" .. texts.Size(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.rename" then
		return texts.Terminal(call.on) .. ": rename(" .. call_observer.quote_text(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.ask_to_end" then
		return texts.Terminal(call.on) .. ": ask_to_end()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.kill_process" then
		return texts.Terminal(call.on) .. ": kill_process()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminal.remove" then
		return texts.Terminal(call.on) .. ": remove()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "terminal.Terminals.list" then
		return texts.Terminals(call.on) .. ": list()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Terminal))(call.result)
	elseif call.does == "terminal.Terminals.start" then
		return texts.Terminals(call.on) .. ": start(" .. texts.NewTerminal(call.given) .. ")" .. call_observer.create_result_formatter(texts.Terminal)(call.result)
	else
		return texts.Terminals(call.on) .. ": follow_list()" .. call_observer.create_subscription_event_formatter(call_observer.create_list_formatter(texts.Terminal))(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
