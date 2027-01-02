-- From lua/pdog/font_views.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local font_views = require("pdog.font_views")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "a1f2ccd3"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local FontViews_by_registered_object = weak_maps.create() --: is(FontViews_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, font_views.FontViews))
local FontViews_addresses = weak_maps.create() --: is(FontViews_addresses, weak_maps.WeakTable(font_views.FontViews, String))

function M.Section(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.Section))
	local function write(value, path)
		--: is(value, font_views.Section)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "first", json_field_value = codec.number.write(value.first, path .. "/first") }, { json_field_name = "count", json_field_value = codec.number.write(value.count, path .. "/count") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Section)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), first = codec.number.read(fields.first), count = codec.number.read(fields.count) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToDescribe(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.ToDescribe))
	local function write(value, path)
		--: is(value, font_views.ToDescribe)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "index", json_field_value = codec.number.write(value.index, path .. "/index") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.ToDescribe)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), index = codec.number.read(fields.index) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FontDescription(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.FontDescription))
	local function write(value, path)
		--: is(value, font_views.FontDescription)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "faces", json_field_value = codec.number.write(value.faces, path .. "/faces") }, { json_field_name = "names", json_field_value = codec.list(codec.text, endpoint).write(value.names, path .. "/names") }, { json_field_name = "face", json_field_value = codec.content.write(value.face, path .. "/face") }, { json_field_name = "sections", json_field_value = codec.list(M.Section(endpoint), endpoint).write(value.sections, path .. "/sections") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.FontDescription)
		local fields = json_validation.expect_fields(value)
		return { faces = codec.number.read(fields.faces), names = codec.list(codec.text, endpoint).read(fields.names), face = codec.content.read(fields.face), sections = codec.list(M.Section(endpoint), endpoint).read(fields.sections) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Codes(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.Codes))
	local function write(value, path)
		--: is(value, font_views.Codes)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "codes", json_field_value = codec.list(codec.number, endpoint).write(value.codes, path .. "/codes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Codes)
		local fields = json_validation.expect_fields(value)
		return { codes = codec.list(codec.number, endpoint).read(fields.codes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Named(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.Named))
	local function write(value, path)
		--: is(value, font_views.Named)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "names", json_field_value = codec.list(codec.text, endpoint).write(value.names, path .. "/names") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Named)
		local fields = json_validation.expect_fields(value)
		return { names = codec.list(codec.text, endpoint).read(fields.names) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Letters(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.Letters))
	local function write(value, path)
		--: is(value, font_views.Letters)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "text", json_field_value = codec.text.write(value.text, path .. "/text") }, { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") }, { json_field_name = "left", json_field_value = codec.number.write(value.left, path .. "/left") }, { json_field_name = "top", json_field_value = codec.number.write(value.top, path .. "/top") }, { json_field_name = "width", json_field_value = codec.number.write(value.width, path .. "/width") }, { json_field_name = "height", json_field_value = codec.number.write(value.height, path .. "/height") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.Letters)
		local fields = json_validation.expect_fields(value)
		return { text = codec.text.read(fields.text), path = codec.text.read(fields.path), left = codec.number.read(fields.left), top = codec.number.read(fields.top), width = codec.number.read(fields.width), height = codec.number.read(fields.height) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FontViews(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(font_views.FontViews))
	local function write(value, path)
		--: is(value, font_views.FontViews)
		--: is(path, String)
		--: returns(json.Json)
		local address = FontViews_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local describe_function = value.describe
		remote_methods["describe"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.ToDescribe(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return describe_function(argument, on_result) end, M.FontDescription(endpoint), result_path, callback)
		end }
		local names_function = value.names
		remote_methods["names"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Codes(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return names_function(argument, on_result) end, M.Named(endpoint), result_path, callback)
		end }
		local letters_function = value.letters
		remote_methods["letters"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return letters_function(argument, on_result) end, M.Letters(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.font_views.FontViews", codec.create_json_object_without_null_fields({  }), remote_methods)
		FontViews_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(font_views.FontViews)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and FontViews_by_registered_object.get(registered_object) or json_validation.reject("FontViews")
		end
		local remote_object = {
			describe = function(argument, callback) return codec.call_remote_method(endpoint, address, "describe", "reads", M.ToDescribe(endpoint).write(argument, ""), M.FontDescription(endpoint), callback) end,
			names = function(argument, callback) return codec.call_remote_method(endpoint, address, "names", "reads", M.Codes(endpoint).write(argument, ""), M.Named(endpoint), callback) end,
			letters = function(argument, callback) return codec.call_remote_method(endpoint, address, "letters", "reads", file_codec.File(endpoint).write(argument, ""), M.Letters(endpoint), callback) end,
		} --: is(remote_object, font_views.FontViews)
		FontViews_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
