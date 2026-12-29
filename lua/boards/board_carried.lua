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
	local function write(value, way)
		--: is(value, board.Place)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("turned_radians", carried.number.write(value.turned_radians, way .. "/turned_radians")) }) .. "}"
	end
	--: is_function(write, { board.Place, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height), turned_radians = carried.number.read(f.turned_radians) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Place })
	local function key() return nil end
	--: is_function(key, { board.Place }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Place, { carried.Side }, { carried.Carried(board.Place) })

function M.Point(_)
	local function write(value, way)
		--: is(value, board.Point)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")) }) .. "}"
	end
	--: is_function(write, { board.Point, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Point })
	local function key() return nil end
	--: is_function(key, { board.Point }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Point, { carried.Side }, { carried.Carried(board.Point) })

function M.Dash(_)
	local function write(value)
		--: is(value, board.Dash)
		return json.any_text(value)
	end
	--: is_function(write, { board.Dash, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "dashed" then return "dashed" end
		if text == "dotted" then return "dotted" end
		return values.wrong("Dash")
	end
	--: is_function(read, { Optional(json.Json) }, { board.Dash })
	local function key(_)
		return nil
	end
	--: is_function(key, { board.Dash }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Dash, { carried.Side }, { carried.Carried(board.Dash) })

function M.Align(_)
	local function write(value)
		--: is(value, board.Align)
		return json.any_text(value)
	end
	--: is_function(write, { board.Align, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "left" then return "left" end
		if text == "center" then return "center" end
		if text == "right" then return "right" end
		return values.wrong("Align")
	end
	--: is_function(read, { Optional(json.Json) }, { board.Align })
	local function key(_)
		return nil
	end
	--: is_function(key, { board.Align }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Align, { carried.Side }, { carried.Carried(board.Align) })

function M.Look(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Look)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("color", carried.optional(carried.text).write(value.color, way .. "/color")), carried.field("fill", carried.optional(carried.text).write(value.fill, way .. "/fill")), carried.field("line_width", carried.optional(carried.number).write(value.line_width, way .. "/line_width")), carried.field("opacity", carried.optional(carried.number).write(value.opacity, way .. "/opacity")), carried.field("text_size", carried.optional(carried.number).write(value.text_size, way .. "/text_size")), carried.field("dash", carried.optional(M.Dash(side)).write(value.dash, way .. "/dash")), carried.field("align", carried.optional(M.Align(side)).write(value.align, way .. "/align")), carried.field("is_rounded", carried.boolean.write(value.is_rounded, way .. "/is_rounded")) }) .. "}"
	end
	--: is_function(write, { board.Look, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { color = carried.optional(carried.text).read(f.color), fill = carried.optional(carried.text).read(f.fill), line_width = carried.optional(carried.number).read(f.line_width), opacity = carried.optional(carried.number).read(f.opacity), text_size = carried.optional(carried.number).read(f.text_size), dash = carried.optional(M.Dash(side)).read(f.dash), align = carried.optional(M.Align(side)).read(f.align), is_rounded = carried.boolean.read(f.is_rounded) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Look })
	local function key() return nil end
	--: is_function(key, { board.Look }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Look, { carried.Side }, { carried.Carried(board.Look) })

function M.Belongs(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Belongs)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("groups", carried.list(carried.text, side).write(value.groups, way .. "/groups")), carried.field("frame", carried.optional(carried.text).write(value.frame, way .. "/frame")), carried.field("link", carried.optional(carried.content).write(value.link, way .. "/link")), carried.field("is_locked", carried.boolean.write(value.is_locked, way .. "/is_locked")) }) .. "}"
	end
	--: is_function(write, { board.Belongs, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { groups = carried.list(carried.text, side).read(f.groups), frame = carried.optional(carried.text).read(f.frame), link = carried.optional(carried.content).read(f.link), is_locked = carried.boolean.read(f.is_locked) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Belongs })
	local function key() return nil end
	--: is_function(key, { board.Belongs }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Belongs, { carried.Side }, { carried.Carried(board.Belongs) })

function M.ShapeKind(_)
	local function write(value)
		--: is(value, board.ShapeKind)
		return json.any_text(value)
	end
	--: is_function(write, { board.ShapeKind, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "rectangle" then return "rectangle" end
		if text == "ellipse" then return "ellipse" end
		if text == "diamond" then return "diamond" end
		return values.wrong("ShapeKind")
	end
	--: is_function(read, { Optional(json.Json) }, { board.ShapeKind })
	local function key(_)
		return nil
	end
	--: is_function(key, { board.ShapeKind }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ShapeKind, { carried.Side }, { carried.Carried(board.ShapeKind) })

function M.Text(_)
	local function write(value, way)
		--: is(value, board.Text)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"text\""), carried.field("text", carried.content.write(value.text, way .. "/text")), carried.field("is_markdown", carried.boolean.write(value.is_markdown, way .. "/is_markdown")), carried.field("is_wrapped", carried.boolean.write(value.is_wrapped, way .. "/is_wrapped")) }) .. "}"
	end
	--: is_function(write, { board.Text, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "text", text = carried.content.read(f.text), is_markdown = carried.boolean.read(f.is_markdown), is_wrapped = carried.boolean.read(f.is_wrapped) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Text })
	local function key() return nil end
	--: is_function(key, { board.Text }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Text, { carried.Side }, { carried.Carried(board.Text) })

function M.Shape(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Shape)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"shape\""), carried.field("shape", M.ShapeKind(side).write(value.shape, way .. "/shape")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { board.Shape, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "shape", shape = M.ShapeKind(side).read(f.shape), text = carried.optional(carried.content).read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Shape })
	local function key() return nil end
	--: is_function(key, { board.Shape }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Shape, { carried.Side }, { carried.Carried(board.Shape) })

function M.FileThere(_)
	local function write(value, way)
		--: is(value, board.FileThere)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"file\""), carried.field("address", carried.content.write(value.address, way .. "/address")), carried.field("part", carried.optional(carried.content).write(value.part, way .. "/part")) }) .. "}"
	end
	--: is_function(write, { board.FileThere, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "file", address = carried.content.read(f.address), part = carried.optional(carried.content).read(f.part) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.FileThere })
	local function key() return nil end
	--: is_function(key, { board.FileThere }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.FileThere, { carried.Side }, { carried.Carried(board.FileThere) })

function M.Address(_)
	local function write(value, way)
		--: is(value, board.Address)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"address\""), carried.field("address", carried.content.write(value.address, way .. "/address")) }) .. "}"
	end
	--: is_function(write, { board.Address, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "address", address = carried.content.read(f.address) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Address })
	local function key() return nil end
	--: is_function(key, { board.Address }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Address, { carried.Side }, { carried.Carried(board.Address) })

function M.Group(_)
	local function write(value, way)
		--: is(value, board.Group)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"group\""), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { board.Group, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "group", text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Group })
	local function key() return nil end
	--: is_function(key, { board.Group }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Group, { carried.Side }, { carried.Carried(board.Group) })

function M.Crop(_)
	local function write(value, way)
		--: is(value, board.Crop)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("of_width", carried.number.write(value.of_width, way .. "/of_width")), carried.field("of_height", carried.number.write(value.of_height, way .. "/of_height")) }) .. "}"
	end
	--: is_function(write, { board.Crop, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height), of_width = carried.number.read(f.of_width), of_height = carried.number.read(f.of_height) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Crop })
	local function key() return nil end
	--: is_function(key, { board.Crop }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Crop, { carried.Side }, { carried.Carried(board.Crop) })

function M.Picture(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Picture)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"picture\""), carried.field("address", carried.optional(carried.content).write(value.address, way .. "/address")), carried.field("crop", carried.optional(M.Crop(side)).write(value.crop, way .. "/crop")), carried.field("is_mirrored_across", carried.boolean.write(value.is_mirrored_across, way .. "/is_mirrored_across")), carried.field("is_mirrored_down", carried.boolean.write(value.is_mirrored_down, way .. "/is_mirrored_down")) }) .. "}"
	end
	--: is_function(write, { board.Picture, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "picture", address = carried.optional(carried.content).read(f.address), crop = carried.optional(M.Crop(side)).read(f.crop), is_mirrored_across = carried.boolean.read(f.is_mirrored_across), is_mirrored_down = carried.boolean.read(f.is_mirrored_down) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Picture })
	local function key() return nil end
	--: is_function(key, { board.Picture }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Picture, { carried.Side }, { carried.Carried(board.Picture) })

function M.Stroke(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Stroke)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"stroke\""), carried.field("points", carried.list(M.Point(side), side).write(value.points, way .. "/points")), carried.field("is_free", carried.boolean.write(value.is_free, way .. "/is_free")) }) .. "}"
	end
	--: is_function(write, { board.Stroke, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "stroke", points = carried.list(M.Point(side), side).read(f.points), is_free = carried.boolean.read(f.is_free) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Stroke })
	local function key() return nil end
	--: is_function(key, { board.Stroke }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Stroke, { carried.Side }, { carried.Carried(board.Stroke) })

function M.End(_)
	local function write(value, way)
		--: is(value, board.End)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("thing", carried.optional(carried.text).write(value.thing, way .. "/thing")), carried.field("has_arrow", carried.boolean.write(value.has_arrow, way .. "/has_arrow")), carried.field("is_aimed", carried.boolean.write(value.is_aimed, way .. "/is_aimed")) }) .. "}"
	end
	--: is_function(write, { board.End, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { thing = carried.optional(carried.text).read(f.thing), has_arrow = carried.boolean.read(f.has_arrow), is_aimed = carried.boolean.read(f.is_aimed) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.End })
	local function key() return nil end
	--: is_function(key, { board.End }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.End, { carried.Side }, { carried.Carried(board.End) })

function M.Line(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Line)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"line\""), carried.field("points", carried.list(M.Point(side), side).write(value.points, way .. "/points")), carried.field("from", M.End(side).write(value.from, way .. "/from")), carried.field("to", M.End(side).write(value.to, way .. "/to")), carried.field("text", carried.optional(carried.content).write(value.text, way .. "/text")), carried.field("is_square", carried.boolean.write(value.is_square, way .. "/is_square")) }) .. "}"
	end
	--: is_function(write, { board.Line, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "line", points = carried.list(M.Point(side), side).read(f.points), from = M.End(side).read(f.from), to = M.End(side).read(f.to), text = carried.optional(carried.content).read(f.text), is_square = carried.boolean.read(f.is_square) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Line })
	local function key() return nil end
	--: is_function(key, { board.Line }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Line, { carried.Side }, { carried.Carried(board.Line) })

function M.Unknown(_)
	local function write(value, way)
		--: is(value, board.Unknown)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"unknown\""), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { board.Unknown, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "unknown", name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Unknown })
	local function key() return nil end
	--: is_function(key, { board.Unknown }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Unknown, { carried.Side }, { carried.Carried(board.Unknown) })

function M.What(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.What)
		--: is(way, String)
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
	--: is_function(write, { board.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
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
	--: is_function(read, { Optional(json.Json) }, { board.What })
	local function key(value)
		--: is(value, board.What)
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
	--: is_function(key, { board.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(board.What) })

function M.Item(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Item)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("place", M.Place(side).write(value.place, way .. "/place")), carried.field("look", M.Look(side).write(value.look, way .. "/look")), carried.field("belongs", M.Belongs(side).write(value.belongs, way .. "/belongs")), carried.field("what", M.What(side).write(value.what, way .. "/what")) }) .. "}"
	end
	--: is_function(write, { board.Item, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), place = M.Place(side).read(f.place), look = M.Look(side).read(f.look), belongs = M.Belongs(side).read(f.belongs), what = M.What(side).read(f.what) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Item })
	local function key() return nil end
	--: is_function(key, { board.Item }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Item, { carried.Side }, { carried.Carried(board.Item) })

function M.Add(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Add)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"add\""), carried.field("item", M.Item(side).write(value.item, way .. "/item")), carried.field("above", carried.optional(carried.text).write(value.above, way .. "/above")) }) .. "}"
	end
	--: is_function(write, { board.Add, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "add", item = M.Item(side).read(f.item), above = carried.optional(carried.text).read(f.above) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Add })
	local function key() return nil end
	--: is_function(key, { board.Add }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Add, { carried.Side }, { carried.Carried(board.Add) })

function M.Remove(_)
	local function write(value, way)
		--: is(value, board.Remove)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"remove\""), carried.field("id", carried.text.write(value.id, way .. "/id")) }) .. "}"
	end
	--: is_function(write, { board.Remove, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "remove", id = carried.text.read(f.id) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Remove })
	local function key() return nil end
	--: is_function(key, { board.Remove }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Remove, { carried.Side }, { carried.Carried(board.Remove) })

function M.NewPlace(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.NewPlace)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"place\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("place", M.Place(side).write(value.place, way .. "/place")) }) .. "}"
	end
	--: is_function(write, { board.NewPlace, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "place", id = carried.text.read(f.id), place = M.Place(side).read(f.place) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.NewPlace })
	local function key() return nil end
	--: is_function(key, { board.NewPlace }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewPlace, { carried.Side }, { carried.Carried(board.NewPlace) })

function M.NewWhat(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.NewWhat)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"what\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("what", M.What(side).write(value.what, way .. "/what")) }) .. "}"
	end
	--: is_function(write, { board.NewWhat, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "what", id = carried.text.read(f.id), what = M.What(side).read(f.what) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.NewWhat })
	local function key() return nil end
	--: is_function(key, { board.NewWhat }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewWhat, { carried.Side }, { carried.Carried(board.NewWhat) })

function M.NewLook(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.NewLook)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"look\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("look", M.Look(side).write(value.look, way .. "/look")) }) .. "}"
	end
	--: is_function(write, { board.NewLook, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "look", id = carried.text.read(f.id), look = M.Look(side).read(f.look) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.NewLook })
	local function key() return nil end
	--: is_function(key, { board.NewLook }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewLook, { carried.Side }, { carried.Carried(board.NewLook) })

function M.NewBelongs(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.NewBelongs)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"belongs\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("belongs", M.Belongs(side).write(value.belongs, way .. "/belongs")) }) .. "}"
	end
	--: is_function(write, { board.NewBelongs, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "belongs", id = carried.text.read(f.id), belongs = M.Belongs(side).read(f.belongs) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.NewBelongs })
	local function key() return nil end
	--: is_function(key, { board.NewBelongs }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewBelongs, { carried.Side }, { carried.Carried(board.NewBelongs) })

function M.NewOrder(_)
	local function write(value, way)
		--: is(value, board.NewOrder)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is", "\"order\""), carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("above", carried.optional(carried.text).write(value.above, way .. "/above")) }) .. "}"
	end
	--: is_function(write, { board.NewOrder, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is = "order", id = carried.text.read(f.id), above = carried.optional(carried.text).read(f.above) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.NewOrder })
	local function key() return nil end
	--: is_function(key, { board.NewOrder }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.NewOrder, { carried.Side }, { carried.Carried(board.NewOrder) })

function M.Edit(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Edit)
		--: is(way, String)
		if value.is == "add" then return M.Add(side).write(value, way) end
		if value.is == "remove" then return M.Remove(side).write(value, way) end
		if value.is == "place" then return M.NewPlace(side).write(value, way) end
		if value.is == "what" then return M.NewWhat(side).write(value, way) end
		if value.is == "look" then return M.NewLook(side).write(value, way) end
		if value.is == "belongs" then return M.NewBelongs(side).write(value, way) end
		return M.NewOrder(side).write(value, way)
	end
	--: is_function(write, { board.Edit, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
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
	--: is_function(read, { Optional(json.Json) }, { board.Edit })
	local function key(value)
		--: is(value, board.Edit)
		if value.is == "add" then return M.Add(side).key(value) end
		if value.is == "remove" then return M.Remove(side).key(value) end
		if value.is == "place" then return M.NewPlace(side).key(value) end
		if value.is == "what" then return M.NewWhat(side).key(value) end
		if value.is == "look" then return M.NewLook(side).key(value) end
		if value.is == "belongs" then return M.NewBelongs(side).key(value) end
		return M.NewOrder(side).key(value)
	end
	--: is_function(key, { board.Edit }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Edit, { carried.Side }, { carried.Carried(board.Edit) })

function M.Board(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Board)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("items", carried.list(M.Item(side), side).write(value.items, way .. "/items")), carried.field("holds", carried.list(carried.text, side).write(value.holds, way .. "/holds")), carried.field("background", carried.optional(carried.text).write(value.background, way .. "/background")) }) .. "}"
	end
	--: is_function(write, { board.Board, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { items = carried.list(M.Item(side), side).read(f.items), holds = carried.list(carried.text, side).read(f.holds), background = carried.optional(carried.text).read(f.background) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Board })
	local function key() return nil end
	--: is_function(key, { board.Board }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Board, { carried.Side }, { carried.Carried(board.Board) })

function M.Changed(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.Changed)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("board", M.Board(side).write(value.board, way .. "/board")), carried.field("back", carried.list(M.Edit(side), side).write(value.back, way .. "/back")), carried.field("unfit", carried.list(M.Edit(side), side).write(value.unfit, way .. "/unfit")) }) .. "}"
	end
	--: is_function(write, { board.Changed, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { board = M.Board(side).read(f.board), back = carried.list(M.Edit(side), side).read(f.back), unfit = carried.list(M.Edit(side), side).read(f.unfit) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.Changed })
	local function key() return nil end
	--: is_function(key, { board.Changed }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Changed, { carried.Side }, { carried.Carried(board.Changed) })

function M.File(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, board.File)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("format", carried.text.write(value.format, way .. "/format")), carried.field("content", carried.content.write(value.content, way .. "/content")), carried.field("board", M.Board(side).write(value.board, way .. "/board")) }) .. "}"
	end
	--: is_function(write, { board.File, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { format = carried.text.read(f.format), content = carried.content.read(f.content), board = M.Board(side).read(f.board) }
	end
	--: is_function(read, { Optional(json.Json) }, { board.File })
	local function key() return nil end
	--: is_function(key, { board.File }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.File, { carried.Side }, { carried.Carried(board.File) })

return M
