-- From lua/boards/board.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local board = require("boards.board")
local results = require("results")
local watching = require("watching")

--: ContentPlace = OneOf("Address.address", "Belongs.link", "File.content", "FileThere.address", "FileThere.part", "Group.text", "Line.text", "Picture.address", "Shape.text", "Text.text")
--: Belongs = { groups = List(String), frame = Optional(String), link = Optional(watching.Content), is_locked = Boolean }
--: Text = { is = "text", text = watching.Content, is_markdown = Boolean, is_wrapped = Boolean }
--: Shape = { is = "shape", shape = board.ShapeKind, text = Optional(watching.Content) }
--: FileThere = { is = "file", address = watching.Content, part = Optional(watching.Content) }
--: Address = { is = "address", address = watching.Content }
--: Group = { is = "group", text = watching.Content }
--: Picture = { is = "picture", address = Optional(watching.Content), crop = Optional(board.Crop), is_mirrored_across = Boolean, is_mirrored_down = Boolean }
--: Line = { is = "line", points = List(board.Point), from = board.End, to = board.End, text = Optional(watching.Content), is_square = Boolean }
--: What = OneOf(Text, Shape, FileThere, Address, Group, Picture, board.Stroke, Line, board.Unknown)
--: Item = { id = String, place = board.Place, look = board.Look, belongs = Belongs, what = What }
--: Add = { is = "add", item = Item, above = Optional(String) }
--: NewWhat = { is = "what", id = String, what = What }
--: NewBelongs = { is = "belongs", id = String, belongs = Belongs }
--: Edit = OneOf(Add, board.Remove, board.NewPlace, NewWhat, board.NewLook, NewBelongs, board.NewOrder)
--: Board = { items = List(Item), holds = List(String), background = Optional(String) }
--: Changed = { board = Board, back = List(Edit), unfit = List(Edit) }
--: File = { format = String, content = watching.Content, board = Board }
--: Watcher = { keeps_content = Optional(Function({ ContentPlace }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.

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

function kinds.Dash(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Dash, { Watcher }, { watching.Kind(board.Dash, board.Dash) })
function texts.Dash(value)
	--: is(value, board.Dash)
	return watching.quoted(value)
end

function kinds.Align(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Align, { Watcher }, { watching.Kind(board.Align, board.Align) })
function texts.Align(value)
	--: is(value, board.Align)
	return watching.quoted(value)
end

function kinds.Look(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Look, { Watcher }, { watching.Kind(board.Look, board.Look) })
function texts.Look(value)
	--: is(value, board.Look)
	return watching.fields("Look", watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("fill", watching.optional_text(watching.quoted)(value.fill)) .. watching.field("line_width", watching.optional_text(watching.number_text)(value.line_width)) .. watching.field("opacity", watching.optional_text(watching.number_text)(value.opacity)) .. watching.field("text_size", watching.optional_text(watching.number_text)(value.text_size)) .. watching.field("dash", watching.optional_text(texts.Dash)(value.dash)) .. watching.field("align", watching.optional_text(texts.Align)(value.align)) .. watching.field("is_rounded", watching.boolean_text(value.is_rounded)))
end

function kinds.Belongs(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Belongs)
		local own = { groups = value.groups, frame = value.frame, link = watching.optional(watching.content(keeps(watcher, "Belongs.link"))).note(value.link), is_locked = value.is_locked } --: is(own, Belongs)
		return own
	end
	--: is_function(note, { board.Belongs }, { Belongs })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Belongs, { Watcher }, { watching.Kind(board.Belongs, Belongs) })
function texts.Belongs(value)
	--: is(value, Belongs)
	return watching.fields("Belongs", watching.field("groups", watching.list_text(watching.quoted)(value.groups)) .. watching.field("frame", watching.optional_text(watching.quoted)(value.frame)) .. watching.field("link", watching.optional_text(watching.content_text)(value.link)) .. watching.field("is_locked", watching.boolean_text(value.is_locked)))
end

function kinds.ShapeKind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.ShapeKind, { Watcher }, { watching.Kind(board.ShapeKind, board.ShapeKind) })
function texts.ShapeKind(value)
	--: is(value, board.ShapeKind)
	return watching.quoted(value)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Text)
		local own = { is = "text", text = watching.content(keeps(watcher, "Text.text")).note(value.text), is_markdown = value.is_markdown, is_wrapped = value.is_wrapped } --: is(own, Text)
		return own
	end
	--: is_function(note, { board.Text }, { Text })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Text, { Watcher }, { watching.Kind(board.Text, Text) })
function texts.Text(value)
	--: is(value, Text)
	return watching.fields("Text", watching.field("text", watching.content_text(value.text)) .. watching.field("is_markdown", watching.boolean_text(value.is_markdown)) .. watching.field("is_wrapped", watching.boolean_text(value.is_wrapped)))
end

function kinds.Shape(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Shape)
		local own = { is = "shape", shape = value.shape, text = watching.optional(watching.content(keeps(watcher, "Shape.text"))).note(value.text) } --: is(own, Shape)
		return own
	end
	--: is_function(note, { board.Shape }, { Shape })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Shape, { Watcher }, { watching.Kind(board.Shape, Shape) })
function texts.Shape(value)
	--: is(value, Shape)
	return watching.fields("Shape", watching.field("shape", texts.ShapeKind(value.shape)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.FileThere(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.FileThere)
		local own = { is = "file", address = watching.content(keeps(watcher, "FileThere.address")).note(value.address), part = watching.optional(watching.content(keeps(watcher, "FileThere.part"))).note(value.part) } --: is(own, FileThere)
		return own
	end
	--: is_function(note, { board.FileThere }, { FileThere })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.FileThere, { Watcher }, { watching.Kind(board.FileThere, FileThere) })
function texts.FileThere(value)
	--: is(value, FileThere)
	return watching.fields("FileThere", watching.field("address", watching.content_text(value.address)) .. watching.field("part", watching.optional_text(watching.content_text)(value.part)))
end

function kinds.Address(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Address)
		local own = { is = "address", address = watching.content(keeps(watcher, "Address.address")).note(value.address) } --: is(own, Address)
		return own
	end
	--: is_function(note, { board.Address }, { Address })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Address, { Watcher }, { watching.Kind(board.Address, Address) })
function texts.Address(value)
	--: is(value, Address)
	return watching.fields("Address", watching.field("address", watching.content_text(value.address)))
end

function kinds.Group(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Group)
		local own = { is = "group", text = watching.content(keeps(watcher, "Group.text")).note(value.text) } --: is(own, Group)
		return own
	end
	--: is_function(note, { board.Group }, { Group })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Group, { Watcher }, { watching.Kind(board.Group, Group) })
function texts.Group(value)
	--: is(value, Group)
	return watching.fields("Group", watching.field("text", watching.content_text(value.text)))
end

function kinds.Crop(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Crop, { Watcher }, { watching.Kind(board.Crop, board.Crop) })
function texts.Crop(value)
	--: is(value, board.Crop)
	return watching.fields("Crop", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("of_width", watching.number_text(value.of_width)) .. watching.field("of_height", watching.number_text(value.of_height)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Picture)
		local own = { is = "picture", address = watching.optional(watching.content(keeps(watcher, "Picture.address"))).note(value.address), crop = value.crop, is_mirrored_across = value.is_mirrored_across, is_mirrored_down = value.is_mirrored_down } --: is(own, Picture)
		return own
	end
	--: is_function(note, { board.Picture }, { Picture })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Picture, { Watcher }, { watching.Kind(board.Picture, Picture) })
function texts.Picture(value)
	--: is(value, Picture)
	return watching.fields("Picture", watching.field("address", watching.optional_text(watching.content_text)(value.address)) .. watching.field("crop", watching.optional_text(texts.Crop)(value.crop)) .. watching.field("is_mirrored_across", watching.boolean_text(value.is_mirrored_across)) .. watching.field("is_mirrored_down", watching.boolean_text(value.is_mirrored_down)))
end

function kinds.Stroke(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Stroke, { Watcher }, { watching.Kind(board.Stroke, board.Stroke) })
function texts.Stroke(value)
	--: is(value, board.Stroke)
	return watching.fields("Stroke", watching.field("points", watching.list_text(texts.Point)(value.points)) .. watching.field("is_free", watching.boolean_text(value.is_free)))
end

function kinds.End(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.End, { Watcher }, { watching.Kind(board.End, board.End) })
function texts.End(value)
	--: is(value, board.End)
	return watching.fields("End", watching.field("thing", watching.optional_text(watching.quoted)(value.thing)) .. watching.field("has_arrow", watching.boolean_text(value.has_arrow)) .. watching.field("is_aimed", watching.boolean_text(value.is_aimed)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Line)
		local own = { is = "line", points = value.points, from = value.from, to = value.to, text = watching.optional(watching.content(keeps(watcher, "Line.text"))).note(value.text), is_square = value.is_square } --: is(own, Line)
		return own
	end
	--: is_function(note, { board.Line }, { Line })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Line, { Watcher }, { watching.Kind(board.Line, Line) })
function texts.Line(value)
	--: is(value, Line)
	return watching.fields("Line", watching.field("points", watching.list_text(texts.Point)(value.points)) .. watching.field("from", texts.End(value.from)) .. watching.field("to", texts.End(value.to)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)) .. watching.field("is_square", watching.boolean_text(value.is_square)))
end

function kinds.Unknown(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Unknown, { Watcher }, { watching.Kind(board.Unknown, board.Unknown) })
function texts.Unknown(value)
	--: is(value, board.Unknown)
	return watching.fields("Unknown", watching.field("name", watching.quoted(value.name)))
end

function kinds.What(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.What)
		if value.is == "text" then return kinds.Text(watcher).note(value)
		elseif value.is == "shape" then return kinds.Shape(watcher).note(value)
		elseif value.is == "file" then return kinds.FileThere(watcher).note(value)
		elseif value.is == "address" then return kinds.Address(watcher).note(value)
		elseif value.is == "group" then return kinds.Group(watcher).note(value)
		elseif value.is == "picture" then return kinds.Picture(watcher).note(value)
		elseif value.is == "stroke" then return kinds.Stroke(watcher).note(value)
		elseif value.is == "line" then return kinds.Line(watcher).note(value)
		else return kinds.Unknown(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.What, { Watcher }, { watching.Kind(board.What, What) })
function texts.What(value)
	--: is(value, What)
		if value.is == "text" then return texts.Text(value)
		elseif value.is == "shape" then return texts.Shape(value)
		elseif value.is == "file" then return texts.FileThere(value)
		elseif value.is == "address" then return texts.Address(value)
		elseif value.is == "group" then return texts.Group(value)
		elseif value.is == "picture" then return texts.Picture(value)
		elseif value.is == "stroke" then return texts.Stroke(value)
		elseif value.is == "line" then return texts.Line(value)
		else return texts.Unknown(value) end
end

function kinds.Item(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Item)
		local own = { id = value.id, place = value.place, look = value.look, belongs = kinds.Belongs(watcher).note(value.belongs), what = kinds.What(watcher).note(value.what) } --: is(own, Item)
		return own
	end
	--: is_function(note, { board.Item }, { Item })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Item, { Watcher }, { watching.Kind(board.Item, Item) })
function texts.Item(value)
	--: is(value, Item)
	return watching.fields("Item", watching.field("id", watching.quoted(value.id)) .. watching.field("place", texts.Place(value.place)) .. watching.field("look", texts.Look(value.look)) .. watching.field("belongs", texts.Belongs(value.belongs)) .. watching.field("what", texts.What(value.what)))
end

function kinds.Add(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Add)
		local own = { is = "add", item = kinds.Item(watcher).note(value.item), above = value.above } --: is(own, Add)
		return own
	end
	--: is_function(note, { board.Add }, { Add })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Add, { Watcher }, { watching.Kind(board.Add, Add) })
function texts.Add(value)
	--: is(value, Add)
	return watching.fields("Add", watching.field("item", texts.Item(value.item)) .. watching.field("above", watching.optional_text(watching.quoted)(value.above)))
end

function kinds.Remove(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Remove, { Watcher }, { watching.Kind(board.Remove, board.Remove) })
function texts.Remove(value)
	--: is(value, board.Remove)
	return watching.fields("Remove", watching.field("id", watching.quoted(value.id)))
end

function kinds.NewPlace(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewPlace, { Watcher }, { watching.Kind(board.NewPlace, board.NewPlace) })
function texts.NewPlace(value)
	--: is(value, board.NewPlace)
	return watching.fields("NewPlace", watching.field("id", watching.quoted(value.id)) .. watching.field("place", texts.Place(value.place)))
end

function kinds.NewWhat(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewWhat)
		local own = { is = "what", id = value.id, what = kinds.What(watcher).note(value.what) } --: is(own, NewWhat)
		return own
	end
	--: is_function(note, { board.NewWhat }, { NewWhat })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewWhat, { Watcher }, { watching.Kind(board.NewWhat, NewWhat) })
function texts.NewWhat(value)
	--: is(value, NewWhat)
	return watching.fields("NewWhat", watching.field("id", watching.quoted(value.id)) .. watching.field("what", texts.What(value.what)))
end

function kinds.NewLook(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewLook, { Watcher }, { watching.Kind(board.NewLook, board.NewLook) })
function texts.NewLook(value)
	--: is(value, board.NewLook)
	return watching.fields("NewLook", watching.field("id", watching.quoted(value.id)) .. watching.field("look", texts.Look(value.look)))
end

function kinds.NewBelongs(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.NewBelongs)
		local own = { is = "belongs", id = value.id, belongs = kinds.Belongs(watcher).note(value.belongs) } --: is(own, NewBelongs)
		return own
	end
	--: is_function(note, { board.NewBelongs }, { NewBelongs })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.NewBelongs, { Watcher }, { watching.Kind(board.NewBelongs, NewBelongs) })
function texts.NewBelongs(value)
	--: is(value, NewBelongs)
	return watching.fields("NewBelongs", watching.field("id", watching.quoted(value.id)) .. watching.field("belongs", texts.Belongs(value.belongs)))
end

function kinds.NewOrder(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.NewOrder, { Watcher }, { watching.Kind(board.NewOrder, board.NewOrder) })
function texts.NewOrder(value)
	--: is(value, board.NewOrder)
	return watching.fields("NewOrder", watching.field("id", watching.quoted(value.id)) .. watching.field("above", watching.optional_text(watching.quoted)(value.above)))
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Edit)
		if value.is == "add" then return kinds.Add(watcher).note(value)
		elseif value.is == "remove" then return kinds.Remove(watcher).note(value)
		elseif value.is == "place" then return kinds.NewPlace(watcher).note(value)
		elseif value.is == "what" then return kinds.NewWhat(watcher).note(value)
		elseif value.is == "look" then return kinds.NewLook(watcher).note(value)
		elseif value.is == "belongs" then return kinds.NewBelongs(watcher).note(value)
		else return kinds.NewOrder(watcher).note(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Edit, { Watcher }, { watching.Kind(board.Edit, Edit) })
function texts.Edit(value)
	--: is(value, Edit)
		if value.is == "add" then return texts.Add(value)
		elseif value.is == "remove" then return texts.Remove(value)
		elseif value.is == "place" then return texts.NewPlace(value)
		elseif value.is == "what" then return texts.NewWhat(value)
		elseif value.is == "look" then return texts.NewLook(value)
		elseif value.is == "belongs" then return texts.NewBelongs(value)
		else return texts.NewOrder(value) end
end

function kinds.Board(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Board)
		local own = { items = watching.list(kinds.Item(watcher)).note(value.items), holds = value.holds, background = value.background } --: is(own, Board)
		return own
	end
	--: is_function(note, { board.Board }, { Board })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Board, { Watcher }, { watching.Kind(board.Board, Board) })
function texts.Board(value)
	--: is(value, Board)
	return watching.fields("Board", watching.field("items", watching.list_text(texts.Item)(value.items)) .. watching.field("holds", watching.list_text(watching.quoted)(value.holds)) .. watching.field("background", watching.optional_text(watching.quoted)(value.background)))
end

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.Changed)
		local own = { board = kinds.Board(watcher).note(value.board), back = watching.list(kinds.Edit(watcher)).note(value.back), unfit = watching.list(kinds.Edit(watcher)).note(value.unfit) } --: is(own, Changed)
		return own
	end
	--: is_function(note, { board.Changed }, { Changed })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.Changed, { Watcher }, { watching.Kind(board.Changed, Changed) })
function texts.Changed(value)
	--: is(value, Changed)
	return watching.fields("Changed", watching.field("board", texts.Board(value.board)) .. watching.field("back", watching.list_text(texts.Edit)(value.back)) .. watching.field("unfit", watching.list_text(texts.Edit)(value.unfit)))
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	local function note(value)
		--: is(value, board.File)
		local own = { format = value.format, content = watching.content(keeps(watcher, "File.content")).note(value.content), board = kinds.Board(watcher).note(value.board) } --: is(own, File)
		return own
	end
	--: is_function(note, { board.File }, { File })
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
--: is_function(kinds.File, { Watcher }, { watching.Kind(board.File, File) })
function texts.File(value)
	--: is(value, File)
	return watching.fields("File", watching.field("format", watching.quoted(value.format)) .. watching.field("content", watching.content_text(value.content)) .. watching.field("board", texts.Board(value.board)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
