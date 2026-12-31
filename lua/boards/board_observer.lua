-- From lua/boards/board.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local board = require("boards.board")
local results = require("results")
local call_observer = require("call_observer")

--: Place = OneOf("Address.address", "File.content", "FileThere.address", "FileThere.subpath", "Group.text", "ItemMetadata.link", "Line.text", "Picture.address", "Shape.text", "Text.text")
--: ItemMetadata = { groups = List(String), frame = Optional(String), link = Optional(call_observer.ObservedContent), is_locked = Boolean }
--: Text = { discriminator = "text", text = call_observer.ObservedContent, is_markdown = Boolean, is_wrapped = Boolean }
--: Shape = { discriminator = "shape", shape = board.ShapeKind, text = Optional(call_observer.ObservedContent) }
--: FileThere = { discriminator = "file", address = call_observer.ObservedContent, subpath = Optional(call_observer.ObservedContent) }
--: Address = { discriminator = "address", address = call_observer.ObservedContent }
--: Group = { discriminator = "group", text = call_observer.ObservedContent }
--: Picture = { discriminator = "picture", address = Optional(call_observer.ObservedContent), crop = Optional(board.Crop), is_mirrored_across = Boolean, is_mirrored_down = Boolean }
--: Line = { discriminator = "line", relative_points = List(board.Point), source_end = board.LineEnd, target_end = board.LineEnd, text = Optional(call_observer.ObservedContent), is_square = Boolean }
--: ItemContent = OneOf(Text, Shape, FileThere, Address, Group, Picture, board.Stroke, Line, board.Unknown)
--: Item = { id = String, rectangle = board.RotatedRectangle, style = board.ItemStyle, metadata = ItemMetadata, content = ItemContent }
--: Add = { discriminator = "add", item = Item, above_item_id = Optional(String) }
--: ContentEdit = { discriminator = "what", id = String, content = ItemContent }
--: MetadataEdit = { discriminator = "belongs", id = String, metadata = ItemMetadata }
--: Edit = OneOf(Add, board.Remove, board.RectangleEdit, ContentEdit, board.StyleEdit, MetadataEdit, board.OrderEdit)
--: Board = { items = List(Item), supported_features = List(String), background = Optional(String) }
--: Changed = { board = Board, inverse_edits = List(Edit), unfit = List(Edit) }
--: File = { format = String, content = call_observer.ObservedContent, board = Board }
--: Watcher = { keeps_content = Optional(Function({ Place }, { Boolean })) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.

local function keeps(watcher, place)
	--: is(watcher, Watcher)
	--: is(place, Place)
	--: returns(Boolean)
	local keeps_content = watcher.keeps_content
	return keeps_content ~= nil and keeps_content(place)
end

function kinds.RotatedRectangle(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.RotatedRectangle, board.RotatedRectangle))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RotatedRectangle(value)
	--: is(value, board.RotatedRectangle)
	--: returns(String)
	return call_observer.format_record("RotatedRectangle", call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("width", call_observer.text_from_number(value.width)) .. call_observer.format_field("height", call_observer.text_from_number(value.height)) .. call_observer.format_field("turned_radians", call_observer.text_from_number(value.turned_radians)))
end

function kinds.Point(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Point, board.Point))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Point(value)
	--: is(value, board.Point)
	--: returns(String)
	return call_observer.format_record("Point", call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)))
end

function kinds.Dash(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Dash, board.Dash))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Dash(value)
	--: is(value, board.Dash)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Align(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Align, board.Align))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Align(value)
	--: is(value, board.Align)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.ItemStyle(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.ItemStyle, board.ItemStyle))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ItemStyle(value)
	--: is(value, board.ItemStyle)
	--: returns(String)
	return call_observer.format_record("ItemStyle", call_observer.format_field("color", call_observer.create_optional_formatter(call_observer.quote_text)(value.color)) .. call_observer.format_field("fill", call_observer.create_optional_formatter(call_observer.quote_text)(value.fill)) .. call_observer.format_field("line_width", call_observer.create_optional_formatter(call_observer.text_from_number)(value.line_width)) .. call_observer.format_field("opacity", call_observer.create_optional_formatter(call_observer.text_from_number)(value.opacity)) .. call_observer.format_field("text_size", call_observer.create_optional_formatter(call_observer.text_from_number)(value.text_size)) .. call_observer.format_field("dash", call_observer.create_optional_formatter(texts.Dash)(value.dash)) .. call_observer.format_field("align", call_observer.create_optional_formatter(texts.Align)(value.align)) .. call_observer.format_field("is_rounded", call_observer.text_from_boolean(value.is_rounded)))
end

function kinds.ItemMetadata(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.ItemMetadata, ItemMetadata))
	local function create_observed_value(value)
		--: is(value, board.ItemMetadata)
		--: returns(ItemMetadata)
		local own = { groups = value.groups, frame = value.frame, link = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "ItemMetadata.link"))).create_observed_value(value.link), is_locked = value.is_locked } --: is(own, ItemMetadata)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ItemMetadata(value)
	--: is(value, ItemMetadata)
	--: returns(String)
	return call_observer.format_record("ItemMetadata", call_observer.format_field("groups", call_observer.create_list_formatter(call_observer.quote_text)(value.groups)) .. call_observer.format_field("frame", call_observer.create_optional_formatter(call_observer.quote_text)(value.frame)) .. call_observer.format_field("link", call_observer.create_optional_formatter(call_observer.text_from_content)(value.link)) .. call_observer.format_field("is_locked", call_observer.text_from_boolean(value.is_locked)))
end

function kinds.ShapeKind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.ShapeKind, board.ShapeKind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.ShapeKind(value)
	--: is(value, board.ShapeKind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Text(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Text, Text))
	local function create_observed_value(value)
		--: is(value, board.Text)
		--: returns(Text)
		local own = { discriminator = "text", text = call_observer.create_content_wrapper(keeps(watcher, "Text.text")).create_observed_value(value.text), is_markdown = value.is_markdown, is_wrapped = value.is_wrapped } --: is(own, Text)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Text(value)
	--: is(value, Text)
	--: returns(String)
	return call_observer.format_record("Text", call_observer.format_field("text", call_observer.text_from_content(value.text)) .. call_observer.format_field("is_markdown", call_observer.text_from_boolean(value.is_markdown)) .. call_observer.format_field("is_wrapped", call_observer.text_from_boolean(value.is_wrapped)))
end

function kinds.Shape(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Shape, Shape))
	local function create_observed_value(value)
		--: is(value, board.Shape)
		--: returns(Shape)
		local own = { discriminator = "shape", shape = value.shape, text = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Shape.text"))).create_observed_value(value.text) } --: is(own, Shape)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Shape(value)
	--: is(value, Shape)
	--: returns(String)
	return call_observer.format_record("Shape", call_observer.format_field("shape", texts.ShapeKind(value.shape)) .. call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_content)(value.text)))
end

function kinds.FileThere(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.FileThere, FileThere))
	local function create_observed_value(value)
		--: is(value, board.FileThere)
		--: returns(FileThere)
		local own = { discriminator = "file", address = call_observer.create_content_wrapper(keeps(watcher, "FileThere.address")).create_observed_value(value.address), subpath = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "FileThere.subpath"))).create_observed_value(value.subpath) } --: is(own, FileThere)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.FileThere(value)
	--: is(value, FileThere)
	--: returns(String)
	return call_observer.format_record("FileThere", call_observer.format_field("address", call_observer.text_from_content(value.address)) .. call_observer.format_field("subpath", call_observer.create_optional_formatter(call_observer.text_from_content)(value.subpath)))
end

function kinds.Address(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Address, Address))
	local function create_observed_value(value)
		--: is(value, board.Address)
		--: returns(Address)
		local own = { discriminator = "address", address = call_observer.create_content_wrapper(keeps(watcher, "Address.address")).create_observed_value(value.address) } --: is(own, Address)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Address(value)
	--: is(value, Address)
	--: returns(String)
	return call_observer.format_record("Address", call_observer.format_field("address", call_observer.text_from_content(value.address)))
end

function kinds.Group(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Group, Group))
	local function create_observed_value(value)
		--: is(value, board.Group)
		--: returns(Group)
		local own = { discriminator = "group", text = call_observer.create_content_wrapper(keeps(watcher, "Group.text")).create_observed_value(value.text) } --: is(own, Group)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Group(value)
	--: is(value, Group)
	--: returns(String)
	return call_observer.format_record("Group", call_observer.format_field("text", call_observer.text_from_content(value.text)))
end

function kinds.Crop(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Crop, board.Crop))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Crop(value)
	--: is(value, board.Crop)
	--: returns(String)
	return call_observer.format_record("Crop", call_observer.format_field("x", call_observer.text_from_number(value.x)) .. call_observer.format_field("y", call_observer.text_from_number(value.y)) .. call_observer.format_field("width", call_observer.text_from_number(value.width)) .. call_observer.format_field("height", call_observer.text_from_number(value.height)) .. call_observer.format_field("of_width", call_observer.text_from_number(value.of_width)) .. call_observer.format_field("of_height", call_observer.text_from_number(value.of_height)))
end

function kinds.Picture(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Picture, Picture))
	local function create_observed_value(value)
		--: is(value, board.Picture)
		--: returns(Picture)
		local own = { discriminator = "picture", address = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Picture.address"))).create_observed_value(value.address), crop = value.crop, is_mirrored_across = value.is_mirrored_across, is_mirrored_down = value.is_mirrored_down } --: is(own, Picture)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Picture(value)
	--: is(value, Picture)
	--: returns(String)
	return call_observer.format_record("Picture", call_observer.format_field("address", call_observer.create_optional_formatter(call_observer.text_from_content)(value.address)) .. call_observer.format_field("crop", call_observer.create_optional_formatter(texts.Crop)(value.crop)) .. call_observer.format_field("is_mirrored_across", call_observer.text_from_boolean(value.is_mirrored_across)) .. call_observer.format_field("is_mirrored_down", call_observer.text_from_boolean(value.is_mirrored_down)))
end

function kinds.Stroke(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Stroke, board.Stroke))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Stroke(value)
	--: is(value, board.Stroke)
	--: returns(String)
	return call_observer.format_record("Stroke", call_observer.format_field("relative_points", call_observer.create_list_formatter(texts.Point)(value.relative_points)) .. call_observer.format_field("is_free", call_observer.text_from_boolean(value.is_free)))
end

function kinds.LineEnd(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.LineEnd, board.LineEnd))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.LineEnd(value)
	--: is(value, board.LineEnd)
	--: returns(String)
	return call_observer.format_record("LineEnd", call_observer.format_field("connected_item_id", call_observer.create_optional_formatter(call_observer.quote_text)(value.connected_item_id)) .. call_observer.format_field("has_arrow", call_observer.text_from_boolean(value.has_arrow)) .. call_observer.format_field("is_aimed", call_observer.text_from_boolean(value.is_aimed)))
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Line, Line))
	local function create_observed_value(value)
		--: is(value, board.Line)
		--: returns(Line)
		local own = { discriminator = "line", relative_points = value.relative_points, source_end = value.source_end, target_end = value.target_end, text = call_observer.create_optional_wrapper(call_observer.create_content_wrapper(keeps(watcher, "Line.text"))).create_observed_value(value.text), is_square = value.is_square } --: is(own, Line)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Line(value)
	--: is(value, Line)
	--: returns(String)
	return call_observer.format_record("Line", call_observer.format_field("relative_points", call_observer.create_list_formatter(texts.Point)(value.relative_points)) .. call_observer.format_field("source_end", texts.LineEnd(value.source_end)) .. call_observer.format_field("target_end", texts.LineEnd(value.target_end)) .. call_observer.format_field("text", call_observer.create_optional_formatter(call_observer.text_from_content)(value.text)) .. call_observer.format_field("is_square", call_observer.text_from_boolean(value.is_square)))
end

function kinds.Unknown(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Unknown, board.Unknown))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Unknown(value)
	--: is(value, board.Unknown)
	--: returns(String)
	return call_observer.format_record("Unknown", call_observer.format_field("name", call_observer.quote_text(value.name)))
end

function kinds.ItemContent(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.ItemContent, ItemContent))
	local function create_observed_value(value)
		--: is(value, board.ItemContent)
		--: returns(ItemContent)
		if value.discriminator == "text" then return kinds.Text(watcher).create_observed_value(value)
		elseif value.discriminator == "shape" then return kinds.Shape(watcher).create_observed_value(value)
		elseif value.discriminator == "file" then return kinds.FileThere(watcher).create_observed_value(value)
		elseif value.discriminator == "address" then return kinds.Address(watcher).create_observed_value(value)
		elseif value.discriminator == "group" then return kinds.Group(watcher).create_observed_value(value)
		elseif value.discriminator == "picture" then return kinds.Picture(watcher).create_observed_value(value)
		elseif value.discriminator == "stroke" then return kinds.Stroke(watcher).create_observed_value(value)
		elseif value.discriminator == "line" then return kinds.Line(watcher).create_observed_value(value)
		else return kinds.Unknown(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ItemContent(value)
	--: is(value, ItemContent)
	--: returns(String)
		if value.discriminator == "text" then return texts.Text(value)
		elseif value.discriminator == "shape" then return texts.Shape(value)
		elseif value.discriminator == "file" then return texts.FileThere(value)
		elseif value.discriminator == "address" then return texts.Address(value)
		elseif value.discriminator == "group" then return texts.Group(value)
		elseif value.discriminator == "picture" then return texts.Picture(value)
		elseif value.discriminator == "stroke" then return texts.Stroke(value)
		elseif value.discriminator == "line" then return texts.Line(value)
		else return texts.Unknown(value) end
end

function kinds.Item(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Item, Item))
	local function create_observed_value(value)
		--: is(value, board.Item)
		--: returns(Item)
		local own = { id = value.id, rectangle = value.rectangle, style = value.style, metadata = kinds.ItemMetadata(watcher).create_observed_value(value.metadata), content = kinds.ItemContent(watcher).create_observed_value(value.content) } --: is(own, Item)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Item(value)
	--: is(value, Item)
	--: returns(String)
	return call_observer.format_record("Item", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("rectangle", texts.RotatedRectangle(value.rectangle)) .. call_observer.format_field("style", texts.ItemStyle(value.style)) .. call_observer.format_field("metadata", texts.ItemMetadata(value.metadata)) .. call_observer.format_field("content", texts.ItemContent(value.content)))
end

function kinds.Add(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Add, Add))
	local function create_observed_value(value)
		--: is(value, board.Add)
		--: returns(Add)
		local own = { discriminator = "add", item = kinds.Item(watcher).create_observed_value(value.item), above_item_id = value.above_item_id } --: is(own, Add)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Add(value)
	--: is(value, Add)
	--: returns(String)
	return call_observer.format_record("Add", call_observer.format_field("item", texts.Item(value.item)) .. call_observer.format_field("above_item_id", call_observer.create_optional_formatter(call_observer.quote_text)(value.above_item_id)))
end

function kinds.Remove(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.Remove, board.Remove))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Remove(value)
	--: is(value, board.Remove)
	--: returns(String)
	return call_observer.format_record("Remove", call_observer.format_field("id", call_observer.quote_text(value.id)))
end

function kinds.RectangleEdit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.RectangleEdit, board.RectangleEdit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.RectangleEdit(value)
	--: is(value, board.RectangleEdit)
	--: returns(String)
	return call_observer.format_record("RectangleEdit", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("rectangle", texts.RotatedRectangle(value.rectangle)))
end

function kinds.ContentEdit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.ContentEdit, ContentEdit))
	local function create_observed_value(value)
		--: is(value, board.ContentEdit)
		--: returns(ContentEdit)
		local own = { discriminator = "what", id = value.id, content = kinds.ItemContent(watcher).create_observed_value(value.content) } --: is(own, ContentEdit)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.ContentEdit(value)
	--: is(value, ContentEdit)
	--: returns(String)
	return call_observer.format_record("ContentEdit", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("content", texts.ItemContent(value.content)))
end

function kinds.StyleEdit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.StyleEdit, board.StyleEdit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.StyleEdit(value)
	--: is(value, board.StyleEdit)
	--: returns(String)
	return call_observer.format_record("StyleEdit", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("style", texts.ItemStyle(value.style)))
end

function kinds.MetadataEdit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.MetadataEdit, MetadataEdit))
	local function create_observed_value(value)
		--: is(value, board.MetadataEdit)
		--: returns(MetadataEdit)
		local own = { discriminator = "belongs", id = value.id, metadata = kinds.ItemMetadata(watcher).create_observed_value(value.metadata) } --: is(own, MetadataEdit)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.MetadataEdit(value)
	--: is(value, MetadataEdit)
	--: returns(String)
	return call_observer.format_record("MetadataEdit", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("metadata", texts.ItemMetadata(value.metadata)))
end

function kinds.OrderEdit(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(board.OrderEdit, board.OrderEdit))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.OrderEdit(value)
	--: is(value, board.OrderEdit)
	--: returns(String)
	return call_observer.format_record("OrderEdit", call_observer.format_field("id", call_observer.quote_text(value.id)) .. call_observer.format_field("above_item_id", call_observer.create_optional_formatter(call_observer.quote_text)(value.above_item_id)))
end

function kinds.Edit(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Edit, Edit))
	local function create_observed_value(value)
		--: is(value, board.Edit)
		--: returns(Edit)
		if value.discriminator == "add" then return kinds.Add(watcher).create_observed_value(value)
		elseif value.discriminator == "remove" then return kinds.Remove(watcher).create_observed_value(value)
		elseif value.discriminator == "place" then return kinds.RectangleEdit(watcher).create_observed_value(value)
		elseif value.discriminator == "what" then return kinds.ContentEdit(watcher).create_observed_value(value)
		elseif value.discriminator == "look" then return kinds.StyleEdit(watcher).create_observed_value(value)
		elseif value.discriminator == "belongs" then return kinds.MetadataEdit(watcher).create_observed_value(value)
		else return kinds.OrderEdit(watcher).create_observed_value(value) end
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Edit(value)
	--: is(value, Edit)
	--: returns(String)
		if value.discriminator == "add" then return texts.Add(value)
		elseif value.discriminator == "remove" then return texts.Remove(value)
		elseif value.discriminator == "place" then return texts.RectangleEdit(value)
		elseif value.discriminator == "what" then return texts.ContentEdit(value)
		elseif value.discriminator == "look" then return texts.StyleEdit(value)
		elseif value.discriminator == "belongs" then return texts.MetadataEdit(value)
		else return texts.OrderEdit(value) end
end

function kinds.Board(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Board, Board))
	local function create_observed_value(value)
		--: is(value, board.Board)
		--: returns(Board)
		local own = { items = call_observer.create_list_wrapper(kinds.Item(watcher)).create_observed_value(value.items), supported_features = value.supported_features, background = value.background } --: is(own, Board)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Board(value)
	--: is(value, Board)
	--: returns(String)
	return call_observer.format_record("Board", call_observer.format_field("items", call_observer.create_list_formatter(texts.Item)(value.items)) .. call_observer.format_field("supported_features", call_observer.create_list_formatter(call_observer.quote_text)(value.supported_features)) .. call_observer.format_field("background", call_observer.create_optional_formatter(call_observer.quote_text)(value.background)))
end

function kinds.Changed(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.Changed, Changed))
	local function create_observed_value(value)
		--: is(value, board.Changed)
		--: returns(Changed)
		local own = { board = kinds.Board(watcher).create_observed_value(value.board), inverse_edits = call_observer.create_list_wrapper(kinds.Edit(watcher)).create_observed_value(value.inverse_edits), unfit = call_observer.create_list_wrapper(kinds.Edit(watcher)).create_observed_value(value.unfit) } --: is(own, Changed)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.Changed(value)
	--: is(value, Changed)
	--: returns(String)
	return call_observer.format_record("Changed", call_observer.format_field("board", texts.Board(value.board)) .. call_observer.format_field("inverse_edits", call_observer.create_list_formatter(texts.Edit)(value.inverse_edits)) .. call_observer.format_field("unfit", call_observer.create_list_formatter(texts.Edit)(value.unfit)))
end

function kinds.File(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(board.File, File))
	local function create_observed_value(value)
		--: is(value, board.File)
		--: returns(File)
		local own = { format = value.format, content = call_observer.create_content_wrapper(keeps(watcher, "File.content")).create_observed_value(value.content), board = kinds.Board(watcher).create_observed_value(value.board) } --: is(own, File)
		return own
	end
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = create_observed_value }
end
function texts.File(value)
	--: is(value, File)
	--: returns(String)
	return call_observer.format_record("File", call_observer.format_field("format", call_observer.quote_text(value.format)) .. call_observer.format_field("content", call_observer.text_from_content(value.content)) .. call_observer.format_field("board", texts.Board(value.board)))
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
