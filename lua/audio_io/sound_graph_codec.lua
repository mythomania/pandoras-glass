-- From lua/audio_io/sound_graph.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local sound_graph = require("audio_io.sound_graph")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "f60d1722"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local LevelMeter_by_registered_object = weak_maps.create() --: is(LevelMeter_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, sound_graph.LevelMeter))
local LevelMeter_addresses = weak_maps.create() --: is(LevelMeter_addresses, weak_maps.WeakTable(sound_graph.LevelMeter, String))
local SoundGraph_by_registered_object = weak_maps.create() --: is(SoundGraph_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, sound_graph.SoundGraph))
local SoundGraph_addresses = weak_maps.create() --: is(SoundGraph_addresses, weak_maps.WeakTable(sound_graph.SoundGraph, String))

function M.EndpointType(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.EndpointType))
	local function write(value)
		--: is(value, sound_graph.EndpointType)
		--: returns(json.Json)
		return value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.EndpointType)
		local text = json_validation.expect_text(value)
		if text == "program" then return "program" end
		if text == "device" then return "device" end
		if text == "monitor" then return "monitor" end
		if text == "internal" then return "internal" end
		return json_validation.reject("EndpointType")
	end
	local function key_from_value(_)
		--: is(_, sound_graph.EndpointType)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ConnectionCreator(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.ConnectionCreator))
	local function write(value)
		--: is(value, sound_graph.ConnectionCreator)
		--: returns(json.Json)
		return value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.ConnectionCreator)
		local text = json_validation.expect_text(value)
		if text == "system" then return "system" end
		if text == "user" then return "user" end
		return json_validation.reject("ConnectionCreator")
	end
	local function key_from_value(_)
		--: is(_, sound_graph.ConnectionCreator)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SoundEndpoint(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.SoundEndpoint))
	local function write(value, path)
		--: is(value, sound_graph.SoundEndpoint)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "is_source", json_field_value = codec.boolean.write(value.is_source, path .. "/is_source") }, { json_field_name = "endpoint_type", json_field_value = M.EndpointType(endpoint).write(value.endpoint_type, path .. "/endpoint_type") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "stream_description", json_field_value = codec.optional(codec.text).write(value.stream_description, path .. "/stream_description") }, { json_field_name = "icon_name", json_field_value = codec.optional(codec.text).write(value.icon_name, path .. "/icon_name") }, { json_field_name = "process_id", json_field_value = codec.optional(codec.number).write(value.process_id, path .. "/process_id") }, { json_field_name = "app_id", json_field_value = codec.optional(codec.text).write(value.app_id, path .. "/app_id") }, { json_field_name = "executable_name", json_field_value = codec.optional(codec.text).write(value.executable_name, path .. "/executable_name") }, { json_field_name = "opposite_endpoint_key", json_field_value = codec.optional(codec.text).write(value.opposite_endpoint_key, path .. "/opposite_endpoint_key") }, { json_field_name = "is_active", json_field_value = codec.boolean.write(value.is_active, path .. "/is_active") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.SoundEndpoint)
		local fields = json_validation.expect_fields(value)
		return { key = codec.text.read(fields.key), is_source = codec.boolean.read(fields.is_source), endpoint_type = M.EndpointType(endpoint).read(fields.endpoint_type), name = codec.text.read(fields.name), stream_description = codec.optional(codec.text).read(fields.stream_description), icon_name = codec.optional(codec.text).read(fields.icon_name), process_id = codec.optional(codec.number).read(fields.process_id), app_id = codec.optional(codec.text).read(fields.app_id), executable_name = codec.optional(codec.text).read(fields.executable_name), opposite_endpoint_key = codec.optional(codec.text).read(fields.opposite_endpoint_key), is_active = codec.boolean.read(fields.is_active) }
	end
	local function key_from_value(value)
		--: is(value, sound_graph.SoundEndpoint)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Connection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Connection))
	local function write(value, path)
		--: is(value, sound_graph.Connection)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "source_key", json_field_value = codec.text.write(value.source_key, path .. "/source_key") }, { json_field_name = "destination_key", json_field_value = codec.text.write(value.destination_key, path .. "/destination_key") }, { json_field_name = "is_active", json_field_value = codec.boolean.write(value.is_active, path .. "/is_active") }, { json_field_name = "created_by", json_field_value = M.ConnectionCreator(endpoint).write(value.created_by, path .. "/created_by") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Connection)
		local fields = json_validation.expect_fields(value)
		return { source_key = codec.text.read(fields.source_key), destination_key = codec.text.read(fields.destination_key), is_active = codec.boolean.read(fields.is_active), created_by = M.ConnectionCreator(endpoint).read(fields.created_by) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Graph(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Graph))
	local function write(value, path)
		--: is(value, sound_graph.Graph)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "endpoints", json_field_value = codec.list(M.SoundEndpoint(endpoint), endpoint).write(value.endpoints, path .. "/endpoints") }, { json_field_name = "connections", json_field_value = codec.list(M.Connection(endpoint), endpoint).write(value.connections, path .. "/connections") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Graph)
		local fields = json_validation.expect_fields(value)
		return { endpoints = codec.list(M.SoundEndpoint(endpoint), endpoint).read(fields.endpoints), connections = codec.list(M.Connection(endpoint), endpoint).read(fields.connections) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.PeakLevel(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.PeakLevel))
	local function write(value, path)
		--: is(value, sound_graph.PeakLevel)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "endpoint_key", json_field_value = codec.text.write(value.endpoint_key, path .. "/endpoint_key") }, { json_field_name = "peak", json_field_value = codec.number.write(value.peak, path .. "/peak") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.PeakLevel)
		local fields = json_validation.expect_fields(value)
		return { endpoint_key = codec.text.read(fields.endpoint_key), peak = codec.number.read(fields.peak) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.LevelsMeasured(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.LevelsMeasured))
	local function write(value, path)
		--: is(value, sound_graph.LevelsMeasured)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "levels", json_field_value = codec.list(M.PeakLevel(endpoint), endpoint).write(value.levels, path .. "/levels") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.LevelsMeasured)
		local fields = json_validation.expect_fields(value)
		return { levels = codec.list(M.PeakLevel(endpoint), endpoint).read(fields.levels) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.GraphChanged(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.GraphChanged))
	local function write(_, _)
		--: is(_, sound_graph.GraphChanged); is(_, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({  })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.GraphChanged)
		json_validation.expect_fields(value)
		return {  }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ConnectionKeys(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.ConnectionKeys))
	local function write(value, path)
		--: is(value, sound_graph.ConnectionKeys)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "source_key", json_field_value = codec.text.write(value.source_key, path .. "/source_key") }, { json_field_name = "destination_key", json_field_value = codec.text.write(value.destination_key, path .. "/destination_key") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.ConnectionKeys)
		local fields = json_validation.expect_fields(value)
		return { source_key = codec.text.read(fields.source_key), destination_key = codec.text.read(fields.destination_key) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.EndpointKeys(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.EndpointKeys))
	local function write(value, path)
		--: is(value, sound_graph.EndpointKeys)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "endpoint_keys", json_field_value = codec.list(codec.text, endpoint).write(value.endpoint_keys, path .. "/endpoint_keys") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.EndpointKeys)
		local fields = json_validation.expect_fields(value)
		return { endpoint_keys = codec.list(codec.text, endpoint).read(fields.endpoint_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.LevelMeter(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.LevelMeter))
	local function write(value, path)
		--: is(value, sound_graph.LevelMeter)
		--: is(path, String)
		--: returns(json.Json)
		local address = LevelMeter_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local subscribe_to_levels_function = value.subscribe_to_levels
		remote_methods["subscribe_to_levels"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_levels_function, M.LevelsMeasured(endpoint), result_path, callback) end }
		local registered_object = endpoint.register_object(path, "audio_io.sound_graph.LevelMeter", codec.create_json_object_without_null_fields({  }), remote_methods)
		LevelMeter_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.LevelMeter)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and LevelMeter_by_registered_object.get(registered_object) or json_validation.reject("LevelMeter")
		end
		local remote_object = {
			subscribe_to_levels = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_levels", M.LevelsMeasured(endpoint), listener) end,
		} --: is(remote_object, sound_graph.LevelMeter)
		LevelMeter_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SoundGraph(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.SoundGraph))
	local function write(value, path)
		--: is(value, sound_graph.SoundGraph)
		--: is(path, String)
		--: returns(json.Json)
		local address = SoundGraph_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_graph_function = value.read_graph
		remote_methods["read_graph"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_graph_function, M.Graph(endpoint), result_path, callback)
		end }
		local subscribe_to_changes_function = value.subscribe_to_changes
		remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, M.GraphChanged(endpoint), result_path, callback) end }
		local connect_function = value.connect
		remote_methods["connect"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.ConnectionKeys(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return connect_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local disconnect_function = value.disconnect
		remote_methods["disconnect"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.ConnectionKeys(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return disconnect_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local create_level_meter_function = value.create_level_meter
		if create_level_meter_function then
			remote_methods["create_level_meter"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
				local argument = M.EndpointKeys(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return create_level_meter_function(argument, on_result) end, M.LevelMeter(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "audio_io.sound_graph.SoundGraph", codec.create_json_object_without_null_fields({  }), remote_methods)
		SoundGraph_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.SoundGraph)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and SoundGraph_by_registered_object.get(registered_object) or json_validation.reject("SoundGraph")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			read_graph = function(callback) return codec.call_remote_method(endpoint, address, "read_graph", "reads", nil, M.Graph(endpoint), callback) end,
			subscribe_to_changes = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", M.GraphChanged(endpoint), listener) end,
			connect = function(argument, callback) return codec.call_remote_method(endpoint, address, "connect", "can repeat", M.ConnectionKeys(endpoint).write(argument, ""), codec.no_value, callback) end,
			disconnect = function(argument, callback) return codec.call_remote_method(endpoint, address, "disconnect", "can repeat", M.ConnectionKeys(endpoint).write(argument, ""), codec.no_value, callback) end,
			create_level_meter = method_names["create_level_meter"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "create_level_meter", "reads", M.EndpointKeys(endpoint).write(argument, ""), M.LevelMeter(endpoint), callback) end or nil,
		} --: is(remote_object, sound_graph.SoundGraph)
		SoundGraph_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
