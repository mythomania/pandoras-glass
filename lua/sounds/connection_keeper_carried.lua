-- From lua/sounds/connection_keeper.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local connection_keeper = require("sounds.connection_keeper")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local sound_graph_carried = require("sounds.sound_graph_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "abbbbc54"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Keeper_of = weak.create() --: is(Keeper_of, weak.Weak(carried.Entry, connection_keeper.Keeper))
local Keeper_at = weak.create() --: is(Keeper_at, weak.Weak(connection_keeper.Keeper, String))

function M.Identity(_)
	local function write(value, way)
		--: is(value, connection_keeper.Identity)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("gives", carried.boolean.write(value.gives, way .. "/gives")), carried.field("kind", carried.text.write(value.kind, way .. "/kind")), carried.field("application", carried.text.write(value.application, way .. "/application")), carried.field("about", carried.optional(carried.text).write(value.about, way .. "/about")), carried.field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.field("said", carried.optional(carried.text).write(value.said, way .. "/said")) }) .. "}"
	end
	--: is_function(write, { connection_keeper.Identity, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { gives = carried.boolean.read(f.gives), kind = carried.text.read(f.kind), application = carried.text.read(f.application), about = carried.optional(carried.text).read(f.about), program_file = carried.optional(carried.text).read(f.program_file), icon_name = carried.optional(carried.text).read(f.icon_name), said = carried.optional(carried.text).read(f.said) }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Identity })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Identity }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Identity, { carried.Side }, { carried.Carried(connection_keeper.Identity) })

function M.Remembered(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, connection_keeper.Remembered)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", M.Identity(side).write(value.from, way .. "/from")), carried.field("to", M.Identity(side).write(value.to, way .. "/to")) }) .. "}"
	end
	--: is_function(write, { connection_keeper.Remembered, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = M.Identity(side).read(f.from), to = M.Identity(side).read(f.to) }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Remembered })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Remembered }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Remembered, { carried.Side }, { carried.Carried(connection_keeper.Remembered) })

function M.Fitting(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, connection_keeper.Fitting)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", M.Identity(side).write(value.from, way .. "/from")), carried.field("to", M.Identity(side).write(value.to, way .. "/to")), carried.field("from_keys", carried.list(carried.text, side).write(value.from_keys, way .. "/from_keys")), carried.field("to_keys", carried.list(carried.text, side).write(value.to_keys, way .. "/to_keys")) }) .. "}"
	end
	--: is_function(write, { connection_keeper.Fitting, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = M.Identity(side).read(f.from), to = M.Identity(side).read(f.to), from_keys = carried.list(carried.text, side).read(f.from_keys), to_keys = carried.list(carried.text, side).read(f.to_keys) }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Fitting })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Fitting }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Fitting, { carried.Side }, { carried.Carried(connection_keeper.Fitting) })

function M.Looked(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, connection_keeper.Looked)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("remembered", carried.list(M.Fitting(side), side).write(value.remembered, way .. "/remembered")) }) .. "}"
	end
	--: is_function(write, { connection_keeper.Looked, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { remembered = carried.list(M.Fitting(side), side).read(f.remembered) }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Looked })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Looked }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Looked, { carried.Side }, { carried.Carried(connection_keeper.Looked) })

function M.Remembering(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, connection_keeper.Remembering)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("kept", M.Remembered(side).write(value.kept, way .. "/kept")), carried.field("is_new", carried.boolean.write(value.is_new, way .. "/is_new")) }) .. "}"
	end
	--: is_function(write, { connection_keeper.Remembering, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { kept = M.Remembered(side).read(f.kept), is_new = carried.boolean.read(f.is_new) }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Remembering })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Remembering }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Remembering, { carried.Side }, { carried.Carried(connection_keeper.Remembering) })

function M.Changed(_)
	local function write(_, _)
		return "{" .. carried.join({  }) .. "}"
	end
	--: is_function(write, { connection_keeper.Changed, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		values.fields(value)
		return {  }
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Changed })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Changed }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Changed, { carried.Side }, { carried.Carried(connection_keeper.Changed) })

function M.Keeper(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, connection_keeper.Keeper)
		--: is(way, String)
		local at = Keeper_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_look = value.look
		calls["look"] = { does = "reads", call = function(_, own_way, hear)
			return carried.give(own_look, M.Looked(side), own_way, hear)
		end }
		local own_follow = value.follow
		calls["follow"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow, M.Changed(side), own_way, hear) end }
		local own_remember = value.remember
		calls["remember"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = sound_graph_carried.Pair(side).read(given)
			return carried.give(function(told) return own_remember(own_given, told) end, M.Remembering(side), own_way, hear)
		end }
		local own_add = value.add
		calls["add"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Remembered(side).read(given)
			return carried.give(function(told) return own_add(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_forget = value.forget
		calls["forget"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Remembered(side).read(given)
			return carried.give(function(told) return own_forget(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local entry = side.add(way, "sounds.connection_keeper.Keeper", carried.join({ carried.field("graph", sound_graph_carried.SoundGraph(side).write(value.graph, way .. "/graph")) }), calls)
		Keeper_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { connection_keeper.Keeper, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Keeper_of.get(entry) or values.wrong("Keeper")
		end
		local own = {
			graph = sound_graph_carried.SoundGraph(side).read(f.graph),
			look = function(told) return carried.ask(side, at, "look", "reads", nil, M.Looked(side), told) end,
			follow = function(follower) return carried.follow(side, at, "follow", M.Changed(side), follower) end,
			remember = function(given, told) return carried.ask(side, at, "remember", "can repeat", sound_graph_carried.Pair(side).write(given, ""), M.Remembering(side), told) end,
			add = function(given, told) return carried.ask(side, at, "add", "can repeat", M.Remembered(side).write(given, ""), carried.nothing, told) end,
			forget = function(given, told) return carried.ask(side, at, "forget", "can repeat", M.Remembered(side).write(given, ""), carried.nothing, told) end,
		} --: is(own, connection_keeper.Keeper)
		Keeper_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { connection_keeper.Keeper })
	local function key() return nil end
	--: is_function(key, { connection_keeper.Keeper }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Keeper, { carried.Side }, { carried.Carried(connection_keeper.Keeper) })

return M
