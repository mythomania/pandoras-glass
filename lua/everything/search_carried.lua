-- From lua/everything/search.lua. Made by tools/carried/write.lua: don't change it here.
local carried = require("web.carried")
local search = require("everything.search")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "f584e766"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Search_of = weak.create() --: is(Search_of, weak.Weak(carried.Entry, search.Search))
local Search_at = weak.create() --: is(Search_at, weak.Weak(search.Search, String))

function M.Match(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, search.Match)
		--: is(way, String)
		return "{" .. carried.join({ carried.field("at", carried.text.write(value.at, way .. "/at")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_folder", carried.boolean.write(value.is_folder, way .. "/is_folder")), carried.field("places", carried.list(carried.text, side).write(value.places, way .. "/places")), carried.field("line", carried.optional(carried.text).write(value.line, way .. "/line")) }) .. "}"
	end
	--: is_function(write, { search.Match, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		return { at = carried.text.read(f.at), name = carried.text.read(f.name), is_folder = carried.boolean.read(f.is_folder), places = carried.list(carried.text, side).read(f.places), line = carried.optional(carried.text).read(f.line) }
	end
	--: is_function(read, { Optional(json.Json) }, { search.Match })
	local function key() return nil end
	--: is_function(key, { search.Match }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Match, { carried.Side }, { carried.Carried(search.Match) })

function M.Search(side)
	--: is(side, carried.Side)
	local function write(value, way)
		--: is(value, search.Search)
		--: is(way, String)
		local at = Search_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_find = value.find
		calls["find"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.give(function(told) return own_find(own_given, told) end, carried.part(M.Match(side), side), own_way, hear)
		end }
		local entry = side.add(way, "everything.search.Search", carried.join({  }), calls)
		Search_of.set(entry, value)
		return entry.text
	end
	--: is_function(write, { search.Search, String }, { String })
	local function read(value)
		--: is(value, Optional(json.Json))
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Search_of.get(entry) or values.wrong("Search")
		end
		local own = {
			find = function(given, told) return carried.ask(side, at, "find", "reads", carried.text.write(given, ""), carried.part(M.Match(side), side), told) end,
		} --: is(own, search.Search)
		Search_at.set(own, at)
		return own
	end
	--: is_function(read, { Optional(json.Json) }, { search.Search })
	local function key() return nil end
	--: is_function(key, { search.Search }, { Optional(String) })
	return { write = write, read = read, key = key, version = VERSION }
end
--: is_function(M.Search, { carried.Side }, { carried.Carried(search.Search) })

return M
