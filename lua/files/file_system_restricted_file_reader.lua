-- Implements files.restricted_file_reader over a file system, which it narrows to the given directories. The check and the access that follows it are
-- separate steps, so a program that replaces a directory with a link between the two can lead the access elsewhere. It protects against what is written
-- in the files that are read, not against a program that changes them while they are read.
local failures = require("failures")
--: local file_system_interfaces = require("files.file_system")
local results = require("results")
local restricted_file_readers = require("files.restricted_file_reader")

local M = {}

-- readable_directory_paths: absolute. One can be a link, such as NixOS's /run/current-system: what it leads to at the time of a call can be read then.
--: FileSystemRestrictedFileReaderDependencies = { readable_file_system = file_system_interfaces.FileSystem, readable_directory_paths = List(String) }

-- The path with "." and ".." taken out as text, without looking at any link.
local function normalize_path_text(absolute_path)
	--: is(absolute_path, String)
	--: returns(String)
	local components = {} --: is(components, List(String))
	for component in absolute_path:gmatch("[^/]+") do
		if component == ".." then components[#components] = nil
		elseif component ~= "." then components[#components + 1] = component end
	end
	return "/" .. table.concat(components, "/")
end

local function is_inside_any_directory(item_path, directory_paths)
	--: is(item_path, String); is(directory_paths, List(String))
	--: returns(Boolean)
	for _, directory_path in ipairs(directory_paths) do
		if directory_path == "/" or item_path == directory_path or item_path:sub(1, #directory_path + 1) == directory_path .. "/" then return true end
	end
	return false
end

local function reject_request(rejection_message)
	--: is(rejection_message, String)
	--: returns(failures.RequestRejected)
	return { discriminator = "request rejected", rejection_message = rejection_message }
end

function M.create_file_system_restricted_file_reader(dependencies)
	--: is(dependencies, FileSystemRestrictedFileReaderDependencies)
	--: returns(restricted_file_readers.RestrictedFileReader)
	local file_system = dependencies.readable_file_system
	local written_directory_paths = {} --: is(written_directory_paths, List(String))
	for i, directory_path in ipairs(dependencies.readable_directory_paths) do written_directory_paths[i] = normalize_path_text(directory_path) end

	-- A path without links can only be textually inside a written directory if that is no link, so resolving the directories is needed only otherwise.
	local function is_allowed(item_path)
		--: is(item_path, String)
		--: returns(Boolean)
		if is_inside_any_directory(item_path, written_directory_paths) then return true end
		local resolved_directory_paths = {} --: is(resolved_directory_paths, List(String))
		for _, directory_path in ipairs(written_directory_paths) do
			local resolved_directory_path = file_system.realpath(directory_path)
			if resolved_directory_path then resolved_directory_paths[#resolved_directory_paths + 1] = resolved_directory_path end
		end
		return is_inside_any_directory(item_path, resolved_directory_paths)
	end

	local function resolve_path_links(readable_path)
		--: is(readable_path, String)
		--: returns(String, Nil)
		--: returns(Nil, restricted_file_readers.RestrictedFileReadError)
		if readable_path:sub(1, 1) ~= "/" then return nil, reject_request("not an absolute path: " .. readable_path) end
		if not is_allowed(normalize_path_text(readable_path)) then return nil, failures.permission_denied end
		local resolved_path = file_system.realpath(readable_path)
		if not resolved_path then return nil, restricted_file_readers.path_not_found end
		if not is_allowed(resolved_path) then return nil, failures.permission_denied end
		return resolved_path, nil
	end

	return {
		resolve_path_links = resolve_path_links,
		read_restricted_file_bytes = function(readable_file_path)
			--: is(readable_file_path, String)
			local resolved_path, resolve_error = resolve_path_links(readable_file_path)
			if not resolved_path then return nil, resolve_error end
			local file_bytes, error_message = file_system.read_file(resolved_path)
			if not file_bytes then return nil, reject_request(error_message or "cannot read " .. resolved_path) end
			return file_bytes, nil
		end,
		read_first_file_bytes = function(readable_file_path, max_read_byte_count)
			--: is(readable_file_path, String); is(max_read_byte_count, Number)
			local resolved_path, resolve_error = resolve_path_links(readable_file_path)
			if not resolved_path then return nil, resolve_error end
			local file, error_message = file_system.open_file_for_reading(resolved_path)
			if not file then return nil, reject_request(error_message or "cannot open " .. resolved_path) end
			local first_bytes, read_error_message = file:read(max_read_byte_count)
			file:close()
			if not first_bytes then return nil, reject_request(read_error_message or "cannot read " .. resolved_path) end
			return first_bytes, nil
		end,
		list_directory_entry_names = function(readable_directory_path)
			--: is(readable_directory_path, String)
			local resolved_path, resolve_error = resolve_path_links(readable_directory_path)
			if not resolved_path then return nil, resolve_error end
			local entries, error_message = file_system.list_directory(resolved_path)
			if not entries then return nil, reject_request(error_message or "cannot list " .. resolved_path) end
			local entry_names = {} --: is(entry_names, List(String))
			for i, entry in ipairs(entries) do entry_names[i] = entry.name end
			return entry_names, nil
		end,
		find_restricted_file_status = function(readable_path)
			--: is(readable_path, String)
			local resolved_path, resolve_error = resolve_path_links(readable_path)
			if not resolved_path then return nil, resolve_error end
			local path_status = file_system.stat(resolved_path)
			if not path_status then return nil, restricted_file_readers.path_not_found end
			local restricted_file_status = { is_restricted_path_directory = file_system.find_file_type(resolved_path) == "dir", file_size_bytes = path_status.size, file_modified_at_unix_seconds = path_status.mtime + path_status.mtime_nsec / 1e9 } --: is(restricted_file_status, restricted_file_readers.RestrictedFileStatus)
			return restricted_file_status, nil
		end,
		find_download_origin_url = function(readable_file_path)
			--: is(readable_file_path, String)
			local resolved_path, resolve_error = resolve_path_links(readable_file_path)
			if not resolved_path then return nil, resolve_error end
			for _, attribute in ipairs(file_system.list_extended_attributes(resolved_path) or {}) do
				-- freedesktop.org, "Common Extended Attributes".
				if attribute.name == "user.xdg.origin.url" or attribute.name == "xdg.origin.url" then return attribute.text or "", nil end
			end
			return "", nil
		end,
	}
end

return M
