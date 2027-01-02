-- From lua/disks/drive_rows.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local drive_rows = require("disks.drive_rows")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "cb9483b0"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Row_by_registered_object = weak_maps.create() --: is(Row_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, drive_rows.Row))
local Row_addresses = weak_maps.create() --: is(Row_addresses, weak_maps.WeakTable(drive_rows.Row, String))
local Listing_by_registered_object = weak_maps.create() --: is(Listing_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, drive_rows.Listing))
local Listing_addresses = weak_maps.create() --: is(Listing_addresses, weak_maps.WeakTable(drive_rows.Listing, String))

function M.Row(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(drive_rows.Row))
	local function write(value, path)
		--: is(value, drive_rows.Row)
		--: is(path, String)
		--: returns(json.Json)
		local address = Row_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local open_place_function = value.open_place
		if open_place_function then
			remote_methods["open_place"] = { side_effects = "changes", call = function(_, result_path, callback)
				return codec.serve_call(open_place_function, codec.text, result_path, callback)
			end }
		end
		local unlock_place_function = value.unlock_place
		if unlock_place_function then
			remote_methods["unlock_place"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.confidential.read(json_value)
				return codec.serve_call(function(on_result) return unlock_place_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local mount_drive_function = value.mount_drive
		if mount_drive_function then
			remote_methods["mount_drive"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(mount_drive_function, codec.no_value, result_path, callback)
			end }
		end
		local unmount_drive_function = value.unmount_drive
		if unmount_drive_function then
			remote_methods["unmount_drive"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(unmount_drive_function, codec.no_value, result_path, callback)
			end }
		end
		local eject_drive_function = value.eject_drive
		if eject_drive_function then
			remote_methods["eject_drive"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(eject_drive_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "disks.drive_rows.Row", codec.create_json_object_without_null_fields({ { json_field_name = "key", json_field_value = codec.text.write(value.key, path .. "/key") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "properties", json_field_value = codec.list(property_codec.Property(endpoint), endpoint).write(value.properties, path .. "/properties") } }), remote_methods)
		Row_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(drive_rows.Row)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Row_by_registered_object.get(registered_object) or json_validation.reject("Row")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			key = codec.text.read(fields.key),
			name = codec.text.read(fields.name),
			properties = codec.list(property_codec.Property(endpoint), endpoint).read(fields.properties),
			open_place = method_names["open_place"] and function(callback) return codec.call_remote_method(endpoint, address, "open_place", "changes", nil, codec.text, callback) end or nil,
			unlock_place = method_names["unlock_place"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "unlock_place", "changes", codec.confidential.write(argument, ""), codec.no_value, callback) end or nil,
			mount_drive = method_names["mount_drive"] and function(callback) return codec.call_remote_method(endpoint, address, "mount_drive", "can repeat", nil, codec.no_value, callback) end or nil,
			unmount_drive = method_names["unmount_drive"] and function(callback) return codec.call_remote_method(endpoint, address, "unmount_drive", "can repeat", nil, codec.no_value, callback) end or nil,
			eject_drive = method_names["eject_drive"] and function(callback) return codec.call_remote_method(endpoint, address, "eject_drive", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, drive_rows.Row)
		Row_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, drive_rows.Row)
		--: returns(Optional(String))
		return value.key
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ListChanges(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(drive_rows.ListChanges))
	local function write(value, path)
		--: is(value, drive_rows.ListChanges)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "changed_rows", json_field_value = codec.list(M.Row(endpoint), endpoint).write(value.changed_rows, path .. "/changed_rows") }, { json_field_name = "removed_keys", json_field_value = codec.list(codec.text, endpoint).write(value.removed_keys, path .. "/removed_keys") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(drive_rows.ListChanges)
		local fields = json_validation.expect_fields(value)
		return { changed_rows = codec.list(M.Row(endpoint), endpoint).read(fields.changed_rows), removed_keys = codec.list(codec.text, endpoint).read(fields.removed_keys) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Listing(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(drive_rows.Listing))
	local function write(value, path)
		--: is(value, drive_rows.Listing)
		--: is(path, String)
		--: returns(json.Json)
		local address = Listing_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", item_method_name = "find_row_by_key", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list_page(M.Row(endpoint), endpoint), result_path, callback)
		end }
		local find_row_by_key_function = value.find_row_by_key
		remote_methods["find_row_by_key"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_row_by_key_function(argument, on_result) end, codec.optional(M.Row(endpoint)), result_path, callback)
		end }
		local subscribe_to_changes_function = value.subscribe_to_changes
		if subscribe_to_changes_function then
			remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, M.ListChanges(endpoint), result_path, callback) end }
		end
		local registered_object = endpoint.register_object(path, "disks.drive_rows.Listing", codec.create_json_object_without_null_fields({  }), remote_methods)
		Listing_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(drive_rows.Listing)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Listing_by_registered_object.get(registered_object) or json_validation.reject("Listing")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list_page(M.Row(endpoint), endpoint), callback) end,
			find_row_by_key = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_row_by_key", "reads", codec.text.write(argument, ""), codec.optional(M.Row(endpoint)), callback) end,
			subscribe_to_changes = method_names["subscribe_to_changes"] and endpoint.subscribe_to_events and function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", M.ListChanges(endpoint), listener) end or nil,
		} --: is(remote_object, drive_rows.Listing)
		Listing_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
