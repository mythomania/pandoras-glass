-- From lua/pdog/resource_opener.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local resource_opener = require("pdog.resource_opener")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local folder_codec = require("folders.folder_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "c934836b"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local Opener_by_registered_object = weak_maps.create() --: is(Opener_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, resource_opener.Opener))
local Opener_addresses = weak_maps.create() --: is(Opener_addresses, weak_maps.WeakTable(resource_opener.Opener, String))

function M.Where(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(resource_opener.Where))
	local function write(value, path)
		--: is(value, resource_opener.Where)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Where)
		local fields = json_validation.expect_fields(value)
		return { path = codec.text.read(fields.path) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Inside(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(resource_opener.Inside))
	local function write(value, path)
		--: is(value, resource_opener.Inside)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "path", json_field_value = codec.text.write(value.path, path .. "/path") }, { json_field_name = "within", json_field_value = codec.list(codec.text, endpoint).write(value.within, path .. "/within") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Inside)
		local fields = json_validation.expect_fields(value)
		return { path = codec.text.read(fields.path), within = codec.list(codec.text, endpoint).read(fields.within) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Place(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(resource_opener.Place))
	local function write(value, path)
		--: is(value, resource_opener.Place)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "address", json_field_value = codec.text.write(value.address, path .. "/address") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Place)
		local fields = json_validation.expect_fields(value)
		return { address = codec.text.read(fields.address) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Opener(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(resource_opener.Opener))
	local function write(value, path)
		--: is(value, resource_opener.Opener)
		--: is(path, String)
		--: returns(json.Json)
		local address = Opener_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local open_folder_function = value.open_folder
		remote_methods["open_folder"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Where(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return open_folder_function(argument, on_result) end, folder_codec.Folder(endpoint), result_path, callback)
		end }
		local open_inside_function = value.open_inside
		remote_methods["open_inside"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Inside(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return open_inside_function(argument, on_result) end, folder_codec.Folder(endpoint), result_path, callback)
		end }
		local open_place_function = value.open_place
		remote_methods["open_place"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Place(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return open_place_function(argument, on_result) end, folder_codec.Folder(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.resource_opener.Opener", codec.create_json_object_without_null_fields({  }), remote_methods)
		Opener_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(resource_opener.Opener)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Opener_by_registered_object.get(registered_object) or json_validation.reject("Opener")
		end
		local remote_object = {
			open_folder = function(argument, callback) return codec.call_remote_method(endpoint, address, "open_folder", "reads", M.Where(endpoint).write(argument, ""), folder_codec.Folder(endpoint), callback) end,
			open_inside = function(argument, callback) return codec.call_remote_method(endpoint, address, "open_inside", "reads", M.Inside(endpoint).write(argument, ""), folder_codec.Folder(endpoint), callback) end,
			open_place = function(argument, callback) return codec.call_remote_method(endpoint, address, "open_place", "reads", M.Place(endpoint).write(argument, ""), folder_codec.Folder(endpoint), callback) end,
		} --: is(remote_object, resource_opener.Opener)
		Opener_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
