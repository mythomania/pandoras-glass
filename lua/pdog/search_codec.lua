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
local Search_of = weak.create() --: is(Search_of, weak.WeakTable(carried.RegisteredObject, search.Search))
local Search_at = weak.create() --: is(Search_at, weak.WeakTable(search.Search, String))

function M.Match(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Match))
	local function write(value, way)
		--: is(value, search.Match)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("address", carried.text.write(value.address, way .. "/address")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("is_folder", carried.boolean.write(value.is_folder, way .. "/is_folder")), carried.serialize_field("parent_folder_names", carried.list(carried.text, side).write(value.parent_folder_names, way .. "/parent_folder_names")), carried.serialize_field("line", carried.optional(carried.text).write(value.line, way .. "/line")), carried.serialize_field("rank", carried.number.write(value.rank, way .. "/rank")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Match)
		local f = values.expect_fields(value)
		return { address = carried.text.read(f.address), name = carried.text.read(f.name), is_folder = carried.boolean.read(f.is_folder), parent_folder_names = carried.list(carried.text, side).read(f.parent_folder_names), line = carried.optional(carried.text).read(f.line), rank = carried.number.read(f.rank) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Wanted(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Wanted))
	local function write(value, way)
		--: is(value, search.Wanted)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("query", carried.text.write(value.query, way .. "/query")), carried.serialize_field("content_search_mode", carried.text.write(value.content_search_mode, way .. "/content_search_mode")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Wanted)
		local f = values.expect_fields(value)
		return { query = carried.text.read(f.query), content_search_mode = carried.text.read(f.content_search_mode) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Asked(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Asked))
	local function write(value, way)
		--: is(value, search.Asked)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("source", carried.text.write(value.source, way .. "/source")), carried.serialize_field("query", carried.text.write(value.query, way .. "/query")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Asked)
		local f = values.expect_fields(value)
		return { source = carried.text.read(f.source), query = carried.text.read(f.query) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Row(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Row))
	local function write(value, way)
		--: is(value, search.Row)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("key", carried.text.write(value.key, way .. "/key")), carried.serialize_field("label", carried.text.write(value.label, way .. "/label")), carried.serialize_field("secondary_text", carried.text.write(value.secondary_text, way .. "/secondary_text")), carried.serialize_field("is_first", carried.boolean.write(value.is_first, way .. "/is_first")), carried.serialize_field("fit", carried.optional(carried.number).write(value.fit, way .. "/fit")), carried.serialize_field("address_to_open", carried.optional(carried.text).write(value.address_to_open, way .. "/address_to_open")), carried.serialize_field("copies", carried.optional(carried.text).write(value.copies, way .. "/copies")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Row)
		local f = values.expect_fields(value)
		return { key = carried.text.read(f.key), label = carried.text.read(f.label), secondary_text = carried.text.read(f.secondary_text), is_first = carried.boolean.read(f.is_first), fit = carried.optional(carried.number).read(f.fit), address_to_open = carried.optional(carried.text).read(f.address_to_open), copies = carried.optional(carried.text).read(f.copies) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Search(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(search.Search))
	local function write(value, way)
		--: is(value, search.Search)
		--: is(way, String)
		--: returns(String)
		local at = Search_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_ask = value.ask
		calls["ask"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Asked(side).read(given)
			return carried.serve_call(function(told) return own_ask(own_given, told) end, carried.list_page(M.Row(side), side), own_way, hear)
		end }
		local own_search_files = value.search_files
		calls["search_files"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = M.Wanted(side).read(given)
			return carried.serve_call(function(told) return own_search_files(own_given, told) end, carried.list_page(M.Match(side), side), own_way, hear)
		end }
		local entry = side.register_object(way, "pdog.search.Search", carried.join_fields({ carried.serialize_field("sources", carried.list(carried.text, side).write(value.sources, way .. "/sources")) }), calls)
		Search_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Search)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Search_of.get(entry) or values.reject("Search")
		end
		local own = {
			sources = carried.list(carried.text, side).read(f.sources),
			ask = function(given, told) return carried.call_remote_method(side, at, "ask", "reads", M.Asked(side).write(given, ""), carried.list_page(M.Row(side), side), told) end,
			search_files = function(given, told) return carried.call_remote_method(side, at, "search_files", "reads", M.Wanted(side).write(given, ""), carried.list_page(M.Match(side), side), told) end,
		} --: is(own, search.Search)
		Search_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
