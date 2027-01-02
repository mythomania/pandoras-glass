-- From lua/pdog/search.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local search = require("pdog.search")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "439d5025"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Search_by_registered_object = weak_maps.create() --: is(Search_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, search.Search))
local Search_addresses = weak_maps.create() --: is(Search_addresses, weak_maps.WeakTable(search.Search, String))

function M.Match(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(search.Match))
	local function write(value, path)
		--: is(value, search.Match)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "address", json_field_value = codec.text.write(value.address, path .. "/address") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "is_folder", json_field_value = codec.boolean.write(value.is_folder, path .. "/is_folder") }, { json_field_name = "parent_folder_names", json_field_value = codec.list(codec.text, endpoint).write(value.parent_folder_names, path .. "/parent_folder_names") }, { json_field_name = "line", json_field_value = codec.optional(codec.text).write(value.line, path .. "/line") }, { json_field_name = "rank", json_field_value = codec.number.write(value.rank, path .. "/rank") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Match)
		local fields = json_validation.expect_fields(value)
		return { address = codec.text.read(fields.address), name = codec.text.read(fields.name), is_folder = codec.boolean.read(fields.is_folder), parent_folder_names = codec.list(codec.text, endpoint).read(fields.parent_folder_names), line = codec.optional(codec.text).read(fields.line), rank = codec.number.read(fields.rank) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Wanted(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(search.Wanted))
	local function write(value, path)
		--: is(value, search.Wanted)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "query", json_field_value = codec.text.write(value.query, path .. "/query") }, { json_field_name = "content_search_mode", json_field_value = codec.text.write(value.content_search_mode, path .. "/content_search_mode") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Wanted)
		local fields = json_validation.expect_fields(value)
		return { query = codec.text.read(fields.query), content_search_mode = codec.text.read(fields.content_search_mode) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Asked(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(search.Asked))
	local function write(value, path)
		--: is(value, search.Asked)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "source", json_field_value = codec.text.write(value.source, path .. "/source") }, { json_field_name = "query", json_field_value = codec.text.write(value.query, path .. "/query") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Asked)
		local fields = json_validation.expect_fields(value)
		return { source = codec.text.read(fields.source), query = codec.text.read(fields.query) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Row(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(search.Row))
	local function write(value, path)
		--: is(value, search.Row)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "label", json_field_value = codec.text.write(value.label, path .. "/label") }, { json_field_name = "secondary_text", json_field_value = codec.text.write(value.secondary_text, path .. "/secondary_text") }, { json_field_name = "is_first", json_field_value = codec.boolean.write(value.is_first, path .. "/is_first") }, { json_field_name = "fit", json_field_value = codec.optional(codec.number).write(value.fit, path .. "/fit") }, { json_field_name = "address_to_open", json_field_value = codec.optional(codec.text).write(value.address_to_open, path .. "/address_to_open") }, { json_field_name = "copies", json_field_value = codec.optional(codec.text).write(value.copies, path .. "/copies") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Row)
		local fields = json_validation.expect_fields(value)
		return { key = codec.text.read(fields.key), label = codec.text.read(fields.label), secondary_text = codec.text.read(fields.secondary_text), is_first = codec.boolean.read(fields.is_first), fit = codec.optional(codec.number).read(fields.fit), address_to_open = codec.optional(codec.text).read(fields.address_to_open), copies = codec.optional(codec.text).read(fields.copies) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Search(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(search.Search))
	local function write(value, path)
		--: is(value, search.Search)
		--: is(path, String)
		--: returns(json.Json)
		local address = Search_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local ask_function = value.ask
		remote_methods["ask"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Asked(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return ask_function(argument, on_result) end, codec.list_page(M.Row(endpoint), endpoint), result_path, callback)
		end }
		local search_files_function = value.search_files
		remote_methods["search_files"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Wanted(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return search_files_function(argument, on_result) end, codec.list_page(M.Match(endpoint), endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.search.Search", codec.create_json_object_without_null_fields({ { json_field_name = "sources", json_field_value = codec.list(codec.text, endpoint).write(value.sources, path .. "/sources") } }), remote_methods)
		Search_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(search.Search)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Search_by_registered_object.get(registered_object) or json_validation.reject("Search")
		end
		local remote_object = {
			sources = codec.list(codec.text, endpoint).read(fields.sources),
			ask = function(argument, callback) return codec.call_remote_method(endpoint, address, "ask", "reads", M.Asked(endpoint).write(argument, ""), codec.list_page(M.Row(endpoint), endpoint), callback) end,
			search_files = function(argument, callback) return codec.call_remote_method(endpoint, address, "search_files", "reads", M.Wanted(endpoint).write(argument, ""), codec.list_page(M.Match(endpoint), endpoint), callback) end,
		} --: is(remote_object, search.Search)
		Search_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
