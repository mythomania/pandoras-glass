-- From lua/pdog/search.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local search = require("pdog.search")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "4e347f77"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local Search_of = weak.create() --: is(Search_of, weak.WeakTable(carried.Entry, search.Search))
local Search_at = weak.create() --: is(Search_at, weak.WeakTable(search.Search, String))

function M.Match(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Match))
	local function write(value, way)
		--: is(value, search.Match)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("address", carried.text.write(value.address, way .. "/address")), carried.field("name", carried.text.write(value.name, way .. "/name")), carried.field("is_folder", carried.boolean.write(value.is_folder, way .. "/is_folder")), carried.field("parent_folder_names", carried.list(carried.text, side).write(value.parent_folder_names, way .. "/parent_folder_names")), carried.field("line", carried.optional(carried.text).write(value.line, way .. "/line")), carried.field("rank", carried.number.write(value.rank, way .. "/rank")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Match)
		local f = values.fields(value)
		return { address = carried.text.read(f.address), name = carried.text.read(f.name), is_folder = carried.boolean.read(f.is_folder), parent_folder_names = carried.list(carried.text, side).read(f.parent_folder_names), line = carried.optional(carried.text).read(f.line), rank = carried.number.read(f.rank) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Wanted(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Wanted))
	local function write(value, way)
		--: is(value, search.Wanted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("query", carried.text.write(value.query, way .. "/query")), carried.field("content_search_mode", carried.text.write(value.content_search_mode, way .. "/content_search_mode")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Wanted)
		local f = values.fields(value)
		return { query = carried.text.read(f.query), content_search_mode = carried.text.read(f.content_search_mode) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Asked(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Asked))
	local function write(value, way)
		--: is(value, search.Asked)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("source", carried.text.write(value.source, way .. "/source")), carried.field("query", carried.text.write(value.query, way .. "/query")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Asked)
		local f = values.fields(value)
		return { source = carried.text.read(f.source), query = carried.text.read(f.query) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Row(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Row))
	local function write(value, way)
		--: is(value, search.Row)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join({ carried.field("key", carried.text.write(value.key, way .. "/key")), carried.field("label", carried.text.write(value.label, way .. "/label")), carried.field("secondary_text", carried.text.write(value.secondary_text, way .. "/secondary_text")), carried.field("is_first", carried.boolean.write(value.is_first, way .. "/is_first")), carried.field("fit", carried.optional(carried.number).write(value.fit, way .. "/fit")), carried.field("address_to_open", carried.optional(carried.text).write(value.address_to_open, way .. "/address_to_open")), carried.field("copies", carried.optional(carried.text).write(value.copies, way .. "/copies")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Row)
		local f = values.fields(value)
		return { key = carried.text.read(f.key), label = carried.text.read(f.label), secondary_text = carried.text.read(f.secondary_text), is_first = carried.boolean.read(f.is_first), fit = carried.optional(carried.number).read(f.fit), address_to_open = carried.optional(carried.text).read(f.address_to_open), copies = carried.optional(carried.text).read(f.copies) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key = key, version = VERSION }
end

function M.Search(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Search))
	local function write(value, way)
		--: is(value, search.Search)
		--: is(way, String)
		--: returns(String)
		local at = Search_at.get(value)
		if at then return carried.reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_ask = value.ask
		calls["ask"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Asked(side).read(given)
			return carried.give(function(told) return own_ask(own_given, told) end, carried.list_page(M.Row(side), side), own_way, hear)
		end }
		local own_search_files = value.search_files
		calls["search_files"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.give(function(told) return own_search_files(own_given, told) end, carried.list_page(M.Match(side), side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.search.Search", carried.join({ carried.field("sources", carried.list(carried.text, side).write(value.sources, way .. "/sources")) }), calls)
		Search_of.set(entry, value)
		return entry.text
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Search)
		local f = values.fields(value)
		local at = values.text(f.at)
		if values.is_nil(f.can) then
			local entry = side.find_object(at)
			return entry and Search_of.get(entry) or values.wrong("Search")
		end
		local own = {
			sources = carried.list(carried.text, side).read(f.sources),
			ask = function(given, told) return carried.ask(side, at, "ask", "reads", M.Asked(side).write(given, ""), carried.list_page(M.Row(side), side), told) end,
			search_files = function(given, told) return carried.ask(side, at, "search_files", "reads", M.Wanted(side).write(given, ""), carried.list_page(M.Match(side), side), told) end,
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
