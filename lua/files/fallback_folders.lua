-- What a stand-in (files.app_folders) has of the folder that it stands for, and how what is only in it gets back there.
--
--   stand_ins.new(files, view) -> StandIns; files: files.file_system's Files; view: bind.memory's
--   StandIns:
--     fill_stand_in(folder, stand_in, begins): gives a new stand-in what can be read in the folder, and notes there how both were then. begins: files.app_folders'. has_marks(stand_in): whether that was done
--     changes_since(folder, stand_in) -> FolderChanges: what is another than it was then
--       all_names(): of all files in either, and of those that were there then, sorted. was_in_both(name): in both then
--       is_folder_changed(name): somebody else changed, made or removed it in the folder. What an earlier attempt has already taken over from the stand-in isn't
--       is_stand_in_changed(name): it was changed, made or removed in the stand-in. A link that is as it was isn't
--       now_equal(name): the folder has it as the stand-in does from now on. keep_marks(): keeps that, so that the next attempt goes on from there
--       comes(name, mark): it's about to be put into the folder, where it will have this mark. For what won't have the same bytes there, so that it's known also if this ends right after
--     copy_safely(from, to, coming) -> true, or nil and why: whole and on the disk when it returns, else what was at `to` is still there. from: links are followed. coming(mark) (optional): called right before
--       the new file gets its name. write_safely(bytes, to, coming): the same with this content
--     mark_at(path): another one for whatever was changed, replaced or removed, and the same after a file only got another name; nil if there's no file
--     is_same_file(one, other): two files with the same bytes. first_free(path) -> the path, or with a number before its ending, where nothing is
--     take_files(folder, stand_in) -> true, or nil and why: for a folder of files that are the person's. Nothing in the folder is replaced or removed: where both have another file of one name, that of the
--       stand-in gets a free one. renamed_in(folder) -> those, ever: { [path in the stand-in] = path in the folder }
--     remove_stand_in(stand_in): with all that is in it, but not what a link leads to. It's gone at once: of one that is only half there, it would seem as if the person had deleted the rest
local json = require("web.json")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local paths = require("path")
local values = require("web.json_validation")

--: ChooseInitialContent = Function({ String }, { OneOf("copy", "link", "nothing") })
--: FolderChanges = { list_relative_paths = Function({}, { Optional(List(String)), Optional(String) }), existed_in_both = Function({ String }, { Boolean }), has_original_changed = Function({ String }, { Boolean }), has_fallback_changed = Function({ String }, { Boolean }),
--:     record_as_merged = Function({ String }, {}), record_incoming_file = Function({ String, String }, {}), save_version_tags = Function({}, {}) }
--: RecordedVersions = { original_version_tag = Optional(String), fallback_version_tag = Optional(String), incoming_version_tag = Optional(String) }
--: BeforeRenameCallback = Function({ String }, {})
--: FallbackFolders = { initialize_fallback_folder = Function({ String, String, ChooseInitialContent }, {}), is_initialized = Function({ String }, { Boolean }), get_changes_since_initialization = Function({ String, String }, { FolderChanges }),
--:     copy_file_atomically = Function({ String, String, Optional(BeforeRenameCallback) }, { Optional(Boolean), Optional(String) }), write_file_atomically = Function({ String, String, Optional(BeforeRenameCallback) }, { Optional(Boolean), Optional(String) }),
--:     find_version_tag = Function({ String }, { Optional(String) }), is_same_file = Function({ String, String }, { Boolean }), find_free_path = Function({ String }, { String }),
--:     merge_user_files = Function({ String, String }, { Optional(Boolean), Optional(String) }), read_renamed_paths = Function({ String }, { Map(String, String) }), remove_fallback_folder = Function({ String }, {}) }

local M = {}

local READ_BYTE_COUNT = 2 ^ 20
-- Of the stand-in itself: the marks.
local VERSIONS_FILE_NAME = ".begun"
-- What got another name when it was put into the folder, by its path in the stand-in: whoever still has that path is led on by it.
local RENAMED_PATHS_FILE_NAME = ".renamed"
-- Begins the name of a copy that isn't whole yet. A person's file can have any other name, so nothing else is passed over.
local TEMPORARY_FILE_PREFIX = ".pdog-taking-"

function M.new(files, view)
	--: is(files, on_disk.FileSystem); is(view, Function({ String }, { memories.View }))
	--: returns(FallbackFolders)
	local function find_version_tag(path)
		--: is(path, String)
		--: returns(Optional(String))
		local status = files.status(path)
		if not status or status.file_type ~= "file" and status.file_type ~= "link" then return nil end
		return ("%s %.0f %.0f.%09.0f %.0f"):format(status.file_type, status.size, status.mtime, status.mtime_nsec, status.inode_number)
	end
	-- fill(file) -> why it can't be written, or nil
	local function create_file_atomically(destination_path, write_content, before_rename)
		--: is(destination_path, String); is(write_content, Function({ on_disk.OpenFile }, { Optional(String) })); is(before_rename, Optional(BeforeRenameCallback))
		--: returns(Optional(Boolean), Optional(String))
		local is_folder_created, folder_error = files.create_private_directories(paths.dirname(destination_path))
		if not is_folder_created then return nil, folder_error end
		-- One that an attempt left which was cut off.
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
	-- Calls each(name, kind) for all that isn't a folder, and into(name) for folders, before what is in them.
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
		-- A name can be any bytes. It isn't to be there half, but it needs no waiting for a disk.
		return files.replace_file_without_sync(fallback_folder .. "/" .. VERSIONS_FILE_NAME, json.serialize_surrogateescape({ discriminator = "object", fields = json_fields })) == true
	end
	local function read_versions(fallback_folder)
		--: is(fallback_folder, String)
		--: returns(Map(String, RecordedVersions))
		local versions_by_path = {} --: is(versions_by_path, Map(String, RecordedVersions))
		local text = files.read_file(fallback_folder .. "/" .. VERSIONS_FILE_NAME)
		pcall(function()
			for relative_path, tags in pairs(values.expect_fields(json.parse_surrogateescape(text or ""))) do
				local tag_items = values.expect_items(tags)
				local original_version_tag, fallback_version_tag, incoming_version_tag = values.expect_text(tag_items[1]), values.expect_text(tag_items[2]), values.expect_text(tag_items[3])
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
			for old_path, new_path in pairs(values.expect_fields(json.parse_surrogateescape(text))) do new_path_by_old_path[old_path] = values.expect_text(new_path) end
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
		-- Of a removal that was cut off.
		remove_folder_tree(removed_path)
		if files.rename_and_replace(fallback_folder, removed_path) then remove_folder_tree(removed_path) end
	end, is_initialized = function(fallback_folder) return files.find_file_type(fallback_folder .. "/" .. VERSIONS_FILE_NAME) ~= nil end, initialize_fallback_folder = function(folder, stand_in, choose_initial_content)
		local versions_by_path = {} --: is(versions_by_path, Map(String, RecordedVersions))
		visit_files(folder, "", function(relative_path, file_type)
			local initial_content, source_path, copy_path = choose_initial_content(relative_path), folder .. "/" .. relative_path, stand_in .. "/" .. relative_path
			-- As it is before it's read: what is changed meanwhile is another then.
			local original_version_tag = find_version_tag(source_path)
			if initial_content == "nothing" or not original_version_tag then return end
			local is_created
			if initial_content == "link" then is_created = files.create_link(source_path, copy_path) else is_created = file_type == "file" and copy_file_atomically(source_path, copy_path) end
			if is_created then versions_by_path[relative_path] = { original_version_tag = original_version_tag, fallback_version_tag = find_version_tag(copy_path), incoming_version_tag = nil } end
		end, function(relative_path) if choose_initial_content(relative_path) ~= "nothing" then files.create_private_directories(stand_in .. "/" .. relative_path) end end)
		-- A database without the log that belongs to it isn't what it was. What isn't noted here counts as unknown, so nothing in the folder is taken for older.
		for relative_path in pairs(versions_by_path) do
			local log_path = relative_path .. "-wal"
			if find_version_tag(folder .. "/" .. log_path) and not versions_by_path[log_path] and choose_initial_content(log_path) ~= "nothing" then
				files.remove_file_or_link(stand_in .. "/" .. relative_path)
				versions_by_path[relative_path] = nil
			end
		end
		if write_versions(stand_in, versions_by_path) then return end
		-- What is typed from now on needs the room more, and without the note nobody would find it later.
		for name in pairs(versions_by_path) do files.remove_file_or_link(stand_in .. "/" .. name) end
		write_versions(stand_in, {})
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
			-- A link was there from the beginning, or leads somewhere where nothing is lost.
			if error_message or file_type ~= "file" then return end
			local source_path, destination_path = fallback_folder .. "/" .. relative_path, folder .. "/" .. relative_path
			-- An attempt before can have given it that name already.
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
