-- From lua/pdog/rendered_texts.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local rendered_texts = require("pdog.rendered_texts")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "2bdcdfb0"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local RenderedTexts_by_registered_object = weak_maps.create() --: is(RenderedTexts_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, rendered_texts.RenderedTexts))
local RenderedTexts_addresses = weak_maps.create() --: is(RenderedTexts_addresses, weak_maps.WeakTable(rendered_texts.RenderedTexts, String))

function M.What(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.What))
	local function write(value, path)
		--: is(value, rendered_texts.What)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "file", json_field_value = codec.optional(file_codec.File(endpoint)).write(value.file, path .. "/file") }, { json_field_name = "is_once", json_field_value = codec.boolean.write(value.is_once, path .. "/is_once") }, { json_field_name = "from", json_field_value = codec.optional(codec.text).write(value.from, path .. "/from") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.What)
		local fields = json_validation.expect_fields(value)
		return { format = codec.text.read(fields.format), text = codec.content.read(fields.text), file = codec.optional(file_codec.File(endpoint)).read(fields.file), is_once = codec.boolean.read(fields.is_once), from = codec.optional(codec.text).read(fields.from) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Beginning(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.Beginning))
	local function write(value, path)
		--: is(value, rendered_texts.Beginning)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") }, { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Beginning)
		local fields = json_validation.expect_fields(value)
		return { format = codec.text.read(fields.format), file = file_codec.File(endpoint).read(fields.file) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Rendered(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.Rendered))
	local function write(value, path)
		--: is(value, rendered_texts.Rendered)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "html", json_field_value = codec.content.write(value.html, path .. "/html") }, { json_field_name = "css", json_field_value = codec.text.write(value.css, path .. "/css") }, { json_field_name = "next", json_field_value = codec.optional(codec.text).write(value.next, path .. "/next") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Rendered)
		local fields = json_validation.expect_fields(value)
		return { html = codec.content.read(fields.html), css = codec.text.read(fields.css), next = codec.optional(codec.text).read(fields.next) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Block(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.Block))
	local function write(value, path)
		--: is(value, rendered_texts.Block)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") }, { json_field_name = "number", json_field_value = codec.number.write(value.number, path .. "/number") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Block)
		local fields = json_validation.expect_fields(value)
		return { format = codec.text.read(fields.format), text = codec.content.read(fields.text), number = codec.number.read(fields.number) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Picture(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.Picture))
	local function write(value, path)
		--: is(value, rendered_texts.Picture)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "format", json_field_value = codec.text.write(value.format, path .. "/format") }, { json_field_name = "file", json_field_value = codec.optional(file_codec.File(endpoint)).write(value.file, path .. "/file") }, { json_field_name = "address", json_field_value = codec.content.write(value.address, path .. "/address") }, { json_field_name = "is_once", json_field_value = codec.boolean.write(value.is_once, path .. "/is_once") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.Picture)
		local fields = json_validation.expect_fields(value)
		return { format = codec.text.read(fields.format), file = codec.optional(file_codec.File(endpoint)).read(fields.file), address = codec.content.read(fields.address), is_once = codec.boolean.read(fields.is_once) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.RenderedTexts(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(rendered_texts.RenderedTexts))
	local function write(value, path)
		--: is(value, rendered_texts.RenderedTexts)
		--: is(path, String)
		--: returns(json.Json)
		local address = RenderedTexts_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.What(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_function(argument, on_result) end, M.Rendered(endpoint), result_path, callback)
		end }
		local read_beginning_function = value.read_beginning
		remote_methods["read_beginning"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Beginning(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_beginning_function(argument, on_result) end, M.Rendered(endpoint), result_path, callback)
		end }
		local find_block_function = value.find_block
		remote_methods["find_block"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Block(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return find_block_function(argument, on_result) end, codec.optional(codec.number), result_path, callback)
		end }
		local load_picture_function = value.load_picture
		remote_methods["load_picture"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = M.Picture(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return load_picture_function(argument, on_result) end, file_codec.File(endpoint), result_path, callback)
		end }
		local allow_pictures_function = value.allow_pictures
		if allow_pictures_function then
			remote_methods["allow_pictures"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = file_codec.File(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return allow_pictures_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "pdog.rendered_texts.RenderedTexts", codec.create_json_object_without_null_fields({  }), remote_methods)
		RenderedTexts_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(rendered_texts.RenderedTexts)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and RenderedTexts_by_registered_object.get(registered_object) or json_validation.reject("RenderedTexts")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			read = function(argument, callback) return codec.call_remote_method(endpoint, address, "read", "reads", M.What(endpoint).write(argument, ""), M.Rendered(endpoint), callback) end,
			read_beginning = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_beginning", "reads", M.Beginning(endpoint).write(argument, ""), M.Rendered(endpoint), callback) end,
			find_block = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_block", "reads", M.Block(endpoint).write(argument, ""), codec.optional(codec.number), callback) end,
			load_picture = function(argument, callback) return codec.call_remote_method(endpoint, address, "load_picture", "reads", M.Picture(endpoint).write(argument, ""), file_codec.File(endpoint), callback) end,
			allow_pictures = method_names["allow_pictures"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "allow_pictures", "can repeat", file_codec.File(endpoint).write(argument, ""), codec.no_value, callback) end or nil,
		} --: is(remote_object, rendered_texts.RenderedTexts)
		RenderedTexts_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
