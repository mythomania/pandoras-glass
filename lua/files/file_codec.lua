-- From lua/files/file.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local file = require("files.file")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local property_codec = require("search.property_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "17451754"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local FileContentWriter_by_registered_object = weak_maps.create() --: is(FileContentWriter_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, file.FileContentWriter))
local FileContentWriter_addresses = weak_maps.create() --: is(FileContentWriter_addresses, weak_maps.WeakTable(file.FileContentWriter, String))
local File_by_registered_object = weak_maps.create() --: is(File_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, file.File))
local File_addresses = weak_maps.create() --: is(File_addresses, weak_maps.WeakTable(file.File, String))

function M.ExpectedContentSize(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(file.ExpectedContentSize))
	local function write(value, path)
		--: is(value, file.ExpectedContentSize)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "size_bytes", json_field_value = codec.optional(codec.number).write(value.size_bytes, path .. "/size_bytes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.ExpectedContentSize)
		local fields = json_validation.expect_fields(value)
		return { size_bytes = codec.optional(codec.number).read(fields.size_bytes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Range(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(file.Range))
	local function write(value, path)
		--: is(value, file.Range)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "from_byte", json_field_value = codec.number.write(value.from_byte, path .. "/from_byte") }, { json_field_name = "byte_count", json_field_value = codec.number.write(value.byte_count, path .. "/byte_count") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.Range)
		local fields = json_validation.expect_fields(value)
		return { from_byte = codec.number.read(fields.from_byte), byte_count = codec.number.read(fields.byte_count) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FileContentWriter(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(file.FileContentWriter))
	local function write(value, path)
		--: is(value, file.FileContentWriter)
		--: is(path, String)
		--: returns(json.Json)
		local address = FileContentWriter_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local write_function = value.write
		remote_methods["write"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return write_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local finish_function = value.finish
		remote_methods["finish"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(finish_function, M.File(endpoint), result_path, callback)
		end }
		local cancel_function = value.cancel
		remote_methods["cancel"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(cancel_function, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "files.file.FileContentWriter", codec.create_json_object_without_null_fields({  }), remote_methods)
		FileContentWriter_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.FileContentWriter)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and FileContentWriter_by_registered_object.get(registered_object) or json_validation.reject("FileContentWriter")
		end
		local remote_object = {
			write = function(argument, callback) return codec.call_remote_method(endpoint, address, "write", "changes", codec.content.write(argument, ""), codec.no_value, callback) end,
			finish = function(callback) return codec.call_remote_method(endpoint, address, "finish", "changes", nil, M.File(endpoint), callback) end,
			cancel = function(callback) return codec.call_remote_method(endpoint, address, "cancel", "changes", nil, codec.no_value, callback) end,
		} --: is(remote_object, file.FileContentWriter)
		FileContentWriter_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.File(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(file.File))
	local function write(value, path)
		--: is(value, file.File)
		--: is(path, String)
		--: returns(json.Json)
		local address = File_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local read_function = value.read
		remote_methods["read"] = { side_effects = "reads", is_immutable = true, call = function(_, result_path, callback)
			return codec.serve_call(read_function, codec.content, result_path, callback)
		end }
		local read_part_function = value.read_part
		remote_methods["read_part"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = M.Range(endpoint).read(json_value)
			return codec.serve_call(function(on_result) return read_part_function(argument, on_result) end, codec.content, result_path, callback)
		end }
		local replace_function = value.replace
		if replace_function then
			remote_methods["replace"] = { side_effects = "can repeat", can_destroy_data = true, call = function(json_value, result_path, callback)
				local argument = codec.content.read(json_value)
				return codec.serve_call(function(on_result) return replace_function(argument, on_result) end, M.File(endpoint), result_path, callback)
			end }
		end
		local replace_in_chunks_function = value.replace_in_chunks
		if replace_in_chunks_function then
			remote_methods["replace_in_chunks"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.ExpectedContentSize(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return replace_in_chunks_function(argument, on_result) end, M.FileContentWriter(endpoint), result_path, callback)
			end }
		end
		local set_is_program_function = value.set_is_program
		if set_is_program_function then
			remote_methods["set_is_program"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = codec.boolean.read(json_value)
				return codec.serve_call(function(on_result) return set_is_program_function(argument, on_result) end, M.File(endpoint), result_path, callback)
			end }
		end
		local set_changed_at_function = value.set_changed_at
		if set_changed_at_function then
			remote_methods["set_changed_at"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = codec.number.read(json_value)
				return codec.serve_call(function(on_result) return set_changed_at_function(argument, on_result) end, M.File(endpoint), result_path, callback)
			end }
		end
		local delete_everywhere_function = value.delete_everywhere
		if delete_everywhere_function then
			remote_methods["delete_everywhere"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(delete_everywhere_function, codec.no_value, result_path, callback)
			end }
		end
		local list_properties_function = value.list_properties
		if list_properties_function then
			remote_methods["list_properties"] = { side_effects = "reads", call = function(_, result_path, callback)
				return codec.serve_call(list_properties_function, codec.list(property_codec.Property(endpoint), endpoint), result_path, callback)
			end }
		end
		local list_conversion_data_losses_function = value.list_conversion_data_losses
		if list_conversion_data_losses_function then
			remote_methods["list_conversion_data_losses"] = { side_effects = "reads", call = function(_, result_path, callback)
				return codec.serve_call(list_conversion_data_losses_function, codec.list(codec.data_loss, endpoint), result_path, callback)
			end }
		end
		local set_property_function = value.set_property
		if set_property_function then
			remote_methods["set_property"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = property_codec.Property(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return set_property_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local add_another_property_function = value.add_another_property
		if add_another_property_function then
			remote_methods["add_another_property"] = { side_effects = "can repeat", call = function(json_value, result_path, callback)
				local argument = property_codec.Property(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_another_property_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local remove_property_function = value.remove_property
		if remove_property_function then
			remote_methods["remove_property"] = { side_effects = "can repeat", can_destroy_data = true, call = function(json_value, result_path, callback)
				local argument = property_codec.Property(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return remove_property_function(argument, on_result) end, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "files.file.File", codec.create_json_object_without_null_fields({ { json_field_name = "size_bytes", json_field_value = codec.optional(codec.number).write(value.size_bytes, path .. "/size_bytes") }, { json_field_name = "changed_at_unix_seconds", json_field_value = codec.optional(codec.number).write(value.changed_at_unix_seconds, path .. "/changed_at_unix_seconds") }, { json_field_name = "version", json_field_value = codec.optional(codec.text).write(value.version, path .. "/version") }, { json_field_name = "is_program", json_field_value = codec.optional(codec.boolean).write(value.is_program, path .. "/is_program") }, { json_field_name = "unpacked_bytes_before_start", json_field_value = codec.optional(codec.number).write(value.unpacked_bytes_before_start, path .. "/unpacked_bytes_before_start") }, { json_field_name = "data_losses_on_change", json_field_value = codec.list(codec.data_loss, endpoint).write(value.data_losses_on_change, path .. "/data_losses_on_change") }, { json_field_name = "is_size_needed_first", json_field_value = codec.optional(codec.boolean).write(value.is_size_needed_first, path .. "/is_size_needed_first") } }), remote_methods)
		File_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(file.File)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and File_by_registered_object.get(registered_object) or json_validation.reject("File")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			is_same_as = function(other) return codec.is_same_address(address, File_addresses.get(other)) end,
			size_bytes = codec.optional(codec.number).read(fields.size_bytes),
			changed_at_unix_seconds = codec.optional(codec.number).read(fields.changed_at_unix_seconds),
			version = codec.optional(codec.text).read(fields.version),
			is_program = codec.optional(codec.boolean).read(fields.is_program),
			unpacked_bytes_before_start = codec.optional(codec.number).read(fields.unpacked_bytes_before_start),
			data_losses_on_change = codec.list(codec.data_loss, endpoint).read(fields.data_losses_on_change),
			read = function(callback) return codec.call_remote_method(endpoint, address, "read", "reads", nil, codec.content, callback) end,
			read_part = function(argument, callback) return codec.call_remote_method(endpoint, address, "read_part", "reads", M.Range(endpoint).write(argument, ""), codec.content, callback) end,
			replace = method_names["replace"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "replace", "can repeat", codec.content.write(argument, ""), M.File(endpoint), callback) end or nil,
			replace_in_chunks = method_names["replace_in_chunks"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "replace_in_chunks", "changes", M.ExpectedContentSize(endpoint).write(argument, ""), M.FileContentWriter(endpoint), callback) end or nil,
			is_size_needed_first = codec.optional(codec.boolean).read(fields.is_size_needed_first),
			set_is_program = method_names["set_is_program"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "set_is_program", "can repeat", codec.boolean.write(argument, ""), M.File(endpoint), callback) end or nil,
			set_changed_at = method_names["set_changed_at"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "set_changed_at", "can repeat", codec.number.write(argument, ""), M.File(endpoint), callback) end or nil,
			delete_everywhere = method_names["delete_everywhere"] and function(callback) return codec.call_remote_method(endpoint, address, "delete_everywhere", "can repeat", nil, codec.no_value, callback) end or nil,
			list_properties = method_names["list_properties"] and function(callback) return codec.call_remote_method(endpoint, address, "list_properties", "reads", nil, codec.list(property_codec.Property(endpoint), endpoint), callback) end or nil,
			list_conversion_data_losses = method_names["list_conversion_data_losses"] and function(callback) return codec.call_remote_method(endpoint, address, "list_conversion_data_losses", "reads", nil, codec.list(codec.data_loss, endpoint), callback) end or nil,
			set_property = method_names["set_property"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "set_property", "can repeat", property_codec.Property(endpoint).write(argument, ""), codec.no_value, callback) end or nil,
			add_another_property = method_names["add_another_property"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_another_property", "can repeat", property_codec.Property(endpoint).write(argument, ""), codec.no_value, callback) end or nil,
			remove_property = method_names["remove_property"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "remove_property", "can repeat", property_codec.Property(endpoint).write(argument, ""), codec.no_value, callback) end or nil,
		} --: is(remote_object, file.File)
		File_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
