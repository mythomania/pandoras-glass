-- From lua/folders/folder.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.
local carried = require("web.codec")
local folder = require("folders.folder")
local json = require("web.json")
local values = require("web.argument_validation")
local weak = require("web.weak_map")
local file_codec = require("files.file_codec")

-- Another one if the types are others, so that nothing old is read as something new.
local VERSION = "87003366"
local M = {}
-- What each thing is that was given out, by its Entry; and in the page, where each came from.
local NewFileWriting_of = weak.create() --: is(NewFileWriting_of, weak.WeakTable(carried.RegisteredObject, folder.NewFileWriter))
local NewFileWriting_at = weak.create() --: is(NewFileWriting_at, weak.WeakTable(folder.NewFileWriter, String))
local PlacedFile_of = weak.create() --: is(PlacedFile_of, weak.WeakTable(carried.RegisteredObject, folder.FileEntry))
local PlacedFile_at = weak.create() --: is(PlacedFile_at, weak.WeakTable(folder.FileEntry, String))
local Folder_of = weak.create() --: is(Folder_of, weak.WeakTable(carried.RegisteredObject, folder.Folder))
local Folder_at = weak.create() --: is(Folder_at, weak.WeakTable(folder.Folder, String))
local Subfolder_of = weak.create() --: is(Subfolder_of, weak.WeakTable(carried.RegisteredObject, folder.Subfolder))
local Subfolder_at = weak.create() --: is(Subfolder_at, weak.WeakTable(folder.Subfolder, String))
local Link_of = weak.create() --: is(Link_of, weak.WeakTable(carried.RegisteredObject, folder.Link))
local Link_at = weak.create() --: is(Link_at, weak.WeakTable(folder.Link, String))
local OtherEntry_of = weak.create() --: is(OtherEntry_of, weak.WeakTable(carried.RegisteredObject, folder.OtherEntry))
local OtherEntry_at = weak.create() --: is(OtherEntry_at, weak.WeakTable(folder.OtherEntry, String))
local SubfolderOnlyFields_of = weak.create() --: is(SubfolderOnlyFields_of, weak.WeakTable(carried.RegisteredObject, folder.SubfolderOnlyFields))
local SubfolderOnlyFields_at = weak.create() --: is(SubfolderOnlyFields_at, weak.WeakTable(folder.SubfolderOnlyFields, String))

function M.NewFile(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.NewFile))
	local function write(value, way)
		--: is(value, folder.NewFile)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("content", carried.content.write(value.content, way .. "/content")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFile)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), content = carried.content.read(f.content) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ComingFile(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.NewFileMetadata))
	local function write(value, way)
		--: is(value, folder.NewFileMetadata)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("size_bytes", carried.optional(carried.number).write(value.size_bytes, way .. "/size_bytes")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFileMetadata)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), size_bytes = carried.optional(carried.number).read(f.size_bytes) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewLink(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.NewLink))
	local function write(value, way)
		--: is(value, folder.NewLink)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("link_target", carried.text.write(value.link_target, way .. "/link_target")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewLink)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), link_target = carried.text.read(f.link_target) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.EntryDestination(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.EntryDestination))
	local function write(value, way)
		--: is(value, folder.EntryDestination)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("folder", M.Folder(side).write(value.folder, way .. "/folder")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.EntryDestination)
		local f = values.expect_fields(value)
		return { folder = M.Folder(side).read(f.folder), name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewPlaceOfFile(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.NewHardLink))
	local function write(value, way)
		--: is(value, folder.NewHardLink)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewHardLink)
		local f = values.expect_fields(value)
		return { file = file_codec.File(side).read(f.file), name = carried.text.read(f.name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.NewFileWriting(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.NewFileWriter))
	local function write(value, way)
		--: is(value, folder.NewFileWriter)
		--: is(way, String)
		--: returns(String)
		local at = NewFileWriting_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_write = value.write
		calls["write"] = { side_effects = "changes", call = function(given, own_way, hear)
			local own_given = carried.content.read(given)
			return carried.serve_call(function(told) return own_write(own_given, told) end, carried.no_value, own_way, hear)
		end }
		local own_finish = value.finish
		calls["finish"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_finish, M.PlacedFile(side), own_way, hear)
		end }
		local own_cancel = value.cancel
		calls["cancel"] = { side_effects = "changes", call = function(_, own_way, hear)
			return carried.serve_call(own_cancel, carried.no_value, own_way, hear)
		end }
		local entry = side.register_object(way, "folders.folder.NewFileWriting", carried.join_fields({  }), calls)
		NewFileWriting_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.NewFileWriter)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and NewFileWriting_of.get(entry) or values.reject("NewFileWriting")
		end
		local own = {
			write = function(given, told) return carried.call_remote_method(side, at, "write", "changes", carried.content.write(given, ""), carried.no_value, told) end,
			finish = function(told) return carried.call_remote_method(side, at, "finish", "changes", nil, M.PlacedFile(side), told) end,
			cancel = function(told) return carried.call_remote_method(side, at, "cancel", "changes", nil, carried.no_value, told) end,
		} --: is(own, folder.NewFileWriter)
		NewFileWriting_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.PlacedFile(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.FileEntry))
	local function write(value, way)
		--: is(value, folder.FileEntry)
		--: is(way, String)
		--: returns(String)
		local at = PlacedFile_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"file\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_rename(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.EntryDestination(side).read(given)
				return carried.serve_call(function(told) return own_move_to(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_make_separate = value.break_hard_link
		if own_make_separate then
			calls["make_separate"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_make_separate, M.PlacedFile(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "folders.folder.PlacedFile", carried.join_fields({ carried.serialize_field("discriminator", "\"file\""), carried.serialize_field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.serialize_field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("file", file_codec.File(side).write(value.file, way .. "/file")), carried.serialize_field("count_places", carried.optional(carried.number).write(value.known_hard_link_count, way .. "/count_places")) }), calls)
		PlacedFile_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.FileEntry)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and PlacedFile_of.get(entry) or values.reject("PlacedFile")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			discriminator = "file",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			entity_tag = carried.text.read(f.entity_tag),
			name = carried.text.read(f.name),
			file = file_codec.File(side).read(f.file),
			has_same_path = function(other) return carried.is_same_address(at, PlacedFile_at.get(other)) end,
			known_hard_link_count = carried.optional(carried.number).read(f.count_places),
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.call_remote_method(side, at, "rename", "changes", carried.text.write(given, ""), M.PlacedFile(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.call_remote_method(side, at, "move_to", "changes", M.EntryDestination(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			break_hard_link = can["make_separate"] and function(told) return carried.call_remote_method(side, at, "make_separate", "can repeat", nil, M.PlacedFile(side), told) end or nil,
		} --: is(own, folder.FileEntry)
		PlacedFile_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, folder.FileEntry)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Folder(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.Folder))
	local function write(value, way)
		--: is(value, folder.Folder)
		--: is(way, String)
		--: returns(String)
		local at = Folder_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_list = value.list
		calls["list"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
			return carried.serve_call(own_list, carried.list_page(M.Entry(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_find_one(own_given, told) end, carried.optional(M.Entry(side)), own_way, hear)
		end }
		local own_add_file = value.add_file
		if own_add_file then
			calls["add_file"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.serve_call(function(told) return own_add_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_file_in_pieces = value.add_file_in_chunks
		if own_add_file_in_pieces then
			calls["add_file_in_pieces"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.ComingFile(side).read(given)
				return carried.serve_call(function(told) return own_add_file_in_pieces(own_given, told) end, M.NewFileWriting(side), own_way, hear)
			end }
		end
		local own_add_same_file = value.add_hard_link
		if own_add_same_file then
			calls["add_same_file"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlaceOfFile(side).read(given)
				return carried.serve_call(function(told) return own_add_same_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_folder = value.add_folder
		if own_add_folder then
			calls["add_folder"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_add_folder(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_add_link = value.add_link
		if own_add_link then
			calls["add_link"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewLink(side).read(given)
				return carried.serve_call(function(told) return own_add_link(own_given, told) end, M.Link(side), own_way, hear)
			end }
		end
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow_changes, carried.text, own_way, hear) end }
		end
		local entry = side.register_object(way, "folders.folder.Folder", carried.join_fields({  }), calls)
		Folder_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Folder)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Folder_of.get(entry) or values.reject("Folder")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			list = function(told) return carried.call_remote_method(side, at, "list", "reads", nil, carried.list_page(M.Entry(side), side), told) end,
			find_one = function(given, told) return carried.call_remote_method(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Entry(side)), told) end,
			add_file = can["add_file"] and function(given, told) return carried.call_remote_method(side, at, "add_file", "changes", M.NewFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_file_in_chunks = can["add_file_in_pieces"] and function(given, told) return carried.call_remote_method(side, at, "add_file_in_pieces", "changes", M.ComingFile(side).write(given, ""), M.NewFileWriting(side), told) end or nil,
			add_hard_link = can["add_same_file"] and function(given, told) return carried.call_remote_method(side, at, "add_same_file", "changes", M.NewPlaceOfFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_folder = can["add_folder"] and function(given, told) return carried.call_remote_method(side, at, "add_folder", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			add_link = can["add_link"] and function(given, told) return carried.call_remote_method(side, at, "add_link", "changes", M.NewLink(side).write(given, ""), M.Link(side), told) end or nil,
			follow_changes = can["follow_changes"] and side.subscribe_to_events and function(follower) return carried.subscribe_to_remote_events(side, at, "follow_changes", carried.text, follower) end or nil,
		} --: is(own, folder.Folder)
		Folder_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.ToMove(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.EntryMoveRequest))
	local function write(value, way)
		--: is(value, folder.EntryMoveRequest)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("version_tag", carried.text.write(value.version_tag, way .. "/version_tag")), carried.serialize_field("to_name", carried.text.write(value.destination_name, way .. "/to_name")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.EntryMoveRequest)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), version_tag = carried.text.read(f.version_tag), destination_name = carried.text.read(f.to_name) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.MovedItem(_)
	--: is(_, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.MovedEntry))
	local function write(value, way)
		--: is(value, folder.MovedEntry)
		--: is(way, String)
		--: returns(String)
		return "{" .. carried.join_fields({ carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("version_tag", carried.text.write(value.version_tag, way .. "/version_tag")) }) .. "}"
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.MovedEntry)
		local f = values.expect_fields(value)
		return { name = carried.text.read(f.name), version_tag = carried.text.read(f.version_tag) }
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Subfolder(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.Subfolder))
	local function write(value, way)
		--: is(value, folder.Subfolder)
		--: is(way, String)
		--: returns(String)
		local at = Subfolder_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"folder\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove_if_empty = value.remove_if_empty
		if own_remove_if_empty then
			calls["remove_if_empty"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_remove_if_empty, carried.no_value, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_rename(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.EntryDestination(side).read(given)
				return carried.serve_call(function(told) return own_move_to(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_list = value.list
		calls["list"] = { side_effects = "reads", item_method_name = "find_one", call = function(_, own_way, hear)
			return carried.serve_call(own_list, carried.list_page(M.Entry(side), side), own_way, hear)
		end }
		local own_find_one = value.find_one
		calls["find_one"] = { side_effects = "reads", call = function(given, own_way, hear)
			local own_given = carried.text.read(given)
			return carried.serve_call(function(told) return own_find_one(own_given, told) end, carried.optional(M.Entry(side)), own_way, hear)
		end }
		local own_add_file = value.add_file
		if own_add_file then
			calls["add_file"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewFile(side).read(given)
				return carried.serve_call(function(told) return own_add_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_file_in_pieces = value.add_file_in_chunks
		if own_add_file_in_pieces then
			calls["add_file_in_pieces"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.ComingFile(side).read(given)
				return carried.serve_call(function(told) return own_add_file_in_pieces(own_given, told) end, M.NewFileWriting(side), own_way, hear)
			end }
		end
		local own_add_same_file = value.add_hard_link
		if own_add_same_file then
			calls["add_same_file"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewPlaceOfFile(side).read(given)
				return carried.serve_call(function(told) return own_add_same_file(own_given, told) end, M.PlacedFile(side), own_way, hear)
			end }
		end
		local own_add_folder = value.add_folder
		if own_add_folder then
			calls["add_folder"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_add_folder(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_add_link = value.add_link
		if own_add_link then
			calls["add_link"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.NewLink(side).read(given)
				return carried.serve_call(function(told) return own_add_link(own_given, told) end, M.Link(side), own_way, hear)
			end }
		end
		local own_follow_changes = value.follow_changes
		if own_follow_changes then
			calls["follow_changes"] = { side_effects = "reads", call = carried.reject_subscription_only_call, subscribe_to_events = function(own_way, hear) return carried.serve_subscription(own_follow_changes, carried.text, own_way, hear) end }
		end
		local entry = side.register_object(way, "folders.folder.Subfolder", carried.join_fields({ carried.serialize_field("discriminator", "\"folder\""), carried.serialize_field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.serialize_field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.serialize_field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		Subfolder_of.set(entry, value)
		Folder_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Subfolder)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Subfolder_of.get(entry) or values.reject("Subfolder")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			discriminator = "folder",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			entity_tag = carried.text.read(f.entity_tag),
			name = carried.text.read(f.name),
			is_same_as = function(other) return carried.is_same_address(at, Subfolder_at.get(other)) end,
			has_same_path = function(other) return carried.is_same_address(at, Subfolder_at.get(other)) end,
			remove_if_empty = can["remove_if_empty"] and function(told) return carried.call_remote_method(side, at, "remove_if_empty", "can repeat", nil, carried.no_value, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.call_remote_method(side, at, "rename", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.call_remote_method(side, at, "move_to", "changes", M.EntryDestination(side).write(given, ""), M.Subfolder(side), told) end or nil,
			list = function(told) return carried.call_remote_method(side, at, "list", "reads", nil, carried.list_page(M.Entry(side), side), told) end,
			find_one = function(given, told) return carried.call_remote_method(side, at, "find_one", "reads", carried.text.write(given, ""), carried.optional(M.Entry(side)), told) end,
			add_file = can["add_file"] and function(given, told) return carried.call_remote_method(side, at, "add_file", "changes", M.NewFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_file_in_chunks = can["add_file_in_pieces"] and function(given, told) return carried.call_remote_method(side, at, "add_file_in_pieces", "changes", M.ComingFile(side).write(given, ""), M.NewFileWriting(side), told) end or nil,
			add_hard_link = can["add_same_file"] and function(given, told) return carried.call_remote_method(side, at, "add_same_file", "changes", M.NewPlaceOfFile(side).write(given, ""), M.PlacedFile(side), told) end or nil,
			add_folder = can["add_folder"] and function(given, told) return carried.call_remote_method(side, at, "add_folder", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			add_link = can["add_link"] and function(given, told) return carried.call_remote_method(side, at, "add_link", "changes", M.NewLink(side).write(given, ""), M.Link(side), told) end or nil,
			follow_changes = can["follow_changes"] and side.subscribe_to_events and function(follower) return carried.subscribe_to_remote_events(side, at, "follow_changes", carried.text, follower) end or nil,
		} --: is(own, folder.Subfolder)
		Subfolder_at.set(own, at)
		Folder_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, folder.Subfolder)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Link(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.Link))
	local function write(value, way)
		--: is(value, folder.Link)
		--: is(way, String)
		--: returns(String)
		local at = Link_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"link\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "folders.folder.Link", carried.join_fields({ carried.serialize_field("discriminator", "\"link\""), carried.serialize_field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.serialize_field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")), carried.serialize_field("link_target", carried.text.write(value.link_target, way .. "/link_target")) }), calls)
		Link_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Link)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and Link_of.get(entry) or values.reject("Link")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			discriminator = "link",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			entity_tag = carried.text.read(f.entity_tag),
			name = carried.text.read(f.name),
			link_target = carried.text.read(f.link_target),
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, folder.Link)
		Link_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, folder.Link)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.OtherEntry(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.OtherEntry))
	local function write(value, way)
		--: is(value, folder.OtherEntry)
		--: is(way, String)
		--: returns(String)
		local at = OtherEntry_at.get(value)
		if at then return carried.serialize_reference(at, { carried.serialize_field("discriminator", "\"other\"") }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove = value.remove
		if own_remove then
			calls["remove"] = { side_effects = "can repeat", can_destroy_data = true, call = function(_, own_way, hear)
				return carried.serve_call(own_remove, carried.no_value, own_way, hear)
			end }
		end
		local entry = side.register_object(way, "folders.folder.OtherEntry", carried.join_fields({ carried.serialize_field("discriminator", "\"other\""), carried.serialize_field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.serialize_field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")), carried.serialize_field("name", carried.text.write(value.name, way .. "/name")) }), calls)
		OtherEntry_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.OtherEntry)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and OtherEntry_of.get(entry) or values.reject("OtherEntry")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			discriminator = "other",
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			entity_tag = carried.text.read(f.entity_tag),
			name = carried.text.read(f.name),
			remove = can["remove"] and function(told) return carried.call_remote_method(side, at, "remove", "can repeat", nil, carried.no_value, told) end or nil,
		} --: is(own, folder.OtherEntry)
		OtherEntry_at.set(own, at)
		return own
	end
	local function key(value)
		--: is(value, folder.OtherEntry)
		--: returns(Optional(String))
		return value.name
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.Entry(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.Entry))
	local function write(value, way)
		--: is(value, folder.Entry)
		--: is(way, String)
		--: returns(String)
		if value.discriminator == "file" then return M.PlacedFile(side).write(value, way) end
		if value.discriminator == "folder" then return M.Subfolder(side).write(value, way) end
		if value.discriminator == "link" then return M.Link(side).write(value, way) end
		return M.OtherEntry(side).write(value, way)
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.Entry)
		local which = values.expect_text(values.expect_fields(value).discriminator)
		if which == "file" then return M.PlacedFile(side).read(value) end
		if which == "folder" then return M.Subfolder(side).read(value) end
		if which == "link" then return M.Link(side).read(value) end
		if which == "other" then return M.OtherEntry(side).read(value) end
		return values.reject("Entry")
	end
	local function key(value)
		--: is(value, folder.Entry)
		--: returns(Optional(String))
		if value.discriminator == "file" then return M.PlacedFile(side).key_from_value(value) end
		if value.discriminator == "folder" then return M.Subfolder(side).key_from_value(value) end
		if value.discriminator == "link" then return M.Link(side).key_from_value(value) end
		return M.OtherEntry(side).key_from_value(value)
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

function M.SubfolderOnlyFields(side)
	--: is(side, carried.Endpoint)
	--: returns(carried.JsonCodec(folder.SubfolderOnlyFields))
	local function write(value, way)
		--: is(value, folder.SubfolderOnlyFields)
		--: is(way, String)
		--: returns(String)
		local at = SubfolderOnlyFields_at.get(value)
		if at then return carried.serialize_reference(at, {  }) end
		local calls = {} --: is(calls, Map(String, carried.RemoteMethod))
		local own_remove_if_empty = value.remove_if_empty
		if own_remove_if_empty then
			calls["remove_if_empty"] = { side_effects = "can repeat", call = function(_, own_way, hear)
				return carried.serve_call(own_remove_if_empty, carried.no_value, own_way, hear)
			end }
		end
		local own_rename = value.rename
		if own_rename then
			calls["rename"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = carried.text.read(given)
				return carried.serve_call(function(told) return own_rename(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local own_move_to = value.move_to
		if own_move_to then
			calls["move_to"] = { side_effects = "changes", call = function(given, own_way, hear)
				local own_given = M.EntryDestination(side).read(given)
				return carried.serve_call(function(told) return own_move_to(own_given, told) end, M.Subfolder(side), own_way, hear)
			end }
		end
		local entry = side.register_object(way, "folders.folder.SubfolderOnlyFields", carried.join_fields({ carried.serialize_field("is_hidden", carried.optional(carried.boolean).write(value.is_hidden, way .. "/is_hidden")), carried.serialize_field("changed_at_unix_seconds", carried.optional(carried.number).write(value.changed_at_unix_seconds, way .. "/changed_at_unix_seconds")), carried.serialize_field("entity_tag", carried.text.write(value.entity_tag, way .. "/entity_tag")) }), calls)
		SubfolderOnlyFields_of.set(entry, value)
		return entry.object_json
	end
	local function read(value)
		--: is(value, Optional(json.Json))
		--: returns(folder.SubfolderOnlyFields)
		local f = values.expect_fields(value)
		local at = values.expect_text(f.at)
		if values.is_null_or_missing(f.can) then
			local entry = side.find_object(at)
			return entry and SubfolderOnlyFields_of.get(entry) or values.reject("SubfolderOnlyFields")
		end
		local can = carried.read_method_names(f.can)
		local own = {
			is_hidden = carried.optional(carried.boolean).read(f.is_hidden),
			changed_at_unix_seconds = carried.optional(carried.number).read(f.changed_at_unix_seconds),
			entity_tag = carried.text.read(f.entity_tag),
			is_same_as = function(other) return carried.is_same_address(at, Subfolder_at.get(other)) end,
			has_same_path = function(other) return carried.is_same_address(at, Subfolder_at.get(other)) end,
			remove_if_empty = can["remove_if_empty"] and function(told) return carried.call_remote_method(side, at, "remove_if_empty", "can repeat", nil, carried.no_value, told) end or nil,
			rename = can["rename"] and function(given, told) return carried.call_remote_method(side, at, "rename", "changes", carried.text.write(given, ""), M.Subfolder(side), told) end or nil,
			move_to = can["move_to"] and function(given, told) return carried.call_remote_method(side, at, "move_to", "changes", M.EntryDestination(side).write(given, ""), M.Subfolder(side), told) end or nil,
		} --: is(own, folder.SubfolderOnlyFields)
		SubfolderOnlyFields_at.set(own, at)
		return own
	end
	local function key()
		--: returns(Optional(String))
		return nil
	end
	return { write = write, read = read, key_from_value = key, types_hash = VERSION }
end

return M
