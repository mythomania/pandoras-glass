-- From lua/pdog/search.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local carried = require("web.carried")
local search = require("pdog.search")
local json = require("web.json")
local values = require("web.values")
local weak = require("web.weak")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "f693c612"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Search_of = weak.create() --: is(Search_of, weak.Weak(carried.Entry, search.Search))
local Search_at = weak.create() --: is(Search_at, weak.Weak(search.Search, String))

function M.Match(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(search.Match))
	local function write(value, way)
		--: is(value, search.Match)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("at", carried.text.write(value.at, way .. "/at")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_folder", carried.boolean.write(value.is_folder, way .. "/is_folder")), carried.field("places", carried.list(carried.text, side).write(value.places, way .. "/places")), carried.field("line", carried.optional(carried.text).write(value.line, way .. "/line")), carried.field("rank", carried.number.write(value.rank, way .. "/rank")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Match)
		local f = values.fields(value)
		return { at = carried.text.read(f.at), name = carried.text.read(f.name), is_folder = carried.boolean.read(f.is_folder), places = carried.list(carried.text, side).read(f.places), line = carried.optional(carried.text).read(f.line), rank = carried.number.read(f.rank) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Wanted(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(search.Wanted))
	local function write(value, way)
		--: is(value, search.Wanted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("words", carried.text.write(value.words, way .. "/words")), carried.field("reads", carried.text.write(value.reads, way .. "/reads")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Wanted)
		local f = values.fields(value)
		return { words = carried.text.read(f.words), reads = carried.text.read(f.reads) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Asked(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(search.Asked))
	local function write(value, way)
		--: is(value, search.Asked)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("source", carried.text.write(value.source, way .. "/source")), carried.field("words", carried.text.write(value.words, way .. "/words")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Asked)
		local f = values.fields(value)
		return { source = carried.text.read(f.source), words = carried.text.read(f.words) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Row(_)
	--: is(_, carried.Side)
	--: returns(carried.Carried(search.Row))
	local function write(value, way)
		--: is(value, search.Row)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("label", carried.text.write(value.label, way .. "/label")), carried.field("note", carried.text.write(value.note, way .. "/note")), carried.field("is_first", carried.boolean.write(value.is_first, way .. "/is_first")), carried.field("fit", carried.optional(carried.number).write(value.fit, way .. "/fit")), carried.field("opens", carried.optional(carried.text).write(value.opens, way .. "/opens")), carried.field("copies", carried.optional(carried.text).write(value.copies, way .. "/copies")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Row)
		local f = values.fields(value)
		return { key = carried.text.read(f.key), label = carried.text.read(f.label), note = carried.text.read(f.note), is_first = carried.boolean.read(f.is_first), fit = carried.optional(carried.number).read(f.fit), opens = carried.optional(carried.text).read(f.opens), copies = carried.optional(carried.text).read(f.copies) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Search(side)
	--: is(side, carried.Side)
	--: returns(carried.Carried(search.Search))
	local function write(value, way)
		--: is(value, search.Search)
		--: is(way, String)
		--: returns(String)
		local at = Search_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.Callable))
		local own_ask = value.ask
		calls["ask"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Asked(side).read(given)
			return carried.give(function(told) return own_ask(own_given, told) end, carried.part(M.Row(side), side), own_way, hear)
		end }
		local own_find = value.find
		calls["find"] = { does = "reads", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.give(function(told) return own_find(own_given, told) end, carried.part(M.Match(side), side), own_way, hear)
		end }
		local entry = side.add(way, "pdog.search.Search", carried.join({ carried.field("sources", carried.list(carried.text, side).write(value.sources, way .. "/sources")) }), calls)
		Search_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Search)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find(at)
			return entry and Search_of.get(entry) or values.wrong("Search")
		end
		local own = {
			sources = carried.list(carried.text, side).read(f.sources),
			ask = function(given, told) return carried.ask(side, at, "ask", "reads", M.Asked(side).write(given, ""), carried.part(M.Row(side), side), told) end,
			find = function(given, told) return carried.ask(side, at, "find", "reads", M.Wanted(side).write(given, ""), carried.part(M.Match(side), side), told) end,
		} --: is(own, search.Search)
		Search_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

return M
