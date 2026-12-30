-- From lua/audio_io/sound_graph.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local sound_graph = require("audio_io.sound_graph")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "9fc2fd7f"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Levels_of = weak.create() --: is(Levels_of, weak.WeakTable(carried.RegisteredObject, sound_graph.Levels))
local Levels_at = weak.create() --: is(Levels_at, weak.WeakTable(sound_graph.Levels, String))
local SoundGraph_of = weak.create() --: is(SoundGraph_of, weak.WeakTable(carried.RegisteredObject, sound_graph.SoundGraph))
local SoundGraph_at = weak.create() --: is(SoundGraph_at, weak.WeakTable(sound_graph.SoundGraph, String))

function M.Kind(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Kind))
	local function write(value)
		--: is(value, sound_graph.Kind)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Kind)
		local text = values.expect_text(value)
		if text == "program" then return "program" end
		if text == "device" then return "device" end
		if text == "monitor" then return "monitor" end
		if text == "made here" then return "made here" end
		return values.reject("Kind")
	end
	local function key(_)
		--: is(_, sound_graph.Kind)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MadeBy(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.MadeBy))
	local function write(value)
		--: is(value, sound_graph.MadeBy)
		--: returns(String)
		return json.serialize_surrogateescape_text(value)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.MadeBy)
		local text = values.expect_text(value)
		if text == "system" then return "system" end
		if text == "person" then return "person" end
		return values.reject("MadeBy")
	end
	local function key(_)
		--: is(_, sound_graph.MadeBy)
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Thing(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Thing))
	local function write(value, way)
		--: is(value, sound_graph.Thing)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("is_source", carried.boolean.write(value.is_source, way .. "/is_source")), carried.serialize_field("endpoint_type", M.Kind(side).write(value.endpoint_type, way .. "/endpoint_type")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("stream_description", carried.optional(carried.text).write(value.stream_description, way .. "/stream_description")), carried.serialize_field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.serialize_field("process_number", carried.optional(carried.number).write(value.process_number, way .. "/process_number")), carried.serialize_field("application_id", carried.optional(carried.text).write(value.application_id, way .. "/application_id")), carried.serialize_field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.serialize_field("other_side", carried.optional(carried.text).write(value.other_side, way .. "/other_side")), carried.serialize_field("is_active", carried.boolean.write(value.is_active, way .. "/is_active")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Thing)
		local f = values.expect_fields(value)
		return { key = carried.text.read(f.key), is_source = carried.boolean.read(f.is_source), endpoint_type = M.Kind(side).read(f.endpoint_type), name = carried.text.read(f.name), stream_description = carried.optional(carried.text).read(f.stream_description), icon_name = carried.optional(carried.text).read(f.icon_name), process_number = carried.optional(carried.number).read(f.process_number), application_id = carried.optional(carried.text).read(f.application_id), program_file = carried.optional(carried.text).read(f.program_file), other_side = carried.optional(carried.text).read(f.other_side), is_active = carried.boolean.read(f.is_active) }
	end
	local function key(value)
		--: is(value, sound_graph.Thing)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Line(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Line))
	local function write(value, way)
		--: is(value, sound_graph.Line)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("source_key", carried.text.write(value.source_key, way .. "/source_key")), carried.serialize_field("destination_key", carried.text.write(value.destination_key, way .. "/destination_key")), carried.serialize_field("is_active", carried.boolean.write(value.is_active, way .. "/is_active")), carried.serialize_field("created_by", M.MadeBy(side).write(value.created_by, way .. "/created_by")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Line)
		local f = values.expect_fields(value)
		return { source_key = carried.text.read(f.source_key), destination_key = carried.text.read(f.destination_key), is_active = carried.boolean.read(f.is_active), created_by = M.MadeBy(side).read(f.created_by) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Graph(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Graph))
	local function write(value, way)
		--: is(value, sound_graph.Graph)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("endpoints", carried.list(M.Thing(side), side).write(value.endpoints, way .. "/endpoints")), carried.serialize_field("lines", carried.list(M.Line(side), side).write(value.lines, way .. "/lines")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Graph)
		local f = values.expect_fields(value)
		return { endpoints = carried.list(M.Thing(side), side).read(f.endpoints), lines = carried.list(M.Line(side), side).read(f.lines) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Level(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Level))
	local function write(value, way)
		--: is(value, sound_graph.Level)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("peak", carried.number.write(value.peak, way .. "/peak")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Level)
		local f = values.expect_fields(value)
		return { key = carried.text.read(f.key), peak = carried.number.read(f.peak) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Heard(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Heard))
	local function write(value, way)
		--: is(value, sound_graph.Heard)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("levels", carried.list(M.Level(side), side).write(value.levels, way .. "/levels")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Heard)
		local f = values.expect_fields(value)
		return { levels = carried.list(M.Level(side), side).read(f.levels) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SomethingChanged(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.SomethingChanged))
	local function write(_, _)
		--: is(_, sound_graph.SomethingChanged); is(_, String)
		--: returns(String)
		return "{" .. carried.join_fields({  }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.SomethingChanged)
		values.expect_fields(value)
		return {  }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Pair(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Pair))
	local function write(value, way)
		--: is(value, sound_graph.Pair)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("source_key", carried.text.write(value.source_key, way .. "/source_key")), carried.serialize_field("destination_key", carried.text.write(value.destination_key, way .. "/destination_key")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Pair)
		local f = values.expect_fields(value)
		return { source_key = carried.text.read(f.source_key), destination_key = carried.text.read(f.destination_key) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Keys(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Keys))
	local function write(value, way)
		--: is(value, sound_graph.Keys)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("keys", carried.list(carried.text, side).write(value.keys, way .. "/keys")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Keys)
		local f = values.expect_fields(value)
		return { keys = carried.list(carried.text, side).read(f.keys) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Levels(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.Levels))
	local function write(value, way)
		--: is(value, sound_graph.Levels)
		--: is(way, String)
		--: returns(String)
		local at = Levels_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_follow = value.follow
		calls["follow"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow, M.Heard(side), own_way, hear) end }
		local entry = side.register_object(way, "audio_io.sound_graph.Levels", carried.join_fields({  }), calls)
		Levels_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.Levels)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Levels_of.get(entry) or values.reject("Levels")
		end
		local own = {
			follow = function(follower) return carried.subscribe_to_remote_events(side, at, "follow", M.Heard(side), follower) end,
		} --: is(own, sound_graph.Levels)
		Levels_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SoundGraph(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(sound_graph.SoundGraph))
	local function write(value, way)
		--: is(value, sound_graph.SoundGraph)
		--: is(way, String)
		--: returns(String)
		local at = SoundGraph_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_graph = value.read_graph
		calls["read_graph"] = { side_effects = "reads", call = function(_, own_way, hear)
			return carried.serve_call(own_read_graph, M.Graph(side), own_way, hear)
		end }
		local own_follow = value.follow
		calls["follow"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow, M.SomethingChanged(side), own_way, hear) end }
		local own_connect = value.connect
		calls["connect"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Pair(side).read(given)
			return carried.serve_call(function(told) return own_connect(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_disconnect = value.disconnect
		calls["disconnect"] = { side_effects = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Pair(side).read(given)
			return carried.serve_call(function(told) return own_disconnect(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_levels = value.levels
		if own_levels then
			calls["levels"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
				local own_given = M.Keys(side).read(given)
				return carried.serve_call(function(told) return own_levels(own_given, told) end, M.Levels(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "audio_io.sound_graph.SoundGraph", carried.join_fields({  }), calls)
		SoundGraph_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(sound_graph.SoundGraph)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and SoundGraph_of.get(entry) or values.reject("SoundGraph")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			read_graph = function(told) return carried.call_remote_method(side, at, "read_graph", "reads", nil, M.Graph(side), told) end,
			follow = function(follower) return carried.subscribe_to_remote_events(side, at, "follow", M.SomethingChanged(side), follower) end,
			connect = function(given, told) return carried.call_remote_method(side, at, "connect", "can repeat", M.Pair(side).write(given, ""), carried.no_value, told) end,
			disconnect = function(given, told) return carried.call_remote_method(side, at, "disconnect", "can repeat", M.Pair(side).write(given, ""), carried.no_value, told) end,
			levels = can["levels"] and function(given, told) return carried.call_remote_method(side, at, "levels", "reads", M.Keys(side).write(given, ""), M.Levels(side), told) end or nil,
		} --: is(own, sound_graph.SoundGraph)
		SoundGraph_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
