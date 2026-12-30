-- From lua/audio_analysis/spectrograms.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local spectrograms = require("audio_analysis.spectrograms")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "9651b9fd"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Spectrograms_by_registered_object = weak_maps.create() --: is(Spectrograms_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, spectrograms.Spectrograms))
local Spectrograms_addresses = weak_maps.create() --: is(Spectrograms_addresses, weak_maps.WeakTable(spectrograms.Spectrograms, String))

function M.SpectrogramInfo(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(spectrograms.SpectrogramInfo))
	local function write(value, path)
		--: is(value, spectrograms.SpectrogramInfo)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("width", codec.number.write(value.width, path .. "/width")), codec.serialize_field("height", codec.number.write(value.height, path .. "/height")), codec.serialize_field("seconds", codec.number.write(value.seconds, path .. "/seconds")), codec.serialize_field("rate", codec.number.write(value.rate, path .. "/rate")), codec.serialize_field("scale", codec.text.write(value.scale, path .. "/scale")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrograms.SpectrogramInfo)
		local fields = json_validation.expect_fields(value)
		return { width = codec.number.read(fields.width), height = codec.number.read(fields.height), seconds = codec.number.read(fields.seconds), rate = codec.number.read(fields.rate), scale = codec.text.read(fields.scale) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Spectrograms(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(spectrograms.Spectrograms))
	local function write(value, path)
		--: is(value, spectrograms.Spectrograms)
		--: is(path, String)
		--: returns(String)
		local address = Spectrograms_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_info_function = value.read_info
		remote_methods["read_info"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_info_function(argument, on_result) end, M.SpectrogramInfo(endpoint), result_path, callback)
		end }
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "audio_analysis.spectrograms.Spectrograms", codec.join_fields({  }), remote_methods)
		Spectrograms_by_registered_object.set(registered_object, value)
		return registered_object.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrograms.Spectrograms)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Spectrograms_by_registered_object.get(registered_object) or json_validation.reject("Spectrograms")
		end
		local remote_object = {
			read_info = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_info", "reads", file_codec.File(endpoint).write(argument, ""), M.SpectrogramInfo(endpoint), callback) end,
			read = function(argument, callback) return codec.call_remote_method(endpoint, address, "read", "reads", file_codec.File(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, spectrograms.Spectrograms)
		Spectrograms_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
