-- From lua/pdog/remote_files.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local remote_files = require("pdog.remote_files")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local folder_codec = require("folders.folder_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "7220bfac"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local RemoteFiles_by_registered_object = weak_maps.create() --: is(RemoteFiles_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, remote_files.RemoteFiles))
local RemoteFiles_addresses = weak_maps.create() --: is(RemoteFiles_addresses, weak_maps.WeakTable(remote_files.RemoteFiles, String))

function M.What(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_files.What))
	local function write(value, path)
		--: is(value, remote_files.What)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "folder", json_field_value = folder_codec.Folder(endpoint).write(value.folder, path .. "/folder") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.What)
		local fields = json_validation.expect_fields(value)
		return { folder = folder_codec.Folder(endpoint).read(fields.folder), name = codec.text.read(fields.name), entity_tag = codec.text.read(fields.entity_tag) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Put(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_files.Put))
	local function write(value, path)
		--: is(value, remote_files.Put)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.Put)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.ToCopy(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_files.ToCopy))
	local function write(value, path)
		--: is(value, remote_files.ToCopy)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "folder", json_field_value = folder_codec.Folder(endpoint).write(value.folder, path .. "/folder") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") }, { json_field_name = "to", json_field_value = folder_codec.Folder(endpoint).write(value.to, path .. "/to") }, { json_field_name = "to_name", json_field_value = codec.text.write(value.to_name, path .. "/to_name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.ToCopy)
		local fields = json_validation.expect_fields(value)
		return { folder = folder_codec.Folder(endpoint).read(fields.folder), name = codec.text.read(fields.name), entity_tag = codec.text.read(fields.entity_tag), to = folder_codec.Folder(endpoint).read(fields.to), to_name = codec.text.read(fields.to_name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Copied(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_files.Copied))
	local function write(value, path)
		--: is(value, remote_files.Copied)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "losses", json_field_value = codec.list(codec.data_loss, endpoint).write(value.losses, path .. "/losses") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.Copied)
		local fields = json_validation.expect_fields(value)
		return { losses = codec.list(codec.data_loss, endpoint).read(fields.losses) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.RemoteFiles(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(remote_files.RemoteFiles))
	local function write(value, path)
		--: is(value, remote_files.RemoteFiles)
		--: is(path, String)
		--: returns(json.Json)
		local address = RemoteFiles_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local put_in_trash_function = value.put_in_trash
		remote_methods["put_in_trash"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.What(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return put_in_trash_function(argument, on_result) end, M.Put(endpoint), result_path, callback)
		end }
		local copy_function = value.copy
		remote_methods["copy"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = M.ToCopy(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return copy_function(argument, on_result) end, M.Copied(endpoint), result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "pdog.remote_files.RemoteFiles", codec.create_json_object_without_null_fields({  }), remote_methods)
		RemoteFiles_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(remote_files.RemoteFiles)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and RemoteFiles_by_registered_object.get(registered_object) or json_validation.reject("RemoteFiles")
		end
		local remote_object = {
			put_in_trash = function(argument, callback) return codec.call_remote_method(endpoint, address, "put_in_trash", "changes", M.What(endpoint).write(argument, ""), M.Put(endpoint), callback) end,
			copy = function(argument, callback) return codec.call_remote_method(endpoint, address, "copy", "changes", M.ToCopy(endpoint).write(argument, ""), M.Copied(endpoint), callback) end,
		} --: is(remote_object, remote_files.RemoteFiles)
		RemoteFiles_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
