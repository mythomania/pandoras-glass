-- Copies what an app folder contains to the fallback folder that is used in its place (files.app_folders), finds out what has changed in
-- either since then, and merges files back.
--
-- A version tag changes whenever a file is changed, replaced or removed, and stays the same if it's only renamed.
local json = require("web.json")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local paths = require("path")
local json_validation = require("web.json_validation")

-- Takes the path of a file, relative to its folder. Returns "copy" for a file that is written in place, "link" for one that is only read or
-- replaced, which takes no memory, or "nothing" for one that the fallback folder doesn't need.
--: ChooseInitialContent = Function({ String }, { OneOf("copy", "link", "nothing") })
-- All paths are relative to the two folders.
-- list_relative_paths(): Returns the sorted paths of all files in either folder and of those that were there at the initialization. Returns
--   nil and an error message if the fallback folder can't be read completely.
-- has_original_changed(path): Returns whether somebody else has changed, created or removed the file in the original folder. Ignores what
--   an earlier attempt has copied there from the fallback folder.
-- has_fallback_changed(path): Returns whether the file was changed, created or removed in the fallback folder.
-- record_as_merged(path): Records that the file is now the same in both folders.
-- record_incoming_file(path, version_tag): Records which version tag a file will have in the original folder before it gets its name there,
--   and saves it. For files that won't have the same bytes there.
-- save_version_tags(): Saves what was recorded, so that the next attempt continues from there.
--: FolderChanges = { list_relative_paths = Function({}, { Optional(List(String)), Optional(String) }), existed_in_both = Function({ String }, { Boolean }), has_original_changed = Function({ String }, { Boolean }), has_fallback_changed = Function({ String }, { Boolean }),
--:     record_as_merged = Function({ String }, {}), record_incoming_file = Function({ String, String }, {}), save_version_tags = Function({}, {}) }
-- Each tag is nil if there was no file.
--: RecordedVersions = { original_version_tag = Optional(String), fallback_version_tag = Optional(String), incoming_version_tag = Optional(String) }
-- Takes the version tag of the new file right before it gets its name.
--: BeforeRenameCallback = Function({ String }, {})
-- initialize_fallback_folder(folder, fallback_folder, choose_initial_content)
-- copy_file_atomically(source_path, destination_path, before_rename), write_file_atomically(bytes, destination_path, before_rename): When
--   they return true, the disk has the whole file. Otherwise, the destination is unchanged. Links in the source path are followed.
-- find_version_tag(path): Returns nil if there is no file or link.
-- find_free_path(path): Returns the path itself, or with a number before the file extension.
-- merge_user_files(folder, fallback_folder): Copies the files of the user to the folder without replacing or removing anything there. If
--   both have a different file with the same name, the copy gets a free name. Returns nil and an error message if something couldn't be
--   read or copied. Then the fallback folder must be kept.
-- read_renamed_paths(folder): Returns the paths of all files that ever got a free name, by their path in the fallback folder.
-- remove_fallback_folder(fallback_folder): Doesn't follow links. The folder gets another name first, because in one that is only half
--   removed it would look as if the user had deleted the rest.
--: FallbackFolders = { initialize_fallback_folder = Function({ String, String, ChooseInitialContent }, {}), is_initialized = Function({ String }, { Boolean }), get_changes_since_initialization = Function({ String, String }, { FolderChanges }),
--:     copy_file_atomically = Function({ String, String, Optional(BeforeRenameCallback) }, { Optional(Boolean), Optional(String) }), write_file_atomically = Function({ String, String, Optional(BeforeRenameCallback) }, { Optional(Boolean), Optional(String) }),
--:     find_version_tag = Function({ String }, { Optional(String) }), is_same_file = Function({ String, String }, { Boolean }), find_free_path = Function({ String }, { String }),
--:     merge_user_files = Function({ String, String }, { Optional(Boolean), Optional(String) }), read_renamed_paths = Function({ String }, { Map(String, String) }), remove_fallback_folder = Function({ String }, {}) }

local M = {}

local READ_BYTE_COUNT = 2 ^ 20
-- In the fallback folder.
local VERSIONS_FILE_NAME = ".begun"
-- In the original folder. Leads whoever still has the path in the fallback folder to the file.
local RENAMED_PATHS_FILE_NAME = ".renamed"
-- The prefix of an incomplete copy. Files with this prefix are ignored, so it's one that the user doesn't choose.
local TEMPORARY_FILE_PREFIX = ".pdog-taking-"

function M.create_fallback_folders(files, view)
	--: is(files, file_system.FileSystem); is(view, Function({ String }, { memories.View }))
	--: returns(FallbackFolders)
	local function find_version_tag(path)
		--: is(path, String)
		--: returns(Optional(String))
		local status = files.status(path)
		if not status or status.file_type ~= "file" and status.file_type ~= "link" then return nil end
		return ("%s %.0f %.0f.%09.0f %.0f"):format(status.file_type, status.size, status.mtime, status.mtime_nsec, status.inode_number)
	end
	-- write_content: Returns an error message, or nil if it succeeded.
	local function create_file_atomically(destination_path, write_content, before_rename)
		--: is(destination_path, String); is(write_content, Function({ file_system.OpenFile }, { Optional(String) })); is(before_rename, Optional(BeforeRenameCallback))
		--: returns(Optional(Boolean), Optional(String))
		local is_folder_created, folder_error = files.create_private_directories(paths.dirname(destination_path))
		if not is_folder_created then return nil, folder_error end
		-- Remove what an interrupted attempt has left.
		local parent_folder, name = destination_path:match("^(.*/)([^/]*)$")
		local temporary_path = (parent_folder or "") .. TEMPORARY_FILE_PREFIX .. (name or destination_path)
		files.remove_file_or_link(temporary_path)
		local temporary_file, error_message = files.create_private_file(temporary_path)
		if temporary_file and not error_message then error_message = write_content(temporary_file) end
		if temporary_file and not error_message then
			local is_synced, sync_error = temporary_file:sync()
			if not is_synced then error_message = sync_error or "it can't be written" end
		end
		if temporary_file then temporary_file:close() end
		if temporary_file and not error_message then
			if before_rename then before_rename(find_version_tag(temporary_path) or "") end
			local is_renamed, rename_error = files.rename_and_replace(temporary_path, destination_path)
			if is_renamed then return files.sync_directory(paths.dirname(destination_path)) end
			error_message = rename_error
		end
		files.remove_file_or_link(temporary_path)
		return nil, error_message or "it can't be written"
	end
	local function copy_file_atomically(source_path, destination_path, before_rename)
		--: is(source_path, String); is(destination_path, String); is(before_rename, Optional(BeforeRenameCallback))
		--: returns(Optional(Boolean), Optional(String))
		local source_file, open_error = files.open_file_for_reading(source_path)
		if not source_file then return nil, open_error end
		local size, size_error = source_file:size()
		if not size then
			source_file:close()
			return nil, size_error
		end
		local offset = 0
		local is_copied, copy_error = create_file_atomically(destination_path, function(file)
			while offset < size do
				local bytes, read_error = source_file:read_at(offset, math.min(READ_BYTE_COUNT, size - offset))
				if not bytes or bytes:size() == 0 then return read_error or source_path .. " can't be read as a whole" end
				local is_written, write_error = file:write(bytes)
				if not is_written then return write_error or "it can't be written" end
				offset = offset + bytes:size()
			end
			return nil
		end, before_rename)
		source_file:close()
		return is_copied, copy_error
	end
	local function is_same_file(first_path, second_path)
		--: is(first_path, String); is(second_path, String)
		--: returns(Boolean)
		local first_file, second_file = files.open_file_for_reading(first_path), files.open_file_for_reading(second_path)
		local size = first_file and first_file:size()
		local is_same, offset = first_file ~= nil and second_file ~= nil and size ~= nil and size == second_file:size(), 0
		while first_file and second_file and size and is_same and offset < size do
			local byte_count = math.min(READ_BYTE_COUNT, size - offset)
			local first_part, second_part = first_file:read_at(offset, byte_count), second_file:read_at(offset, byte_count)
			is_same = first_part ~= nil and second_part ~= nil and first_part:size() == byte_count and second_part:size() == byte_count and first_part:text(0, byte_count) == second_part:text(0, byte_count)
			offset = offset + byte_count
		end
		if first_file then first_file:close() end
		if second_file then second_file:close() end
		return is_same
	end
	-- Calls on_folder before on_file for what is in the folder. Returns the first error, but visits everything that can be read.
	local function visit_files(folder_path, path_prefix, on_file, on_folder)
		--: is(folder_path, String); is(path_prefix, String); is(on_file, Function({ String, String }, {})); is(on_folder, Function({ String }, {}))
		--: returns(Optional(String))
		local entries, list_error = files.list_directory(folder_path)
		if not entries then return list_error or "the folder can't be read" end
		local first_error = nil --: is(first_error, Optional(String))
		for _, entry in ipairs(entries) do
			local relative_path = path_prefix .. entry.name
			local status, status_error = files.status(folder_path .. "/" .. entry.name)
			if not status then
				if not files.is_path_free(folder_path .. "/" .. entry.name) then first_error = first_error or status_error end
				continue
			end
			if entry.name:sub(1, #TEMPORARY_FILE_PREFIX) == TEMPORARY_FILE_PREFIX or path_prefix == "" and (entry.name == VERSIONS_FILE_NAME or entry.name == RENAMED_PATHS_FILE_NAME) then continue end
			if status.file_type == "dir" then
				on_folder(relative_path)
				local nested_error = visit_files(folder_path .. "/" .. entry.name, relative_path .. "/", on_file, on_folder)
				first_error = first_error or nested_error
			elseif status.file_type ~= "other" then on_file(relative_path, status.file_type) end
		end
		return first_error
	end
	local function write_versions(fallback_folder, versions_by_path)
		--: is(fallback_folder, String); is(versions_by_path, Map(String, RecordedVersions))
		--: returns(Boolean)
		local json_fields = {} --: is(json_fields, Map(String, json.Json))
		for relative_path, versions in pairs(versions_by_path) do json_fields[relative_path] = { discriminator = "list", items = { versions.original_version_tag or "", versions.fallback_version_tag or "", versions.incoming_version_tag or "" } } end
		-- It has to be complete, but doesn't need to wait for a disk, because it's in memory.
		return files.replace_file_without_sync(fallback_folder .. "/" .. VERSIONS_FILE_NAME, json.serialize_surrogateescape({ discriminator = "object", fields = json_fields })) == true
	end
	local function read_versions(fallback_folder)
		--: is(fallback_folder, String)
		--: returns(Map(String, RecordedVersions))
		local versions_by_path = {} --: is(versions_by_path, Map(String, RecordedVersions))
		local text = files.read_file(fallback_folder .. "/" .. VERSIONS_FILE_NAME)
		pcall(function()
			for relative_path, tags in pairs(json_validation.expect_fields(json.parse_surrogateescape(text or ""))) do
				local tag_items = json_validation.expect_items(tags)
				local original_version_tag, fallback_version_tag, incoming_version_tag = json_validation.expect_text(tag_items[1]), json_validation.expect_text(tag_items[2]), json_validation.expect_text(tag_items[3])
				versions_by_path[relative_path] = { original_version_tag = original_version_tag ~= "" and original_version_tag or nil, fallback_version_tag = fallback_version_tag ~= "" and fallback_version_tag or nil, incoming_version_tag = incoming_version_tag ~= "" and incoming_version_tag or nil }
			end
		end)
		return versions_by_path
	end
	local function remove_folder_tree(path)
		--: is(path, String)
		--: returns()
		for _, entry in ipairs(files.list_directory(path) or {}) do
			local entry_path = path .. "/" .. entry.name
			local status = files.status(entry_path)
			if status and status.file_type == "dir" then remove_folder_tree(entry_path) else files.remove_file_or_link(entry_path) end
		end
		files.remove_empty_directory(path)
	end
	local function add_number_to_path(path, number)
		--: is(path, String); is(number, Number)
		--: returns(String)
		local stem, extension = path:match("^(.*[^/])(%.[^./]*)$")
		return (stem or path) .. " " .. ("%d"):format(number) .. (extension or "")
	end
	local function find_free_path(path)
		--: is(path, String)
		--: returns(String)
		local number, free_path = 1, path
		while not files.is_path_free(free_path) do
			number = number + 1
			free_path = add_number_to_path(path, number)
		end
		return free_path
	end
	local function read_renamed_paths(folder)
		--: is(folder, String)
		--: returns(Map(String, String))
		local new_path_by_old_path = {} --: is(new_path_by_old_path, Map(String, String))
		local text = files.read_file(folder .. "/" .. RENAMED_PATHS_FILE_NAME)
		if text then pcall(function()
			for old_path, new_path in pairs(json_validation.expect_fields(json.parse_surrogateescape(text))) do new_path_by_old_path[old_path] = json_validation.expect_text(new_path) end
		end) end
		return new_path_by_old_path
	end

	local fallback_folders = { copy_file_atomically = copy_file_atomically, find_version_tag = find_version_tag, write_file_atomically = function(bytes, destination_path, before_rename)
		return create_file_atomically(destination_path, function(file)
			local is_written, error_message = file:write(view(bytes))
			return not is_written and (error_message or "it can't be written") or nil
		end, before_rename)
	end, is_same_file = is_same_file, find_free_path = find_free_path, remove_fallback_folder = function(fallback_folder)
		local removed_path = fallback_folder .. ".gone"
		-- Remove what an interrupted removal has left.
		remove_folder_tree(removed_path)
		if files.rename_and_replace(fallback_folder, removed_path) then remove_folder_tree(removed_path) end
	end, is_initialized = function(fallback_folder) return files.find_file_type(fallback_folder .. "/" .. VERSIONS_FILE_NAME) ~= nil end, initialize_fallback_folder = function(folder, fallback_folder, choose_initial_content)
		local versions_by_path = {} --: is(versions_by_path, Map(String, RecordedVersions))
		visit_files(folder, "", function(relative_path, file_type)
			local initial_content, source_path, copy_path = choose_initial_content(relative_path), folder .. "/" .. relative_path, fallback_folder .. "/" .. relative_path
			-- Read before the file is copied, so that a change in the meantime counts as a change.
			local original_version_tag = find_version_tag(source_path)
			if initial_content == "nothing" or not original_version_tag then return end
			local is_created
			if initial_content == "link" then is_created = files.create_link(source_path, copy_path) else is_created = file_type == "file" and copy_file_atomically(source_path, copy_path) end
			if is_created then versions_by_path[relative_path] = { original_version_tag = original_version_tag, fallback_version_tag = find_version_tag(copy_path), incoming_version_tag = nil } end
		end, function(relative_path) if choose_initial_content(relative_path) ~= "nothing" then files.create_private_directories(fallback_folder .. "/" .. relative_path) end end)
		-- Without the write-ahead log that belongs to it, a database has older content, so it isn't copied either. Files without recorded
		-- versions count as unknown, so nothing in the folder is considered to be older.
		for relative_path in pairs(versions_by_path) do
			local log_path = relative_path .. "-wal"
			if find_version_tag(folder .. "/" .. log_path) and not versions_by_path[log_path] and choose_initial_content(log_path) ~= "nothing" then
				files.remove_file_or_link(fallback_folder .. "/" .. relative_path)
				versions_by_path[relative_path] = nil
			end
		end
		if write_versions(fallback_folder, versions_by_path) then return end
		-- What the user types from now on needs the memory more, and without the recorded versions nobody would find the fallback folder
		-- later.
		for name in pairs(versions_by_path) do files.remove_file_or_link(fallback_folder .. "/" .. name) end
		write_versions(fallback_folder, {})
	end, get_changes_since_initialization = function(folder, fallback_folder)
		local versions_by_path = read_versions(fallback_folder)
		local folder_changes = { list_relative_paths = function()
			--: returns(Optional(List(String)), Optional(String))
			local is_listed, relative_paths = {}, {} --: is(is_listed, Set(String)); is(relative_paths, List(String))
			local function add_path(relative_path) if not is_listed[relative_path] then is_listed[relative_path], relative_paths[#relative_paths + 1] = true, relative_path end end
			for relative_path in pairs(versions_by_path) do add_path(relative_path) end
			visit_files(folder, "", add_path, function() end)
			local error_message = visit_files(fallback_folder, "", add_path, function() end)
			if error_message then return nil, error_message end
			table.sort(relative_paths)
			return relative_paths
		end, existed_in_both = function(name) 
			local versions = versions_by_path[name]
			return versions ~= nil and versions.original_version_tag ~= nil and versions.fallback_version_tag ~= nil
		end, has_original_changed = function(name)
			local versions, current_tag = versions_by_path[name], find_version_tag(folder .. "/" .. name)
			if (versions and versions.original_version_tag) == current_tag or versions and current_tag and versions.incoming_version_tag == current_tag then return false end
			local fallback_tag = find_version_tag(fallback_folder .. "/" .. name)
			if not current_tag then return fallback_tag ~= nil end
			return not fallback_tag or not is_same_file(folder .. "/" .. name, fallback_folder .. "/" .. name)
		end, has_fallback_changed = function(name) return (versions_by_path[name] and versions_by_path[name].fallback_version_tag) ~= find_version_tag(fallback_folder .. "/" .. name) end, record_as_merged = function(name)
			local original_tag, fallback_tag = find_version_tag(folder .. "/" .. name), find_version_tag(fallback_folder .. "/" .. name)
			versions_by_path[name] = (original_tag or fallback_tag) and { original_version_tag = original_tag, fallback_version_tag = fallback_tag, incoming_version_tag = nil } or nil
		end, record_incoming_file = function(name, version_tag)
			local versions = versions_by_path[name] or { original_version_tag = nil, fallback_version_tag = nil, incoming_version_tag = nil } --: is(versions, RecordedVersions)
			versions_by_path[name], versions.incoming_version_tag = versions, version_tag
			write_versions(fallback_folder, versions_by_path)
		end, save_version_tags = function() write_versions(fallback_folder, versions_by_path) end } --: is(folder_changes, FolderChanges)
		return folder_changes
	end, read_renamed_paths = read_renamed_paths, merge_user_files = function(folder, fallback_folder)
		local new_path_by_old_path, error_message, has_new_renames = read_renamed_paths(folder), nil, false --: is(error_message, Optional(String)); is(has_new_renames, Boolean)
		local visit_error = visit_files(fallback_folder, "", function(relative_path, file_type)
			-- Links were created at the initialization, or lead to a file that stays where it is.
			if error_message or file_type ~= "file" then return end
			local source_path, destination_path = fallback_folder .. "/" .. relative_path, folder .. "/" .. relative_path
			-- An earlier attempt can have copied it to this name.
			local number, original_path, is_already_copied = 1, destination_path, false
			while not is_already_copied and not files.is_path_free(destination_path) do
				is_already_copied = is_same_file(source_path, destination_path)
				if not is_already_copied then number, destination_path = number + 1, add_number_to_path(original_path, number + 1) end
			end
			local renamed_path = destination_path ~= original_path and destination_path or nil
			if new_path_by_old_path[source_path] ~= renamed_path then new_path_by_old_path[source_path], has_new_renames = renamed_path, true end
			if is_already_copied then return end
			local is_copied, copy_error = copy_file_atomically(source_path, destination_path)
			if not is_copied then error_message = copy_error or "it can't be written" end
		end, function(relative_path) if not error_message and files.is_path_free(folder .. "/" .. relative_path) then files.create_private_directories(folder .. "/" .. relative_path) end end)
		error_message = error_message or visit_error
		if not error_message and has_new_renames then
			local json_fields = {} --: is(json_fields, Map(String, json.Json))
			for old_path, new_path in pairs(new_path_by_old_path) do json_fields[old_path] = new_path end
			local is_written, write_error = files.replace_file(folder .. "/" .. RENAMED_PATHS_FILE_NAME, json.serialize_surrogateescape({ discriminator = "object", fields = json_fields }))
			if not is_written then error_message = write_error or "it can't be written" end
		end
		if error_message then return nil, error_message end
		return true
	end } --: is(fallback_folders, FallbackFolders)
	return fallback_folders
end

return M
