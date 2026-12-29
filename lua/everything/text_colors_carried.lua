-- From lua/everything/text_colors.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local text_colors = require("everything.text_colors")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "5a20be92"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local TextColors_of = weak.create() --: is(TextColors_of, weak.Weak(carried.Entry, text_colors.TextColors))
local TextColors_at = weak.create() --: is(TextColors_at, weak.Weak(text_colors.TextColors, String))

function M.What(_)
	local function write(value, way)
		--: is(value, text_colors.What)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("language", carried.text.write(value.language, way .. "/language")), carried.field("around", carried.optional(carried.text).write(value.around, way .. "/around")), carried.field("text", carried.content.write(value.text, way .. "/text")) }) .. "}"
	end
	--: is_function(write, { text_colors.What, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { language = carried.text.read(f.language), around = carried.optional(carried.text).read(f.around), text = carried.content.read(f.text) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_colors.What })
	local function key() return nil end
	--: is_function(key, { text_colors.What }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.What, { carried.Side }, { carried.Carried(text_colors.What) })

function M.Colors(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_colors.Colors)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("names", carried.list(carried.text, side).write(value.names, way .. "/names")), carried.field("places", carried.list(carried.number, side).write(value.places, way .. "/places")) }) .. "}"
	end
	--: is_function(write, { text_colors.Colors, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { names = carried.list(carried.text, side).read(f.names), places = carried.list(carried.number, side).read(f.places) }
	end
	--: is_function(read, { Optional(json.Json) }, { text_colors.Colors })
	local function key() return nil end
	--: is_function(key, { text_colors.Colors }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Colors, { carried.Side }, { carried.Carried(text_colors.Colors) })

function M.TextColors(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, text_colors.TextColors)
		--: is(way, String)
		local at = TextColors_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_read = value.read
		calls["read"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_read(own_given, told) end, M.Colors(side), own_way, hear)
		end }
		local own_outline = value.outline
		calls["outline"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.What(side).read(given)
			return carried.give(function(told) return own_outline(own_given, told) end, M.Colors(side), own_way, hear)
		end }
		local entry = side.add(way, "everything.text_colors.TextColors", carried.join({  }), calls)
		TextColors_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { text_colors.TextColors, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and TextColors_of.get(entry) or values.wrong("TextColors")
		end
		local own = {
			read = function(given, told) return carried.ask(side, at, "read", "reads", M.What(side).write(given, ""), M.Colors(side), told) end,
			outline = function(given, told) return carried.ask(side, at, "outline", "reads", M.What(side).write(given, ""), M.Colors(side), told) end,
		} --: is(own, text_colors.TextColors)
		TextColors_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { text_colors.TextColors })
	local function key() return nil end
	--: is_function(key, { text_colors.TextColors }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.TextColors, { carried.Side }, { carried.Carried(text_colors.TextColors) })

return M
