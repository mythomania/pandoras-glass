-- From lua/sound/waveforms.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local waveforms = require("sound.waveforms")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")
local file_carried = require("files.file_carried")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "60f457a9"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Waveforms_of = weak.create() --: is(Waveforms_of, weak.Weak(carried.Entry, waveforms.Waveforms))
local Waveforms_at = weak.create() --: is(Waveforms_at, weak.Weak(waveforms.Waveforms, String))

function M.Waveform(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, waveforms.Waveform)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("levels", carried.list(carried.number, side).write(value.levels, way .. "/levels")), carried.field("seconds", carried.number.write(value.seconds, way .. "/seconds")) }) .. "}"
	end
	--: is_function(write, { waveforms.Waveform, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { levels = carried.list(carried.number, side).read(f.levels), seconds = carried.number.read(f.seconds) }
	end
	--: is_function(read, { Optional(json.Json) }, { waveforms.Waveform })
	local function key() return nil end
	--: is_function(key, { waveforms.Waveform }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Waveform, { carried.Side }, { carried.Carried(waveforms.Waveform) })

function M.Waveforms(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, waveforms.Waveforms)
		--: is(way, String)
		local at = Waveforms_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", lasts = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, M.Waveform(side), own_way, hear)
		end }
		local entry = side.add(way, "sound.waveforms.Waveforms", carried.join({  }), calls)
		Waveforms_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { waveforms.Waveforms, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Waveforms_of.get(entry) or values.wrong("Waveforms")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", file_carried.File(side).write(given, ""), M.Waveform(side), told) end,
		} --: is(own, waveforms.Waveforms)
		Waveforms_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { waveforms.Waveforms })
	local function key() return nil end
	--: is_function(key, { waveforms.Waveforms }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Waveforms, { carried.Side }, { carried.Carried(waveforms.Waveforms) })

return M
