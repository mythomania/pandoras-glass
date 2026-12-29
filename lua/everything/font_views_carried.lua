-- From lua/everything/font_views.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local font_views = require("everything.font_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "5d13563f"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local FontViews_of = weak.create() --: is(FontViews_of, weak.Weak(carried.Entry, font_views.FontViews))
local FontViews_at = weak.create() --: is(FontViews_at, weak.Weak(font_views.FontViews, String))

function M.Section(_)
	local function write(value, way)
		--: is(value, font_views.Section)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("first", carried.number.write(value.first, way .. "/first")), carried.field("count", carried.number.write(value.count, way .. "/count")) }) .. "}"
	end
	--: is_function(write, { font_views.Section, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { name = carried.text.read(f.name), first = carried.number.read(f.first), count = carried.number.read(f.count) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.Section })
	local function key() return nil end
	--: is_function(key, { font_views.Section }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Section, { carried.Side }, { carried.Carried(font_views.Section) })

function M.ToDescribe(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, font_views.ToDescribe)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("file", file_carried.File(side).write(value.file, way .. "/file")), carried.field("index", carried.number.write(value.index, way .. "/index")) }) .. "}"
	end
	--: is_function(write, { font_views.ToDescribe, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { file = file_carried.File(side).read(f.file), index = carried.number.read(f.index) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.ToDescribe })
	local function key() return nil end
	--: is_function(key, { font_views.ToDescribe }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.ToDescribe, { carried.Side }, { carried.Carried(font_views.ToDescribe) })

function M.Described(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, font_views.Described)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("faces", carried.number.write(value.faces, way .. "/faces")), carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")), carried.field("face", carried.content.write(value.face, way .. "/face")), carried.field("sections", carried.list(M.Section(side), side).write(value.sections, way .. "/sections")) }) .. "}"
	end
	--: is_function(write, { font_views.Described, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { faces = carried.number.read(f.faces), names = carried.list(carried.text, side).read(f.names), face = carried.content.read(f.face), sections = carried.list(M.Section(side), side).read(f.sections) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.Described })
	local function key() return nil end
	--: is_function(key, { font_views.Described }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Described, { carried.Side }, { carried.Carried(font_views.Described) })

function M.Codes(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, font_views.Codes)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("codes", carried.list(carried.number, side).write(value.codes, way .. "/codes")) }) .. "}"
	end
	--: is_function(write, { font_views.Codes, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { codes = carried.list(carried.number, side).read(f.codes) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.Codes })
	local function key() return nil end
	--: is_function(key, { font_views.Codes }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Codes, { carried.Side }, { carried.Carried(font_views.Codes) })

function M.Named(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, font_views.Named)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")) }) .. "}"
	end
	--: is_function(write, { font_views.Named, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { names = carried.list(carried.text, side).read(f.names) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.Named })
	local function key() return nil end
	--: is_function(key, { font_views.Named }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Named, { carried.Side }, { carried.Carried(font_views.Named) })

function M.Letters(_)
	local function write(value, way)
		--: is(value, font_views.Letters)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("text", carried.text.write(value.text, way .. "/text")), carried.field("path", carried.text.write(value.path, way .. "/path")), carried.field("left", carried.number.write(value.left, way .. "/left")), carried.field("top", carried.number.write(value.top, way .. "/top")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")) }) .. "}"
	end
	--: is_function(write, { font_views.Letters, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { text = carried.text.read(f.text), path = carried.text.read(f.path), left = carried.number.read(f.left), top = carried.number.read(f.top), width = carried.number.read(f.width), height = carried.number.read(f.height) }
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.Letters })
	local function key() return nil end
	--: is_function(key, { font_views.Letters }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Letters, { carried.Side }, { carried.Carried(font_views.Letters) })

function M.FontViews(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, font_views.FontViews)
		--: is(way, String)
		local at = FontViews_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_describe = value.describe
		calls["describe"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = M.ToDescribe(side).read(given)
			return carried.give(function(told) return own_describe(own_given, told) end, M.Described(side), own_way, hear)
		end }
		local own_names = value.names
		calls["names"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Codes(side).read(given)
			return carried.give(function(told) return own_names(own_given, told) end, M.Named(side), own_way, hear)
		end }
		local own_letters = value.letters
		calls["letters"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_letters(own_given, told) end, M.Letters(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.font_views.FontViews", carried.join({  }), calls)
		FontViews_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { font_views.FontViews, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and FontViews_of.get(entry) or values.wrong("FontViews")
		end
		local own = {
			describe = function(given, told) return carried.ask(side, at, "describe", "reads", M.ToDescribe(side).write(given, ""), M.Described(side), told) end,
			names = function(given, told) return carried.ask(side, at, "names", "reads", M.Codes(side).write(given, ""), M.Named(side), told) end,
			letters = function(given, told) return carried.ask(side, at, "letters", "reads", file_carried.File(side).write(given, ""), M.Letters(side), told) end,
		} --: is(own, font_views.FontViews)
		FontViews_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { font_views.FontViews })
	local function key() return nil end
	--: is_function(key, { font_views.FontViews }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.FontViews, { carried.Side }, { carried.Carried(font_views.FontViews) })

return M
