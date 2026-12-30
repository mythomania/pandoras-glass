-- From lua/pdog/rendered_texts.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local rendered_texts = require("pdog.rendered_texts")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "2a54713a"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local RenderedTexts_of = weak.create() --: is(RenderedTexts_of, weak.WeakTable(carried.RegisteredObject, rendered_texts.RenderedTexts))
local RenderedTexts_at = weak.create() --: is(RenderedTexts_at, weak.WeakTable(rendered_texts.RenderedTexts, String))

function M.What(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.What))
	local function write(value, way)
		--: is(value, rendered_texts.What)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("format", carried.text.write(value.format, way .. "/format")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("file", carried.optional(file_codec.File(side)).write(value.file, way .. "/file")), carried.serialize_field("is_once", carried.boolean.write(value.is_once, way .. "/is_once")), carried.serialize_field("from", carried.optional(carried.text).write(value.from, way .. "/from")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.What)
		local f = values.expect_fields(value)
		return { format = carried.text.read(f.format), text = carried.content.read(f.text), file = carried.optional(file_codec.File(side)).read(f.file), is_once = carried.boolean.read(f.is_once), from = carried.optional(carried.text).read(f.from) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Beginning(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.Beginning))
	local function write(value, way)
		--: is(value, rendered_texts.Beginning)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("format", carried.text.write(value.format, way .. "/format")), carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Beginning)
		local f = values.expect_fields(value)
		return { format = carried.text.read(f.format), file = file_codec.File(side).read(f.file) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Rendered(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.Rendered))
	local function write(value, way)
		--: is(value, rendered_texts.Rendered)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("html", carried.content.write(value.html, way .. "/html")), carried.serialize_field("css", carried.text.write(value.css, way .. "/css")), carried.serialize_field("next", carried.optional(carried.text).write(value.next, way .. "/next")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Rendered)
		local f = values.expect_fields(value)
		return { html = carried.content.read(f.html), css = carried.text.read(f.css), next = carried.optional(carried.text).read(f.next) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Block(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.Block))
	local function write(value, way)
		--: is(value, rendered_texts.Block)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("format", carried.text.write(value.format, way .. "/format")), carried.serialize_field("text", carried.content.write(value.text, way .. "/text")), carried.serialize_field("number", carried.number.write(value.number, way .. "/number")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Block)
		local f = values.expect_fields(value)
		return { format = carried.text.read(f.format), text = carried.content.read(f.text), number = carried.number.read(f.number) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Picture(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.Picture))
	local function write(value, way)
		--: is(value, rendered_texts.Picture)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("format", carried.text.write(value.format, way .. "/format")), carried.serialize_field("file", carried.optional(file_codec.File(side)).write(value.file, way .. "/file")), carried.serialize_field("address", carried.content.write(value.address, way .. "/address")), carried.serialize_field("is_once", carried.boolean.write(value.is_once, way .. "/is_once")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Picture)
		local f = values.expect_fields(value)
		return { format = carried.text.read(f.format), file = carried.optional(file_codec.File(side)).read(f.file), address = carried.content.read(f.address), is_once = carried.boolean.read(f.is_once) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.RenderedTexts(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(rendered_texts.RenderedTexts))
	local function write(value, way)
		--: is(value, rendered_texts.RenderedTexts)
		--: is(way, String)
		--: returns(String)
		local at = RenderedTexts_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.serve_call(function(told) return own_read(own_given, told) end, M.Rendered(side), own_way, hear)
		end }
		local own_read_beginning = value.read_beginning
		calls["read_beginning"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Beginning(side).read(given)
			return carried.serve_call(function(told) return own_read_beginning(own_given, told) end, M.Rendered(side), own_way, hear)
		end }
		local own_find_block = value.find_block
		calls["find_block"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Block(side).read(given)
			return carried.serve_call(function(told) return own_find_block(own_given, told) end, carried.optional(carried.number), own_way, hear)
		end }
		local own_load_picture = value.load_picture
		calls["load_picture"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = M.Picture(side).read(given)
			return carried.serve_call(function(told) return own_load_picture(own_given, told) end, file_codec.File(side), own_way, hear)
		end }
		local own_allow_pictures = value.allow_pictures
		if own_allow_pictures then
			calls["allow_pictures"] = { side_effects = "can repeat", call = function(given, own_way, hear)
				local own_given = file_codec.File(side).read(given)
				return carried.serve_call(function(told) return own_allow_pictures(own_given, told) end, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "pdog.rendered_texts.RenderedTexts", carried.join_fields({  }), calls)
		RenderedTexts_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.RenderedTexts)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and RenderedTexts_of.get(entry) or values.reject("RenderedTexts")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			read = function(given, told) return carried.call_remote_method(side, at, "read", "reads", M.What(side).write(given, ""), M.Rendered(side), told) end,
			read_beginning = function(given, told) return carried.call_remote_method(side, at, "read_beginning", "reads", M.Beginning(side).write(given, ""), M.Rendered(side), told) end,
			find_block = function(given, told) return carried.call_remote_method(side, at, "find_block", "reads", M.Block(side).write(given, ""), carried.optional(carried.number), told) end,
			load_picture = function(given, told) return carried.call_remote_method(side, at, "load_picture", "reads", M.Picture(side).write(given, ""), file_codec.File(side), told) end,
			allow_pictures = can["allow_pictures"] and function(given, told) return carried.call_remote_method(side, at, "allow_pictures", "can repeat", file_codec.File(side).write(given, ""), carried.no_value, told) end or nil,
		} --: is(own, rendered_texts.RenderedTexts)
		RenderedTexts_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
