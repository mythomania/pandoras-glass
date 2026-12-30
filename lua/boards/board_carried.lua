-- From lua/boards/board.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local board = require("boards.board")
local json = require("web.json")
local values = require("web.values")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "25609064"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.

function M.Place(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Place))
	local function write(value, way)
		--: is(value, board.Place)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("turned_radians", carried.number.write(value.turned_radians, way .. "/turned_radians")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Place)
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
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Point))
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
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Dash))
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
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Align))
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

function M.Look(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Look))
	local function write(value, way)
		--: is(value, board.Look)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("color", carried.optional(carried.text).write(value.color, way .. "/color")), carried.field("fill", carried.optional(carried.text).write(value.fill, way .. "/fill")), carried.field("line_width", carried.optional(carried.number).write(value.line_width, way .. "/line_width")), carried.field("opacity", carried.optional(carried.number).write(value.opacity, way .. "/opacity")), carried.field("text_size", carried.optional(carried.number).write(value.text_size, way .. "/text_size")), carried.field("dash", carried.optional(M.Dash(side)).write(value.dash, way .. "/dash")), carried.field("align", carried.optional(M.Align(side)).write(value.align, way .. "/align")), carried.field("is_rounded", carried.boolean.write(value.is_rounded, way .. "/is_rounded")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Look)
		local f = values.fields(value)
		return { color = carried.optional(carried.text).read(f.color), fill = carried.optional(carried.text).read(f.fill), line_width = carried.optional(carried.number).read(f.line_width), opacity = carried.optional(carried.number).read(f.opacity), text_size = carried.optional(carried.number).read(f.text_size), dash = carried.optional(M.Dash(side)).read(f.dash), align = carried.optional(M.Align(side)).read(f.align), is_rounded = carried.boolean.read(f.is_rounded) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Belongs(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Belongs))
	local function write(value, way)
		--: is(value, board.Belongs)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("groups", carried.list(carried.text, side).write(value.groups, way .. "/groups")), carried.field("frame", carried.optional(carried.text).write(value.frame, way .. "/frame")), carried.field("link", carried.optional(carried.content).write(value.link, way .. "/link")), carried.field("is_locked", carried.boolean.write(value.is_locked, way .. "/is_locked")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Belongs)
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
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.ShapeKind))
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
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Text))
	local function write(value, way)
		--: is(value, board.Text)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"text\""), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("is_markdown", carried.boolean.write(value.is_markdown, way .. "/is_markdown")), carried.field("is_wrapped", carried.boolean.write(value.is_wrapped, way .. "/is_wrapped")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Text)
		local f = values.fields(value)
		return { is = "text", text = carried.content.read(f.text), is_markdown = carried.boolean.read(f.is_markdown), is_wrapped = carried.boolean.read(f.is_wrapped) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Shape(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Shape))
	local function write(value, way)
		--: is(value, board.Shape)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"shape\""), carried.field("shape", M.ShapeKind(side).write(value.shape, way .. "/shape")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Shape)
		local f = values.fields(value)
		return { is = "shape", shape = M.ShapeKind(side).read(f.shape), text = carried.optional(carried.content).read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.FileThere(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.FileThere))
	local function write(value, way)
		--: is(value, board.FileThere)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"file\""), carried.field("address", carried.content.write(value.address, way .. "/address")), carried.field("part", carried.optional(carried.content).write(value.part, way .. "/part")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.FileThere)
		local f = values.fields(value)
		return { is = "file", address = carried.content.read(f.address), part = carried.optional(carried.content).read(f.part) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Address(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Address))
	local function write(value, way)
		--: is(value, board.Address)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"address\""), carried.field("address", carried.content.write(value.address, way .. "/address")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Address)
		local f = values.fields(value)
		return { is = "address", address = carried.content.read(f.address) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Group(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Group))
	local function write(value, way)
		--: is(value, board.Group)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"group\""), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Group)
		local f = values.fields(value)
		return { is = "group", text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Crop(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Crop))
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
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Picture))
	local function write(value, way)
		--: is(value, board.Picture)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"picture\""), carried.field("address", carried.optional(carried.content).write(value.address, way .. "/address")), carried.field("crop", carried.optional(M.Crop(side)).write(value.crop, way .. "/crop")), carried.field("is_mirrored_across", carried.boolean.write(value.is_mirrored_across, way .. "/is_mirrored_across")), carried.field("is_mirrored_down", carried.boolean.write(value.is_mirrored_down, way .. "/is_mirrored_down")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Picture)
		local f = values.fields(value)
		return { is = "picture", address = carried.optional(carried.content).read(f.address), crop = carried.optional(M.Crop(side)).read(f.crop), is_mirrored_across = carried.boolean.read(f.is_mirrored_across), is_mirrored_down = carried.boolean.read(f.is_mirrored_down) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Stroke(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Stroke))
	local function write(value, way)
		--: is(value, board.Stroke)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"stroke\""), carried.field("points", carried.list(M.Point(side), side).write(value.points, way .. "/points")), carried.field("is_free", carried.boolean.write(value.is_free, way .. "/is_free")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Stroke)
		local f = values.fields(value)
		return { is = "stroke", points = carried.list(M.Point(side), side).read(f.points), is_free = carried.boolean.read(f.is_free) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.End(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.End))
	local function write(value, way)
		--: is(value, board.End)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("thing", carried.optional(carried.text).write(value.thing, way .. "/thing")), carried.field("has_arrow", carried.boolean.write(value.has_arrow, way .. "/has_arrow")), carried.field("is_aimed", carried.boolean.write(value.is_aimed, way .. "/is_aimed")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.End)
		local f = values.fields(value)
		return { thing = carried.optional(carried.text).read(f.thing), has_arrow = carried.boolean.read(f.has_arrow), is_aimed = carried.boolean.read(f.is_aimed) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Line(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Line))
	local function write(value, way)
		--: is(value, board.Line)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"line\""), carried.field("points", carried.list(M.Point(side), side).write(value.points, way .. "/points")), carried.field("from", M.End(side).write(value.from, way .. "/from")), carried.field("to", M.End(side).write(value.to, way .. "/to")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("is_square", carried.boolean.write(value.is_square, way .. "/is_square")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Line)
		local f = values.fields(value)
		return { is = "line", points = carried.list(M.Point(side), side).read(f.points), from = M.End(side).read(f.from), to = M.End(side).read(f.to), text = carried.optional(carried.content).read(f.text), is_square = carried.boolean.read(f.is_square) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Unknown(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Unknown))
	local function write(value, way)
		--: is(value, board.Unknown)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"unknown\""), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Unknown)
		local f = values.fields(value)
		return { is = "unknown", name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.What(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.What))
	local function write(value, way)
		--: is(value, board.What)
		--: is(way, String)
		--: returns(String)
		if value.is == "text" then return M.Text(side).write(value, way) end
		if value.is == "shape" then return M.Shape(side).write(value, way) end
		if value.is == "file" then return M.FileThere(side).write(value, way) end
		if value.is == "address" then return M.Address(side).write(value, way) end
		if value.is == "group" then return M.Group(side).write(value, way) end
		if value.is == "picture" then return M.Picture(side).write(value, way) end
		if value.is == "stroke" then return M.Stroke(side).write(value, way) end
		if value.is == "line" then return M.Line(side).write(value, way) end
		return M.Unknown(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.What)
		local which = values.text(values.fields(value).is)
		if which == "text" then return M.Text(side).read(value) end
		if which == "shape" then return M.Shape(side).read(value) end
		if which == "file" then return M.FileThere(side).read(value) end
		if which == "address" then return M.Address(side).read(value) end
		if which == "group" then return M.Group(side).read(value) end
		if which == "picture" then return M.Picture(side).read(value) end
		if which == "stroke" then return M.Stroke(side).read(value) end
		if which == "line" then return M.Line(side).read(value) end
		if which == "unknown" then return M.Unknown(side).read(value) end
		return values.wrong("What")
	end
	local function key(value)
		--: is(value, board.What)
		--: returns(Optional(String))
		if value.is == "text" then return M.Text(side).key(value) end
		if value.is == "shape" then return M.Shape(side).key(value) end
		if value.is == "file" then return M.FileThere(side).key(value) end
		if value.is == "address" then return M.Address(side).key(value) end
		if value.is == "group" then return M.Group(side).key(value) end
		if value.is == "picture" then return M.Picture(side).key(value) end
		if value.is == "stroke" then return M.Stroke(side).key(value) end
		if value.is == "line" then return M.Line(side).key(value) end
		return M.Unknown(side).key(value)
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Item(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Item))
	local function write(value, way)
		--: is(value, board.Item)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("place", M.Place(side).write(value.place, way .. "/place")), carried.field("look", M.Look(side).write(value.look, way .. "/look")), carried.field("belongs", M.Belongs(side).write(value.belongs, way .. "/belongs")), carried.field("what", M.What(side).write(value.what, way .. "/what")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Item)
		local f = values.fields(value)
		return { id = carried.text.read(f.id), place = M.Place(side).read(f.place), look = M.Look(side).read(f.look), belongs = M.Belongs(side).read(f.belongs), what = M.What(side).read(f.what) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Add(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Add))
	local function write(value, way)
		--: is(value, board.Add)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"add\""), carried.field("item", M.Item(side).write(value.item, way .. "/item")), carried.field("above", carried.optional(carried.text).write(value.above, way .. "/above")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Add)
		local f = values.fields(value)
		return { is = "add", item = M.Item(side).read(f.item), above = carried.optional(carried.text).read(f.above) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Remove(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.Remove))
	local function write(value, way)
		--: is(value, board.Remove)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"remove\""), carried.field("id", carried.text.write(value.id, way .. "/id")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Remove)
		local f = values.fields(value)
		return { is = "remove", id = carried.text.read(f.id) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.NewPlace(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.NewPlace))
	local function write(value, way)
		--: is(value, board.NewPlace)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"place\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("place", M.Place(side).write(value.place, way .. "/place")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.NewPlace)
		local f = values.fields(value)
		return { is = "place", id = carried.text.read(f.id), place = M.Place(side).read(f.place) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.NewWhat(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.NewWhat))
	local function write(value, way)
		--: is(value, board.NewWhat)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"what\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("what", M.What(side).write(value.what, way .. "/what")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.NewWhat)
		local f = values.fields(value)
		return { is = "what", id = carried.text.read(f.id), what = M.What(side).read(f.what) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.NewLook(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.NewLook))
	local function write(value, way)
		--: is(value, board.NewLook)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"look\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("look", M.Look(side).write(value.look, way .. "/look")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.NewLook)
		local f = values.fields(value)
		return { is = "look", id = carried.text.read(f.id), look = M.Look(side).read(f.look) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.NewBelongs(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.NewBelongs))
	local function write(value, way)
		--: is(value, board.NewBelongs)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"belongs\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("belongs", M.Belongs(side).write(value.belongs, way .. "/belongs")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.NewBelongs)
		local f = values.fields(value)
		return { is = "belongs", id = carried.text.read(f.id), belongs = M.Belongs(side).read(f.belongs) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.NewOrder(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(board.NewOrder))
	local function write(value, way)
		--: is(value, board.NewOrder)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("is", "\"order\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("above", carried.optional(carried.text).write(value.above, way .. "/above")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.NewOrder)
		local f = values.fields(value)
		return { is = "order", id = carried.text.read(f.id), above = carried.optional(carried.text).read(f.above) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Edit(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Edit))
	local function write(value, way)
		--: is(value, board.Edit)
		--: is(way, String)
		--: returns(String)
		if value.is == "add" then return M.Add(side).write(value, way) end
		if value.is == "remove" then return M.Remove(side).write(value, way) end
		if value.is == "place" then return M.NewPlace(side).write(value, way) end
		if value.is == "what" then return M.NewWhat(side).write(value, way) end
		if value.is == "look" then return M.NewLook(side).write(value, way) end
		if value.is == "belongs" then return M.NewBelongs(side).write(value, way) end
		return M.NewOrder(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Edit)
		local which = values.text(values.fields(value).is)
		if which == "add" then return M.Add(side).read(value) end
		if which == "remove" then return M.Remove(side).read(value) end
		if which == "place" then return M.NewPlace(side).read(value) end
		if which == "what" then return M.NewWhat(side).read(value) end
		if which == "look" then return M.NewLook(side).read(value) end
		if which == "belongs" then return M.NewBelongs(side).read(value) end
		if which == "order" then return M.NewOrder(side).read(value) end
		return values.wrong("Edit")
	end
	local function key(value)
		--: is(value, board.Edit)
		--: returns(Optional(String))
		if value.is == "add" then return M.Add(side).key(value) end
		if value.is == "remove" then return M.Remove(side).key(value) end
		if value.is == "place" then return M.NewPlace(side).key(value) end
		if value.is == "what" then return M.NewWhat(side).key(value) end
		if value.is == "look" then return M.NewLook(side).key(value) end
		if value.is == "belongs" then return M.NewBelongs(side).key(value) end
		return M.NewOrder(side).key(value)
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Board(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Board))
	local function write(value, way)
		--: is(value, board.Board)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("items", carried.list(M.Item(side), side).write(value.items, way .. "/items")), carried.field("holds", carried.list(carried.text, side).write(value.holds, way .. "/holds")), carried.field("background", carried.optional(carried.text).write(value.background, way .. "/background")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Board)
		local f = values.fields(value)
		return { items = carried.list(M.Item(side), side).read(f.items), holds = carried.list(carried.text, side).read(f.holds), background = carried.optional(carried.text).read(f.background) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Changed(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.Changed))
	local function write(value, way)
		--: is(value, board.Changed)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("board", M.Board(side).write(value.board, way .. "/board")), carried.field("back", carried.list(M.Edit(side), side).write(value.back, way .. "/back")), carried.field("unfit", carried.list(M.Edit(side), side).write(value.unfit, way .. "/unfit")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(board.Changed)
		local f = values.fields(value)
		return { board = M.Board(side).read(f.board), back = carried.list(M.Edit(side), side).read(f.back), unfit = carried.list(M.Edit(side), side).read(f.unfit) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.File(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(board.File))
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
