-- From lua/sound/spectrograms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local spectrograms = require("sound.spectrograms")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "a220a79a"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Spectrograms_of = weak.create() --: is(Spectrograms_of, weak.Weak(carried.Entry, spectrograms.Spectrograms))
local Spectrograms_at = weak.create() --: is(Spectrograms_at, weak.Weak(spectrograms.Spectrograms, String))

function M.Look(_)
	local function write(value, way)
		--: is(value, spectrograms.Look)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("seconds", carried.number.write(value.seconds, way .. "/seconds")), carried.field("rate", carried.number.write(value.rate, way .. "/rate")), carried.field("scale", carried.text.write(value.scale, way .. "/scale")) }) .. "}"
	end
	--: is_function(write, { spectrograms.Look, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { width = carried.number.read(f.width), height = carried.number.read(f.height), seconds = carried.number.read(f.seconds), rate = carried.number.read(f.rate), scale = carried.text.read(f.scale) }
	end
	--: is_function(read, { Optional(json.Json) }, { spectrograms.Look })
	local function key() return nil end
	--: is_function(key, { spectrograms.Look }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Look, { carried.Side }, { carried.Carried(spectrograms.Look) })

function M.Spectrograms(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, spectrograms.Spectrograms)
		--: is(way, String)
		local at = Spectrograms_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_look = value.look
		calls["look"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_look(own_given, told) end, M.Look(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.add(way, "sound.spectrograms.Spectrograms", carried.join({  }), calls)
		Spectrograms_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { spectrograms.Spectrograms, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Spectrograms_of.get(entry) or values.wrong("Spectrograms")
		end
		local own = {
			look = function(given, told) return carried.ask(side, at, "look", "reads", file_carried.File(side).write(given, ""), M.Look(side), told) end,
			read = function(given, told) return carried.ask(side, at, "read", "reads", file_carried.File(side).write(given, ""), carried.content, told) end,
		} --: is(own, spectrograms.Spectrograms)
		Spectrograms_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { spectrograms.Spectrograms })
	local function key() return nil end
	--: is_function(key, { spectrograms.Spectrograms }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Spectrograms, { carried.Side }, { carried.Carried(spectrograms.Spectrograms) })

return M
