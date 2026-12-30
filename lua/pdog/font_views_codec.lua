-- From lua/pdog/font_views.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local font_views = require("pdog.font_views")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "fe8df4c4"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local FontViews_of = weak.create() --: is(FontViews_of, weak.WeakTable(carried.Entry, font_views.FontViews))
local FontViews_at = weak.create() --: is(FontViews_at, weak.WeakTable(font_views.FontViews, String))

function M.Section(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.Section))
	local function write(value, way)
		--: is(value, font_views.Section)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("first", carried.number.write(value.first, way .. "/first")), carried.field("count", carried.number.write(value.count, way .. "/count")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Section)
		local f = values.fields(value)
		return { name = carried.text.read(f.name), first = carried.number.read(f.first), count = carried.number.read(f.count) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.ToDescribe(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.ToDescribe))
	local function write(value, way)
		--: is(value, font_views.ToDescribe)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.field("index", carried.number.write(value.index, way .. "/index")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.ToDescribe)
		local f = values.fields(value)
		return { file = file_codec.File(side).read(f.file), index = carried.number.read(f.index) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.FontDescription(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.FontDescription))
	local function write(value, way)
		--: is(value, font_views.FontDescription)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("faces", carried.number.write(value.faces, way .. "/faces")), carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")), carried.field("face", carried.content.write(value.face, way .. "/face")), carried.field("sections", carried.list(M.Section(side), side).write(value.sections, way .. "/sections")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.FontDescription)
		local f = values.fields(value)
		return { faces = carried.number.read(f.faces), names = carried.list(carried.text, side).read(f.names), face = carried.content.read(f.face), sections = carried.list(M.Section(side), side).read(f.sections) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Codes(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.Codes))
	local function write(value, way)
		--: is(value, font_views.Codes)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("codes", carried.list(carried.number, side).write(value.codes, way .. "/codes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Codes)
		local f = values.fields(value)
		return { codes = carried.list(carried.number, side).read(f.codes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Named(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.Named))
	local function write(value, way)
		--: is(value, font_views.Named)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Named)
		local f = values.fields(value)
		return { names = carried.list(carried.text, side).read(f.names) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Letters(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.Letters))
	local function write(value, way)
		--: is(value, font_views.Letters)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("text", carried.text.write(value.text, way .. "/text")), carried.field("path", carried.text.write(value.path, way .. "/path")), carried.field("left", carried.number.write(value.left, way .. "/left")), carried.field("top", carried.number.write(value.top, way .. "/top")), carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Letters)
		local f = values.fields(value)
		return { text = carried.text.read(f.text), path = carried.text.read(f.path), left = carried.number.read(f.left), top = carried.number.read(f.top), width = carried.number.read(f.width), height = carried.number.read(f.height) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.FontViews(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(font_views.FontViews))
	local function write(value, way)
		--: is(value, font_views.FontViews)
		--: is(way, String)
		--: returns(String)
		local at = FontViews_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_describe = value.describe
		calls["describe"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.ToDescribe(side).read(given)
			return carried.give(function(told) return own_describe(own_given, told) end, M.FontDescription(side), own_way, hear)
		end }
		local own_names = value.names
		calls["names"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Codes(side).read(given)
			return carried.give(function(told) return own_names(own_given, told) end, M.Named(side), own_way, hear)
		end }
		local own_letters = value.letters
		calls["letters"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.give(function(told) return own_letters(own_given, told) end, M.Letters(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.font_views.FontViews", carried.join({  }), calls)
		FontViews_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.FontViews)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and FontViews_of.get(entry) or values.wrong("FontViews")
		end
		local own = {
			describe = function(given, told) return carried.ask(side, at, "describe", "reads", M.ToDescribe(side).write(given, ""), M.FontDescription(side), told) end,
			names = function(given, told) return carried.ask(side, at, "names", "reads", M.Codes(side).write(given, ""), M.Named(side), told) end,
			letters = function(given, told) return carried.ask(side, at, "letters", "reads", file_codec.File(side).write(given, ""), M.Letters(side), told) end,
		} --: is(own, font_views.FontViews)
		FontViews_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
