-- From lua/audio_analysis/spectrograms.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local spectrograms = require("audio_analysis.spectrograms")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "840ba0a9"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Spectrograms_of = weak.create() --: is(Spectrograms_of, weak.WeakTable(carried.Entry, spectrograms.Spectrograms))
local Spectrograms_at = weak.create() --: is(Spectrograms_at, weak.WeakTable(spectrograms.Spectrograms, String))

function M.SpectrogramInfo(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(spectrograms.SpectrogramInfo))
	local function write(value, way)
		--: is(value, spectrograms.SpectrogramInfo)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("width", carried.number.write(value.width, way .. "/width")), carried.field("height", carried.number.write(value.height, way .. "/height")), carried.field("seconds", carried.number.write(value.seconds, way .. "/seconds")), carried.field("rate", carried.number.write(value.rate, way .. "/rate")), carried.field("scale", carried.text.write(value.scale, way .. "/scale")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrograms.SpectrogramInfo)
		local f = values.fields(value)
		return { width = carried.number.read(f.width), height = carried.number.read(f.height), seconds = carried.number.read(f.seconds), rate = carried.number.read(f.rate), scale = carried.text.read(f.scale) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Spectrograms(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(spectrograms.Spectrograms))
	local function write(value, way)
		--: is(value, spectrograms.Spectrograms)
		--: is(way, String)
		--: returns(String)
		local at = Spectrograms_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read_info = value.read_info
		calls["read_info"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.give(function(told) return own_read_info(own_given, told) end, M.SpectrogramInfo(side), own_way, hear)
		end }
		local own_read = value.read
		calls["read"] = { side_effects = "reads", is_immutable = true, call = function(given, own_way, hear)
			local own_given = file_codec.File(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, carried.content, own_way, hear)
		end }
		local entry = side.register_object(way, "audio_analysis.spectrograms.Spectrograms", carried.join({  }), calls)
		Spectrograms_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(spectrograms.Spectrograms)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Spectrograms_of.get(entry) or values.wrong("Spectrograms")
		end
		local own = {
			read_info = function(given, told) return carried.ask(side, at, "read_info", "reads", file_codec.File(side).write(given, ""), M.SpectrogramInfo(side), told) end,
			read = function(given, told) return carried.ask(side, at, "read", "reads", file_codec.File(side).write(given, ""), carried.content, told) end,
		} --: is(own, spectrograms.Spectrograms)
		Spectrograms_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
