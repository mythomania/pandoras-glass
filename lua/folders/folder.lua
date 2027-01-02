-- Folders of any storage, and functions that work for all of them. Files are described in files.file.
--
-- Entries are snapshots. An operation on an entry applies to exactly the item that was returned, and fails with "NAME has changed since it
-- was loaded" if another item has its name now, or if the content of a file has changed. This also applies to entries that were found or
-- added. Looking up the name again before an operation loses this protection. Implementations document the remaining race conditions.
--
-- Names are byte strings without "/" and "\0", and not "", "." or "..". Storages with further restrictions fail with an error message.
local files = require("files.file")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: NewFile = { name = String, content = results.Content(String) }
-- size_bytes: nil if unknown. Some storages refuse that, because they have to send the size first.
--: NewFileMetadata = { name = String, size_bytes = Optional(Number) }
-- link_target: Relative to the folder that contains the link, or to the outermost folder if it starts with "/". It needn't exist.
--: NewLink = { name = String, link_target = String }
--: EntryDestination = { folder = Folder, name = String }
-- file: Must be in the same storage.
--: NewHardLink = { file = files.File, name = String }
--: NewFileWriter = results.ContentWriter(FileEntry)
-- is_hidden: Whether the system marks the entry as hidden, as Windows does; nil if it doesn't. Names that start with "." aren't marked.
-- entity_tag: Distinguishes the entry from others that may take its place, for code that only has the values, such as a web page.
--   "" if the server provides nothing to distinguish them; operations then apply to any entry of this type and name.
-- file: Changes made through this File or Files derived from it don't count as changes by others: remove, rename and move_to still work
--   afterwards, and return the current file. Implementations have to inform the FileEntry of each change.
-- has_same_path(other): Returns whether both are at the same path, whatever is there now.
-- known_hard_link_count: The number of hard links of the file, in any folder; nil if unknown. If there are several, file.replace is nil,
--   because it could only replace one of them.
-- remove: Removes this entry, which deletes the file if it was the only hard link.
-- rename, move_to: Atomic. Fail if the name exists. move_to fails for other storages; use move_file_by_copying for them.
-- break_hard_link: Gives this entry its own copy of the file.
local FileEntry = {} --: is_interface(FileEntry)
FileEntry.discriminator = {} --: is_interface_field(FileEntry.discriminator, "file")
FileEntry.is_hidden = {} --: is_interface_field(FileEntry.is_hidden, Optional(Boolean))
FileEntry.entity_tag = {} --: is_interface_field(FileEntry.entity_tag, String)
FileEntry.name = {} --: is_interface_field(FileEntry.name, results.Key(String))
FileEntry.file = {} --: is_interface_field(FileEntry.file, files.File)
function FileEntry.has_same_path(other_file_entry)
	--: is(other_file_entry, FileEntry)
	--: returns(Boolean)
end
FileEntry.known_hard_link_count = {} --: is_interface_field(FileEntry.known_hard_link_count, Optional(Number))
FileEntry.remove = {} --: is_interface_field(FileEntry.remove, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
FileEntry.rename = {} --: is_interface_field(FileEntry.rename, Optional(Function({ String, results.ResultCallback(FileEntry) }, { Operation })))
FileEntry.move_to = {} --: is_interface_field(FileEntry.move_to, Optional(Function({ EntryDestination, results.ResultCallback(FileEntry) }, { Operation })))
FileEntry.break_hard_link = {} --: is_interface_field(FileEntry.break_hard_link, Optional(Function({ results.ResultCallback(FileEntry) }, { Operation })))
-- list: Calls back with the direct entries, unordered, each name once.
-- find_entry_by_name(name, callback): Calls back with the current entry, or with nil if there is none.
-- add_file, add_file_in_chunks, add_hard_link, add_folder, add_link: Fail if the name exists. add_file_in_chunks is for large content.
-- subscribe_to_changes: Reports the names of direct entries that were added, changed or removed. Can report a change several times, and
--   also the temporary names of a NewFileWriter.
local Folder = {} --: is_interface(Folder)
function Folder.list(on_folder_list_result)
	--: is(on_folder_list_result, results.ResultCallback(results.ListPage(Entry)))
	--: returns(Operation)
end
function Folder.find_entry_by_name(folder_entry_name, on_folder_find_entry_by_name_result)
	--: is(folder_entry_name, results.Key(String))
	--: is(on_folder_find_entry_by_name_result, results.ResultCallback(Optional(Entry)))
	--: returns(Operation)
end
Folder.add_file = {} --: is_interface_field(Folder.add_file, Optional(Function({ NewFile, results.ResultCallback(FileEntry) }, { Operation })))
Folder.add_file_in_chunks = {} --: is_interface_field(Folder.add_file_in_chunks, Optional(Function({ NewFileMetadata, results.ResultCallback(NewFileWriter) }, { Operation })))
Folder.add_hard_link = {} --: is_interface_field(Folder.add_hard_link, Optional(Function({ NewHardLink, results.ResultCallback(FileEntry) }, { Operation })))
Folder.add_folder = {} --: is_interface_field(Folder.add_folder, Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })))
Folder.add_link = {} --: is_interface_field(Folder.add_link, Optional(Function({ NewLink, results.ResultCallback(Link) }, { Operation })))
Folder.subscribe_to_changes = {} --: is_interface_field(Folder.subscribe_to_changes, Optional(Function({ results.EventListener(String) }, { Operation })))
-- For moving many entries at once (move_entries in folders.disk_folder).
-- version_tag: From CompactListing; "" accepts any entry with this name, and "file" any file.
-- destination_name: "" keeps the name, and appends a number if it exists.
--: EntryMoveRequest = { name = String, version_tag = String, destination_name = String }
--: MovedEntry = { name = String, version_tag = String }
-- changed_at_unix_seconds: When an entry was last added, removed or renamed directly in this folder; nil if unknown.
-- is_same_as(other): Returns whether both are the same folder, even if it was renamed.
-- remove_if_empty: Fails if the folder isn't empty.
-- rename, move_to: As in FileEntry; the content moves too.
local Subfolder = {} --: is_interface(Subfolder)
Subfolder.discriminator = {} --: is_interface_field(Subfolder.discriminator, "folder")
Subfolder.is_hidden = {} --: is_interface_field(Subfolder.is_hidden, Optional(Boolean))
Subfolder.changed_at_unix_seconds = {} --: is_interface_field(Subfolder.changed_at_unix_seconds, Optional(Number))
Subfolder.entity_tag = {} --: is_interface_field(Subfolder.entity_tag, String)
Subfolder.name = {} --: is_interface_field(Subfolder.name, results.Key(String))
function Subfolder.is_same_as(other_subfolder)
	--: is(other_subfolder, Subfolder)
	--: returns(Boolean)
end
function Subfolder.has_same_path(other_subfolder)
	--: is(other_subfolder, Subfolder)
	--: returns(Boolean)
end
Subfolder.remove_if_empty = {} --: is_interface_field(Subfolder.remove_if_empty, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
Subfolder.rename = {} --: is_interface_field(Subfolder.rename, Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })))
Subfolder.move_to = {} --: is_interface_field(Subfolder.move_to, Optional(Function({ EntryDestination, results.ResultCallback(Subfolder) }, { Operation })))
Subfolder.list = Folder.list
Subfolder.find_entry_by_name = Folder.find_entry_by_name
Subfolder.add_file = Folder.add_file
Subfolder.add_file_in_chunks = Folder.add_file_in_chunks
Subfolder.add_hard_link = Folder.add_hard_link
Subfolder.add_folder = Folder.add_folder
Subfolder.add_link = Folder.add_link
Subfolder.subscribe_to_changes = Folder.subscribe_to_changes
--: extends(Subfolder, Folder)
-- link_target: As stored. Links are never followed.
local Link = {} --: is_interface(Link)
Link.discriminator = {} --: is_interface_field(Link.discriminator, "link")
Link.is_hidden = {} --: is_interface_field(Link.is_hidden, Optional(Boolean))
Link.entity_tag = {} --: is_interface_field(Link.entity_tag, String)
Link.name = {} --: is_interface_field(Link.name, results.Key(String))
Link.link_target = {} --: is_interface_field(Link.link_target, String)
Link.remove = {} --: is_interface_field(Link.remove, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
-- Anything else, such as a device.
local OtherEntry = {} --: is_interface(OtherEntry)
OtherEntry.discriminator = {} --: is_interface_field(OtherEntry.discriminator, "other")
OtherEntry.is_hidden = {} --: is_interface_field(OtherEntry.is_hidden, Optional(Boolean))
OtherEntry.entity_tag = {} --: is_interface_field(OtherEntry.entity_tag, String)
OtherEntry.name = {} --: is_interface_field(OtherEntry.name, results.Key(String))
OtherEntry.remove = {} --: is_interface_field(OtherEntry.remove, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
--: Entry = OneOf(FileEntry, Subfolder, Link, OtherEntry)
local SubfolderOnlyFields = {} --: is_interface(SubfolderOnlyFields)
SubfolderOnlyFields.is_hidden = Subfolder.is_hidden
SubfolderOnlyFields.changed_at_unix_seconds = Subfolder.changed_at_unix_seconds
SubfolderOnlyFields.entity_tag = Subfolder.entity_tag
SubfolderOnlyFields.is_same_as = Subfolder.is_same_as
SubfolderOnlyFields.has_same_path = Subfolder.has_same_path
SubfolderOnlyFields.remove_if_empty = Subfolder.remove_if_empty
SubfolderOnlyFields.rename = Subfolder.rename
SubfolderOnlyFields.move_to = Subfolder.move_to

-- find_name_error(name): Returns why a name isn't allowed, or nil if it is.
function M.find_name_error(name)
	--: is(name, String)
	--: returns(Optional(String))
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("%q isn't a valid name"):format(name) end
	return nil
end

function M.subfolder_from_folder(name, folder, subfolder_only_fields)
	--: is(name, String)
	--: is(folder, Folder)
	--: is(subfolder_only_fields, SubfolderOnlyFields)
	--: returns(Subfolder)
	return { discriminator = "folder", is_hidden = subfolder_only_fields.is_hidden, changed_at_unix_seconds = subfolder_only_fields.changed_at_unix_seconds, entity_tag = subfolder_only_fields.entity_tag, name = name, is_same_as = subfolder_only_fields.is_same_as, has_same_path = subfolder_only_fields.has_same_path, remove_if_empty = subfolder_only_fields.remove_if_empty, rename = subfolder_only_fields.rename, move_to = subfolder_only_fields.move_to,
		list = folder.list, find_entry_by_name = folder.find_entry_by_name, add_file = folder.add_file, add_file_in_chunks = folder.add_file_in_chunks, add_hard_link = folder.add_hard_link, add_folder = folder.add_folder, add_link = folder.add_link,
		subscribe_to_changes = folder.subscribe_to_changes }
end

-- is_link_target_outside(folder_path, link_target): Returns whether a link in this folder leads out of the outermost folder.
--   Absolute targets always do. Only compares the texts, so it doesn't notice if a part of the target is itself a link that leads out.
-- folder_path: Relative to the outermost folder: "" or "a/b".
function M.is_link_target_outside(folder_path, link_target)
	--: is(folder_path, String)
	--: is(link_target, String)
	--: returns(Boolean)
	if link_target:sub(1, 1) == "/" then return true end
	local depth = 0
	for _ in folder_path:gmatch("[^/]+") do depth = depth + 1 end
	for path_part in link_target:gmatch("[^/]+") do
		if path_part == ".." then depth = depth - 1 elseif path_part ~= "." then depth = depth + 1 end
		if depth < 0 then return true end
	end
	return false
end

local ADDING_UNSUPPORTED_MESSAGE = "nothing can be added there"


-- get_entry_by_name(folder, name, callback): Calls find_entry_by_name, but fails if there is no such entry.
function M.get_entry_by_name(folder, name, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(callback, results.ResultCallback(Entry))
	--: returns(Operation)
	return folder.find_entry_by_name(name, function(result)
		if result.discriminator ~= "done" then return callback(result) end
		local entry = result.value
		callback(entry and results.success(entry) or results.failed(name .. " doesn't exist"))
	end)
end

-- Copies the properties, the executable permission and the modification time. Calls continuation with what couldn't be copied.
local function copy_metadata(operation_sequence, source, destination, continuation)
	--: is(operation_sequence, results.OperationSequenceWithProgress)
	--: is(source, files.File)
	--: is(destination, files.File)
	--: is(continuation, Function({ List(results.DataLoss) }, {}))
	--: returns()
	local data_losses = {} --: is(data_losses, List(results.DataLoss))
	local function add_data_loss(lost_item_description, reason)
		--: is(lost_item_description, String); is(reason, String)
		--: returns()
		data_losses[#data_losses + 1] = { lost_item_description = lost_item_description, reason = reason }
	end
	-- Has to be last, because the other changes update the modification time.
	local function copy_modification_time()
		local changed_at_unix_seconds, set_changed_at = source.changed_at_unix_seconds, destination.set_changed_at
		if not changed_at_unix_seconds or not set_changed_at then return continuation(data_losses) end
		operation_sequence.set_current_operation(set_changed_at(changed_at_unix_seconds, function(result)
			if result.discriminator == "done" then return continuation(data_losses) end
			add_data_loss("the modification time", results.error_message_from_result(result))
			continuation(data_losses)
		end))
	end
	local function copy_executable_permission()
		if not source.is_program or destination.is_program then return copy_modification_time() end
		local set_is_program = destination.set_is_program
		if not set_is_program then
			add_data_loss("the executable permission", "not supported there")
			return copy_modification_time()
		end
		operation_sequence.set_current_operation(set_is_program(true, function(result)
			if result.discriminator == "done" then return copy_modification_time() end
			add_data_loss("the executable permission", results.error_message_from_result(result))
			copy_modification_time()
		end))
	end
	local list_properties = source.list_properties
	if not list_properties then return copy_executable_permission() end
	operation_sequence.set_current_operation(list_properties(function(result)
		if result.discriminator ~= "done" then
			add_data_loss("its properties", results.error_message_from_result(result))
			return copy_executable_permission()
		end
		local properties, copied_names = result.value, {}
		--: is(copied_names, Set(String))
		local index = 0
		local function copy_next_property()
			--: returns()
			index = index + 1
			local copied_property = properties[index]
			if not copied_property then return copy_executable_permission() end
			local name = copied_property.name
			local add_property = destination.set_property
			if copied_names[name] then add_property = destination.add_another_property end
			copied_names[name] = true
			if not add_property then
				add_data_loss("the property " .. name, "not supported there")
				return copy_next_property()
			end
			operation_sequence.set_current_operation(add_property(copied_property, function(add_result)
				if add_result.discriminator == "done" then return copy_next_property() end
				add_data_loss("the property " .. name, results.error_message_from_result(add_result))
				copy_next_property()
			end))
		end
		copy_next_property()
	end))
end

-- copy_file(file, destination, callback): Creates a new file with the same content, across storages too. Reports progress. The data losses
--   list metadata that couldn't be copied.
function M.copy_file(file, destination, callback)
	--: is(file, files.File)
	--: is(destination, EntryDestination)
	--: is(callback, results.ResultCallback(results.WithDataLosses(FileEntry)))
	--: returns(Operation)
	local operation_sequence, folder, name = results.create_operation_sequence_with_progress(), destination.folder, destination.name
	local function copy_metadata_and_finish(result)
		--: is(result, results.Result(FileEntry))
		if result.discriminator ~= "done" then return callback(result) end
		copy_metadata(operation_sequence, file, result.value.file, function(data_losses)
			-- Read again, so that it includes the metadata.
			operation_sequence.set_current_operation(M.get_entry_by_name(folder, name, function(entry_result)
				--: is(entry_result, results.Result(Entry))
				if entry_result.discriminator ~= "done" then return callback(entry_result) end
				local copy = entry_result.value
				if copy.discriminator ~= "file" or copy.file.size_bytes ~= result.value.file.size_bytes then return callback(results.failed(name .. " has changed since it was loaded")) end
				callback(results.success_with_data_losses(copy, data_losses))
			end))
		end)
	end
	--: is(copy_metadata_and_finish, results.ResultCallback(FileEntry))
	local add_file_in_chunks, add_file, size_bytes = folder.add_file_in_chunks, folder.add_file, file.size_bytes
	if add_file_in_chunks and not (add_file and size_bytes and size_bytes <= files.COPY_CHUNK_BYTES) then
		local write_operation = files.copy_content(file, function(writer_callback) return add_file_in_chunks({ name = name, size_bytes = size_bytes }, writer_callback) end, copy_metadata_and_finish)
		local follow_progress = write_operation.subscribe_to_progress
		if follow_progress then follow_progress(operation_sequence.report_progress) end
		operation_sequence.set_current_operation(write_operation)
	elseif add_file then
		operation_sequence.set_current_operation(file.read(function(content_result)
			if content_result.discriminator ~= "done" then return callback(content_result) end
			operation_sequence.set_current_operation(add_file({ name = name, content = content_result.value }, copy_metadata_and_finish))
		end))
	else operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = 1 }, function() callback(results.failed(ADDING_UNSUPPORTED_MESSAGE)) end)) end
	return operation_sequence.operation
end

-- move_file_by_copying(file_entry, destination, callback): Copies the file, then removes the original. Reports progress. If the removal
--   fails, both files exist, and the result is "failed" or "unclear".
function M.move_file_by_copying(file_entry, destination, callback)
	--: is(file_entry, FileEntry)
	--: is(destination, EntryDestination)
	--: is(callback, results.ResultCallback(results.WithDataLosses(FileEntry)))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence_with_progress()
	local copy_operation = M.copy_file(file_entry.file, destination, function(copy_result)
		if copy_result.discriminator ~= "done" then return callback(copy_result) end
		local remove = file_entry.remove
		if not remove then return callback(results.failed(file_entry.name .. " was copied, but the original can't be removed")) end
		operation_sequence.set_current_operation(remove(function(remove_result)
			if remove_result.discriminator == "done" then return callback(copy_result) end
			local error_message = file_entry.name .. " was copied, but the original wasn't removed: " .. results.error_message_from_result(remove_result)
			if remove_result.discriminator == "unclear" then callback({ discriminator = "unclear", error_message = error_message }) else callback(results.failed(error_message)) end
		end))
	end)
	local follow_progress = copy_operation.subscribe_to_progress
	if follow_progress then follow_progress(operation_sequence.report_progress) end
	operation_sequence.set_current_operation(copy_operation)
	return operation_sequence.operation
end

-- copy_folder(source_folder, destination, max_bytes, callback): Copies recursively and reports progress. The data losses list links that
--   the destination doesn't support or that lead out of the folder, special files, hard links, entries that couldn't be listed, and what
--   copy_file loses. A caller that removes the original afterwards has to keep it if there are any.
--   If it fails, the files that were already copied remain.
-- max_bytes: Fails if the files contain more than this in total. nil: no limit.
-- on_copy_found_in_source(): Called if the destination is inside of the source folder. The copy itself isn't copied then. Requires a
--   destination name that nothing in the source folder has, because storages can't always tell whether two folders are the same. nil: The
--   destination is never inside of the source folder.
function M.copy_folder(source_folder, destination, max_bytes, callback, on_copy_found_in_source)
	--: is(source_folder, Folder)
	--: is(destination, EntryDestination)
	--: is(max_bytes, Optional(Number))
	--: is(callback, results.ResultCallback(results.WithDataLosses(Subfolder)))
	--: is(on_copy_found_in_source, Optional(Function({}, {})))
	--: returns(Operation)
	local operation_sequence, data_losses, copied_file_count, copied_bytes = results.create_operation_sequence_with_progress(), {}, 0, 0
	--: is(data_losses, List(results.DataLoss))
	local function add_data_loss(lost_item_description, reason)
		--: is(lost_item_description, String); is(reason, String)
		--: returns()
		data_losses[#data_losses + 1] = { lost_item_description = lost_item_description, reason = reason }
	end
	-- Counts the bytes that are read, because sizes in archives can be wrong.
	local function limit_file_size(file)
		--: is(file, files.File)
		--: returns(files.File)
		if not max_bytes then return file end
		local max_total_bytes = max_bytes
		local function read_part(range, part_callback)
			--: is(range, files.Range)
			--: is(part_callback, results.ResultCallback(String))
			--: returns(Operation)
			return file.read_part(range, function(part_result)
				if part_result.discriminator == "done" and copied_bytes + range.from_byte + #part_result.value > max_total_bytes then return part_callback(results.failed(("it contains more than %.0f bytes"):format(max_total_bytes))) end
				part_callback(part_result)
			end)
		end
		-- size_bytes is nil, so that the file is copied in chunks.
		local limited_file = { is_same_as = file.is_same_as, size_bytes = nil, changed_at_unix_seconds = file.changed_at_unix_seconds, is_program = file.is_program, data_losses_on_change = {}, list_properties = file.list_properties, read_part = read_part, read = file.read } --: is(limited_file, files.File)
		limited_file.read = function(content_callback) return files.read_whole_file(limited_file, content_callback) end
		return limited_file
	end
	local function copy_entries(source, target_folder, relative_path, continuation)
		--: is(source, Folder)
		--: is(target_folder, Folder)
		--: is(relative_path, String)
		--: is(continuation, Function({}, {}))
		--: returns()
		operation_sequence.set_current_operation(results.list_all_with_data_losses(source.list, function(result)
			--: is(result, results.Result(results.WithDataLosses(List(Entry))))
			if result.discriminator ~= "done" then return callback(result) end
			for _, data_loss in ipairs(result.value.data_losses) do add_data_loss(relative_path .. data_loss.lost_item_description, data_loss.reason) end
			local remaining_entries = result.value.value
			local function copy_next_entry()
				--: returns()
				if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
				local entry = table.remove(remaining_entries)
				if not entry then return continuation() end
				local name = entry.name
				if entry.discriminator == "folder" and on_copy_found_in_source and name == destination.name then
					on_copy_found_in_source()
					copy_next_entry()
				elseif entry.discriminator == "folder" then
					local add_folder = target_folder.add_folder
					if not add_folder then return callback(results.failed(ADDING_UNSUPPORTED_MESSAGE)) end
					operation_sequence.set_current_operation(add_folder(name, function(subfolder_result)
						if subfolder_result.discriminator ~= "done" then return callback(subfolder_result) end
						copy_entries(entry, subfolder_result.value, relative_path .. name .. "/", copy_next_entry)
					end))
				elseif entry.discriminator == "file" then
					operation_sequence.set_current_operation(M.copy_file(limit_file_size(entry.file), { folder = target_folder, name = name }, function(copy_result)
						-- Names the file, since there can be thousands.
						if copy_result.discriminator == "failed" then return callback(results.failed(relative_path .. name .. ": " .. copy_result.error_message)) end
						if copy_result.discriminator ~= "done" then return callback(copy_result) end
						copied_file_count = copied_file_count + 1
						copied_bytes = copied_bytes + (copy_result.value.value.file.size_bytes or 0)
						if (entry.known_hard_link_count or 1) > 1 then add_data_loss(relative_path .. name .. ": its hard links", "each was copied as a separate file") end
						for _, data_loss in ipairs(copy_result.value.data_losses) do add_data_loss(relative_path .. name .. ": " .. data_loss.lost_item_description, data_loss.reason) end
						operation_sequence.report_progress({ completed_count = copied_file_count, total_count = nil, unit = "files" })
						copy_next_entry()
					end))
				elseif entry.discriminator == "link" then
					local add_link = target_folder.add_link
					if not add_link or M.is_link_target_outside(relative_path, entry.link_target) then
						add_data_loss(relative_path .. name, add_link and "it points outside of the copied folder" or "links aren't supported there")
						return copy_next_entry()
					end
					operation_sequence.set_current_operation(add_link({ name = name, link_target = entry.link_target }, function(link_result)
						if link_result.discriminator ~= "done" then return callback(link_result) end
						copy_next_entry()
					end))
				else
					add_data_loss(relative_path .. name, "it's neither a file, a folder nor a link")
					copy_next_entry()
				end
			end
			copy_next_entry()
		end))
	end
	local add_destination_folder = destination.folder.add_folder
	operation_sequence.set_current_operation(source_folder.list(function(first_page_result)
		--: is(first_page_result, results.Result(results.ListPage(Entry)))
		if first_page_result.discriminator ~= "done" then return callback(first_page_result) end
		if not add_destination_folder then return callback(results.failed(ADDING_UNSUPPORTED_MESSAGE)) end
		operation_sequence.set_current_operation(add_destination_folder(destination.name, function(subfolder_result)
			if subfolder_result.discriminator ~= "done" then return callback(subfolder_result) end
			copy_entries(source_folder, subfolder_result.value, "", function() callback(results.success_with_data_losses(subfolder_result.value, data_losses)) end)
		end))
	end))
	return operation_sequence.operation
end

-- remove_with_contents(subfolder, callback): Removes recursively. Stops at the first failure; what was already removed stays removed.
--   Removes the current content, so if the entity_tag is "", this can be the content of a different folder.
function M.remove_with_contents(subfolder, callback)
	--: is(subfolder, Subfolder)
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(subfolder.list, function(entries_result)
		--: is(entries_result, results.Result(List(Entry)))
		if entries_result.discriminator ~= "done" then return callback(entries_result) end
		local remaining_entries = entries_result.value
		local function remove_next(result)
			--: is(result, results.Result(NoValue))
			if result.discriminator ~= "done" then return callback(result) end
			local entry = table.remove(remaining_entries)
			local remove = nil
			--: is(remove, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
			if not entry then
				remove = subfolder.remove_if_empty
				if remove then return operation_sequence.set_current_operation(remove(callback)) end
			elseif entry.discriminator == "folder" then return operation_sequence.set_current_operation(M.remove_with_contents(entry, remove_next))
			elseif entry.discriminator == "file" then remove = entry.remove
			elseif entry.discriminator == "link" then remove = entry.remove
			else remove = entry.remove end
			if not remove then return callback(results.failed("nothing can be removed there")) end
			operation_sequence.set_current_operation(remove(remove_next))
		end
		--: is(remove_next, results.ResultCallback(NoValue))
		remove_next(results.success_without_value)
	end))
	return operation_sequence.operation
end

-- get_entry_if_unchanged(folder, name, expected_entity_tag, callback): Calls get_entry_by_name, but fails if the entity tag differs.
-- expected_entity_tag: nil accepts any entry.
function M.get_entry_if_unchanged(folder, name, expected_entity_tag, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(expected_entity_tag, Optional(String))
	--: is(callback, results.ResultCallback(Entry))
	--: returns(Operation)
	return M.get_entry_by_name(folder, name, function(result)
		if result.discriminator == "done" and expected_entity_tag and result.value.entity_tag ~= expected_entity_tag then return callback(results.failed(name .. " has changed since it was loaded")) end
		callback(result)
	end)
end

local function remove_requested_entry(request_entry, callback)
	--: is(request_entry, Function({ results.ResultCallback(Entry) }, { Operation }))
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(request_entry(function(result)
		if result.discriminator ~= "done" then return callback(result) end
		local entry, remove = result.value, nil
		--: is(remove, Optional(Function({ results.ResultCallback(NoValue) }, { Operation })))
		if entry.discriminator == "folder" then return operation_sequence.set_current_operation(M.remove_with_contents(entry, callback))
		elseif entry.discriminator == "file" then remove = entry.remove
		elseif entry.discriminator == "link" then remove = entry.remove
		else remove = entry.remove end
		if not remove then return callback(results.failed("nothing can be removed there")) end
		operation_sequence.set_current_operation(remove(callback))
	end))
	return operation_sequence.operation
end

-- remove_entry_with_contents_if_unchanged(folder, name, expected_entity_tag, callback): Like get_entry_if_unchanged, but removes the entry,
--   and folders recursively. Always requires the entity tag, because the name alone can belong to a different entry by now.
function M.remove_entry_with_contents_if_unchanged(folder, name, expected_entity_tag, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(expected_entity_tag, String)
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	return remove_requested_entry(function(on_entry) return M.get_entry_if_unchanged(folder, name, expected_entity_tag, on_entry) end, callback)
end

-- remove_entry_with_contents_by_name(folder, name, callback): Removes whatever has this name now, and folders recursively. Only for
--   folders whose entries have no entity tag.
function M.remove_entry_with_contents_by_name(folder, name, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	return remove_requested_entry(function(on_entry) return M.get_entry_by_name(folder, name, on_entry) end, callback)
end

M.FileEntry, M.Folder, M.Subfolder, M.Link, M.OtherEntry, M.SubfolderOnlyFields = FileEntry, Folder, Subfolder, Link, OtherEntry, SubfolderOnlyFields
M.folder_interface_function_effects = {
	[FileEntry.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[FileEntry.break_hard_link] = { is_safe_to_repeat = true },
	[Folder.list] = { changes_nothing_observable = true },
	[Folder.find_entry_by_name] = { changes_nothing_observable = true },
	[Folder.subscribe_to_changes] = { changes_nothing_observable = true },
	[Subfolder.remove_if_empty] = { is_safe_to_repeat = true },
	[Link.remove] = { is_safe_to_repeat = true },
	[OtherEntry.remove] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
}
--: is(M.folder_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
