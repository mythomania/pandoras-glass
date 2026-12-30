-- From lua/audio_io/connection_keeper.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local connection_keeper = require("audio_io.connection_keeper")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local sound_graph_codec = require("audio_io.sound_graph_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "e4677d9a"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local ConnectionStore_of = weak.create() --: is(ConnectionStore_of, weak.WeakTable(carried.RegisteredObject, connection_keeper.ConnectionStore))
local ConnectionStore_at = weak.create() --: is(ConnectionStore_at, weak.WeakTable(connection_keeper.ConnectionStore, String))

function M.Identity(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.Identity))
	local function write(value, way)
		--: is(value, connection_keeper.Identity)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("is_source", carried.boolean.write(value.is_source, way .. "/is_source")), carried.serialize_field("endpoint_type", carried.text.write(value.endpoint_type, way .. "/endpoint_type")), carried.serialize_field("application", carried.text.write(value.application, way .. "/application")), carried.serialize_field("stream_description", carried.optional(carried.text).write(value.stream_description, way .. "/stream_description")), carried.serialize_field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.serialize_field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.serialize_field("last_stream_description", carried.optional(carried.text).write(value.last_stream_description, way .. "/last_stream_description")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Identity)
		local f = values.expect_fields(value)
		return { is_source = carried.boolean.read(f.is_source), endpoint_type = carried.text.read(f.endpoint_type), application = carried.text.read(f.application), stream_description = carried.optional(carried.text).read(f.stream_description), program_file = carried.optional(carried.text).read(f.program_file), icon_name = carried.optional(carried.text).read(f.icon_name), last_stream_description = carried.optional(carried.text).read(f.last_stream_description) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SavedConnection(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.SavedConnection))
	local function write(value, way)
		--: is(value, connection_keeper.SavedConnection)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("source", M.Identity(side).write(value.source, way .. "/source")), carried.serialize_field("destination", M.Identity(side).write(value.destination, way .. "/destination")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.SavedConnection)
		local f = values.expect_fields(value)
		return { source = M.Identity(side).read(f.source), destination = M.Identity(side).read(f.destination) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MatchedConnection(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.MatchedConnection))
	local function write(value, way)
		--: is(value, connection_keeper.MatchedConnection)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("source", M.Identity(side).write(value.source, way .. "/source")), carried.serialize_field("destination", M.Identity(side).write(value.destination, way .. "/destination")), carried.serialize_field("from_keys", carried.list(carried.text, side).write(value.from_keys, way .. "/from_keys")), carried.serialize_field("to_keys", carried.list(carried.text, side).write(value.to_keys, way .. "/to_keys")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.MatchedConnection)
		local f = values.expect_fields(value)
		return { source = M.Identity(side).read(f.source), destination = M.Identity(side).read(f.destination), from_keys = carried.list(carried.text, side).read(f.from_keys), to_keys = carried.list(carried.text, side).read(f.to_keys) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Looked(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.Looked))
	local function write(value, way)
		--: is(value, connection_keeper.Looked)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("remembered", carried.list(M.MatchedConnection(side), side).write(value.remembered, way .. "/remembered")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Looked)
		local f = values.expect_fields(value)
		return { remembered = carried.list(M.MatchedConnection(side), side).read(f.remembered) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Remembering(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.Remembering))
	local function write(value, way)
		--: is(value, connection_keeper.Remembering)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("kept", M.SavedConnection(side).write(value.kept, way .. "/kept")), carried.serialize_field("is_new", carried.boolean.write(value.is_new, way .. "/is_new")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Remembering)
		local f = values.expect_fields(value)
		return { kept = M.SavedConnection(side).read(f.kept), is_new = carried.boolean.read(f.is_new) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Changed(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.Changed))
	local function write(_, _)
		--: is(_, connection_keeper.Changed); is(_, String)
		--: returns(String)
		return "{" .. carried.join_fields({  }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.Changed)
		values.expect_fields(value)
		return {  }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ConnectionStore(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(connection_keeper.ConnectionStore))
	local function write(value, way)
		--: is(value, connection_keeper.ConnectionStore)
		--: is(way, String)
		--: returns(String)
		local at = ConnectionStore_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_connections = value.read_connections
		calls["read_connections"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read_connections, M.Looked(side), own_way, hear)
		end }
		local own_follow = value.follow
		calls["follow"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow, M.Changed(side), own_way, hear) end }
		local own_remember = value.remember
		calls["remember"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = sound_graph_codec.Pair(side).read(given)
			return carried.serve_call(function(told) return own_remember(own_given, told) end, M.Remembering(side), own_way, hear)
		end }
		local own_add_connection = value.add_connection
		calls["add_connection"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = M.SavedConnection(side).read(given)
			return carried.serve_call(function(told) return own_add_connection(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_forget = value.forget
		calls["forget"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = M.SavedConnection(side).read(given)
			return carried.serve_call(function(told) return own_forget(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "audio_io.connection_keeper.ConnectionStore", carried.join_fields({ carried.serialize_field("graph", sound_graph_codec.SoundGraph(side).write(value.graph, way .. "/graph")) }), calls)
		ConnectionStore_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(connection_keeper.ConnectionStore)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and ConnectionStore_of.get(entry) or values.reject("ConnectionStore")
		end
		local own = {
			graph = sound_graph_codec.SoundGraph(side).read(f.graph),
			read_connections = function(told) return carried.call_remote_method(side, at, "read_connections", "reads", nil, M.Looked(side), told) end,
			follow = function(follower) return carried.subscribe_to_remote_events(side, at, "follow", M.Changed(side), follower) end,
			remember = function(given, told) return carried.call_remote_method(side, at, "remember", "can repeat", sound_graph_codec.Pair(side).write(given, ""), M.Remembering(side), told) end,
			add_connection = function(given, told) return carried.call_remote_method(side, at, "add_connection", "can repeat", M.SavedConnection(side).write(given, ""), carried.no_value, told) end,
			forget = function(given, told) return carried.call_remote_method(side, at, "forget", "can repeat", M.SavedConnection(side).write(given, ""), carried.no_value, told) end,
		} --: is(own, connection_keeper.ConnectionStore)
		ConnectionStore_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
