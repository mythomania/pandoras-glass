-- Temporary files for programs that need content as a named file, such as file managers.
local file_system = require("files.file_system")
local path = require("path")

-- Each file has its own folder, because names can be equal. The folders are reused, so their number is limited.
local MAX_FOLDERS, MAX_AGE_SECONDS = 64, 86400

-- directory: Must not be used by anything else.
--: TemporaryFilesOptions = { files = file_system.FileSystem, now_unix_seconds = Function({}, { Number }), directory = String }
--: is_data_type(TemporaryFilesOptions)

local M = {}

-- Removes control characters and anything that would lead to another directory. Limits the name to 200 bytes, because ext4 and others allow
-- 255.
function M.sanitize_file_name(name)
	--: is(name, String)
	--: returns(String)
	local sanitized_name = name:gsub("[/%c]", " "):gsub("^[%s.]+", ""):gsub("%s+$", "")
	if #sanitized_name > 200 then
		local extension = sanitized_name:match("%.%w+$") or ""
		sanitized_name = sanitized_name:sub(1, 200 - #extension):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. extension
	end
	return sanitized_name ~= "" and sanitized_name or "Untitled"
end

-- create_file(name, bytes): Creates a file with this content, and with this name as far as that is possible. Returns its path, or nil and
--   an error message.
-- delete_old_files(): Deletes files that are older than a day. Programs don't say when they no longer need a file, and a clipboard can keep
--   a path for a long time.
--: TemporaryFiles = { create_file = Function({ String, String }, { Optional(String), Optional(String) }), delete_old_files = Function({}, {}) }
function M.create_temporary_files(options)
	--: is(options, TemporaryFilesOptions)
	--: returns(TemporaryFiles)
	local files, last_folder_number = options.files, 0
	local function get_folder_path(folder_number)
		--: is(folder_number, Number)
		--: returns(String)
		return path.join(options.directory, ("%02d"):format(folder_number))
	end
	-- In seconds. Returns math.huge if the folder is empty.
	local function get_newest_file_age(folder_number)
		--: is(folder_number, Number)
		--: returns(Number)
		local age = math.huge
		for _, entry in ipairs(files.list_directory(get_folder_path(folder_number)) or {}) do
			local stat = files.stat(path.join(get_folder_path(folder_number), entry.name))
			if stat then age = math.min(age, options.now_unix_seconds() - stat.mtime) end
		end
		return age
	end
	local function remove_files(folder_number)
		--: is(folder_number, Number)
		--: returns()
		for _, entry in ipairs(files.list_directory(get_folder_path(folder_number)) or {}) do files.remove_file_or_link(path.join(get_folder_path(folder_number), entry.name)) end
	end
	return { create_file = function(name, bytes)
			--: is(name, String)
			--: is(bytes, String)
			-- Use an empty folder, or else the one whose file is the oldest.
			local chosen_folder_number, max_age = last_folder_number % MAX_FOLDERS + 1, -1
			for i = 1, MAX_FOLDERS do
				local folder_number = (last_folder_number + i - 1) % MAX_FOLDERS + 1
				local age = get_newest_file_age(folder_number)
				if age > max_age then chosen_folder_number, max_age = folder_number, age end
				if age == math.huge then break end
			end
			last_folder_number = chosen_folder_number
			remove_files(chosen_folder_number)
			local file_path = path.join(get_folder_path(chosen_folder_number), M.sanitize_file_name(name))
			local is_written, error_message = files.replace_file_without_sync(file_path, bytes)
			if not is_written then return nil, error_message end
			return file_path
		end, delete_old_files = function()
			for folder_number = 1, MAX_FOLDERS do if get_newest_file_age(folder_number) > MAX_AGE_SECONDS then remove_files(folder_number) end end
		end }
end

return M
