-- From lua/everything/picture_edits.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local picture_edits = require("everything.picture_edits")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")
local folder_carried = require("folders.folder_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "e854ffc1"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local PictureEdits_of = weak.create() --: is(PictureEdits_of, weak.Weak(carried.Entry, picture_edits.PictureEdits))
local PictureEdits_at = weak.create() --: is(PictureEdits_at, weak.Weak(picture_edits.PictureEdits, String))

function M.Point(_)
	local function write(value, way)
		--: is(value, picture_edits.Point)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Point, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Point })
	local function key() return nil end
	--: is_function(key, { picture_edits.Point }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Point, { carried.Side }, { carried.Carried(picture_edits.Point) })

function M.Shape(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.Shape)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.number.write(value.id, way .. "/id")), carried.field("is", carried.text.write(value.is, way .. "/is")), carried.field("points", carried.list(M.Point(side), side).write(value.points, way .. "/points")), carried.field("stroke", carried.number.write(value.stroke, way .. "/stroke")), carried.field("fill", carried.number.write(value.fill, way .. "/fill")), carried.field("size", carried.number.write(value.size, way .. "/size")), carried.field("text", carried.text.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Shape, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.number.read(f.id), is = carried.text.read(f.is), points = carried.list(M.Point(side), side).read(f.points), stroke = carried.number.read(f.stroke), fill = carried.number.read(f.fill), size = carried.number.read(f.size), text = carried.text.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Shape })
	local function key() return nil end
	--: is_function(key, { picture_edits.Shape }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Shape, { carried.Side }, { carried.Carried(picture_edits.Shape) })

function M.Area(_)
	local function write(value, way)
		--: is(value, picture_edits.Area)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("x", carried.number.write(value.x, way .. "/x")), carried.field("y", carried.number.write(value.y, way .. "/y")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Area, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { x = carried.number.read(f.x), y = carried.number.read(f.y), width = carried.number.read(f.width), height = carried.number.read(f.height) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Area })
	local function key() return nil end
	--: is_function(key, { picture_edits.Area }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Area, { carried.Side }, { carried.Carried(picture_edits.Area) })

function M.Jpeg(_)
	local function write(value, way)
		--: is(value, picture_edits.Jpeg)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("way", carried.number.write(value.way, way .. "/way")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("step_x", carried.number.write(value.step_x, way .. "/step_x")), carried.field("step_y", carried.number.write(value.step_y, way .. "/step_y")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Jpeg, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { way = carried.number.read(f.way), width = carried.number.read(f.width), height = carried.number.read(f.height), step_x = carried.number.read(f.step_x), step_y = carried.number.read(f.step_y) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Jpeg })
	local function key() return nil end
	--: is_function(key, { picture_edits.Jpeg }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Jpeg, { carried.Side }, { carried.Carried(picture_edits.Jpeg) })

function M.Look(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.Look)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.field("is_jpeg", carried.boolean.write(value.is_jpeg, way .. "/is_jpeg")), carried.field("formats", carried.optional(carried.list(carried.text, side)).write(value.formats, way .. "/formats")), carried.field("jpeg", carried.optional(M.Jpeg(side)).write(value.jpeg, way .. "/jpeg")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Look, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { is_png = carried.boolean.read(f.is_png), is_jpeg = carried.boolean.read(f.is_jpeg), formats = carried.optional(carried.list(carried.text, side)).read(f.formats), jpeg = carried.optional(M.Jpeg(side)).read(f.jpeg) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Look })
	local function key() return nil end
	--: is_function(key, { picture_edits.Look }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Look, { carried.Side }, { carried.Carried(picture_edits.Look) })

function M.Wanted(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.Wanted)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("part", carried.optional(M.Area(side)).write(value.part, way .. "/part")), carried.field("is_bare", carried.boolean.write(value.is_bare, way .. "/is_bare")), carried.field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.field("is_jpeg", carried.optional(carried.boolean).write(value.is_jpeg, way .. "/is_jpeg")), carried.field("format", carried.optional(carried.text).write(value.format, way .. "/format")), carried.field("step", carried.optional(carried.text).write(value.step, way .. "/step")), carried.field("most_bytes", carried.optional(carried.number).write(value.most_bytes, way .. "/most_bytes")), carried.field("like_jpeg", carried.optional(carried.number).write(value.like_jpeg, way .. "/like_jpeg")), carried.field("shapes", carried.optional(carried.list(M.Shape(side), side)).write(value.shapes, way .. "/shapes")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Wanted, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), part = carried.optional(M.Area(side)).read(f.part), is_bare = carried.boolean.read(f.is_bare), is_png = carried.boolean.read(f.is_png), is_jpeg = carried.optional(carried.boolean).read(f.is_jpeg), format = carried.optional(carried.text).read(f.format), step = carried.optional(carried.text).read(f.step), most_bytes = carried.optional(carried.number).read(f.most_bytes), like_jpeg = carried.optional(carried.number).read(f.like_jpeg), shapes = carried.optional(carried.list(M.Shape(side), side)).read(f.shapes) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Wanted })
	local function key() return nil end
	--: is_function(key, { picture_edits.Wanted }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Wanted, { carried.Side }, { carried.Carried(picture_edits.Wanted) })

function M.Made(_)
	local function write(value, way)
		--: is(value, picture_edits.Made)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("is_png", carried.boolean.write(value.is_png, way .. "/is_png")), carried.field("format", carried.optional(carried.text).write(value.format, way .. "/format")), carried.field("said", carried.optional(carried.text).write(value.said, way .. "/said")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Made, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), is_png = carried.boolean.read(f.is_png), format = carried.optional(carried.text).read(f.format), said = carried.optional(carried.text).read(f.said) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Made })
	local function key() return nil end
	--: is_function(key, { picture_edits.Made }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Made, { carried.Side }, { carried.Carried(picture_edits.Made) })

function M.ToAdd(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.ToAdd)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("folder", folder_carried.Folder(side).write(value.folder, way .. "/folder")), carried.field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	--: is_function(write, { picture_edits.ToAdd, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), folder = folder_carried.Folder(side).read(f.folder), name = carried.text.read(f.name) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.ToAdd })
	local function key() return nil end
	--: is_function(key, { picture_edits.ToAdd }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToAdd, { carried.Side }, { carried.Carried(picture_edits.ToAdd) })

function M.ToReplace(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.ToReplace)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("file", file_carried.File(side).write(value.file, way .. "/file")) }) .. "}"
	end
	--: is_function(write, { picture_edits.ToReplace, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), file = file_carried.File(side).read(f.file) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.ToReplace })
	local function key() return nil end
	--: is_function(key, { picture_edits.ToReplace }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToReplace, { carried.Side }, { carried.Carried(picture_edits.ToReplace) })

function M.Before(_)
	local function write(value, way)
		--: is(value, picture_edits.Before)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("id", carried.text.write(value.id, way .. "/id")), carried.field("is_in_trash", carried.boolean.write(value.is_in_trash, way .. "/is_in_trash")) }) .. "}"
	end
	--: is_function(write, { picture_edits.Before, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { id = carried.text.read(f.id), is_in_trash = carried.boolean.read(f.is_in_trash) }
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.Before })
	local function key() return nil end
	--: is_function(key, { picture_edits.Before }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Before, { carried.Side }, { carried.Carried(picture_edits.Before) })

function M.PictureEdits(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, picture_edits.PictureEdits)
		--: is(way, String)
		local at = PictureEdits_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_look = value.look
		calls["look"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_look(own_given, told) end, M.Look(side), own_way, hear)
		end }
		local own_make = value.make
		calls["make"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.give(function(told) return own_make(own_given, told) end, M.Made(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local own_add = value.add
		calls["add"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.ToAdd(side).read(given)
			return carried.give(function(told) return own_add(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_replace = value.replace
		calls["replace"] = { does = "changes", call = function(given, own_way, hear)
			local own_given = M.ToReplace(side).read(given)
			return carried.give(function(told) return own_replace(own_given, told) end, M.Before(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.picture_edits.PictureEdits", carried.join({  }), calls)
		PictureEdits_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { picture_edits.PictureEdits, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and PictureEdits_of.get(entry) or values.wrong("PictureEdits")
		end
		local own = {
			look = function(given, told) return carried.ask(side, at, "look", "reads", file_carried.File(side).write(given, ""), M.Look(side), told) end,
			make = function(given, told) return carried.ask(side, at, "make", "changes", M.Wanted(side).write(given, ""), M.Made(side), told) end,
			read = function(given, told) return carried.ask(side, at, "read", "reads", carried.text.write(given, ""), carried.content, told) end,
			add = function(given, told) return carried.ask(side, at, "add", "changes", M.ToAdd(side).write(given, ""), carried.nothing, told) end,
			replace = function(given, told) return carried.ask(side, at, "replace", "changes", M.ToReplace(side).write(given, ""), M.Before(side), told) end,
		} --: is(own, picture_edits.PictureEdits)
		PictureEdits_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { picture_edits.PictureEdits })
	local function key() return nil end
	--: is_function(key, { picture_edits.PictureEdits }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.PictureEdits, { carried.Side }, { carried.Carried(picture_edits.PictureEdits) })

return M
