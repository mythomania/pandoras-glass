-- From lua/audio_analysis/waveforms.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local waveforms = require("audio_analysis.waveforms")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "b39ba36e"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Waveforms_by_registered_object = weak_maps.create() --: is(Waveforms_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, waveforms.Waveforms))
local Waveforms_addresses = weak_maps.create() --: is(Waveforms_addresses, weak_maps.WeakTable(waveforms.Waveforms, String))

function M.Waveform(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(waveforms.Waveform))
	local function write(value, path)
		--: is(value, waveforms.Waveform)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "sample_ranges", json_field_value = codec.list(codec.number, endpoint).write(value.sample_ranges, path .. "/sample_ranges") }, { json_field_name = "duration_seconds", json_field_value = codec.number.write(value.duration_seconds, path .. "/duration_seconds") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(waveforms.Waveform)
		local fields = json_validation.expect_fields(value)
		return { sample_ranges = codec.list(codec.number, endpoint).read(fields.sample_ranges), duration_seconds = codec.number.read(fields.duration_seconds) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Waveforms(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(waveforms.Waveforms))
	local function write(value, path)
		--: is(value, waveforms.Waveforms)
		--: is(path, String)
		--: returns(json.Json)
		local address = Waveforms_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_waveform_function = value.read_waveform
		remote_methods["read_waveform"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
			local argument = file_codec.File(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_waveform_function(argument, on_result) end, M.Waveform(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "audio_analysis.waveforms.Waveforms", codec.create_json_object_without_null_fields({  }), remote_methods)
		Waveforms_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(waveforms.Waveforms)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Waveforms_by_registered_object.get(registered_object) or json_validation.reject("Waveforms")
		end
		local remote_object = {
			read_waveform = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_waveform", "reads", file_codec.File(endpoint).write(argument, ""), M.Waveform(endpoint), callback) end,
		} --: is(remote_object, waveforms.Waveforms)
		Waveforms_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
