-- From lua/audio_io/sound_graph.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local sound_graph = require("audio_io.sound_graph")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "e394c1ff"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Levels_by_registered_object = weak_maps.create() --: is(Levels_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, sound_graph.Levels))
local Levels_addresses = weak_maps.create() --: is(Levels_addresses, weak_maps.WeakTable(sound_graph.Levels, String))
local SoundGraph_by_registered_object = weak_maps.create() --: is(SoundGraph_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, sound_graph.SoundGraph))
local SoundGraph_addresses = weak_maps.create() --: is(SoundGraph_addresses, weak_maps.WeakTable(sound_graph.SoundGraph, String))

function M.Kind(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Kind))
	local function write(value)
		--: is(value, sound_graph.Kind)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Kind)
		local text = json_validation.expect_text(value)
		if text == "program" then return "program" end
		if text == "device" then return "device" end
		if text == "monitor" then return "monitor" end
		if text == "made here" then return "made here" end
		return json_validation.reject("Kind")
	end
	local function key_from_value(_)
		--: is(_, sound_graph.Kind)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MadeBy(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.MadeBy))
	local function write(value)
		--: is(value, sound_graph.MadeBy)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.MadeBy)
		local text = json_validation.expect_text(value)
		if text == "system" then return "system" end
		if text == "person" then return "person" end
		return json_validation.reject("MadeBy")
	end
	local function key_from_value(_)
		--: is(_, sound_graph.MadeBy)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Thing(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Thing))
	local function write(value, path)
		--: is(value, sound_graph.Thing)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("key", codec.text.write(value.key, path .. "/key")), codec.serialize_field("is_source", codec.boolean.write(value.is_source, path .. "/is_source")), codec.serialize_field("endpoint_type", M.Kind(endpoint).write(value.endpoint_type, path .. "/endpoint_type")), codec.serialize_field("name", codec.text.write(value.name, path .. "/name")), codec.serialize_field("stream_description", codec.optional(codec.text).write(value.stream_description, path .. "/stream_description")), codec.serialize_field("icon_name", codec.optional(codec.text).write(value.icon_name, path .. "/icon_name")), codec.serialize_field("process_number", codec.optional(codec.number).write(value.process_number, path .. "/process_number")), codec.serialize_field("application_id", codec.optional(codec.text).write(value.application_id, path .. "/application_id")), codec.serialize_field("program_file", codec.optional(codec.text).write(value.program_file, path .. "/program_file")), codec.serialize_field("other_side", codec.optional(codec.text).write(value.other_side, path .. "/other_side")), codec.serialize_field("is_active", codec.boolean.write(value.is_active, path .. "/is_active")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Thing)
		local fields = json_validation.expect_fields(value)
		return { key = codec.text.read(fields.key), is_source = codec.boolean.read(fields.is_source), endpoint_type = M.Kind(endpoint).read(fields.endpoint_type), name = codec.text.read(fields.name), stream_description = codec.optional(codec.text).read(fields.stream_description), icon_name = codec.optional(codec.text).read(fields.icon_name), process_number = codec.optional(codec.number).read(fields.process_number), application_id = codec.optional(codec.text).read(fields.application_id), program_file = codec.optional(codec.text).read(fields.program_file), other_side = codec.optional(codec.text).read(fields.other_side), is_active = codec.boolean.read(fields.is_active) }
	end
	local function key_from_value(value)
		--: is(value, sound_graph.Thing)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Line(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Line))
	local function write(value, path)
		--: is(value, sound_graph.Line)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("source_key", codec.text.write(value.source_key, path .. "/source_key")), codec.serialize_field("destination_key", codec.text.write(value.destination_key, path .. "/destination_key")), codec.serialize_field("is_active", codec.boolean.write(value.is_active, path .. "/is_active")), codec.serialize_field("created_by", M.MadeBy(endpoint).write(value.created_by, path .. "/created_by")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Line)
		local fields = json_validation.expect_fields(value)
		return { source_key = codec.text.read(fields.source_key), destination_key = codec.text.read(fields.destination_key), is_active = codec.boolean.read(fields.is_active), created_by = M.MadeBy(endpoint).read(fields.created_by) }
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
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("endpoints", codec.list(M.Thing(endpoint), endpoint).write(value.endpoints, path .. "/endpoints")), codec.serialize_field("lines", codec.list(M.Line(endpoint), endpoint).write(value.lines, path .. "/lines")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Graph)
		local fields = json_validation.expect_fields(value)
		return { endpoints = codec.list(M.Thing(endpoint), endpoint).read(fields.endpoints), lines = codec.list(M.Line(endpoint), endpoint).read(fields.lines) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Level(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Level))
	local function write(value, path)
		--: is(value, sound_graph.Level)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("key", codec.text.write(value.key, path .. "/key")), codec.serialize_field("peak", codec.number.write(value.peak, path .. "/peak")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Level)
		local fields = json_validation.expect_fields(value)
		return { key = codec.text.read(fields.key), peak = codec.number.read(fields.peak) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Heard(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Heard))
	local function write(value, path)
		--: is(value, sound_graph.Heard)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("levels", codec.list(M.Level(endpoint), endpoint).write(value.levels, path .. "/levels")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Heard)
		local fields = json_validation.expect_fields(value)
		return { levels = codec.list(M.Level(endpoint), endpoint).read(fields.levels) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SomethingChanged(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.SomethingChanged))
	local function write(_, _)
		--: is(_, sound_graph.SomethingChanged); is(_, String)
		--: returns(String)
		return "{" .. codec.join_fields({  }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.SomethingChanged)
		json_validation.expect_fields(value)
		return {  }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Pair(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Pair))
	local function write(value, path)
		--: is(value, sound_graph.Pair)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("source_key", codec.text.write(value.source_key, path .. "/source_key")), codec.serialize_field("destination_key", codec.text.write(value.destination_key, path .. "/destination_key")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Pair)
		local fields = json_validation.expect_fields(value)
		return { source_key = codec.text.read(fields.source_key), destination_key = codec.text.read(fields.destination_key) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Keys(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Keys))
	local function write(value, path)
		--: is(value, sound_graph.Keys)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("keys", codec.list(codec.text, endpoint).write(value.keys, path .. "/keys")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Keys)
		local fields = json_validation.expect_fields(value)
		return { keys = codec.list(codec.text, endpoint).read(fields.keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Levels(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(sound_graph.Levels))
	local function write(value, path)
		--: is(value, sound_graph.Levels)
		--: is(path, String)
		--: returns(String)
		local address = Levels_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local follow_function = value.follow
		remote_methods["follow"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(follow_function, M.Heard(endpoint), result_path, callback) end }
		local registered_object = endpoint.register_object(path, "audio_io.sound_graph.Levels", codec.join_fields({  }), remote_methods)
		Levels_by_registered_object.set(registered_object, value)
		return registered_object.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Levels)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Levels_by_registered_object.get(registered_object) or json_validation.reject("Levels")
		end
		local remote_object = {
			follow = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "follow", M.Heard(endpoint), listener) end,
		} --: is(remote_object, sound_graph.Levels)
		Levels_addresses.set(remote_object, address)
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
		--: returns(String)
		local address = SoundGraph_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_graph_function = value.read_graph
		remote_methods["read_graph"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_graph_function, M.Graph(endpoint), result_path, callback)
		end }
		local follow_function = value.follow
		remote_methods["follow"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(follow_function, M.SomethingChanged(endpoint), result_path, callback) end }
		local connect_function = value.connect
		remote_methods["connect"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.Pair(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return connect_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local disconnect_function = value.disconnect
		remote_methods["disconnect"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.Pair(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return disconnect_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local levels_function = value.levels
		if levels_function then
			remote_methods["levels"] = { side_effects = "reads", is_immutable = true, call = function(json_value, result_path, callback)
				local argument = M.Keys(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return levels_function(argument, on_result) end, M.Levels(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "audio_io.sound_graph.SoundGraph", codec.join_fields({  }), remote_methods)
		SoundGraph_by_registered_object.set(registered_object, value)
		return registered_object.object_json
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
			follow = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "follow", M.SomethingChanged(endpoint), listener) end,
			connect = function(argument, callback) return codec.call_remote_method(endpoint, address, "connect", "can repeat", M.Pair(endpoint).write(argument, ""), codec.no_value, callback) end,
			disconnect = function(argument, callback) return codec.call_remote_method(endpoint, address, "disconnect", "can repeat", M.Pair(endpoint).write(argument, ""), codec.no_value, callback) end,
			levels = method_names["levels"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "levels", "reads", M.Keys(endpoint).write(argument, ""), M.Levels(endpoint), callback) end or nil,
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
