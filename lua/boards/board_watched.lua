-- From lua/boards/board.lua. Made by tools/watched/write.lua: don't change it here.
local board = require("boards.board")
local results = require("results")
local watching = require("watching")

--: ContentPlace = OneOf("AddressThing.address", "Board.content", "FileThing.address", "FileThing.part", "GroupThing.text", "Line.text", "NewLine.text", "NewText.text", "PictureThing.address", "ShapeThing.text", "TextThing.text")
--: TextThing = { is = "text", place = board.Place, color = Optional(String), text = watching.Content, is_markdown = Boolean }
--: ShapeThing = { is = "shape", place = board.Place, color = Optional(String), shape = board.ShapeKind, text = Optional(watching.Content) }
--: FileThing = { is = "file", place = board.Place, color = Optional(String), address = watching.Content, part = Optional(watching.Content) }
--: AddressThing = { is = "address", place = board.Place, color = Optional(String), address = watching.Content }
--: GroupThing = { is = "group", place = board.Place, color = Optional(String), text = watching.Content }
--: PictureThing = { is = "picture", place = board.Place, color = Optional(String), address = Optional(watching.Content) }
--: Thing = OneOf(TextThing, ShapeThing, FileThing, AddressThing, GroupThing, board.StrokeThing, PictureThing, board.UnknownThing)
--: End = { thing = Optional(Thing), x = Number, y = Number, has_arrow = Boolean }
--: Line = { from = End, to = End, text = Optional(watching.Content), color = Optional(String) }
--: NewThing = { is = "new thing", thing = Thing }
--: NewLine = { is = "new line", from = Thing, to = Thing, text = Optional(watching.Content) }
--: NewText = { is = "new text", thing = Optional(Thing), line = Optional(Line), text = watching.Content }
--: NewPlace = { is = "new place", thing = Thing, place = board.Place }
--: Removal = { is = "removal", thing = Optional(Thing), line = Optional(Line) }
--: Edit = OneOf(NewThing, NewLine, NewText, NewPlace, Removal)
--: Board = { format = String, content = watching.Content, things = List(Thing), lines = List(Line), change = Function({ List(board.Edit), results.Told(board.Board) }, { results.Running }) }
--: Call = { does = "board.Board.change", on = Board, given = List(Edit), result = Optional(results.Result(Board)) }
--: Watcher = { began = watching.Began(Call), keeps_content = Optional(Function({ ContentPlace }, { Boolean })) }
--: Visitor = { Board = Optional(Function({ Board }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Board_originals = weak_map() --: is(Board_originals, Map(board.Board, board.Board))
local Board_whole = weak_map() --: is(Board_whole, Map(Board, board.Board))

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, ContentPlace)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Place(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Place, { Watcher }, { watching.Kind(board.Place, board.Place) })
function texts.Place(value)
	--: is(value, board.Place)
	return watching.fields("Place", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("turned_radians", watching.number_text(value.turned_radians)))
end

function kinds.Point(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Point, { Watcher }, { watching.Kind(board.Point, board.Point) })
function texts.Point(value)
	--: is(value, board.Point)
	return watching.fields("Point", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)))
end

function kinds.ShapeKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ShapeKind, { Watcher }, { watching.Kind(board.ShapeKind, board.ShapeKind) })
function texts.ShapeKind(value)
	--: is(value, board.ShapeKind)
	return watching.quoted(value)
end

function kinds.TextThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.TextThing)
		local own = { is = "text", place = value.place, color = value.color, text = watching.content(keeps(watcher, "TextThing.text")).note(value.text), is_markdown = value.is_markdown } --: is(own, TextThing)
		return own
	end
	--: is_function(note, { board.TextThing }, { TextThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.TextThing, { Watcher }, { watching.Kind(board.TextThing, TextThing) })
function texts.TextThing(value)
	--: is(value, TextThing)
	return watching.fields("TextThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("text", watching.content_text(value.text)) .. watching.field("is_markdown", watching.boolean_text(value.is_markdown)))
end

function kinds.ShapeThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.ShapeThing)
		local own = { is = "shape", place = value.place, color = value.color, shape = value.shape, text = watching.optional(watching.content(keeps(watcher, "ShapeThing.text"))).note(value.text) } --: is(own, ShapeThing)
		return own
	end
	--: is_function(note, { board.ShapeThing }, { ShapeThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.ShapeThing, { Watcher }, { watching.Kind(board.ShapeThing, ShapeThing) })
function texts.ShapeThing(value)
	--: is(value, ShapeThing)
	return watching.fields("ShapeThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("shape", texts.ShapeKind(value.shape)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.FileThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.FileThing)
		local own = { is = "file", place = value.place, color = value.color, address = watching.content(keeps(watcher, "FileThing.address")).note(value.address), part = watching.optional(watching.content(keeps(watcher, "FileThing.part"))).note(value.part) } --: is(own, FileThing)
		return own
	end
	--: is_function(note, { board.FileThing }, { FileThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.FileThing, { Watcher }, { watching.Kind(board.FileThing, FileThing) })
function texts.FileThing(value)
	--: is(value, FileThing)
	return watching.fields("FileThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("address", watching.content_text(value.address)) .. watching.field("part", watching.optional_text(watching.content_text)(value.part)))
end

function kinds.AddressThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.AddressThing)
		local own = { is = "address", place = value.place, color = value.color, address = watching.content(keeps(watcher, "AddressThing.address")).note(value.address) } --: is(own, AddressThing)
		return own
	end
	--: is_function(note, { board.AddressThing }, { AddressThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.AddressThing, { Watcher }, { watching.Kind(board.AddressThing, AddressThing) })
function texts.AddressThing(value)
	--: is(value, AddressThing)
	return watching.fields("AddressThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("address", watching.content_text(value.address)))
end

function kinds.GroupThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.GroupThing)
		local own = { is = "group", place = value.place, color = value.color, text = watching.content(keeps(watcher, "GroupThing.text")).note(value.text) } --: is(own, GroupThing)
		return own
	end
	--: is_function(note, { board.GroupThing }, { GroupThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.GroupThing, { Watcher }, { watching.Kind(board.GroupThing, GroupThing) })
function texts.GroupThing(value)
	--: is(value, GroupThing)
	return watching.fields("GroupThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.StrokeThing(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.StrokeThing, { Watcher }, { watching.Kind(board.StrokeThing, board.StrokeThing) })
function texts.StrokeThing(value)
	--: is(value, board.StrokeThing)
	return watching.fields("StrokeThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("points", watching.list_text(texts.Point)(value.points)))
end

function kinds.PictureThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.PictureThing)
		local own = { is = "picture", place = value.place, color = value.color, address = watching.optional(watching.content(keeps(watcher, "PictureThing.address"))).note(value.address) } --: is(own, PictureThing)
		return own
	end
	--: is_function(note, { board.PictureThing }, { PictureThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.PictureThing, { Watcher }, { watching.Kind(board.PictureThing, PictureThing) })
function texts.PictureThing(value)
	--: is(value, PictureThing)
	return watching.fields("PictureThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("address", watching.optional_text(watching.content_text)(value.address)))
end

function kinds.UnknownThing(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.UnknownThing, { Watcher }, { watching.Kind(board.UnknownThing, board.UnknownThing) })
function texts.UnknownThing(value)
	--: is(value, board.UnknownThing)
	return watching.fields("UnknownThing", watching.field("place", texts.Place(value.place)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("what", watching.quoted(value.what)))
end

function kinds.Thing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Thing)
		if value.is == "text" then return kinds.TextThing(watcher).note(value)
		elseif value.is == "shape" then return kinds.ShapeThing(watcher).note(value)
		elseif value.is == "file" then return kinds.FileThing(watcher).note(value)
		elseif value.is == "address" then return kinds.AddressThing(watcher).note(value)
		elseif value.is == "group" then return kinds.GroupThing(watcher).note(value)
		elseif value.is == "stroke" then return kinds.StrokeThing(watcher).note(value)
		elseif value.is == "picture" then return kinds.PictureThing(watcher).note(value)
		else return kinds.UnknownThing(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Thing, { Watcher }, { watching.Kind(board.Thing, Thing) })
function texts.Thing(value)
	--: is(value, Thing)
		if value.is == "text" then return texts.TextThing(value)
		elseif value.is == "shape" then return texts.ShapeThing(value)
		elseif value.is == "file" then return texts.FileThing(value)
		elseif value.is == "address" then return texts.AddressThing(value)
		elseif value.is == "group" then return texts.GroupThing(value)
		elseif value.is == "stroke" then return texts.StrokeThing(value)
		elseif value.is == "picture" then return texts.PictureThing(value)
		else return texts.UnknownThing(value) end
end

function kinds.End(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.End)
		local own = { thing = watching.optional(kinds.Thing(watcher)).note(value.thing), x = value.x, y = value.y, has_arrow = value.has_arrow } --: is(own, End)
		return own
	end
	--: is_function(note, { board.End }, { End })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.End, { Watcher }, { watching.Kind(board.End, End) })
function texts.End(value)
	--: is(value, End)
	return watching.fields("End", watching.field("thing", watching.optional_text(texts.Thing)(value.thing)) .. watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("has_arrow", watching.boolean_text(value.has_arrow)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Line)
		local own = { from = kinds.End(watcher).note(value.from), to = kinds.End(watcher).note(value.to), text = watching.optional(watching.content(keeps(watcher, "Line.text"))).note(value.text), color = value.color } --: is(own, Line)
		return own
	end
	--: is_function(note, { board.Line }, { Line })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(board.Line, Line) })
function texts.Line(value)
	--: is(value, Line)
	return watching.fields("Line", watching.field("from", texts.End(value.from)) .. watching.field("to", texts.End(value.to)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)) .. watching.field("color", watching.optional_text(watching.quoted)(value.color)))
end

function kinds.NewThing(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewThing)
		local own = { is = "new thing", thing = kinds.Thing(watcher).note(value.thing) } --: is(own, NewThing)
		return own
	end
	--: is_function(note, { board.NewThing }, { NewThing })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewThing, { Watcher }, { watching.Kind(board.NewThing, NewThing) })
function texts.NewThing(value)
	--: is(value, NewThing)
	return watching.fields("NewThing", watching.field("thing", texts.Thing(value.thing)))
end

function kinds.NewLine(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewLine)
		local own = { is = "new line", from = kinds.Thing(watcher).note(value.from), to = kinds.Thing(watcher).note(value.to), text = watching.optional(watching.content(keeps(watcher, "NewLine.text"))).note(value.text) } --: is(own, NewLine)
		return own
	end
	--: is_function(note, { board.NewLine }, { NewLine })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewLine, { Watcher }, { watching.Kind(board.NewLine, NewLine) })
function texts.NewLine(value)
	--: is(value, NewLine)
	return watching.fields("NewLine", watching.field("from", texts.Thing(value.from)) .. watching.field("to", texts.Thing(value.to)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.NewText(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewText)
		local own = { is = "new text", thing = watching.optional(kinds.Thing(watcher)).note(value.thing), line = watching.optional(kinds.Line(watcher)).note(value.line), text = watching.content(keeps(watcher, "NewText.text")).note(value.text) } --: is(own, NewText)
		return own
	end
	--: is_function(note, { board.NewText }, { NewText })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewText, { Watcher }, { watching.Kind(board.NewText, NewText) })
function texts.NewText(value)
	--: is(value, NewText)
	return watching.fields("NewText", watching.field("thing", watching.optional_text(texts.Thing)(value.thing)) .. watching.field("line", watching.optional_text(texts.Line)(value.line)) .. watching.field("text", watching.content_text(value.text)))
end

function kinds.NewPlace(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewPlace)
		local own = { is = "new place", thing = kinds.Thing(watcher).note(value.thing), place = value.place } --: is(own, NewPlace)
		return own
	end
	--: is_function(note, { board.NewPlace }, { NewPlace })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewPlace, { Watcher }, { watching.Kind(board.NewPlace, NewPlace) })
function texts.NewPlace(value)
	--: is(value, NewPlace)
	return watching.fields("NewPlace", watching.field("thing", texts.Thing(value.thing)) .. watching.field("place", texts.Place(value.place)))
end

function kinds.Removal(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Removal)
		local own = { is = "removal", thing = watching.optional(kinds.Thing(watcher)).note(value.thing), line = watching.optional(kinds.Line(watcher)).note(value.line) } --: is(own, Removal)
		return own
	end
	--: is_function(note, { board.Removal }, { Removal })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Removal, { Watcher }, { watching.Kind(board.Removal, Removal) })
function texts.Removal(value)
	--: is(value, Removal)
	return watching.fields("Removal", watching.field("thing", watching.optional_text(texts.Thing)(value.thing)) .. watching.field("line", watching.optional_text(texts.Line)(value.line)))
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Edit)
		if value.is == "new thing" then return kinds.NewThing(watcher).note(value)
		elseif value.is == "new line" then return kinds.NewLine(watcher).note(value)
		elseif value.is == "new text" then return kinds.NewText(watcher).note(value)
		elseif value.is == "new place" then return kinds.NewPlace(watcher).note(value)
		else return kinds.Removal(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Edit, { Watcher }, { watching.Kind(board.Edit, Edit) })
function texts.Edit(value)
	--: is(value, Edit)
		if value.is == "new thing" then return texts.NewThing(value)
		elseif value.is == "new line" then return texts.NewLine(value)
		elseif value.is == "new text" then return texts.NewText(value)
		elseif value.is == "new place" then return texts.NewPlace(value)
		else return texts.Removal(value) end
end

function kinds.Board(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Board)
		local own = { format = value.format, content = watching.content(keeps(watcher, "Board.content")).note(value.content), things = watching.list(kinds.Thing(watcher)).note(value.things), lines = watching.list(kinds.Line(watcher)).note(value.lines), change = value.change } --: is(own, Board)
		if keeps(watcher, "AddressThing.address") and keeps(watcher, "Board.content") and keeps(watcher, "FileThing.address") and keeps(watcher, "FileThing.part") and keeps(watcher, "GroupThing.text") and keeps(watcher, "Line.text") and keeps(watcher, "PictureThing.address") and keeps(watcher, "ShapeThing.text") and keeps(watcher, "TextThing.text") then Board_whole[own] = value end
		return own
	end
	--: is_function(note, { board.Board }, { Board })
	local function unwrap(value)
		--: is(value, board.Board)
		return Board_originals[value] or value
	end
	--: is_function(unwrap, { board.Board }, { board.Board })
	local function wrap(value)
		--: is(value, board.Board)
		local own_change = value.change
		local kept = {} --: is(kept, List(board.Board))
		local function on() return note(kept[1] or value) end
		local wrapped = {
			format = value.format,
			content = value.content,
			things = value.things,
			lines = value.lines,
			change = function(given, told)
			local given_noted = watching.list(kinds.Edit(watcher)).note(given)
			return watching.called(function(own_told) return own_change(watching.list(kinds.Edit(watcher)).unwrap(given), own_told) end, kinds.Board(watcher), watcher.began, function(result)
				local call = { does = "board.Board.change", on = on(), given = given_noted, result = result } --: is(call, Call)
				return call
			end)(told)
		end,
		} --: is(wrapped, board.Board)
		kept[1] = wrapped
		Board_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { board.Board }, { board.Board })
	return { wrap = wrap, unwrap = unwrap, note = note }
end
--: is_function(kinds.Board, { Watcher }, { watching.Kind(board.Board, Board) })
function texts.Board(value)
	--: is(value, Board)
	return watching.fields("Board", watching.field("format", watching.quoted(value.format)) .. watching.field("content", watching.content_text(value.content)) .. watching.field("things", watching.list_text(texts.Thing)(value.things)) .. watching.field("lines", watching.list_text(texts.Line)(value.lines)))
end
function walks.Board(value, visitor)
	--: is(value, Board)
	--: is(visitor, Visitor)
	local take = visitor.Board
	if take then take(value) end
end

function M.Board(value, watcher)
	--: is(value, board.Board)
	--: is(watcher, Watcher)
	return kinds.Board(watcher).wrap(value)
end
--: is_function(M.Board, { board.Board, Watcher }, { board.Board })

function M.whole_Board(value)
	--: is(value, Board)
	return Board_whole[value]
end
--: is_function(M.whole_Board, { Board }, { Optional(board.Board) })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	walks.Board(call.on, visitor)
	watching.walk_result(walks.Board)(call.result, visitor)
end

function M.to_text(call)
	--: is(call, Call)
	return texts.Board(call.on) .. ": change(" .. watching.list_text(texts.Edit)(call.given) .. ")" .. watching.result_text(texts.Board)(call.result)
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
