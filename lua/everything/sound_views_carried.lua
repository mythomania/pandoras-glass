-- From lua/everything/sound_views.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local sound_views = require("everything.sound_views")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "62d827f6"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Levels_of = weak.create() --: is(Levels_of, weak.Weak(carried.Entry, sound_views.Levels))
local Levels_at = weak.create() --: is(Levels_at, weak.Weak(sound_views.Levels, String))
local SoundViews_of = weak.create() --: is(SoundViews_of, weak.Weak(carried.Entry, sound_views.SoundViews))
local SoundViews_at = weak.create() --: is(SoundViews_at, weak.Weak(sound_views.SoundViews, String))

function M.Thing(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Thing)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("gives", carried.boolean.write(value.gives, way .. "/gives")), carried.field("kind", carried.text.write(value.kind, way .. "/kind")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("about", carried.optional(carried.text).write(value.about, way .. "/about")), carried.field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.field("process_number", carried.optional(carried.number).write(value.process_number, way .. "/process_number")), carried.field("application_id", carried.optional(carried.text).write(value.application_id, way .. "/application_id")), carried.field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.field("other_side", carried.optional(carried.text).write(value.other_side, way .. "/other_side")), carried.field("is_busy", carried.boolean.write(value.is_busy, way .. "/is_busy")) }) .. "}"
	end
	--: is_function(write, { sound_views.Thing, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { key = carried.text.read(f.key), gives = carried.boolean.read(f.gives), kind = carried.text.read(f.kind), name = carried.text.read(f.name), about = carried.optional(carried.text).read(f.about), icon_name = carried.optional(carried.text).read(f.icon_name), process_number = carried.optional(carried.number).read(f.process_number), application_id = carried.optional(carried.text).read(f.application_id), program_file = carried.optional(carried.text).read(f.program_file), other_side = carried.optional(carried.text).read(f.other_side), is_busy = carried.boolean.read(f.is_busy) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Thing })
	local function key(value)
		--: is(value, sound_views.Thing)
		return value.key
	end
	--: is_function(key, { sound_views.Thing }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Thing, { carried.Side }, { carried.Carried(sound_views.Thing) })

function M.Line(_)
	local function write(value, way)
		--: is(value, sound_views.Line)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", carried.text.write(value.from, way .. "/from")), carried.field("to", carried.text.write(value.to, way .. "/to")), carried.field("is_busy", carried.boolean.write(value.is_busy, way .. "/is_busy")), carried.field("made_by", carried.text.write(value.made_by, way .. "/made_by")) }) .. "}"
	end
	--: is_function(write, { sound_views.Line, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = carried.text.read(f.from), to = carried.text.read(f.to), is_busy = carried.boolean.read(f.is_busy), made_by = carried.text.read(f.made_by) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Line })
	local function key() return nil end
	--: is_function(key, { sound_views.Line }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Line, { carried.Side }, { carried.Carried(sound_views.Line) })

function M.Identity(_)
	local function write(value, way)
		--: is(value, sound_views.Identity)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("gives", carried.boolean.write(value.gives, way .. "/gives")), carried.field("kind", carried.text.write(value.kind, way .. "/kind")), carried.field("application", carried.text.write(value.application, way .. "/application")), carried.field("about", carried.optional(carried.text).write(value.about, way .. "/about")), carried.field("program_file", carried.optional(carried.text).write(value.program_file, way .. "/program_file")), carried.field("icon_name", carried.optional(carried.text).write(value.icon_name, way .. "/icon_name")), carried.field("said", carried.optional(carried.text).write(value.said, way .. "/said")) }) .. "}"
	end
	--: is_function(write, { sound_views.Identity, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { gives = carried.boolean.read(f.gives), kind = carried.text.read(f.kind), application = carried.text.read(f.application), about = carried.optional(carried.text).read(f.about), program_file = carried.optional(carried.text).read(f.program_file), icon_name = carried.optional(carried.text).read(f.icon_name), said = carried.optional(carried.text).read(f.said) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Identity })
	local function key() return nil end
	--: is_function(key, { sound_views.Identity }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Identity, { carried.Side }, { carried.Carried(sound_views.Identity) })

function M.Remembered(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Remembered)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", M.Identity(side).write(value.from, way .. "/from")), carried.field("to", M.Identity(side).write(value.to, way .. "/to")), carried.field("from_keys", carried.list(carried.text, side).write(value.from_keys, way .. "/from_keys")), carried.field("to_keys", carried.list(carried.text, side).write(value.to_keys, way .. "/to_keys")) }) .. "}"
	end
	--: is_function(write, { sound_views.Remembered, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = M.Identity(side).read(f.from), to = M.Identity(side).read(f.to), from_keys = carried.list(carried.text, side).read(f.from_keys), to_keys = carried.list(carried.text, side).read(f.to_keys) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Remembered })
	local function key() return nil end
	--: is_function(key, { sound_views.Remembered }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Remembered, { carried.Side }, { carried.Carried(sound_views.Remembered) })

function M.Kept(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Kept)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", M.Identity(side).write(value.from, way .. "/from")), carried.field("to", M.Identity(side).write(value.to, way .. "/to")) }) .. "}"
	end
	--: is_function(write, { sound_views.Kept, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = M.Identity(side).read(f.from), to = M.Identity(side).read(f.to) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Kept })
	local function key() return nil end
	--: is_function(key, { sound_views.Kept }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Kept, { carried.Side }, { carried.Carried(sound_views.Kept) })

function M.Remembering(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Remembering)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("kept", M.Kept(side).write(value.kept, way .. "/kept")), carried.field("is_new", carried.boolean.write(value.is_new, way .. "/is_new")) }) .. "}"
	end
	--: is_function(write, { sound_views.Remembering, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { kept = M.Kept(side).read(f.kept), is_new = carried.boolean.read(f.is_new) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Remembering })
	local function key() return nil end
	--: is_function(key, { sound_views.Remembering }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Remembering, { carried.Side }, { carried.Carried(sound_views.Remembering) })

function M.Graph(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Graph)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("things", carried.list(M.Thing(side), side).write(value.things, way .. "/things")), carried.field("lines", carried.list(M.Line(side), side).write(value.lines, way .. "/lines")), carried.field("remembered", carried.list(M.Remembered(side), side).write(value.remembered, way .. "/remembered")) }) .. "}"
	end
	--: is_function(write, { sound_views.Graph, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { things = carried.list(M.Thing(side), side).read(f.things), lines = carried.list(M.Line(side), side).read(f.lines), remembered = carried.list(M.Remembered(side), side).read(f.remembered) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Graph })
	local function key() return nil end
	--: is_function(key, { sound_views.Graph }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Graph, { carried.Side }, { carried.Carried(sound_views.Graph) })

function M.Level(_)
	local function write(value, way)
		--: is(value, sound_views.Level)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("peak", carried.number.write(value.peak, way .. "/peak")) }) .. "}"
	end
	--: is_function(write, { sound_views.Level, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { key = carried.text.read(f.key), peak = carried.number.read(f.peak) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Level })
	local function key() return nil end
	--: is_function(key, { sound_views.Level }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Level, { carried.Side }, { carried.Carried(sound_views.Level) })

function M.Heard(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Heard)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("levels", carried.list(M.Level(side), side).write(value.levels, way .. "/levels")) }) .. "}"
	end
	--: is_function(write, { sound_views.Heard, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { levels = carried.list(M.Level(side), side).read(f.levels) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Heard })
	local function key() return nil end
	--: is_function(key, { sound_views.Heard }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Heard, { carried.Side }, { carried.Carried(sound_views.Heard) })

function M.SomethingChanged(_)
	local function write(_, _)
		return "{" .. carried.join({  }) .. "}"
	end
	--: is_function(write, { sound_views.SomethingChanged, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		values.fields(value)
		return {  }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.SomethingChanged })
	local function key() return nil end
	--: is_function(key, { sound_views.SomethingChanged }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SomethingChanged, { carried.Side }, { carried.Carried(sound_views.SomethingChanged) })

function M.Pair(_)
	local function write(value, way)
		--: is(value, sound_views.Pair)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("from", carried.text.write(value.from, way .. "/from")), carried.field("to", carried.text.write(value.to, way .. "/to")) }) .. "}"
	end
	--: is_function(write, { sound_views.Pair, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { from = carried.text.read(f.from), to = carried.text.read(f.to) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Pair })
	local function key() return nil end
	--: is_function(key, { sound_views.Pair }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Pair, { carried.Side }, { carried.Carried(sound_views.Pair) })

function M.Keys(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Keys)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("keys", carried.list(carried.text, side).write(value.keys, way .. "/keys")) }) .. "}"
	end
	--: is_function(write, { sound_views.Keys, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { keys = carried.list(carried.text, side).read(f.keys) }
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Keys })
	local function key() return nil end
	--: is_function(key, { sound_views.Keys }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Keys, { carried.Side }, { carried.Carried(sound_views.Keys) })

function M.Levels(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.Levels)
		--: is(way, String)
		local at = Levels_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_follow = value.follow
		calls["follow"] = { does = "reads", call = carried.only_followed, follow = function(own_way, hear) return carried.give_followed(own_follow, M.Heard(side), own_way, hear) end }
		local entry = side.add(way, "everything.sound_views.Levels", carried.join({  }), calls)
		Levels_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { sound_views.Levels, String }, { String })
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
		} --: is(own, sound_views.Levels)
		Levels_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.Levels })
	local function key() return nil end
	--: is_function(key, { sound_views.Levels }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Levels, { carried.Side }, { carried.Carried(sound_views.Levels) })

function M.SoundViews(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, sound_views.SoundViews)
		--: is(way, String)
		local at = SoundViews_at.get(value)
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
		local own_remember = value.remember
		calls["remember"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Pair(side).read(given)
			return carried.give(function(told) return own_remember(own_given, told) end, M.Remembering(side), own_way, hear)
		end }
		local own_remember_kept = value.remember_kept
		calls["remember_kept"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Kept(side).read(given)
			return carried.give(function(told) return own_remember_kept(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_forget = value.forget
		calls["forget"] = { does = "can repeat", call = function(given, own_way, hear)
			local own_given = M.Kept(side).read(given)
			return carried.give(function(told) return own_forget(own_given, told) end, carried.nothing, own_way, hear)
		end }
		local own_levels = value.levels
		if own_levels then
			calls["levels"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
				local own_given = M.Keys(side).read(given)
				return carried.give(function(told) return own_levels(own_given, told) end, M.Levels(side), own_way, hear)
			end }
		end
		local entry = side.add(way, "everything.sound_views.SoundViews", carried.join({  }), calls)
		SoundViews_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { sound_views.SoundViews, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and SoundViews_of.get(entry) or values.wrong("SoundViews")
		end
		local can = carried.names(f.can)
		local own = {
			look = function(told) return carried.ask(side, at, "look", "reads", nil, M.Graph(side), told) end,
			follow = function(follower) return carried.follow(side, at, "follow", M.SomethingChanged(side), follower) end,
			connect = function(given, told) return carried.ask(side, at, "connect", "can repeat", M.Pair(side).write(given, ""), carried.nothing, told) end,
			disconnect = function(given, told) return carried.ask(side, at, "disconnect", "can repeat", M.Pair(side).write(given, ""), carried.nothing, told) end,
			remember = function(given, told) return carried.ask(side, at, "remember", "can repeat", M.Pair(side).write(given, ""), M.Remembering(side), told) end,
			remember_kept = function(given, told) return carried.ask(side, at, "remember_kept", "can repeat", M.Kept(side).write(given, ""), carried.nothing, told) end,
			forget = function(given, told) return carried.ask(side, at, "forget", "can repeat", M.Kept(side).write(given, ""), carried.nothing, told) end,
			levels = can["levels"] and function(given, told) return carried.ask(side, at, "levels", "reads", M.Keys(side).write(given, ""), M.Levels(side), told) end or nil,
		} --: is(own, sound_views.SoundViews)
		SoundViews_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { sound_views.SoundViews })
	local function key() return nil end
	--: is_function(key, { sound_views.SoundViews }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.SoundViews, { carried.Side }, { carried.Carried(sound_views.SoundViews) })

return M
