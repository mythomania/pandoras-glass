-- Implements files.replaceable_text_file over a file system, which it narrows to one file.
--
-- The new content is written to another file in the same directory, which then exchanges names with the old one in one step. Only after that can the replaced content be checked for certain: if it
-- isn't what was expected, the names are exchanged again. So there is a whole file at every moment.
local failures = require("failures")
--: local file_system_interfaces = require("files.file_system")
local replaceable_text_files = require("files.replaceable_text_file")

local M = {}

-- replaceable_text_file_path: can be a symbolic link, which stays one, or not exist yet.
--: FileSystemReplaceableTextFileDependencies = { replaceable_text_file_system = file_system_interfaces.FileSystem, replaceable_text_file_path = String }

local MAX_TEMPORARY_NAME_COUNT = 1000

local function create_rejection(message)
	--: is(message, Optional(String))
	--: returns(failures.RequestRejected)
	return { discriminator = "request rejected", rejection_message = message or "" }
end

function M.create_file_system_replaceable_text_file(dependencies)
	--: is(dependencies, FileSystemReplaceableTextFileDependencies)
	--: returns(replaceable_text_files.ReplaceableTextFile)
	local files, file_path = dependencies.replaceable_text_file_system, dependencies.replaceable_text_file_path

	local function read_state()
		--: returns(replaceable_text_files.TextFileState, Nil)
		--: returns(Nil, replaceable_text_files.TextFileReadError)
		if files.is_path_free(file_path) then return { resolved_text_file_path = file_path, text_file_content = nil }, nil end
		local resolved_path, path_error = files.realpath(file_path)
		if not resolved_path then return nil, create_rejection(path_error) end
		local status, status_error = files.status(resolved_path)
		if not status then return nil, create_rejection(status_error) end
		if status.file_type ~= "file" then return nil, create_rejection(resolved_path .. " isn't a file") end
		local content, read_error = files.read_file(resolved_path)
		if not content then return nil, create_rejection(read_error) end
		return { resolved_text_file_path = resolved_path, text_file_content = content }, nil
	end

	local function check_replacement()
		--: returns(True, Nil)
		--: returns(Nil, replaceable_text_files.TextFileReadError)
		if files.is_path_free(file_path) then return true, nil end
		-- Replacing it would work, but whoever made it read-only didn't want that.
		if not files.can_write(file_path) then return nil, failures.permission_denied end
		local resolved_path, path_error = files.realpath(file_path)
		if not resolved_path then return nil, create_rejection(path_error) end
		local status, status_error = files.status(resolved_path)
		if not status then return nil, create_rejection(status_error) end
		if status.hard_link_count > 1 then return nil, create_rejection("the file has several names (hard links), of which only one would get the change") end
		return true, nil
	end

	-- Creates an empty file that only this user can access.
	local function create_temporary_file(directory_path, file_name)
		--: is(directory_path, String); is(file_name, String)
		--: returns(String, Nil)
		--: returns(Nil, failures.RequestRejected)
		-- A file that was left by a crash can have the only copy of something, so its name isn't used again.
		for i = 1, MAX_TEMPORARY_NAME_COUNT do
			local temporary_path = ("%s/.%s.%d.pdog-new"):format(directory_path, file_name, i)
			if files.is_path_free(temporary_path) then
				local temporary_file, create_error = files.create_private_file(temporary_path)
				if not temporary_file then return nil, create_rejection(create_error) end
				temporary_file:close()
				return temporary_path, nil
			end
		end
		return nil, create_rejection("there are too many temporary files next to it")
	end

	local function replace_content(expected_state, new_content)
		--: is(expected_state, replaceable_text_files.TextFileState); is(new_content, String)
		--: returns(replaceable_text_files.TextFileReplacement, Nil)
		--: returns(Nil, replaceable_text_files.TextFileReadError)
		local can_replace, check_error = check_replacement()
		if not can_replace then return nil, check_error end
		local current_state, state_error = read_state()
		if not current_state then return nil, state_error end
		local replaced_path, expected_content = expected_state.resolved_text_file_path, expected_state.text_file_content
		if current_state.resolved_text_file_path ~= replaced_path or current_state.text_file_content ~= expected_content then return { text_file_replacement_outcome = "text file outdated" }, nil end
		local directory_path, file_name = replaced_path:match("^(.*)/([^/]+)$")
		if type(directory_path) ~= "string" or type(file_name) ~= "string" then return nil, create_rejection("not a path of a file") end
		if not expected_content and directory_path ~= "" then
			local is_created, create_error = files.create_private_directories(directory_path)
			if not is_created then return nil, create_rejection(create_error) end
		end
		local new_path, temporary_error = create_temporary_file(directory_path, file_name)
		if not new_path then return nil, temporary_error end
		local function give_up(message)
			--: is(message, Optional(String))
			--: returns(Nil, failures.RequestRejected)
			files.remove_file_or_link(new_path)
			return nil, create_rejection(message)
		end
		local function sync_names()
			--: returns()
			files.sync_directory(directory_path == "" and "/" or directory_path)
		end
		-- Keeps the permissions of the empty file, so nobody else can read the content meanwhile.
		local is_written, write_error = files.replace_file(new_path, new_content)
		if not is_written then return give_up(write_error) end

		if not expected_content then
			local is_named, name_error = files.rename_without_replacing(new_path, replaced_path)
			if not is_named then
				files.remove_file_or_link(new_path)
				if not files.is_path_free(replaced_path) then return { text_file_replacement_outcome = "text file outdated" }, nil end
				return nil, create_rejection(name_error)
			end
			sync_names()
			return { text_file_replacement_outcome = "text file replaced" }, nil
		end

		local status, status_error = files.status(replaced_path)
		if not status then return give_up(status_error) end
		local attributes, attributes_error = files.list_extended_attributes(replaced_path)
		if not attributes then return give_up(attributes_error) end
		for _, attribute in ipairs(attributes) do
			local is_set, set_error = files.set_extended_attribute(new_path, attribute.name, attribute.text)
			if not is_set then return give_up(set_error) end
		end
		local has_permissions, permissions_error = files.set_permissions(new_path, status.permission_bits)
		if not has_permissions then return give_up(permissions_error) end

		if not files.exchange_names(new_path, replaced_path) then
			-- This file system can't exchange names. What another program writes between this check and the next step is lost.
			if files.read_file(replaced_path) ~= expected_content then
				files.remove_file_or_link(new_path)
				return { text_file_replacement_outcome = "text file outdated" }, nil
			end
			local is_replaced, replace_error = files.rename_and_replace(new_path, replaced_path)
			if not is_replaced then return give_up(replace_error) end
			sync_names()
			return { text_file_replacement_outcome = "text file replaced" }, nil
		end
		sync_names()
		if files.read_file(new_path) == expected_content then
			files.remove_file_or_link(new_path)
			return { text_file_replacement_outcome = "text file replaced" }, nil
		end
		if files.exchange_names(new_path, replaced_path) and files.read_file(new_path) == new_content then
			sync_names()
			files.remove_file_or_link(new_path)
			return { text_file_replacement_outcome = "text file outdated" }, nil
		end
		return { text_file_replacement_outcome = "text file replacement interrupted", kept_text_file_path = new_path }, nil
	end

	return { read_text_file_state = read_state, check_text_file_replacement = check_replacement, replace_text_file_content = replace_content }
end

return M
