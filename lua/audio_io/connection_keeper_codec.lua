-- From lua/audio_io/connection_keeper.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local connection_keeper = require("audio_io.connection_keeper")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local sound_graph_codec = require("audio_io.sound_graph_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "066618f7"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local ConnectionStore_by_registered_object = weak_maps.create() --: is(ConnectionStore_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, connection_keeper.ConnectionStore))
local ConnectionStore_addresses = weak_maps.create() --: is(ConnectionStore_addresses, weak_maps.WeakTable(connection_keeper.ConnectionStore, String))

function M.Identity(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.Identity))
	local function write(value, path)
		--: is(value, connection_keeper.Identity)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("is_source", codec.boolean.write(value.is_source, path .. "/is_source")), codec.serialize_field("endpoint_type", codec.text.write(value.endpoint_type, path .. "/endpoint_type")), codec.serialize_field("application", codec.text.write(value.application, path .. "/application")), codec.serialize_field("stream_description", codec.optional(codec.text).write(value.stream_description, path .. "/stream_description")), codec.serialize_field("program_file", codec.optional(codec.text).write(value.program_file, path .. "/program_file")), codec.serialize_field("icon_name", codec.optional(codec.text).write(value.icon_name, path .. "/icon_name")), codec.serialize_field("last_stream_description", codec.optional(codec.text).write(value.last_stream_description, path .. "/last_stream_description")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Identity)
		local fields = json_validation.expect_fields(value)
		return { is_source = codec.boolean.read(fields.is_source), endpoint_type = codec.text.read(fields.endpoint_type), application = codec.text.read(fields.application), stream_description = codec.optional(codec.text).read(fields.stream_description), program_file = codec.optional(codec.text).read(fields.program_file), icon_name = codec.optional(codec.text).read(fields.icon_name), last_stream_description = codec.optional(codec.text).read(fields.last_stream_description) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SavedConnection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.SavedConnection))
	local function write(value, path)
		--: is(value, connection_keeper.SavedConnection)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("source", M.Identity(endpoint).write(value.source, path .. "/source")), codec.serialize_field("destination", M.Identity(endpoint).write(value.destination, path .. "/destination")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.SavedConnection)
		local fields = json_validation.expect_fields(value)
		return { source = M.Identity(endpoint).read(fields.source), destination = M.Identity(endpoint).read(fields.destination) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MatchedConnection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.MatchedConnection))
	local function write(value, path)
		--: is(value, connection_keeper.MatchedConnection)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("source", M.Identity(endpoint).write(value.source, path .. "/source")), codec.serialize_field("destination", M.Identity(endpoint).write(value.destination, path .. "/destination")), codec.serialize_field("from_keys", codec.list(codec.text, endpoint).write(value.from_keys, path .. "/from_keys")), codec.serialize_field("to_keys", codec.list(codec.text, endpoint).write(value.to_keys, path .. "/to_keys")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.MatchedConnection)
		local fields = json_validation.expect_fields(value)
		return { source = M.Identity(endpoint).read(fields.source), destination = M.Identity(endpoint).read(fields.destination), from_keys = codec.list(codec.text, endpoint).read(fields.from_keys), to_keys = codec.list(codec.text, endpoint).read(fields.to_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Looked(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.Looked))
	local function write(value, path)
		--: is(value, connection_keeper.Looked)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("remembered", codec.list(M.MatchedConnection(endpoint), endpoint).write(value.remembered, path .. "/remembered")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Looked)
		local fields = json_validation.expect_fields(value)
		return { remembered = codec.list(M.MatchedConnection(endpoint), endpoint).read(fields.remembered) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Remembering(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.Remembering))
	local function write(value, path)
		--: is(value, connection_keeper.Remembering)
		--: is(path, String)
		--: returns(String)
		return "{" .. codec.join_fields({ codec.serialize_field("kept", M.SavedConnection(endpoint).write(value.kept, path .. "/kept")), codec.serialize_field("is_new", codec.boolean.write(value.is_new, path .. "/is_new")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Remembering)
		local fields = json_validation.expect_fields(value)
		return { kept = M.SavedConnection(endpoint).read(fields.kept), is_new = codec.boolean.read(fields.is_new) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Changed(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.Changed))
	local function write(_, _)
		--: is(_, connection_keeper.Changed); is(_, String)
		--: returns(String)
		return "{" .. codec.join_fields({  }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Changed)
		json_validation.expect_fields(value)
		return {  }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ConnectionStore(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_keeper.ConnectionStore))
	local function write(value, path)
		--: is(value, connection_keeper.ConnectionStore)
		--: is(path, String)
		--: returns(String)
		local address = ConnectionStore_addresses.get(value)
		if address then return codec.serialize_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_connections_function = value.read_connections
		remote_methods["read_connections"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_connections_function, M.Looked(endpoint), result_path, callback)
		end }
		local follow_function = value.follow
		remote_methods["follow"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(follow_function, M.Changed(endpoint), result_path, callback) end }
		local remember_function = value.remember
		remote_methods["remember"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = sound_graph_codec.Pair(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return remember_function(argument, on_result) end, M.Remembering(endpoint), result_path, callback)
		end }
		local add_connection_function = value.add_connection
		remote_methods["add_connection"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.SavedConnection(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return add_connection_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local forget_function = value.forget
		remote_methods["forget"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.SavedConnection(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return forget_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "audio_io.connection_keeper.ConnectionStore", codec.join_fields({ codec.serialize_field("graph", sound_graph_codec.SoundGraph(endpoint).write(value.graph, path .. "/graph")) }), remote_methods)
		ConnectionStore_by_registered_object.set(registered_object, value)
		return registered_object.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.ConnectionStore)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and ConnectionStore_by_registered_object.get(registered_object) or json_validation.reject("ConnectionStore")
		end
		local remote_object = {
			graph = sound_graph_codec.SoundGraph(endpoint).read(fields.graph),
			read_connections = function(callback) return codec.call_remote_method(endpoint, address, "read_connections", "reads", nil, M.Looked(endpoint), callback) end,
			follow = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "follow", M.Changed(endpoint), listener) end,
			remember = function(argument, callback) return codec.call_remote_method(endpoint, address, "remember", "can repeat", sound_graph_codec.Pair(endpoint).write(argument, ""), M.Remembering(endpoint), callback) end,
			add_connection = function(argument, callback) return codec.call_remote_method(endpoint, address, "add_connection", "can repeat", M.SavedConnection(endpoint).write(argument, ""), codec.no_value, callback) end,
			forget = function(argument, callback) return codec.call_remote_method(endpoint, address, "forget", "can repeat", M.SavedConnection(endpoint).write(argument, ""), codec.no_value, callback) end,
		} --: is(remote_object, connection_keeper.ConnectionStore)
		ConnectionStore_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
