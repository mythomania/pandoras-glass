-- From lua/files/trash_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local trash_rows = require("files.trash_rows")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "6f9e918e"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local TrashRow_by_registered_object = weak_maps.create() --: is(TrashRow_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, trash_rows.TrashRow))
local TrashRow_addresses = weak_maps.create() --: is(TrashRow_addresses, weak_maps.WeakTable(trash_rows.TrashRow, String))
local TrashListing_by_registered_object = weak_maps.create() --: is(TrashListing_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, trash_rows.TrashListing))
local TrashListing_addresses = weak_maps.create() --: is(TrashListing_addresses, weak_maps.WeakTable(trash_rows.TrashListing, String))

function M.TrashRow(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(trash_rows.TrashRow))
	local function write(value, path)
		--: is(value, trash_rows.TrashRow)
		--: is(path, String)
		--: returns(json.Json)
		local address = TrashRow_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local registered_object = endpoint.register_object(path, "files.trash_rows.TrashRow", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "properties", json_field_value = codec.list(property_codec.Property(endpoint), endpoint).write(value.properties, path .. "/properties") } }), remote_methods)
		TrashRow_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(trash_rows.TrashRow)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and TrashRow_by_registered_object.get(registered_object) or json_validation.reject("TrashRow")
		end
		local remote_object = {
			key = codec.text.read(fields.key),
			name = codec.text.read(fields.name),
			properties = codec.list(property_codec.Property(endpoint), endpoint).read(fields.properties),
		} --: is(remote_object, trash_rows.TrashRow)
		TrashRow_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, trash_rows.TrashRow)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TrashRowChanges(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(trash_rows.TrashRowChanges))
	local function write(value, path)
		--: is(value, trash_rows.TrashRowChanges)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "changed_rows", json_field_value = codec.list(M.TrashRow(endpoint), endpoint).write(value.changed_rows, path .. "/changed_rows") }, { json_field_name = "removed_keys", json_field_value = codec.list(codec.text, endpoint).write(value.removed_keys, path .. "/removed_keys") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(trash_rows.TrashRowChanges)
		local fields = json_validation.expect_fields(value)
		return { changed_rows = codec.list(M.TrashRow(endpoint), endpoint).read(fields.changed_rows), removed_keys = codec.list(codec.text, endpoint).read(fields.removed_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.TrashListing(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(trash_rows.TrashListing))
	local function write(value, path)
		--: is(value, trash_rows.TrashListing)
		--: is(path, String)
		--: returns(json.Json)
		local address = TrashListing_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", item_method_name = "find_row_by_key", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list_page(M.TrashRow(endpoint), endpoint), result_path, callback)
		end }
		local find_row_by_key_function = value.find_row_by_key
		remote_methods["find_row_by_key"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_row_by_key_function(argument, on_result) end, codec.optional(M.TrashRow(endpoint)), result_path, callback)
		end }
		local subscribe_to_changes_function = value.subscribe_to_changes
		if subscribe_to_changes_function then
			remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, M.TrashRowChanges(endpoint), result_path, callback) end }
		end
		local registered_object = endpoint.register_object(path, "files.trash_rows.TrashListing", codec.create_json_object_without_null_fields({  }), remote_methods)
		TrashListing_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(trash_rows.TrashListing)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and TrashListing_by_registered_object.get(registered_object) or json_validation.reject("TrashListing")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list_page(M.TrashRow(endpoint), endpoint), callback) end,
			find_row_by_key = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_row_by_key", "reads", codec.text.write(argument, ""), codec.optional(M.TrashRow(endpoint)), callback) end,
			subscribe_to_changes = method_names["subscribe_to_changes"] and endpoint.subscribe_to_events and function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", M.TrashRowChanges(endpoint), listener) end or nil,
		} --: is(remote_object, trash_rows.TrashListing)
		TrashListing_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
