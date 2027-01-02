-- From lua/audio_analysis/spectrogram_images.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local spectrogram_images = require("audio_analysis.spectrogram_images")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "90ebf3a5"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local SpectrogramImages_by_registered_object = weak_maps.create() --: is(SpectrogramImages_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, spectrogram_images.SpectrogramImages))
local SpectrogramImages_addresses = weak_maps.create() --: is(SpectrogramImages_addresses, weak_maps.WeakTable(spectrogram_images.SpectrogramImages, String))

function M.SpectrogramInfo(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(spectrogram_images.SpectrogramInfo))
	local function write(value, path)
		--: is(value, spectrogram_images.SpectrogramInfo)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "width_px", json_field_value = codec.number.write(value.width_px, path .. "/width_px") }, { json_field_name = "height_px", json_field_value = codec.number.write(value.height_px, path .. "/height_px") }, { json_field_name = "duration_seconds", json_field_value = codec.number.write(value.duration_seconds, path .. "/duration_seconds") }, { json_field_name = "samples_per_second", json_field_value = codec.number.write(value.samples_per_second, path .. "/samples_per_second") }, { json_field_name = "frequency_scale", json_field_value = codec.text.write(value.frequency_scale, path .. "/frequency_scale") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrogram_images.SpectrogramInfo)
		local fields = json_validation.expect_fields(value)
		return { width_px = codec.number.read(fields.width_px), height_px = codec.number.read(fields.height_px), duration_seconds = codec.number.read(fields.duration_seconds), samples_per_second = codec.number.read(fields.samples_per_second), frequency_scale = codec.text.read(fields.frequency_scale) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SpectrogramImages(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(spectrogram_images.SpectrogramImages))
	local function write(value, path)
		--: is(value, spectrogram_images.SpectrogramImages)
		--: is(path, String)
		--: returns(json.Json)
		local address = SpectrogramImages_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_info_function = value.read_info
		remote_methods["read_info"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_info_function(argument, on_result) end, M.SpectrogramInfo(endpoint), result_path, callback)
		end }
		local read_image_function = value.read_image
		remote_methods["read_image"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_image_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "audio_analysis.spectrogram_images.SpectrogramImages", codec.create_json_object_without_null_fields({  }), remote_methods)
		SpectrogramImages_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrogram_images.SpectrogramImages)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and SpectrogramImages_by_registered_object.get(registered_object) or json_validation.reject("SpectrogramImages")
		end
		local remote_object = {
			read_info = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_info", "reads", file_codec.File(endpoint).write(argument, ""), M.SpectrogramInfo(endpoint), callback) end,
			read_image = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_image", "reads", file_codec.File(endpoint).write(argument, ""), codec.content, callback) end,
		} --: is(remote_object, spectrogram_images.SpectrogramImages)
		SpectrogramImages_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
