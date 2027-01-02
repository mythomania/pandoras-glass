-- From lua/folders/folder.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local codec = require("web.codec")
local folder = require("folders.folder")
local json = require("web.json")
local json_validation = require("web.json_validation")
local weak_maps = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Changes when the types change, so that cached responses of other types aren't decoded.
local TYPES_HASH = "c63c9ef1"
local M = {}
-- On the computer, the object of each registered object. In the page, the address of each object.
local NewFileWriter_by_registered_object = weak_maps.create() --: is(NewFileWriter_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.NewFileWriter))
local NewFileWriter_addresses = weak_maps.create() --: is(NewFileWriter_addresses, weak_maps.WeakTable(folder.NewFileWriter, String))
local FileEntry_by_registered_object = weak_maps.create() --: is(FileEntry_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.FileEntry))
local FileEntry_addresses = weak_maps.create() --: is(FileEntry_addresses, weak_maps.WeakTable(folder.FileEntry, String))
local Folder_by_registered_object = weak_maps.create() --: is(Folder_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.Folder))
local Folder_addresses = weak_maps.create() --: is(Folder_addresses, weak_maps.WeakTable(folder.Folder, String))
local Subfolder_by_registered_object = weak_maps.create() --: is(Subfolder_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.Subfolder))
local Subfolder_addresses = weak_maps.create() --: is(Subfolder_addresses, weak_maps.WeakTable(folder.Subfolder, String))
local Link_by_registered_object = weak_maps.create() --: is(Link_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.Link))
local Link_addresses = weak_maps.create() --: is(Link_addresses, weak_maps.WeakTable(folder.Link, String))
local OtherEntry_by_registered_object = weak_maps.create() --: is(OtherEntry_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.OtherEntry))
local OtherEntry_addresses = weak_maps.create() --: is(OtherEntry_addresses, weak_maps.WeakTable(folder.OtherEntry, String))
local SubfolderOnlyFields_by_registered_object = weak_maps.create() --: is(SubfolderOnlyFields_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, folder.SubfolderOnlyFields))
local SubfolderOnlyFields_addresses = weak_maps.create() --: is(SubfolderOnlyFields_addresses, weak_maps.WeakTable(folder.SubfolderOnlyFields, String))

function M.NewFile(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.NewFile))
	local function write(value, path)
		--: is(value, folder.NewFile)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "content", json_field_value = codec.content.write(value.content, path .. "/content") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFile)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), content = codec.content.read(fields.content) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewFileMetadata(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.NewFileMetadata))
	local function write(value, path)
		--: is(value, folder.NewFileMetadata)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "size_bytes", json_field_value = codec.optional(codec.number).write(value.size_bytes, path .. "/size_bytes") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFileMetadata)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), size_bytes = codec.optional(codec.number).read(fields.size_bytes) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewLink(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.NewLink))
	local function write(value, path)
		--: is(value, folder.NewLink)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "link_target", json_field_value = codec.text.write(value.link_target, path .. "/link_target") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewLink)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), link_target = codec.text.read(fields.link_target) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.EntryDestination(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.EntryDestination))
	local function write(value, path)
		--: is(value, folder.EntryDestination)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "folder", json_field_value = M.Folder(endpoint).write(value.folder, path .. "/folder") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.EntryDestination)
		local fields = json_validation.expect_fields(value)
		return { folder = M.Folder(endpoint).read(fields.folder), name = codec.text.read(fields.name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewHardLink(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.NewHardLink))
	local function write(value, path)
		--: is(value, folder.NewHardLink)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewHardLink)
		local fields = json_validation.expect_fields(value)
		return { file = file_codec.File(endpoint).read(fields.file), name = codec.text.read(fields.name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.NewFileWriter(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.NewFileWriter))
	local function write(value, path)
		--: is(value, folder.NewFileWriter)
		--: is(path, String)
		--: returns(json.Json)
		local address = NewFileWriter_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local write_function = value.write
		remote_methods["write"] = { side_effects = "changes", call = function(json_value, result_path, callback)
			local argument = codec.content.read(json_value)
			return codec.serve_call(function(on_result) return write_function(argument, on_result) end, codec.no_value, result_path, callback)
		end }
		local finish_function = value.finish
		remote_methods["finish"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(finish_function, M.FileEntry(endpoint), result_path, callback)
		end }
		local cancel_function = value.cancel
		remote_methods["cancel"] = { side_effects = "changes", call = function(_, result_path, callback)
			return codec.serve_call(cancel_function, codec.no_value, result_path, callback)
		end }
		local registered_object = endpoint.register_object(path, "folders.folder.NewFileWriter", codec.create_json_object_without_null_fields({  }), remote_methods)
		NewFileWriter_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFileWriter)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and NewFileWriter_by_registered_object.get(registered_object) or json_validation.reject("NewFileWriter")
		end
		local remote_object = {
			write = function(argument, callback) return codec.call_remote_method(endpoint, address, "write", "changes", codec.content.write(argument, ""), codec.no_value, callback) end,
			finish = function(callback) return codec.call_remote_method(endpoint, address, "finish", "changes", nil, M.FileEntry(endpoint), callback) end,
			cancel = function(callback) return codec.call_remote_method(endpoint, address, "cancel", "changes", nil, codec.no_value, callback) end,
		} --: is(remote_object, folder.NewFileWriter)
		NewFileWriter_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FileEntry(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.FileEntry))
	local function write(value, path)
		--: is(value, folder.FileEntry)
		--: is(path, String)
		--: returns(json.Json)
		local address = FileEntry_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "file" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local rename_function = value.rename
		if rename_function then
			remote_methods["rename"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return rename_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local move_to_function = value.move_to
		if move_to_function then
			remote_methods["move_to"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.EntryDestination(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return move_to_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local break_hard_link_function = value.break_hard_link
		if break_hard_link_function then
			remote_methods["break_hard_link"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(break_hard_link_function, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.FileEntry", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "file" }, { json_field_name = "is_hidden", json_field_value = codec.optional(codec.boolean).write(value.is_hidden, path .. "/is_hidden") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "file", json_field_value = file_codec.File(endpoint).write(value.file, path .. "/file") }, { json_field_name = "known_hard_link_count", json_field_value = codec.optional(codec.number).write(value.known_hard_link_count, path .. "/known_hard_link_count") } }), remote_methods)
		FileEntry_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.FileEntry)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and FileEntry_by_registered_object.get(registered_object) or json_validation.reject("FileEntry")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			discriminator = "file",
			is_hidden = codec.optional(codec.boolean).read(fields.is_hidden),
			entity_tag = codec.text.read(fields.entity_tag),
			name = codec.text.read(fields.name),
			file = file_codec.File(endpoint).read(fields.file),
			has_same_path = function(other) return codec.is_same_address(address, FileEntry_addresses.get(other)) end,
			known_hard_link_count = codec.optional(codec.number).read(fields.known_hard_link_count),
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
			rename = method_names["rename"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "rename", "changes", codec.text.write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			move_to = method_names["move_to"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "move_to", "changes", M.EntryDestination(endpoint).write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			break_hard_link = method_names["break_hard_link"] and function(callback) return codec.call_remote_method(endpoint, address, "break_hard_link", "can repeat", nil, M.FileEntry(endpoint), callback) end or nil,
		} --: is(remote_object, folder.FileEntry)
		FileEntry_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, folder.FileEntry)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Folder(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.Folder))
	local function write(value, path)
		--: is(value, folder.Folder)
		--: is(path, String)
		--: returns(json.Json)
		local address = Folder_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", item_method_name = "find_entry_by_name", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list_page(M.Entry(endpoint), endpoint), result_path, callback)
		end }
		local find_entry_by_name_function = value.find_entry_by_name
		remote_methods["find_entry_by_name"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_entry_by_name_function(argument, on_result) end, codec.optional(M.Entry(endpoint)), result_path, callback)
		end }
		local add_file_function = value.add_file
		if add_file_function then
			remote_methods["add_file"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewFile(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_file_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local add_file_in_chunks_function = value.add_file_in_chunks
		if add_file_in_chunks_function then
			remote_methods["add_file_in_chunks"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewFileMetadata(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_file_in_chunks_function(argument, on_result) end, M.NewFileWriter(endpoint), result_path, callback)
			end }
		end
		local add_hard_link_function = value.add_hard_link
		if add_hard_link_function then
			remote_methods["add_hard_link"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewHardLink(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_hard_link_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local add_folder_function = value.add_folder
		if add_folder_function then
			remote_methods["add_folder"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return add_folder_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local add_link_function = value.add_link
		if add_link_function then
			remote_methods["add_link"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewLink(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_link_function(argument, on_result) end, M.Link(endpoint), result_path, callback)
			end }
		end
		local subscribe_to_changes_function = value.subscribe_to_changes
		if subscribe_to_changes_function then
			remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, codec.text, result_path, callback) end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.Folder", codec.create_json_object_without_null_fields({  }), remote_methods)
		Folder_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Folder)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Folder_by_registered_object.get(registered_object) or json_validation.reject("Folder")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list_page(M.Entry(endpoint), endpoint), callback) end,
			find_entry_by_name = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_entry_by_name", "reads", codec.text.write(argument, ""), codec.optional(M.Entry(endpoint)), callback) end,
			add_file = method_names["add_file"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_file", "changes", M.NewFile(endpoint).write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			add_file_in_chunks = method_names["add_file_in_chunks"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_file_in_chunks", "changes", M.NewFileMetadata(endpoint).write(argument, ""), M.NewFileWriter(endpoint), callback) end or nil,
			add_hard_link = method_names["add_hard_link"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_hard_link", "changes", M.NewHardLink(endpoint).write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			add_folder = method_names["add_folder"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_folder", "changes", codec.text.write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
			add_link = method_names["add_link"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_link", "changes", M.NewLink(endpoint).write(argument, ""), M.Link(endpoint), callback) end or nil,
			subscribe_to_changes = method_names["subscribe_to_changes"] and endpoint.subscribe_to_events and function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", codec.text, listener) end or nil,
		} --: is(remote_object, folder.Folder)
		Folder_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.EntryMoveRequest(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.EntryMoveRequest))
	local function write(value, path)
		--: is(value, folder.EntryMoveRequest)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "version_tag", json_field_value = codec.text.write(value.version_tag, path .. "/version_tag") }, { json_field_name = "destination_name", json_field_value = codec.text.write(value.destination_name, path .. "/destination_name") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.EntryMoveRequest)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), version_tag = codec.text.read(fields.version_tag), destination_name = codec.text.read(fields.destination_name) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.MovedEntry(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.MovedEntry))
	local function write(value, path)
		--: is(value, folder.MovedEntry)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "version_tag", json_field_value = codec.text.write(value.version_tag, path .. "/version_tag") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.MovedEntry)
		local fields = json_validation.expect_fields(value)
		return { name = codec.text.read(fields.name), version_tag = codec.text.read(fields.version_tag) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Subfolder(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.Subfolder))
	local function write(value, path)
		--: is(value, folder.Subfolder)
		--: is(path, String)
		--: returns(json.Json)
		local address = Subfolder_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "folder" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_if_empty_function = value.remove_if_empty
		if remove_if_empty_function then
			remote_methods["remove_if_empty"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(remove_if_empty_function, codec.no_value, result_path, callback)
			end }
		end
		local rename_function = value.rename
		if rename_function then
			remote_methods["rename"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return rename_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local move_to_function = value.move_to
		if move_to_function then
			remote_methods["move_to"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.EntryDestination(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return move_to_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local list_function = value.list
		remote_methods["list"] = { side_effects = "reads", item_method_name = "find_entry_by_name", call = function(_, result_path, callback)
			return codec.serve_call(list_function, codec.list_page(M.Entry(endpoint), endpoint), result_path, callback)
		end }
		local find_entry_by_name_function = value.find_entry_by_name
		remote_methods["find_entry_by_name"] = { side_effects = "reads", call = function(json_value, result_path, callback)
			local argument = codec.text.read(json_value)
			return codec.serve_call(function(on_result) return find_entry_by_name_function(argument, on_result) end, codec.optional(M.Entry(endpoint)), result_path, callback)
		end }
		local add_file_function = value.add_file
		if add_file_function then
			remote_methods["add_file"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewFile(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_file_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local add_file_in_chunks_function = value.add_file_in_chunks
		if add_file_in_chunks_function then
			remote_methods["add_file_in_chunks"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewFileMetadata(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_file_in_chunks_function(argument, on_result) end, M.NewFileWriter(endpoint), result_path, callback)
			end }
		end
		local add_hard_link_function = value.add_hard_link
		if add_hard_link_function then
			remote_methods["add_hard_link"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewHardLink(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_hard_link_function(argument, on_result) end, M.FileEntry(endpoint), result_path, callback)
			end }
		end
		local add_folder_function = value.add_folder
		if add_folder_function then
			remote_methods["add_folder"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return add_folder_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local add_link_function = value.add_link
		if add_link_function then
			remote_methods["add_link"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.NewLink(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return add_link_function(argument, on_result) end, M.Link(endpoint), result_path, callback)
			end }
		end
		local subscribe_to_changes_function = value.subscribe_to_changes
		if subscribe_to_changes_function then
			remote_methods["subscribe_to_changes"] = { side_effects = "reads", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(subscribe_to_changes_function, codec.text, result_path, callback) end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.Subfolder", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "folder" }, { json_field_name = "is_hidden", json_field_value = codec.optional(codec.boolean).write(value.is_hidden, path .. "/is_hidden") }, { json_field_name = "changed_at_unix_seconds", json_field_value = codec.optional(codec.number).write(value.changed_at_unix_seconds, path .. "/changed_at_unix_seconds") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } }), remote_methods)
		Subfolder_by_registered_object.set(registered_object, value)
		Folder_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Subfolder)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Subfolder_by_registered_object.get(registered_object) or json_validation.reject("Subfolder")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			discriminator = "folder",
			is_hidden = codec.optional(codec.boolean).read(fields.is_hidden),
			changed_at_unix_seconds = codec.optional(codec.number).read(fields.changed_at_unix_seconds),
			entity_tag = codec.text.read(fields.entity_tag),
			name = codec.text.read(fields.name),
			is_same_as = function(other) return codec.is_same_address(address, Subfolder_addresses.get(other)) end,
			has_same_path = function(other) return codec.is_same_address(address, Subfolder_addresses.get(other)) end,
			remove_if_empty = method_names["remove_if_empty"] and function(callback) return codec.call_remote_method(endpoint, address, "remove_if_empty", "can repeat", nil, codec.no_value, callback) end or nil,
			rename = method_names["rename"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "rename", "changes", codec.text.write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
			move_to = method_names["move_to"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "move_to", "changes", M.EntryDestination(endpoint).write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
			list = function(callback) return codec.call_remote_method(endpoint, address, "list", "reads", nil, codec.list_page(M.Entry(endpoint), endpoint), callback) end,
			find_entry_by_name = function(argument, callback) return codec.call_remote_method(endpoint, address, "find_entry_by_name", "reads", codec.text.write(argument, ""), codec.optional(M.Entry(endpoint)), callback) end,
			add_file = method_names["add_file"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_file", "changes", M.NewFile(endpoint).write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			add_file_in_chunks = method_names["add_file_in_chunks"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_file_in_chunks", "changes", M.NewFileMetadata(endpoint).write(argument, ""), M.NewFileWriter(endpoint), callback) end or nil,
			add_hard_link = method_names["add_hard_link"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_hard_link", "changes", M.NewHardLink(endpoint).write(argument, ""), M.FileEntry(endpoint), callback) end or nil,
			add_folder = method_names["add_folder"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_folder", "changes", codec.text.write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
			add_link = method_names["add_link"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "add_link", "changes", M.NewLink(endpoint).write(argument, ""), M.Link(endpoint), callback) end or nil,
			subscribe_to_changes = method_names["subscribe_to_changes"] and endpoint.subscribe_to_events and function(listener) return codec.subscribe_to_remote_events(endpoint, address, "subscribe_to_changes", codec.text, listener) end or nil,
		} --: is(remote_object, folder.Subfolder)
		Subfolder_addresses.set(remote_object, address)
		Folder_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, folder.Subfolder)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Link(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.Link))
	local function write(value, path)
		--: is(value, folder.Link)
		--: is(path, String)
		--: returns(json.Json)
		local address = Link_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "link" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.Link", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "link" }, { json_field_name = "is_hidden", json_field_value = codec.optional(codec.boolean).write(value.is_hidden, path .. "/is_hidden") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") }, { json_field_name = "link_target", json_field_value = codec.text.write(value.link_target, path .. "/link_target") } }), remote_methods)
		Link_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Link)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and Link_by_registered_object.get(registered_object) or json_validation.reject("Link")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			discriminator = "link",
			is_hidden = codec.optional(codec.boolean).read(fields.is_hidden),
			entity_tag = codec.text.read(fields.entity_tag),
			name = codec.text.read(fields.name),
			link_target = codec.text.read(fields.link_target),
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, folder.Link)
		Link_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, folder.Link)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.OtherEntry(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.OtherEntry))
	local function write(value, path)
		--: is(value, folder.OtherEntry)
		--: is(path, String)
		--: returns(json.Json)
		local address = OtherEntry_addresses.get(value)
		if address then return codec.create_json_reference(address, { { json_field_name = "discriminator", json_field_value = "other" } }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_function = value.remove
		if remove_function then
			remote_methods["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, result_path, callback)
				return codec.serve_call(remove_function, codec.no_value, result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.OtherEntry", codec.create_json_object_without_null_fields({ { json_field_name = "discriminator", json_field_value = "other" }, { json_field_name = "is_hidden", json_field_value = codec.optional(codec.boolean).write(value.is_hidden, path .. "/is_hidden") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") }, { json_field_name = "name", json_field_value = codec.text.write(value.name, path .. "/name") } }), remote_methods)
		OtherEntry_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.OtherEntry)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and OtherEntry_by_registered_object.get(registered_object) or json_validation.reject("OtherEntry")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			discriminator = "other",
			is_hidden = codec.optional(codec.boolean).read(fields.is_hidden),
			entity_tag = codec.text.read(fields.entity_tag),
			name = codec.text.read(fields.name),
			remove = method_names["remove"] and function(callback) return codec.call_remote_method(endpoint, address, "remove", "can repeat", nil, codec.no_value, callback) end or nil,
		} --: is(remote_object, folder.OtherEntry)
		OtherEntry_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value(value)
		--: is(value, folder.OtherEntry)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.Entry(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.Entry))
	local function write(value, path)
		--: is(value, folder.Entry)
		--: is(path, String)
		--: returns(json.Json)
		if value.discriminator == "file" then return M.FileEntry(endpoint).write(value, path) end
		if value.discriminator == "folder" then return M.Subfolder(endpoint).write(value, path) end
		if value.discriminator == "link" then return M.Link(endpoint).write(value, path) end
		return M.OtherEntry(endpoint).write(value, path)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Entry)
		local discriminator = json_validation.expect_text(json_validation.expect_fields(value).discriminator)
		if discriminator == "file" then return M.FileEntry(endpoint).read(value) end
		if discriminator == "folder" then return M.Subfolder(endpoint).read(value) end
		if discriminator == "link" then return M.Link(endpoint).read(value) end
		if discriminator == "other" then return M.OtherEntry(endpoint).read(value) end
		return json_validation.reject("Entry")
	end
	local function key_from_value(value)
		--: is(value, folder.Entry)
		--: returns(Optional(String))
		if value.discriminator == "file" then return M.FileEntry(endpoint).key_from_value(value) end
		if value.discriminator == "folder" then return M.Subfolder(endpoint).key_from_value(value) end
		if value.discriminator == "link" then return M.Link(endpoint).key_from_value(value) end
		return M.OtherEntry(endpoint).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.SubfolderOnlyFields(endpoint)
	--: is(endpoint, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.SubfolderOnlyFields))
	local function write(value, path)
		--: is(value, folder.SubfolderOnlyFields)
		--: is(path, String)
		--: returns(json.Json)
		local address = SubfolderOnlyFields_addresses.get(value)
		if address then return codec.create_json_reference(address, {  }) end
		local remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))
		local remove_if_empty_function = value.remove_if_empty
		if remove_if_empty_function then
			remote_methods["remove_if_empty"] = { side_effects = "can repeat", call = function(_, result_path, callback)
				return codec.serve_call(remove_if_empty_function, codec.no_value, result_path, callback)
			end }
		end
		local rename_function = value.rename
		if rename_function then
			remote_methods["rename"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = codec.text.read(json_value)
				return codec.serve_call(function(on_result) return rename_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local move_to_function = value.move_to
		if move_to_function then
			remote_methods["move_to"] = { side_effects = "changes", call = function(json_value, result_path, callback)
				local argument = M.EntryDestination(endpoint).read(json_value)
				return codec.serve_call(function(on_result) return move_to_function(argument, on_result) end, M.Subfolder(endpoint), result_path, callback)
			end }
		end
		local registered_object = endpoint.register_object(path, "folders.folder.SubfolderOnlyFields", codec.create_json_object_without_null_fields({ { json_field_name = "is_hidden", json_field_value = codec.optional(codec.boolean).write(value.is_hidden, path .. "/is_hidden") }, { json_field_name = "changed_at_unix_seconds", json_field_value = codec.optional(codec.number).write(value.changed_at_unix_seconds, path .. "/changed_at_unix_seconds") }, { json_field_name = "entity_tag", json_field_value = codec.text.write(value.entity_tag, path .. "/entity_tag") } }), remote_methods)
		SubfolderOnlyFields_by_registered_object.set(registered_object, value)
		return registered_object.object_json_value
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.SubfolderOnlyFields)
		local fields = json_validation.expect_fields(value)
		local address = json_validation.expect_text(fields.at)
		if json_validation.is_null_or_missing(fields.can) then
			local registered_object = endpoint.find_object(address)
			return registered_object and SubfolderOnlyFields_by_registered_object.get(registered_object) or json_validation.reject("SubfolderOnlyFields")
		end
		local method_names = codec.read_method_names(fields.can)
		local remote_object = {
			is_hidden = codec.optional(codec.boolean).read(fields.is_hidden),
			changed_at_unix_seconds = codec.optional(codec.number).read(fields.changed_at_unix_seconds),
			entity_tag = codec.text.read(fields.entity_tag),
			is_same_as = function(other) return codec.is_same_address(address, Subfolder_addresses.get(other)) end,
			has_same_path = function(other) return codec.is_same_address(address, Subfolder_addresses.get(other)) end,
			remove_if_empty = method_names["remove_if_empty"] and function(callback) return codec.call_remote_method(endpoint, address, "remove_if_empty", "can repeat", nil, codec.no_value, callback) end or nil,
			rename = method_names["rename"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "rename", "changes", codec.text.write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
			move_to = method_names["move_to"] and function(argument, callback) return codec.call_remote_method(endpoint, address, "move_to", "changes", M.EntryDestination(endpoint).write(argument, ""), M.Subfolder(endpoint), callback) end or nil,
		} --: is(remote_object, folder.SubfolderOnlyFields)
		SubfolderOnlyFields_addresses.set(remote_object, address)
		return remote_object
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

function M.FolderCopyOptions(_)
	--: is(_, codec.Endpoint)
	--: returns(codec.JsonCodec(folder.FolderCopyOptions))
	local function write(value, path)
		--: is(value, folder.FolderCopyOptions)
		--: is(path, String)
		--: returns(json.Json)
		return codec.create_json_object_without_null_fields({ { json_field_name = "max_total_bytes", json_field_value = codec.optional(codec.number).write(value.max_total_bytes, path .. "/max_total_bytes") }, { json_field_name = "max_concurrent_file_copies", json_field_value = codec.number.write(value.max_concurrent_file_copies, path .. "/max_concurrent_file_copies") }, { json_field_name = "should_skip_unreadable_files", json_field_value = codec.boolean.write(value.should_skip_unreadable_files, path .. "/should_skip_unreadable_files") } })
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.FolderCopyOptions)
		local fields = json_validation.expect_fields(value)
		return { max_total_bytes = codec.optional(codec.number).read(fields.max_total_bytes), max_concurrent_file_copies = codec.number.read(fields.max_concurrent_file_copies), should_skip_unreadable_files = codec.boolean.read(fields.should_skip_unreadable_files) }
	end
	local function key_from_value()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }
end

return M
