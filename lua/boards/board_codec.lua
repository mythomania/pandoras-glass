-- From lua/boards/board.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local board = require("boards.board")
local json = require("web.json")
local values = require("web.argument_validation")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "0b31af78"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.

function M.RotatedRectangle(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.RotatedRectangle))
	local function write(value, way)
		--: is(value, board.RotatedRectangle)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("turned_radians", carried.number.write(value.turned_radians, way .. "/turned_radians")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.RotatedRectangle)
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height), turned_radians = carried.number.read(f.turned_radians) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Point(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Point))
	local function write(value, way)
		--: is(value, board.Point)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Point)
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Dash(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Dash))
	local function write(value)
		--: is(value, board.Dash)
		--: returns(String)
		return json.any_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Dash)
		local text = values.text(value)
		if text == "dashed" then return "dashed" end
		if text == "dotted" then return "dotted" end
		return values.wrong("Dash")
	end
	local function key(_)
		--: is(_, board.Dash)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Align(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Align))
	local function write(value)
		--: is(value, board.Align)
		--: returns(String)
		return json.any_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Align)
		local text = values.text(value)
		if text == "left" then return "left" end
		if text == "center" then return "center" end
		if text == "right" then return "right" end
		return values.wrong("Align")
	end
	local function key(_)
		--: is(_, board.Align)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ItemStyle(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.ItemStyle))
	local function write(value, way)
		--: is(value, board.ItemStyle)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("color", carried.optional(carried.text).write(value.color, way .. "/color")), carried.field("fill", carried.optional(carried.text).write(value.fill, way .. "/fill")), carried.field("line_width", carried.optional(carried.number).write(value.line_width, way .. "/line_width")), carried.field("opacity", carried.optional(carried.number).write(value.opacity, way .. "/opacity")), carried.field("text_size", carried.optional(carried.number).write(value.text_size, way .. "/text_size")), carried.field("dash", carried.optional(M.Dash(side)).write(value.dash, way .. "/dash")), carried.field("align", carried.optional(M.Align(side)).write(value.align, way .. "/align")), carried.field("is_rounded", carried.boolean.write(value.is_rounded, way .. "/is_rounded")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.ItemStyle)
		local f = values.fields(value)
		return { color = carried.optional(carried.text).read(f.color), fill = carried.optional(carried.text).read(f.fill), line_width = carried.optional(carried.number).read(f.line_width), opacity = carried.optional(carried.number).read(f.opacity), text_size = carried.optional(carried.number).read(f.text_size), dash = carried.optional(M.Dash(side)).read(f.dash), align = carried.optional(M.Align(side)).read(f.align), is_rounded = carried.boolean.read(f.is_rounded) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ItemMetadata(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.ItemMetadata))
	local function write(value, way)
		--: is(value, board.ItemMetadata)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("groups", carried.list(carried.text, side).write(value.groups, way .. "/groups")), carried.field("frame", carried.optional(carried.text).write(value.frame, way .. "/frame")), carried.field("link", carried.optional(carried.content).write(value.link, way .. "/link")), carried.field("is_locked", carried.boolean.write(value.is_locked, way .. "/is_locked")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.ItemMetadata)
		local f = values.fields(value)
		return { groups = carried.list(carried.text, side).read(f.groups), frame = carried.optional(carried.text).read(f.frame), link = carried.optional(carried.content).read(f.link), is_locked = carried.boolean.read(f.is_locked) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ShapeKind(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.ShapeKind))
	local function write(value)
		--: is(value, board.ShapeKind)
		--: returns(String)
		return json.any_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.ShapeKind)
		local text = values.text(value)
		if text == "rectangle" then return "rectangle" end
		if text == "ellipse" then return "ellipse" end
		if text == "diamond" then return "diamond" end
		return values.wrong("ShapeKind")
	end
	local function key(_)
		--: is(_, board.ShapeKind)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Text(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Text))
	local function write(value, way)
		--: is(value, board.Text)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"text\""), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("is_markdown", carried.boolean.write(value.is_markdown, way .. "/is_markdown")), carried.field("is_wrapped", carried.boolean.write(value.is_wrapped, way .. "/is_wrapped")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Text)
		local f = values.fields(value)
		return { discriminator = "text", text = carried.content.read(f.text), is_markdown = carried.boolean.read(f.is_markdown), is_wrapped = carried.boolean.read(f.is_wrapped) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Shape(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Shape))
	local function write(value, way)
		--: is(value, board.Shape)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"shape\""), carried.field("shape", M.ShapeKind(side).write(value.shape, way .. "/shape")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Shape)
		local f = values.fields(value)
		return { discriminator = "shape", shape = M.ShapeKind(side).read(f.shape), text = carried.optional(carried.content).read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.FileThere(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.FileThere))
	local function write(value, way)
		--: is(value, board.FileThere)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"file\""), carried.field("address", carried.content.write(value.address, way .. "/address")), carried.field("subpath", carried.optional(carried.content).write(value.subpath, way .. "/subpath")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.FileThere)
		local f = values.fields(value)
		return { discriminator = "file", address = carried.content.read(f.address), subpath = carried.optional(carried.content).read(f.subpath) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Address(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Address))
	local function write(value, way)
		--: is(value, board.Address)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"address\""), carried.field("address", carried.content.write(value.address, way .. "/address")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Address)
		local f = values.fields(value)
		return { discriminator = "address", address = carried.content.read(f.address) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Group(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Group))
	local function write(value, way)
		--: is(value, board.Group)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"group\""), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Group)
		local f = values.fields(value)
		return { discriminator = "group", text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Crop(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Crop))
	local function write(value, way)
		--: is(value, board.Crop)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("of_width", carried.number.write(value.of_width, way .. "/of_width")), carried.field("of_height", carried.number.write(value.of_height, way .. "/of_height")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Crop)
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height), of_width = carried.number.read(f.of_width), of_height = carried.number.read(f.of_height) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Picture(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Picture))
	local function write(value, way)
		--: is(value, board.Picture)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"picture\""), carried.field("address", carried.optional(carried.content).write(value.address, way .. "/address")), carried.field("crop", carried.optional(M.Crop(side)).write(value.crop, way .. "/crop")), carried.field("is_mirrored_across", carried.boolean.write(value.is_mirrored_across, way .. "/is_mirrored_across")), carried.field("is_mirrored_down", carried.boolean.write(value.is_mirrored_down, way .. "/is_mirrored_down")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Picture)
		local f = values.fields(value)
		return { discriminator = "picture", address = carried.optional(carried.content).read(f.address), crop = carried.optional(M.Crop(side)).read(f.crop), is_mirrored_across = carried.boolean.read(f.is_mirrored_across), is_mirrored_down = carried.boolean.read(f.is_mirrored_down) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Stroke(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Stroke))
	local function write(value, way)
		--: is(value, board.Stroke)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"stroke\""), carried.field("relative_points", carried.list(M.Point(side), side).write(value.relative_points, way .. "/relative_points")), carried.field("is_free", carried.boolean.write(value.is_free, way .. "/is_free")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Stroke)
		local f = values.fields(value)
		return { discriminator = "stroke", relative_points = carried.list(M.Point(side), side).read(f.relative_points), is_free = carried.boolean.read(f.is_free) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.LineEnd(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.LineEnd))
	local function write(value, way)
		--: is(value, board.LineEnd)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("connected_item_id", carried.optional(carried.text).write(value.connected_item_id, way .. "/connected_item_id")), carried.field("has_arrow", carried.boolean.write(value.has_arrow, way .. "/has_arrow")), carried.field("is_aimed", carried.boolean.write(value.is_aimed, way .. "/is_aimed")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.LineEnd)
		local f = values.fields(value)
		return { connected_item_id = carried.optional(carried.text).read(f.connected_item_id), has_arrow = carried.boolean.read(f.has_arrow), is_aimed = carried.boolean.read(f.is_aimed) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Line(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Line))
	local function write(value, way)
		--: is(value, board.Line)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"line\""), carried.field("relative_points", carried.list(M.Point(side), side).write(value.relative_points, way .. "/relative_points")), carried.field("source_end", M.LineEnd(side).write(value.source_end, way .. "/source_end")), carried.field("target_end", M.LineEnd(side).write(value.target_end, way .. "/target_end")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("is_square", carried.boolean.write(value.is_square, way .. "/is_square")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Line)
		local f = values.fields(value)
		return { discriminator = "line", relative_points = carried.list(M.Point(side), side).read(f.relative_points), source_end = M.LineEnd(side).read(f.source_end), target_end = M.LineEnd(side).read(f.target_end), text = carried.optional(carried.content).read(f.text), is_square = carried.boolean.read(f.is_square) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Unknown(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Unknown))
	local function write(value, way)
		--: is(value, board.Unknown)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"unknown\""), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Unknown)
		local f = values.fields(value)
		return { discriminator = "unknown", name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ItemContent(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.ItemContent))
	local function write(value, way)
		--: is(value, board.ItemContent)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "text" then return M.Text(side).write(value, way) end
		if value.discriminator == "shape" then return M.Shape(side).write(value, way) end
		if value.discriminator == "file" then return M.FileThere(side).write(value, way) end
		if value.discriminator == "address" then return M.Address(side).write(value, way) end
		if value.discriminator == "group" then return M.Group(side).write(value, way) end
		if value.discriminator == "picture" then return M.Picture(side).write(value, way) end
		if value.discriminator == "stroke" then return M.Stroke(side).write(value, way) end
		if value.discriminator == "line" then return M.Line(side).write(value, way) end
		return M.Unknown(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.ItemContent)
		local which = values.text(values.fields(value).discriminator)
		if which == "text" then return M.Text(side).read(value) end
		if which == "shape" then return M.Shape(side).read(value) end
		if which == "file" then return M.FileThere(side).read(value) end
		if which == "address" then return M.Address(side).read(value) end
		if which == "group" then return M.Group(side).read(value) end
		if which == "picture" then return M.Picture(side).read(value) end
		if which == "stroke" then return M.Stroke(side).read(value) end
		if which == "line" then return M.Line(side).read(value) end
		if which == "unknown" then return M.Unknown(side).read(value) end
		return values.wrong("ItemContent")
	end
	local function key(value)
		--: is(value, board.ItemContent)
		--: returns(Optional(String))
		if value.discriminator == "text" then return M.Text(side).key(value) end
		if value.discriminator == "shape" then return M.Shape(side).key(value) end
		if value.discriminator == "file" then return M.FileThere(side).key(value) end
		if value.discriminator == "address" then return M.Address(side).key(value) end
		if value.discriminator == "group" then return M.Group(side).key(value) end
		if value.discriminator == "picture" then return M.Picture(side).key(value) end
		if value.discriminator == "stroke" then return M.Stroke(side).key(value) end
		if value.discriminator == "line" then return M.Line(side).key(value) end
		return M.Unknown(side).key(value)
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Item(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Item))
	local function write(value, way)
		--: is(value, board.Item)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("rectangle", M.RotatedRectangle(side).write(value.rectangle, way .. "/rectangle")), carried.field("style", M.ItemStyle(side).write(value.style, way .. "/style")), carried.field("metadata", M.ItemMetadata(side).write(value.metadata, way .. "/metadata")), carried.field("content", M.ItemContent(side).write(value.content, way .. "/content")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Item)
		local f = values.fields(value)
		return { id = carried.text.read(f.id), rectangle = M.RotatedRectangle(side).read(f.rectangle), style = M.ItemStyle(side).read(f.style), metadata = M.ItemMetadata(side).read(f.metadata), content = M.ItemContent(side).read(f.content) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Add(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Add))
	local function write(value, way)
		--: is(value, board.Add)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"add\""), carried.field("item", M.Item(side).write(value.item, way .. "/item")), carried.field("above_item_id", carried.optional(carried.text).write(value.above_item_id, way .. "/above_item_id")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Add)
		local f = values.fields(value)
		return { discriminator = "add", item = M.Item(side).read(f.item), above_item_id = carried.optional(carried.text).read(f.above_item_id) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Remove(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Remove))
	local function write(value, way)
		--: is(value, board.Remove)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"remove\""), carried.field("id", carried.text.write(value.id, way .. "/id")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Remove)
		local f = values.fields(value)
		return { discriminator = "remove", id = carried.text.read(f.id) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.RectangleEdit(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.RectangleEdit))
	local function write(value, way)
		--: is(value, board.RectangleEdit)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"place\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("rectangle", M.RotatedRectangle(side).write(value.rectangle, way .. "/rectangle")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.RectangleEdit)
		local f = values.fields(value)
		return { discriminator = "place", id = carried.text.read(f.id), rectangle = M.RotatedRectangle(side).read(f.rectangle) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ContentEdit(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.ContentEdit))
	local function write(value, way)
		--: is(value, board.ContentEdit)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"what\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("content", M.ItemContent(side).write(value.content, way .. "/content")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.ContentEdit)
		local f = values.fields(value)
		return { discriminator = "what", id = carried.text.read(f.id), content = M.ItemContent(side).read(f.content) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.StyleEdit(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.StyleEdit))
	local function write(value, way)
		--: is(value, board.StyleEdit)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"look\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("style", M.ItemStyle(side).write(value.style, way .. "/style")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.StyleEdit)
		local f = values.fields(value)
		return { discriminator = "look", id = carried.text.read(f.id), style = M.ItemStyle(side).read(f.style) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.MetadataEdit(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.MetadataEdit))
	local function write(value, way)
		--: is(value, board.MetadataEdit)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"belongs\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("metadata", M.ItemMetadata(side).write(value.metadata, way .. "/metadata")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.MetadataEdit)
		local f = values.fields(value)
		return { discriminator = "belongs", id = carried.text.read(f.id), metadata = M.ItemMetadata(side).read(f.metadata) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.OrderEdit(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(board.OrderEdit))
	local function write(value, way)
		--: is(value, board.OrderEdit)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("discriminator", "\"order\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("above_item_id", carried.optional(carried.text).write(value.above_item_id, way .. "/above_item_id")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.OrderEdit)
		local f = values.fields(value)
		return { discriminator = "order", id = carried.text.read(f.id), above_item_id = carried.optional(carried.text).read(f.above_item_id) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Edit(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Edit))
	local function write(value, way)
		--: is(value, board.Edit)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "add" then return M.Add(side).write(value, way) end
		if value.discriminator == "remove" then return M.Remove(side).write(value, way) end
		if value.discriminator == "place" then return M.RectangleEdit(side).write(value, way) end
		if value.discriminator == "what" then return M.ContentEdit(side).write(value, way) end
		if value.discriminator == "look" then return M.StyleEdit(side).write(value, way) end
		if value.discriminator == "belongs" then return M.MetadataEdit(side).write(value, way) end
		return M.OrderEdit(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Edit)
		local which = values.text(values.fields(value).discriminator)
		if which == "add" then return M.Add(side).read(value) end
		if which == "remove" then return M.Remove(side).read(value) end
		if which == "place" then return M.RectangleEdit(side).read(value) end
		if which == "what" then return M.ContentEdit(side).read(value) end
		if which == "look" then return M.StyleEdit(side).read(value) end
		if which == "belongs" then return M.MetadataEdit(side).read(value) end
		if which == "order" then return M.OrderEdit(side).read(value) end
		return values.wrong("Edit")
	end
	local function key(value)
		--: is(value, board.Edit)
		--: returns(Optional(String))
		if value.discriminator == "add" then return M.Add(side).key(value) end
		if value.discriminator == "remove" then return M.Remove(side).key(value) end
		if value.discriminator == "place" then return M.RectangleEdit(side).key(value) end
		if value.discriminator == "what" then return M.ContentEdit(side).key(value) end
		if value.discriminator == "look" then return M.StyleEdit(side).key(value) end
		if value.discriminator == "belongs" then return M.MetadataEdit(side).key(value) end
		return M.OrderEdit(side).key(value)
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Board(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Board))
	local function write(value, way)
		--: is(value, board.Board)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("items", carried.list(M.Item(side), side).write(value.items, way .. "/items")), carried.field("supported_features", carried.list(carried.text, side).write(value.supported_features, way .. "/supported_features")), carried.field("background", carried.optional(carried.text).write(value.background, way .. "/background")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Board)
		local f = values.fields(value)
		return { items = carried.list(M.Item(side), side).read(f.items), supported_features = carried.list(carried.text, side).read(f.supported_features), background = carried.optional(carried.text).read(f.background) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Changed(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.Changed))
	local function write(value, way)
		--: is(value, board.Changed)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("board", M.Board(side).write(value.board, way .. "/board")), carried.field("inverse_edits", carried.list(M.Edit(side), side).write(value.inverse_edits, way .. "/inverse_edits")), carried.field("unfit", carried.list(M.Edit(side), side).write(value.unfit, way .. "/unfit")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Changed)
		local f = values.fields(value)
		return { board = M.Board(side).read(f.board), inverse_edits = carried.list(M.Edit(side), side).read(f.inverse_edits), unfit = carried.list(M.Edit(side), side).read(f.unfit) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.File(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(board.File))
	local function write(value, way)
		--: is(value, board.File)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("content", carried.content.write(value.content, way .. "/content")), carried.field("board", M.Board(side).write(value.board, way .. "/board")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.File)
		local f = values.fields(value)
		return { format = carried.text.read(f.format), content = carried.content.read(f.content), board = M.Board(side).read(f.board) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
