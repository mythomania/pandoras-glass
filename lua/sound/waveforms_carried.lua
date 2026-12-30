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
local Waveforms_of = weak.create() --: is(Waveforms_of, weak.WeakTable(carried.Entry, waveforms.Waveforms))
local Waveforms_at = weak.create() --: is(Waveforms_at, weak.WeakTable(waveforms.Waveforms, String))

function M.Waveform(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(waveforms.Waveform))
	local function write(value, way)
		--: is(value, waveforms.Waveform)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("levels", carried.list(carried.number, side).write(value.levels, way .. "/levels")), carried.field("seconds", carried.number.write(value.seconds, way .. "/seconds")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(waveforms.Waveform)
		local f = values.fields(value)
		return { levels = carried.list(carried.number, side).read(f.levels), seconds = carried.number.read(f.seconds) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Waveforms(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(waveforms.Waveforms))
	local function write(value, way)
		--: is(value, waveforms.Waveforms)
		--: is(way, String)
		--: returns(String)
		local at = Waveforms_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_carried.File(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, M.Waveform(side), own_way, hear)
		end }
		local entry = side.register_object(way, "sound.waveforms.Waveforms", carried.join({  }), calls)
		Waveforms_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(waveforms.Waveforms)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Waveforms_of.get(entry) or values.wrong("Waveforms")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", file_carried.File(side).write(given, ""), M.Waveform(side), told) end,
		} --: is(own, waveforms.Waveforms)
		Waveforms_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
