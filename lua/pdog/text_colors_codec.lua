-- From lua/pdog/text_colors.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local text_colors = require("pdog.text_colors")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "b9290af5"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local TextColors_by_registered_object = weak_maps.create() --: is(TextColors_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, text_colors.TextColors))
local TextColors_addresses = weak_maps.create() --: is(TextColors_addresses, weak_maps.WeakTable(text_colors.TextColors, String))

function M.TextAnalysisRequest(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(text_colors.TextAnalysisRequest))
	local function write(value, path)
		--: is(value, text_colors.TextAnalysisRequest)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "language", json_field_value = codec.text.write(value.language, path .. "/language") }, { json_field_name = "host_language", json_field_value = codec.optional(codec.text).write(value.host_language, path .. "/host_language") }, { json_field_name = "text", json_field_value = codec.content.write(value.text, path .. "/text") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.TextAnalysisRequest)
		local fields = json_validation.expect_fields(value)
		return { language = codec.text.read(fields.language), host_language = codec.optional(codec.text).read(fields.host_language), text = codec.content.read(fields.text) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Colors(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_colors.Colors))
	local function write(value, path)
		--: is(value, text_colors.Colors)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "names", json_field_value = codec.list(codec.text, endpoint).write(value.names, path .. "/names") }, { json_field_name = "token_ranges", json_field_value = codec.list(codec.number, endpoint).write(value.token_ranges, path .. "/token_ranges") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.Colors)
		local fields = json_validation.expect_fields(value)
		return { names = codec.list(codec.text, endpoint).read(fields.names), token_ranges = codec.list(codec.number, endpoint).read(fields.token_ranges) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TextColors(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(text_colors.TextColors))
	local function write(value, path)
		--: is(value, text_colors.TextColors)
		--: is(path, String)
		--: returns(json.Json)
		local address = TextColors_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.TextAnalysisRequest(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_function(argument, on_result) end, M.Colors(endpoint), result_path, callback)
		end }
		local outline_function = value.outline
		remote_methods["outline"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.TextAnalysisRequest(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return outline_function(argument, on_result) end, M.Colors(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.text_colors.TextColors", codec.create_json_object_without_null_fields({  }), remote_methods)
		TextColors_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.TextColors)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and TextColors_by_registered_object.get(registered_object) or json_validation.reject("TextColors")
		end
		local remote_object = {
			read = function(argument, callback) return codec.call_remote_method(endpoint, address, "read", "reads", M.TextAnalysisRequest(endpoint).write(argument, ""), M.Colors(endpoint), callback) end,
			outline = function(argument, callback) return codec.call_remote_method(endpoint, address, "outline", "reads", M.TextAnalysisRequest(endpoint).write(argument, ""), M.Colors(endpoint), callback) end,
		} --: is(remote_object, text_colors.TextColors)
		TextColors_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
