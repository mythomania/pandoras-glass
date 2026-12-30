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
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.Place(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Place, board.Place))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Place(value)
	--: is(value, board.Place)
	--: returns(String)
	return watching.fields("Place", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("turned_radians", watching.number_text(value.turned_radians)))
end

function kinds.Point(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Point, board.Point))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Point(value)
	--: is(value, board.Point)
	--: returns(String)
	return watching.fields("Point", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)))
end

function kinds.Dash(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Dash, board.Dash))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Dash(value)
	--: is(value, board.Dash)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Align(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Align, board.Align))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Align(value)
	--: is(value, board.Align)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Look(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Look, board.Look))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Look(value)
	--: is(value, board.Look)
	--: returns(String)
	return watching.fields("Look", watching.field("color", watching.optional_text(watching.quoted)(value.color)) .. watching.field("fill", watching.optional_text(watching.quoted)(value.fill)) .. watching.field("line_width", watching.optional_text(watching.number_text)(value.line_width)) .. watching.field("opacity", watching.optional_text(watching.number_text)(value.opacity)) .. watching.field("text_size", watching.optional_text(watching.number_text)(value.text_size)) .. watching.field("dash", watching.optional_text(texts.Dash)(value.dash)) .. watching.field("align", watching.optional_text(texts.Align)(value.align)) .. watching.field("is_rounded", watching.boolean_text(value.is_rounded)))
end

function kinds.Belongs(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Belongs, Belongs))
	local function note(value)
		--: is(value, board.Belongs)
		--: returns(Belongs)
		local own = { groups = value.groups, frame = value.frame, link = watching.optional(watching.content(keeps(watcher, "Belongs.link"))).note(value.link), is_locked = value.is_locked } --: is(own, Belongs)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Belongs(value)
	--: is(value, Belongs)
	--: returns(String)
	return watching.fields("Belongs", watching.field("groups", watching.list_text(watching.quoted)(value.groups)) .. watching.field("frame", watching.optional_text(watching.quoted)(value.frame)) .. watching.field("link", watching.optional_text(watching.content_text)(value.link)) .. watching.field("is_locked", watching.boolean_text(value.is_locked)))
end

function kinds.ShapeKind(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.ShapeKind, board.ShapeKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.ShapeKind(value)
	--: is(value, board.ShapeKind)
	--: returns(String)
	return watching.quoted(value)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Text, Text))
	local function note(value)
		--: is(value, board.Text)
		--: returns(Text)
		local own = { is = "text", text = watching.content(keeps(watcher, "Text.text")).note(value.text), is_markdown = value.is_markdown, is_wrapped = value.is_wrapped } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return watching.fields("Text", watching.field("text", watching.content_text(value.text)) .. watching.field("is_markdown", watching.boolean_text(value.is_markdown)) .. watching.field("is_wrapped", watching.boolean_text(value.is_wrapped)))
end

function kinds.Shape(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Shape, Shape))
	local function note(value)
		--: is(value, board.Shape)
		--: returns(Shape)
		local own = { is = "shape", shape = value.shape, text = watching.optional(watching.content(keeps(watcher, "Shape.text"))).note(value.text) } --: is(own, Shape)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Shape(value)
	--: is(value, Shape)
	--: returns(String)
	return watching.fields("Shape", watching.field("shape", texts.ShapeKind(value.shape)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)))
end

function kinds.FileThere(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.FileThere, FileThere))
	local function note(value)
		--: is(value, board.FileThere)
		--: returns(FileThere)
		local own = { is = "file", address = watching.content(keeps(watcher, "FileThere.address")).note(value.address), part = watching.optional(watching.content(keeps(watcher, "FileThere.part"))).note(value.part) } --: is(own, FileThere)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.FileThere(value)
	--: is(value, FileThere)
	--: returns(String)
	return watching.fields("FileThere", watching.field("address", watching.content_text(value.address)) .. watching.field("part", watching.optional_text(watching.content_text)(value.part)))
end

function kinds.Address(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Address, Address))
	local function note(value)
		--: is(value, board.Address)
		--: returns(Address)
		local own = { is = "address", address = watching.content(keeps(watcher, "Address.address")).note(value.address) } --: is(own, Address)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Address(value)
	--: is(value, Address)
	--: returns(String)
	return watching.fields("Address", watching.field("address", watching.content_text(value.address)))
end

function kinds.Group(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Group, Group))
	local function note(value)
		--: is(value, board.Group)
		--: returns(Group)
		local own = { is = "group", text = watching.content(keeps(watcher, "Group.text")).note(value.text) } --: is(own, Group)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Group(value)
	--: is(value, Group)
	--: returns(String)
	return watching.fields("Group", watching.field("text", watching.content_text(value.text)))
end

function kinds.Crop(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Crop, board.Crop))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Crop(value)
	--: is(value, board.Crop)
	--: returns(String)
	return watching.fields("Crop", watching.field("x", watching.number_text(value.x)) .. watching.field("y", watching.number_text(value.y)) .. watching.field("width", watching.number_text(value.width)) .. watching.field("height", watching.number_text(value.height)) .. watching.field("of_width", watching.number_text(value.of_width)) .. watching.field("of_height", watching.number_text(value.of_height)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Picture, Picture))
	local function note(value)
		--: is(value, board.Picture)
		--: returns(Picture)
		local own = { is = "picture", address = watching.optional(watching.content(keeps(watcher, "Picture.address"))).note(value.address), crop = value.crop, is_mirrored_across = value.is_mirrored_across, is_mirrored_down = value.is_mirrored_down } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return watching.fields("Picture", watching.field("address", watching.optional_text(watching.content_text)(value.address)) .. watching.field("crop", watching.optional_text(texts.Crop)(value.crop)) .. watching.field("is_mirrored_across", watching.boolean_text(value.is_mirrored_across)) .. watching.field("is_mirrored_down", watching.boolean_text(value.is_mirrored_down)))
end

function kinds.Stroke(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Stroke, board.Stroke))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Stroke(value)
	--: is(value, board.Stroke)
	--: returns(String)
	return watching.fields("Stroke", watching.field("points", watching.list_text(texts.Point)(value.points)) .. watching.field("is_free", watching.boolean_text(value.is_free)))
end

function kinds.End(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.End, board.End))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.End(value)
	--: is(value, board.End)
	--: returns(String)
	return watching.fields("End", watching.field("thing", watching.optional_text(watching.quoted)(value.thing)) .. watching.field("has_arrow", watching.boolean_text(value.has_arrow)) .. watching.field("is_aimed", watching.boolean_text(value.is_aimed)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Line, Line))
	local function note(value)
		--: is(value, board.Line)
		--: returns(Line)
		local own = { is = "line", points = value.points, from = value.from, to = value.to, text = watching.optional(watching.content(keeps(watcher, "Line.text"))).note(value.text), is_square = value.is_square } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return watching.fields("Line", watching.field("points", watching.list_text(texts.Point)(value.points)) .. watching.field("from", texts.End(value.from)) .. watching.field("to", texts.End(value.to)) .. watching.field("text", watching.optional_text(watching.content_text)(value.text)) .. watching.field("is_square", watching.boolean_text(value.is_square)))
end

function kinds.Unknown(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Unknown, board.Unknown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Unknown(value)
	--: is(value, board.Unknown)
	--: returns(String)
	return watching.fields("Unknown", watching.field("name", watching.quoted(value.name)))
end

function kinds.What(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.What, What))
	local function note(value)
		--: is(value, board.What)
		--: returns(What)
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
function texts.What(value)
	--: is(value, What)
	--: returns(String)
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
	--: returns(watching.Kind(board.Item, Item))
	local function note(value)
		--: is(value, board.Item)
		--: returns(Item)
		local own = { id = value.id, place = value.place, look = value.look, belongs = kinds.Belongs(watcher).note(value.belongs), what = kinds.What(watcher).note(value.what) } --: is(own, Item)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Item(value)
	--: is(value, Item)
	--: returns(String)
	return watching.fields("Item", watching.field("id", watching.quoted(value.id)) .. watching.field("place", texts.Place(value.place)) .. watching.field("look", texts.Look(value.look)) .. watching.field("belongs", texts.Belongs(value.belongs)) .. watching.field("what", texts.What(value.what)))
end

function kinds.Add(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Add, Add))
	local function note(value)
		--: is(value, board.Add)
		--: returns(Add)
		local own = { is = "add", item = kinds.Item(watcher).note(value.item), above = value.above } --: is(own, Add)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Add(value)
	--: is(value, Add)
	--: returns(String)
	return watching.fields("Add", watching.field("item", texts.Item(value.item)) .. watching.field("above", watching.optional_text(watching.quoted)(value.above)))
end

function kinds.Remove(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.Remove, board.Remove))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.Remove(value)
	--: is(value, board.Remove)
	--: returns(String)
	return watching.fields("Remove", watching.field("id", watching.quoted(value.id)))
end

function kinds.NewPlace(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.NewPlace, board.NewPlace))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.NewPlace(value)
	--: is(value, board.NewPlace)
	--: returns(String)
	return watching.fields("NewPlace", watching.field("id", watching.quoted(value.id)) .. watching.field("place", texts.Place(value.place)))
end

function kinds.NewWhat(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.NewWhat, NewWhat))
	local function note(value)
		--: is(value, board.NewWhat)
		--: returns(NewWhat)
		local own = { is = "what", id = value.id, what = kinds.What(watcher).note(value.what) } --: is(own, NewWhat)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.NewWhat(value)
	--: is(value, NewWhat)
	--: returns(String)
	return watching.fields("NewWhat", watching.field("id", watching.quoted(value.id)) .. watching.field("what", texts.What(value.what)))
end

function kinds.NewLook(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.NewLook, board.NewLook))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.NewLook(value)
	--: is(value, board.NewLook)
	--: returns(String)
	return watching.fields("NewLook", watching.field("id", watching.quoted(value.id)) .. watching.field("look", texts.Look(value.look)))
end

function kinds.NewBelongs(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.NewBelongs, NewBelongs))
	local function note(value)
		--: is(value, board.NewBelongs)
		--: returns(NewBelongs)
		local own = { is = "belongs", id = value.id, belongs = kinds.Belongs(watcher).note(value.belongs) } --: is(own, NewBelongs)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.NewBelongs(value)
	--: is(value, NewBelongs)
	--: returns(String)
	return watching.fields("NewBelongs", watching.field("id", watching.quoted(value.id)) .. watching.field("belongs", texts.Belongs(value.belongs)))
end

function kinds.NewOrder(_)
	--: is(_, Watcher)
	--: returns(watching.Kind(board.NewOrder, board.NewOrder))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
function texts.NewOrder(value)
	--: is(value, board.NewOrder)
	--: returns(String)
	return watching.fields("NewOrder", watching.field("id", watching.quoted(value.id)) .. watching.field("above", watching.optional_text(watching.quoted)(value.above)))
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Edit, Edit))
	local function note(value)
		--: is(value, board.Edit)
		--: returns(Edit)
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
function texts.Edit(value)
	--: is(value, Edit)
	--: returns(String)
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
	--: returns(watching.Kind(board.Board, Board))
	local function note(value)
		--: is(value, board.Board)
		--: returns(Board)
		local own = { items = watching.list(kinds.Item(watcher)).note(value.items), holds = value.holds, background = value.background } --: is(own, Board)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Board(value)
	--: is(value, Board)
	--: returns(String)
	return watching.fields("Board", watching.field("items", watching.list_text(texts.Item)(value.items)) .. watching.field("holds", watching.list_text(watching.quoted)(value.holds)) .. watching.field("background", watching.optional_text(watching.quoted)(value.background)))
end

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.Changed, Changed))
	local function note(value)
		--: is(value, board.Changed)
		--: returns(Changed)
		local own = { board = kinds.Board(watcher).note(value.board), back = watching.list(kinds.Edit(watcher)).note(value.back), unfit = watching.list(kinds.Edit(watcher)).note(value.unfit) } --: is(own, Changed)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.Changed(value)
	--: is(value, Changed)
	--: returns(String)
	return watching.fields("Changed", watching.field("board", texts.Board(value.board)) .. watching.field("back", watching.list_text(texts.Edit)(value.back)) .. watching.field("unfit", watching.list_text(texts.Edit)(value.unfit)))
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	--: returns(watching.Kind(board.File, File))
	local function note(value)
		--: is(value, board.File)
		--: returns(File)
		local own = { format = value.format, content = watching.content(keeps(watcher, "File.content")).note(value.content), board = kinds.Board(watcher).note(value.board) } --: is(own, File)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = note }
end
function texts.File(value)
	--: is(value, File)
	--: returns(String)
	return watching.fields("File", watching.field("format", watching.quoted(value.format)) .. watching.field("content", watching.content_text(value.content)) .. watching.field("board", texts.Board(value.board)))
end

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
