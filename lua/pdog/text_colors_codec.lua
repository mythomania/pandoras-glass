-- From lua/pdog/text_colors.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local text_colors = require("pdog.text_colors")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "c7a85b05"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local TextColors_of = weak.create() --: is(TextColors_of, weak.WeakTable(carried.Entry, text_colors.TextColors))
local TextColors_at = weak.create() --: is(TextColors_at, weak.WeakTable(text_colors.TextColors, String))

function M.TextAnalysisRequest(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(text_colors.TextAnalysisRequest))
	local function write(value, way)
		--: is(value, text_colors.TextAnalysisRequest)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("language", carried.text.write(value.language, way .. "/language")), carried.field("host_language", carried.optional(carried.text).write(value.host_language, way .. "/host_language")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.TextAnalysisRequest)
		local f = values.fields(value)
		return { language = carried.text.read(f.language), host_language = carried.optional(carried.text).read(f.host_language), text = carried.content.read(f.text) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Colors(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_colors.Colors))
	local function write(value, way)
		--: is(value, text_colors.Colors)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")), carried.field("token_ranges", carried.list(carried.number, side).write(value.token_ranges, way .. "/token_ranges")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.Colors)
		local f = values.fields(value)
		return { names = carried.list(carried.text, side).read(f.names), token_ranges = carried.list(carried.number, side).read(f.token_ranges) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.TextColors(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(text_colors.TextColors))
	local function write(value, way)
		--: is(value, text_colors.TextColors)
		--: is(way, String)
		--: returns(String)
		local at = TextColors_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_read = value.read
		calls["read"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.TextAnalysisRequest(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, M.Colors(side), own_way, hear)
		end }
		local own_outline = value.outline
		calls["outline"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.TextAnalysisRequest(side).read(given)
			return carried.give(function(told) return own_outline(own_given, told) end, M.Colors(side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.text_colors.TextColors", carried.join({  }), calls)
		TextColors_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(text_colors.TextColors)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and TextColors_of.get(entry) or values.wrong("TextColors")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.TextAnalysisRequest(side).write(given, ""), M.Colors(side), told) end,
			outline = function(given, told) return carried.ask(side, at, "outline", "reads", M.TextAnalysisRequest(side).write(given, ""), M.Colors(side), told) end,
		} --: is(own, text_colors.TextColors)
		TextColors_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
