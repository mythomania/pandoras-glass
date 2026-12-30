-- Folders: named files and folders in a place. Files themselves are described in lua/files/file.lua.
--
--   Folder:
--     list(told): the direct entries, unordered, each name once
--     find_one(name, told): the current Entry with this name, or nil
--     add_file(file, told), add_folder(name, told): fail if the name exists
--     add_file_in_pieces(file, told): the same with a Writing, for large content. size_bytes: nil if unknown, which some implementations refuse because they send it first
--     add_same_file(placed, told): gives a file of this storage another place (a hard link)
--     add_link(link, told): leads_to: relative to this folder, or to the outermost one if it starts with "/". The target needn't exist
--     follow_changes(follower): the names of direct entries that were added, changed or removed. One change can be reported several times, and temporary names of a Writing can appear
--   Entry, distinguished by `discriminator`; a snapshot:
--     Operations on an entry apply to exactly what was returned, and fail with "NAME has changed since it was loaded" if something else has its name now. Files must also have the same content. This
--       also holds for entries that were found, added or followed. Looking up the name again before an operation loses this protection
--     entity_tag: distinguishes this entry from others that may take its place, for code that only has the values, such as a page. "": the server provides nothing to tell them apart, and
--       operations apply to any entry of this kind and name. Implementations document the remaining race conditions
--     is_hidden: the system marks it as one that people aren't to come across, as Windows does; nil: it doesn't. A name that begins with a dot says so by itself
--     "file" and "folder": is_same_place(other): whether both are at the same place, whatever is there now
--       rename(name, told), move_to(place, told): atomic. Fail if the name exists, or if others have changed the file. move_to fails across storages; use move_by_copying there
--     "file": a PlacedFile. file: the File. Changes made through this `file`, or through Files derived from it, don't count as changes by others: remove, rename and move_to still work and
--         return the current file
--       remove(told): removes it from this folder, and deletes the file if this was its only place
--       count_places: the number of places, in any folder; nil if unknown. With several, file.replace is nil, because it could only replace one
--       make_separate(told): gives this place its own copy
--     "folder": also a Folder. changed_at_unix_seconds: when an entry was last added, removed or renamed directly in it; nil if unknown. remove_if_empty(told): fails if it isn't empty. rename, move_to: with its content. is_same_as(other): the same folder, also after it was renamed
--     "link": leads_to: the target as stored. Links are never followed
--     "other": anything else, such as a device
--   A name is a byte string without "/" and "\0", and not "", "." or "..". Folders with further restrictions fail with a reason.
--
-- For any folder. Functions that copy report progress:
--   folder.add_copy(file, place, told): a new file with this content. Can lose properties and the executable flag, and always loses the modification time
--   folder.copy_folder(from, place, most_bytes, told): copies recursively. Can lose links, including all that lead outside, special files, hard links between files, and what add_copy loses.
--     most_bytes: fails before exceeding this; nil: no limit. After a failure, what was copied remains
--   folder.move_by_copying(placed, place, told): copies, then removes. If it's interrupted in between, both exist, and the result is "failed" or "unclear"
--   folder.find(folder, name, told): as find_one, but "failed" if there is none
--   folder.remove_with_contents(subfolder, told): removes recursively, and stops at the first failure; what was already removed is gone. It removes the current content, so with a entity_tag of
--     "" that can be the content of a different folder
--   folder.find_seen(folder, name, seen, told): as find, but "failed" unless the entry's entity_tag equals seen. nil: any
--   folder.remove_at(folder, name, seen, told): removes that entry, folders recursively
--   folder.leads_out(path, leads_to): whether a link in the folder `path` ("" or "a/b") leads out of the whole
-- For implementations:
--   folder.problem_of_name(name) -> why a name isn't allowed, or nil
--   The File of a PlacedFile must inform it of each change.
--   folder.subfolder(name, folder, own) -> a Subfolder. own: the fields that a Folder doesn't have
local files = require("files.file")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: NewFile = { name = String, content = results.Content(String) }
--: NewFileMetadata = { name = String, size_bytes = Optional(Number) }
--: NewLink = { name = String, link_target = String }
--: EntryDestination = { folder = Folder, name = String }
--: NewHardLink = { file = files.File, name = String }
--: NewFileWriter = results.ContentWriter(FileEntry)
--: FileEntry = { discriminator = "file", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), file = files.File, has_same_path = Function({ FileEntry }, { Boolean }), known_hard_link_count = Optional(Number), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(NoValue) }, { Operation })))), rename = Optional(Function({ String, results.ResultCallback(FileEntry) }, { Operation })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(FileEntry) }, { Operation })), break_hard_link = Optional(results.Idempotent(Function({ results.ResultCallback(FileEntry) }, { Operation }))) }
--: Folder = { list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Entry)) }, { Operation })), find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Entry)) }, { Operation })), add_file = Optional(Function({ NewFile, results.ResultCallback(FileEntry) }, { Operation })), add_file_in_chunks = Optional(Function({ NewFileMetadata, results.ResultCallback(NewFileWriter) }, { Operation })), add_hard_link = Optional(Function({ NewHardLink, results.ResultCallback(FileEntry) }, { Operation })), add_folder = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })), add_link = Optional(Function({ NewLink, results.ResultCallback(Link) }, { Operation })), follow_changes = Optional(results.ReadOnly(Function({ results.EventListener(String) }, { Operation }))) }
-- For moving many files at once, as in folders.disk_folder's move_all.
--: EntryMoveRequest = { name = String, version_tag = String, destination_name = String }
--: MovedEntry = { name = String, version_tag = String }
--: Subfolder = { discriminator = "folder", is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), entity_tag = String, name = results.Key(String), is_same_as = Function({ Subfolder }, { Boolean }), has_same_path = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), rename = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(Subfolder) }, { Operation })), list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Entry)) }, { Operation })), find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Entry)) }, { Operation })), add_file = Optional(Function({ NewFile, results.ResultCallback(FileEntry) }, { Operation })), add_file_in_chunks = Optional(Function({ NewFileMetadata, results.ResultCallback(NewFileWriter) }, { Operation })), add_hard_link = Optional(Function({ NewHardLink, results.ResultCallback(FileEntry) }, { Operation })), add_folder = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })), add_link = Optional(Function({ NewLink, results.ResultCallback(Link) }, { Operation })), follow_changes = Optional(results.ReadOnly(Function({ results.EventListener(String) }, { Operation }))) }
--: extends(Subfolder, Folder)
--: Link = { discriminator = "link", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), link_target = String, remove = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))) }
--: OtherEntry = { discriminator = "other", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(NoValue) }, { Operation })))) }
--: Entry = OneOf(FileEntry, Subfolder, Link, OtherEntry)
-- The fields that only a Subfolder has.
--: SubfolderOnlyFields = { is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), entity_tag = String, is_same_as = Function({ Subfolder }, { Boolean }), has_same_path = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.ResultCallback(NoValue) }, { Operation }))), rename = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Operation })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(Subfolder) }, { Operation })) }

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
		list = folder.list, find_one = folder.find_one, add_file = folder.add_file, add_file_in_chunks = folder.add_file_in_chunks, add_hard_link = folder.add_hard_link, add_folder = folder.add_folder, add_link = folder.add_link,
		follow_changes = folder.follow_changes }
end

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

function M.get_entry(folder, name, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(callback, results.ResultCallback(Entry))
	--: returns(Operation)
	return folder.find_one(name, function(result)
		if result.discriminator ~= "done" then return callback(result) end
		local entry = result.value
		callback(entry and results.success(entry) or results.failed(name .. " doesn't exist"))
	end)
end

-- Copies the metadata and properties; next_(losses).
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
	-- Last, as the changes before it are changes too.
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
			operation_sequence.set_current_operation(M.get_entry(folder, name, function(entry_result)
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
	if add_file_in_chunks and not (add_file and size_bytes and size_bytes <= files.PIECE) then
		local write_operation = files.write_content(file, function(writer_callback) return add_file_in_chunks({ name = name, size_bytes = size_bytes }, writer_callback) end, copy_metadata_and_finish)
		local follow_progress = write_operation.subscribe_to_progress
		if follow_progress then follow_progress(operation_sequence.report_progress) end
		operation_sequence.set_current_operation(write_operation)
	elseif add_file then
		operation_sequence.set_current_operation(file.read(function(content_result)
			if content_result.discriminator ~= "done" then return callback(content_result) end
			operation_sequence.set_current_operation(add_file({ name = name, content = content_result.value }, copy_metadata_and_finish))
		end))
	else operation_sequence.set_current_operation(file.read_part({ from_byte = 0, count_bytes = 1 }, function() callback(results.failed(ADDING_UNSUPPORTED_MESSAGE)) end)) end
	return operation_sequence.operation
end

function M.move_by_copying(file_entry, destination, callback)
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

function M.copy_folder(source_folder, destination, max_bytes, callback)
	--: is(source_folder, Folder)
	--: is(destination, EntryDestination)
	--: is(max_bytes, Optional(Number))
	--: is(callback, results.ResultCallback(results.WithDataLosses(Subfolder)))
	--: returns(Operation)
	local operation_sequence, data_losses, copied_file_count, copied_bytes = results.create_operation_sequence_with_progress(), {}, 0, 0
	--: is(data_losses, List(results.DataLoss))
	local function add_data_loss(lost_item_description, reason)
		--: is(lost_item_description, String); is(reason, String)
		--: returns()
		data_losses[#data_losses + 1] = { lost_item_description = lost_item_description, reason = reason }
	end
	-- Limits reading to what remains of most_bytes, because sizes given by archives can be wrong.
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
		-- Files of unknown size are read in pieces.
		local limited_file = { is_same_as = file.is_same_as, size_bytes = nil, changed_at_unix_seconds = file.changed_at_unix_seconds, is_program = file.is_program, data_losses_on_change = {}, list_properties = file.list_properties, read_part = read_part, read = file.read } --: is(limited_file, files.File)
		limited_file.read = function(content_callback) return files.read_whole(limited_file, content_callback) end
		return limited_file
	end
	local function copy_entries(source, target_folder, relative_path, continuation)
		--: is(source, Folder)
		--: is(target_folder, Folder)
		--: is(relative_path, String)
		--: is(continuation, Function({}, {}))
		--: returns()
		operation_sequence.set_current_operation(results.list_all(source.list, function(result)
			--: is(result, results.Result(List(Entry)))
			if result.discriminator ~= "done" then return callback(result) end
			local remaining_entries = result.value
			local function copy_next_entry()
				--: returns()
				if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
				local entry = table.remove(remaining_entries)
				if not entry then return continuation() end
				local name = entry.name
				if entry.discriminator == "folder" then
					local add_folder = target_folder.add_folder
					if not add_folder then return callback(results.failed(ADDING_UNSUPPORTED_MESSAGE)) end
					operation_sequence.set_current_operation(add_folder(name, function(subfolder_result)
						if subfolder_result.discriminator ~= "done" then return callback(subfolder_result) end
						copy_entries(entry, subfolder_result.value, relative_path .. name .. "/", copy_next_entry)
					end))
				elseif entry.discriminator == "file" then
					operation_sequence.set_current_operation(M.copy_file(limit_file_size(entry.file), { folder = target_folder, name = name }, function(copy_result)
						-- Of thousands of files, which one it was.
						if copy_result.discriminator == "failed" then return callback(results.failed(relative_path .. name .. ": " .. copy_result.error_message)) end
						if copy_result.discriminator ~= "done" then return callback(copy_result) end
						copied_file_count = copied_file_count + 1
						copied_bytes = copied_bytes + (copy_result.value.value.file.size_bytes or 0)
						if (entry.known_hard_link_count or 1) > 1 then add_data_loss(relative_path .. name .. ": its hard links", "each was copied as a separate file") end
						for _, data_loss in ipairs(copy_result.value.data_losses) do add_data_loss(relative_path .. name .. ": " .. data_loss.lost_item_description, data_loss.reason) end
						operation_sequence.report_progress({ completed_count = copied_file_count, total = nil, unit = "files" })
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

function M.remove_with_contents(subfolder, callback)
	--: is(subfolder, Subfolder)
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(results.list_all(subfolder.list, function(entries_result)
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

function M.get_unchanged_entry(folder, name, expected_entity_tag, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(expected_entity_tag, Optional(String))
	--: is(callback, results.ResultCallback(Entry))
	--: returns(Operation)
	return M.get_entry(folder, name, function(result)
		if result.discriminator == "done" and expected_entity_tag and result.value.entity_tag ~= expected_entity_tag then return callback(results.failed(name .. " has changed since it was loaded")) end
		callback(result)
	end)
end

function M.remove_unchanged_entry(folder, name, expected_entity_tag, callback)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(expected_entity_tag, Optional(String))
	--: is(callback, results.ResultCallback(NoValue))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	operation_sequence.set_current_operation(M.get_unchanged_entry(folder, name, expected_entity_tag, function(result)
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

return M
