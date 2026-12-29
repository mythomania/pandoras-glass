-- From lua/sounds/sound_graph.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local sound_graph = require("sounds.sound_graph")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "a5a86ec9"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Levels_of = weak.create() --: is(Levels_of, weak.Weak(carried.Entry, sound_graph.Levels))
local Levels_at = weak.create() --: is(Levels_at, weak.Weak(sound_graph.Levels, String))
local SoundGraph_of = weak.create() --: is(SoundGraph_of, weak.Weak(carried.Entry, sound_graph.SoundGraph))
local SoundGraph_at = weak.create() --: is(SoundGraph_at, weak.Weak(sound_graph.SoundGraph, String))

function M.Kind(_)
	local function write(value)
		--: is(value, sound_graph.Kind)
		return json.any_text(value)
	end
	--: is_function(write, { sound_graph.Kind, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "program" then return "program" end
		if text == "device" then return "device" end
		if text == "monitor" then return "monitor" end
		if text == "made here" then return "made here" end
		return values.wrong("Kind")
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Kind })
	local function key(_)
		return nil
	end
	--: is_function(key, { sound_graph.Kind }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Kind, { carried.Side }, { carried.Carried(sound_graph.Kind) })

function M.MadeBy(_)
	local function write(value)
		--: is(value, sound_graph.MadeBy)
		return json.any_text(value)
	end
	--: is_function(write, { sound_graph.MadeBy, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local text = values.text(value)
		if text == "system" then return "system" end
		if text == "person" then return "person" end
		return values.wrong("MadeBy")
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.MadeBy })
	local function key(_)
		return nil
	end
	--: is_function(key, { sound_graph.MadeBy }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.MadeBy, { carried.Side }, { carried.Carried(sound_graph.MadeBy) })

function M.Thing(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Thing)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("gives", carried.boolean.write(value.gives, way .. "/gives")), carried.field("kind", M.Kind(side).write(value.kind, way .. "/kind")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("about", carried.optional(carried.text).write(value.about, way .. "/about")), carried.field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.field("process_number", carried.optional(carried.number).write(value.process_number, way .. "/process_number")), carried.field("application_id", carried.optional(carried.text).write(value.application_id, way .. "/application_id")), carried.field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.field("other_side", carried.optional(carried.text).write(value.other_side, way .. "/other_side")), carried.field("is_busy", carried.boolean.write(value.is_busy, way .. "/is_busy")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Thing, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { key = carried.text.read(f.key), gives = carried.boolean.read(f.gives), kind = M.Kind(side).read(f.kind), name = carried.text.read(f.name), about = carried.optional(carried.text).read(f.about), icon_name = carried.optional(carried.text).read(f.icon_name), process_number = carried.optional(carried.number).read(f.process_number), application_id = carried.optional(carried.text).read(f.application_id), program_file = carried.optional(carried.text).read(f.program_file), other_side = carried.optional(carried.text).read(f.other_side), is_busy = carried.boolean.read(f.is_busy) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Thing })
	local function key(value)
		--: is(value, sound_graph.Thing)
		return value.key
	end
	--: is_function(key, { sound_graph.Thing }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Thing, { carried.Side }, { carried.Carried(sound_graph.Thing) })

function M.Line(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Line)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", carried.text.write(value.from, way .. "/from")), carried.field("to", carried.text.write(value.to, way .. "/to")), carried.field("is_busy", carried.boolean.write(value.is_busy, way .. "/is_busy")), carried.field("made_by", M.MadeBy(side).write(value.made_by, way .. "/made_by")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Line, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = carried.text.read(f.from), to = carried.text.read(f.to), is_busy = carried.boolean.read(f.is_busy), made_by = M.MadeBy(side).read(f.made_by) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Line })
	local function key() return nil end
	--: is_function(key, { sound_graph.Line }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Line, { carried.Side }, { carried.Carried(sound_graph.Line) })

function M.Graph(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Graph)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("things", carried.list(M.Thing(side), side).write(value.things, way .. "/things")), carried.field("lines", carried.list(M.Line(side), side).write(value.lines, way .. "/lines")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Graph, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { things = carried.list(M.Thing(side), side).read(f.things), lines = carried.list(M.Line(side), side).read(f.lines) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Graph })
	local function key() return nil end
	--: is_function(key, { sound_graph.Graph }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Graph, { carried.Side }, { carried.Carried(sound_graph.Graph) })

function M.Level(_)
	local function write(value, way)
		--: is(value, sound_graph.Level)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("peak", carried.number.write(value.peak, way .. "/peak")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Level, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { key = carried.text.read(f.key), peak = carried.number.read(f.peak) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Level })
	local function key() return nil end
	--: is_function(key, { sound_graph.Level }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Level, { carried.Side }, { carried.Carried(sound_graph.Level) })

function M.Heard(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Heard)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("levels", carried.list(M.Level(side), side).write(value.levels, way .. "/levels")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Heard, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { levels = carried.list(M.Level(side), side).read(f.levels) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Heard })
	local function key() return nil end
	--: is_function(key, { sound_graph.Heard }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Heard, { carried.Side }, { carried.Carried(sound_graph.Heard) })

function M.SomethingChanged(_)
	local function write(_, _)
		return "{" .. carried.join({  }) .. "}"
	end
	--: is_function(write, { sound_graph.SomethingChanged, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		values.fields(value)
		return {  }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.SomethingChanged })
	local function key() return nil end
	--: is_function(key, { sound_graph.SomethingChanged }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SomethingChanged, { carried.Side }, { carried.Carried(sound_graph.SomethingChanged) })

function M.Pair(_)
	local function write(value, way)
		--: is(value, sound_graph.Pair)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", carried.text.write(value.from, way .. "/from")), carried.field("to", carried.text.write(value.to, way .. "/to")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Pair, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = carried.text.read(f.from), to = carried.text.read(f.to) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Pair })
	local function key() return nil end
	--: is_function(key, { sound_graph.Pair }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Pair, { carried.Side }, { carried.Carried(sound_graph.Pair) })

function M.Keys(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Keys)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("keys", carried.list(carried.text, side).write(value.keys, way .. "/keys")) }) .. "}"
	end
	--: is_function(write, { sound_graph.Keys, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { keys = carried.list(carried.text, side).read(f.keys) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Keys })
	local function key() return nil end
	--: is_function(key, { sound_graph.Keys }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Keys, { carried.Side }, { carried.Carried(sound_graph.Keys) })

function M.Levels(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.Levels)
		--: is(way, String)
		local at = Levels_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_follow = value.follow
		calls["follow"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow, M.Heard(side), own_way, hear) end }
		local entry = side.add(way, "sounds.sound_graph.Levels", carried.join({  }), calls)
		Levels_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { sound_graph.Levels, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Levels_of.get(entry) or values.wrong("Levels")
		end
		local own = {
			follow = function(follower) return carried.follow(side, at, "follow", M.Heard(side), follower) end,
		} --: is(own, sound_graph.Levels)
		Levels_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.Levels })
	local function key() return nil end
	--: is_function(key, { sound_graph.Levels }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Levels, { carried.Side }, { carried.Carried(sound_graph.Levels) })

function M.SoundGraph(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_graph.SoundGraph)
		--: is(way, String)
		local at = SoundGraph_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_look = value.look
		calls["look"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_look, M.Graph(side), own_way, hear)
		end }
		local own_follow = value.follow
		calls["follow"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow, M.SomethingChanged(side), own_way, hear) end }
		local own_connect = value.connect
		calls["connect"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Pair(side).read(given)
			return carried.give(function(told) return own_connect(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_disconnect = value.disconnect
		calls["disconnect"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Pair(side).read(given)
			return carried.give(function(told) return own_disconnect(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_levels = value.levels
		if own_levels then
			calls["levels"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
				local own_given = M.Keys(side).read(given)
				return carried.give(function(told) return own_levels(own_given, told) end, M.Levels(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "sounds.sound_graph.SoundGraph", carried.join({  }), calls)
		SoundGraph_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { sound_graph.SoundGraph, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and SoundGraph_of.get(entry) or values.wrong("SoundGraph")
		end
		local can = carried.names(f.can)
		local own = {
			look = function(told) return carried.ask(side, at, "look", "reads", nil, M.Graph(side), told) end,
			follow = function(follower) return carried.follow(side, at, "follow", M.SomethingChanged(side), follower) end,
			connect = function(given, told) return carried.ask(side, at, "connect", "can repeat", M.Pair(side).write(given, ""), carried.nothing, told) end,
			disconnect = function(given, told) return carried.ask(side, at, "disconnect", "can repeat", M.Pair(side).write(given, ""), carried.nothing, told) end,
			levels = can["levels"] and function(given, told) return carried.ask(side, at, "levels", "reads", M.Keys(side).write(given, ""), M.Levels(side), told) end or nil,
		} --: is(own, sound_graph.SoundGraph)
		SoundGraph_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { sound_graph.SoundGraph })
	local function key() return nil end
	--: is_function(key, { sound_graph.SoundGraph }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SoundGraph, { carried.Side }, { carried.Carried(sound_graph.SoundGraph) })

return M
