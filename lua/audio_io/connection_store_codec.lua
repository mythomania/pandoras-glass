-- From lua/audio_io/connection_store.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local connection_store = require("audio_io.connection_store")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local sound_graph_codec = require("audio_io.sound_graph_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "6a18f9fe"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local ConnectionStore_by_registered_object = weak_maps.create() --: is(ConnectionStore_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, connection_store.ConnectionStore))
local ConnectionStore_addresses = weak_maps.create() --: is(ConnectionStore_addresses, weak_maps.WeakTable(connection_store.ConnectionStore, String))

function M.EndpointIdentity(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.EndpointIdentity))
	local function write(value, path)
		--: is(value, connection_store.EndpointIdentity)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "is_source", json_field_value = codec.boolean.write(value.is_source, path .. "/is_source") }, { json_field_name = "endpoint_type", json_field_value = codec.text.write(value.endpoint_type, path .. "/endpoint_type") }, { json_field_name = "identifier", json_field_value = codec.text.write(value.identifier, path .. "/identifier") }, { json_field_name = "required_stream_description", json_field_value = codec.optional(codec.text).write(value.required_stream_description, path .. "/required_stream_description") }, { json_field_name = "executable_name", json_field_value = codec.optional(codec.text).write(value.executable_name, path .. "/executable_name") }, { json_field_name = "icon_name", json_field_value = codec.optional(codec.text).write(value.icon_name, path .. "/icon_name") }, { json_field_name = "last_stream_description", json_field_value = codec.optional(codec.text).write(value.last_stream_description, path .. "/last_stream_description") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.EndpointIdentity)
		local fields = json_validation.expect_fields(value)
		return { is_source = codec.boolean.read(fields.is_source), endpoint_type = codec.text.read(fields.endpoint_type), identifier = codec.text.read(fields.identifier), required_stream_description = codec.optional(codec.text).read(fields.required_stream_description), executable_name = codec.optional(codec.text).read(fields.executable_name), icon_name = codec.optional(codec.text).read(fields.icon_name), last_stream_description = codec.optional(codec.text).read(fields.last_stream_description) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SavedConnection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.SavedConnection))
	local function write(value, path)
		--: is(value, connection_store.SavedConnection)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "source", json_field_value = M.EndpointIdentity(endpoint).write(value.source, path .. "/source") }, { json_field_name = "destination", json_field_value = M.EndpointIdentity(endpoint).write(value.destination, path .. "/destination") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.SavedConnection)
		local fields = json_validation.expect_fields(value)
		return { source = M.EndpointIdentity(endpoint).read(fields.source), destination = M.EndpointIdentity(endpoint).read(fields.destination) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MatchedConnection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.MatchedConnection))
	local function write(value, path)
		--: is(value, connection_store.MatchedConnection)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "source", json_field_value = M.EndpointIdentity(endpoint).write(value.source, path .. "/source") }, { json_field_name = "destination", json_field_value = M.EndpointIdentity(endpoint).write(value.destination, path .. "/destination") }, { json_field_name = "source_keys", json_field_value = codec.list(codec.text, endpoint).write(value.source_keys, path .. "/source_keys") }, { json_field_name = "destination_keys", json_field_value = codec.list(codec.text, endpoint).write(value.destination_keys, path .. "/destination_keys") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.MatchedConnection)
		local fields = json_validation.expect_fields(value)
		return { source = M.EndpointIdentity(endpoint).read(fields.source), destination = M.EndpointIdentity(endpoint).read(fields.destination), source_keys = codec.list(codec.text, endpoint).read(fields.source_keys), destination_keys = codec.list(codec.text, endpoint).read(fields.destination_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.StoredConnections(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.StoredConnections))
	local function write(value, path)
		--: is(value, connection_store.StoredConnections)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "connections", json_field_value = codec.list(M.MatchedConnection(endpoint), endpoint).write(value.connections, path .. "/connections") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.StoredConnections)
		local fields = json_validation.expect_fields(value)
		return { connections = codec.list(M.MatchedConnection(endpoint), endpoint).read(fields.connections) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.RememberedConnection(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.RememberedConnection))
	local function write(value, path)
		--: is(value, connection_store.RememberedConnection)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "connection", json_field_value = M.SavedConnection(endpoint).write(value.connection, path .. "/connection") }, { json_field_name = "is_new", json_field_value = codec.boolean.write(value.is_new, path .. "/is_new") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.RememberedConnection)
		local fields = json_validation.expect_fields(value)
		return { connection = M.SavedConnection(endpoint).read(fields.connection), is_new = codec.boolean.read(fields.is_new) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.StoreChanged(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(connection_store.StoreChanged))
	local function write(_, _)
		--: is(_, connection_store.StoreChanged); is(_, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({  })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.StoreChanged)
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
	--: returns(codec.JsonCodec(connection_store.ConnectionStore))
	local function write(value, path)
		--: is(value, connection_store.ConnectionStore)
		--: is(path, String)
		--: returns(json.Json)
		local address = ConnectionStore_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_connections_function = value.read_connections
		remote_methods["read_connections"] = { side_effects = "reads", call = function(_, result_path, callback)
			return codec.serve_call(read_connections_function, M.StoredConnections(endpoint), result_path, callback)
		end }
		local subscribe_to_changes_function = value.subscribe_to_changes
		remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, M.StoreChanged(endpoint), result_path, callback) end }
		local remember_connection_function = value.remember_connection
		remote_methods["remember_connection"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = sound_graph_codec.ConnectionKeys(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return remember_connection_function(argument, on_result) end, M.RememberedConnection(endpoint), result_path, callback)
		end }
		local add_connection_function = value.add_connection
		remote_methods["add_connection"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.SavedConnection(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return add_connection_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local forget_connection_function = value.forget_connection
		remote_methods["forget_connection"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
			local argument = M.SavedConnection(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return forget_connection_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "audio_io.connection_store.ConnectionStore", codec.create_json_object_without_null_fields({ { json_field_name = "graph", json_field_value = sound_graph_codec.SoundGraph(endpoint).write(value.graph, path .. "/graph") } }), remote_methods)
		ConnectionStore_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_store.ConnectionStore)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and ConnectionStore_by_registered_object.get(registered_object) or json_validation.reject("ConnectionStore")
		end
		local remote_object = {
			graph = sound_graph_codec.SoundGraph(endpoint).read(fields.graph),
			read_connections = function(callback) return codec.call_remote_method(endpoint, address, "read_connections", "reads", nil, M.StoredConnections(endpoint), callback) end,
			subscribe_to_changes = function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", M.StoreChanged(endpoint), listener) end,
			remember_connection = function(argument, callback) return codec.call_remote_method(endpoint, address, "remember_connection", "can repeat", sound_graph_codec.ConnectionKeys(endpoint).write(argument, ""), M.RememberedConnection(endpoint), callback) end,
			add_connection = function(argument, callback) return codec.call_remote_method(endpoint, address, "add_connection", "can repeat", M.SavedConnection(endpoint).write(argument, ""), codec.no_value, callback) end,
			forget_connection = function(argument, callback) return codec.call_remote_method(endpoint, address, "forget_connection", "can repeat", M.SavedConnection(endpoint).write(argument, ""), codec.no_value, callback) end,
		} --: is(remote_object, connection_store.ConnectionStore)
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
