-- Implements files.trash with the trash that the desktops on Linux share (specifications.freedesktop.org/trash, 1.0).
--
-- Lists the home trash and, on every mounted file system, "$topdir/.Trash/$uid" (only if ".Trash" is a real directory with the sticky bit)
-- and "$topdir/.Trash-$uid". Moves items to the home trash, and on other file systems to ".Trash/$uid" if it can be used, else to ".Trash-$uid".
local days = require("times.days")
local folder = require("folders.folder")
local move_items = require("files.move_items")
local file_system = require("files.file_system")
local paths = require("path")
local results = require("results")
local trashes = require("files.trash")
local time_zones = require("times.time_zones")

--: local TrashedPathCallback = trashes.TrashedPathCallback
--: local TrashCompletionCallback = trashes.TrashCompletionCallback
--: local TrashInfo = trashes.TrashInfo
-- home_path: The home directory. data_path: $XDG_DATA_HOME.
-- schedule(callback): Calls back after other waiting work. nil: list_trash_items does everything in one go.
--: TrashOptions = {
--:   get_folder = Function({ String }, { folder.Folder }),
--:   files = file_system.FileSystem,
--:   home_path = String,
--:   data_path = String,
--:   user_id = Number,
--:   time_zone = time_zones.TimeZone,
--:   now_unix_seconds = Function({}, { Number }),
--:   schedule = Optional(Function({ Function({}, {}) }, {})),
--: }
--: is_data_type(TrashOptions)
-- A "trash directory" of the specification, with its two subdirectories.
-- top_path: The "top directory". Relative paths in the info files begin there. "" for absolute ones.
--: TrashDirectory = { files_path = String, info_path = String, top_path = String }

local INFO_EXTENSION = ".trashinfo"
local MAX_INFO_FILES_PER_STEP = 200
-- Types in proc_pid_mountinfo(5) that don't contain files of users, or that mount something when they are accessed (autofs).
local IGNORED_FILE_SYSTEMS = { proc = true, sysfs = true, devtmpfs = true, devpts = true, cgroup = true, cgroup2 = true, securityfs = true, debugfs = true, tracefs = true, pstore = true, bpf = true, configfs = true, mqueue = true, hugetlbfs = true, autofs = true, binfmt_misc = true, fusectl = true, efivarfs = true, nsfs = true, rpc_pipefs = true }
--: is(IGNORED_FILE_SYSTEMS, Set(String))

local function get_name(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function create_trash(options)
	--: is(options, TrashOptions)
	--: returns(trashes.Trash)
	local files = options.files
	local home_trash_path, user_trash_suffix = options.data_path .. "/Trash", "/.Trash-" .. options.user_id

	-- Returns the top directory of the file system that contains the item, or nil if the home directory is on the same one. Items are
	-- trashed on their own file system, because moving them to another one isn't atomic.
	local function find_top_directory(item_path)
		--: is(item_path, String)
		--: returns(Optional(String))
		local home_status, device_id = files.status(options.home_path), nil
		--: is(device_id, Optional(Number))
		repeat
			item_path = paths.dirname(item_path)
			local parent_status = files.status(item_path)
			device_id = parent_status and parent_status.device_id
		until device_id or item_path == "/"
		if not home_status or not device_id or device_id == home_status.device_id then return nil end
		while item_path ~= "/" do
			local parent_status = files.status(paths.dirname(item_path))
			if not parent_status or parent_status.device_id ~= device_id then break end
			item_path = paths.dirname(item_path)
		end
		return item_path == "/" and "" or item_path
	end

	local shared_trash_suffix = "/.Trash/" .. options.user_id

	-- Returns the user's trash directory in "$topdir/.Trash", which needn't exist yet. The specification requires that ".Trash" has the sticky
	-- bit and isn't a link. nil if it can't be used, also if the user's own directory is a link, which wouldn't be listed.
	local function find_user_directory_in_shared_trash(top_path)
		--: is(top_path, String)
		--: returns(Optional(String))
		local shared_trash_status = files.status(top_path .. "/.Trash")
		if not shared_trash_status or shared_trash_status.file_type ~= "dir" or not shared_trash_status.has_sticky_bit or files.is_link(top_path .. "/.Trash") then return nil end
		local user_directory_in_shared_trash = top_path .. shared_trash_suffix
		return not files.is_link(user_directory_in_shared_trash) and user_directory_in_shared_trash or nil
	end

	local function create_trash_subdirectories(trash_path, top_path)
		--: is(trash_path, String)
		--: is(top_path, String)
		--: returns(Optional(TrashDirectory), Optional(String))
		local trash_directory = { files_path = trash_path .. "/files", info_path = trash_path .. "/info", top_path = top_path } --: is(trash_directory, TrashDirectory)
		for _, directory_path in ipairs({ trash_directory.files_path, trash_directory.info_path }) do
			local is_created, error_message = files.create_private_directories(directory_path)
			if not is_created then return nil, directory_path .. " can't be created: " .. tostring(error_message) end
		end
		return trash_directory, nil
	end

	local function create_trash_directory(item_path)
		--: is(item_path, String)
		--: returns(Optional(TrashDirectory), Optional(String))
		local top_path = find_top_directory(item_path)
		if not top_path then return create_trash_subdirectories(home_trash_path, "") end
		local user_directory_in_shared_trash = find_user_directory_in_shared_trash(top_path)
		if user_directory_in_shared_trash then
			local shared_trash_directory = create_trash_subdirectories(user_directory_in_shared_trash, top_path)
			if shared_trash_directory then return shared_trash_directory, nil end
		end
		return create_trash_subdirectories(top_path .. user_trash_suffix, top_path)
	end

	local function create_info_text(item_path, top_path, trashed_at_unix_seconds)
		--: is(item_path, String)
		--: is(top_path, String)
		--: is(trashed_at_unix_seconds, Optional(Number))
		--: returns(String)
		if top_path ~= "" and item_path:sub(1, #top_path + 1) == top_path .. "/" then item_path = item_path:sub(#top_path + 2) end
		local day, hour, minute, second = days.date_and_time_from_clock(time_zones.clock_from_unix_seconds(options.time_zone, trashed_at_unix_seconds or options.now_unix_seconds()))
		return "[Trash Info]\nPath=" .. item_path:gsub("[^%w%-%._~/]", function(character)
			--: is(character, String)
			return ("%%%02X"):format(character:byte() or 0)
		end) .. ("\nDeletionDate=%04d-%02d-%02dT%02d:%02d:%02d\n"):format(day.year, day.month, day.day, hour, minute, second)
	end

	-- Creates the info file before the item is moved, so that the original path of everything in the trash is known. Creating it also
	-- reserves the name.
	-- callback(trash_directory, name): nil and an error message if it failed.
	-- original_info: Is written instead of the path and the current time.
	local function reserve_name(item_path, callback, original_info)
		--: is(item_path, String)
		--: is(callback, Function({ Optional(TrashDirectory), String }, {}))
		--: is(original_info, Optional(TrashInfo))
		--: returns()
		local trash_directory, error_message = create_trash_directory(item_path)
		if not trash_directory then return callback(nil, error_message or "") end
		local reserved_directory, info_folder, name = trash_directory, options.get_folder(trash_directory.info_path), get_name(original_info and original_info.origin or item_path)
		local add_file, stem, extension = info_folder.add_file, name:match("^(.+)(%.[^.]+)$")
		if not add_file then return callback(nil, "can't write to " .. reserved_directory.info_path) end
		local function try_number(number)
			--: is(number, Number)
			--: returns()
			local free_name = number == 1 and name or (stem or name) .. " " .. number .. (extension or "")
			if not files.is_path_free(reserved_directory.files_path .. "/" .. free_name) then return try_number(number + 1) end
			add_file({ name = free_name .. INFO_EXTENSION, content = create_info_text(original_info and original_info.origin or item_path, reserved_directory.top_path, original_info and original_info.trashed_at_unix_seconds) }, function(result)
				if result.discriminator == "done" then return callback(reserved_directory, free_name) end
				if not files.is_path_free(reserved_directory.info_path .. "/" .. free_name .. INFO_EXTENSION) then return try_number(number + 1) end
				callback(nil, results.error_message_from_result(result))
			end)
		end
		try_number(1)
	end

	local move_item = move_items({ get_folder = options.get_folder, files = files })

	local function is_in_trash(path)
		--: is(path, String)
		--: returns(Boolean)
		return path:sub(1, #home_trash_path + 7) == home_trash_path .. "/files/" or path:find(user_trash_suffix .. "/files/", 1, true) ~= nil or path:find(shared_trash_suffix .. "/files/", 1, true) ~= nil
	end

	-- Ignores errors, because an info file without an item isn't listed.
	local function remove_info_file(item_path)
		--: is(item_path, String)
		--: returns()
		local trash_path, name = item_path:match("^(.*)/files/([^/]+)$")
		if trash_path and name and is_in_trash(item_path) then files.remove_file_or_link(trash_path .. "/info/" .. name .. INFO_EXTENSION) end
	end

	-- Decodes the octal escapes in proc_pid_mountinfo(5).
	local function unescape_mount_path(text)
		--: is(text, String)
		--: returns(String)
		return (text:gsub("\\(%d%d%d)", function(digits)
			--: is(digits, String)
			return string.char((tonumber(digits, 8) or 0) % 256)
		end))
	end
	-- Returns all trash directories that exist now. The specification requires that "$topdir/.Trash" has the sticky bit and isn't a link.
	local function list_trash_directories()
		--: returns(List(TrashDirectory))
		local trash_directories, is_listed = {}, {} --: is(trash_directories, List(TrashDirectory)); is(is_listed, Set(String))
		local function add(trash_path, top_path)
			--: is(trash_path, String); is(top_path, String)
			--: returns()
			if is_listed[trash_path] or files.find_file_type(trash_path .. "/files") ~= "dir" or files.is_link(trash_path) then return end
			is_listed[trash_path] = true
			trash_directories[#trash_directories + 1] = { files_path = trash_path .. "/files", info_path = trash_path .. "/info", top_path = top_path }
		end
		add(home_trash_path, "")
		for line in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local mount_path, file_system_type = line:match("^%d+ %d+ %S+ %S+ (%S+) .-%- (%S+)")
			if not mount_path or not file_system_type or IGNORED_FILE_SYSTEMS[file_system_type] then continue end
			local top_path = unescape_mount_path(mount_path)
			if top_path == "/" then top_path = "" end
			local user_directory_in_shared_trash = find_user_directory_in_shared_trash(top_path)
			if user_directory_in_shared_trash then add(user_directory_in_shared_trash, top_path) end
			add(top_path .. user_trash_suffix, top_path)
		end
		return trash_directories
	end

	-- Path is percent-encoded, and relative to the top directory unless it begins with "/". DeletionDate is in local time.
	local function read_trash_info(trash_directory, name)
		--: is(trash_directory, TrashDirectory); is(name, String)
		--: returns(Optional(TrashInfo))
		local text = files.read_file(trash_directory.info_path .. "/" .. name .. INFO_EXTENSION)
		local original_path = text and text:match("^%[Trash Info%]") and text:match("\nPath=([^\r\n]*)")
		if not text or not original_path then return nil end
		original_path = original_path:gsub("%%(%x%x)", function(digits)
			--: is(digits, String)
			return string.char(tonumber(digits, 16) or 0)
		end)
		if original_path == "" or original_path:find("%z") then return nil end
		if original_path:sub(1, 1) ~= "/" then original_path = trash_directory.top_path .. "/" .. original_path end
		local year, month, day, hour, minute, second = text:match("\nDeletionDate=(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
		local day_trashed = { year = tonumber(year) or 0, month = tonumber(month) or 0, day = tonumber(day) or 0 } --: is(day_trashed, days.Day)
		local trashed_at_unix_seconds = year and days.is_valid_day(day_trashed) and time_zones.unix_seconds_from_clock(options.time_zone, days.clock_from_date_and_time(day_trashed, tonumber(hour) or 0, tonumber(minute) or 0, tonumber(second) or 0)) or nil
		local trash_info = { path = trash_directory.files_path .. "/" .. name, origin = original_path, trashed_at_unix_seconds = trashed_at_unix_seconds } --: is(trash_info, TrashInfo)
		return trash_info
	end

	return { move_path_to_trash = function(item_path, expected_entity_tag, callback, original_info)
		reserve_name(item_path, function(trash_directory, name)
			if not trash_directory then return callback(nil, name) end
			local trashed_path = trash_directory.files_path .. "/" .. name
			move_item(item_path, trashed_path, expected_entity_tag, function(error_message)
				if not error_message then return callback(trashed_path, "") end
				remove_info_file(trashed_path)
				callback(nil, error_message)
			end)
		end, original_info)
	end, list_trash_items = function(callback)
		local trash_infos, trash_directories, schedule = {}, list_trash_directories(), options.schedule --: is(trash_infos, List(TrashInfo))
		-- The info files of the current trash directory, and how many of them have been read.
		local names, read_count, directory_index = {}, 0, 0 --: is(names, List(String)); is(read_count, Number); is(directory_index, Number)
		local function read_next_info_files()
			for _ = 1, schedule and MAX_INFO_FILES_PER_STEP or math.huge do
				local trash_directory = trash_directories[directory_index]
				local name = names[read_count + 1]
				if not trash_directory or not name then
					directory_index = directory_index + 1
					trash_directory = trash_directories[directory_index]
					if not trash_directory then return callback(trash_infos) end
					names, read_count = {}, 0
					for _, entry in ipairs(files.list_directory(trash_directory.info_path) or {}) do
						if entry.name:sub(-#INFO_EXTENSION) == INFO_EXTENSION and #entry.name > #INFO_EXTENSION then names[#names + 1] = entry.name:sub(1, -#INFO_EXTENSION - 1) end
					end
					continue
				end
				read_count = read_count + 1
				-- There can be an info file without an item, because it's created first.
				local trash_info = not files.is_path_free(trash_directory.files_path .. "/" .. name) and read_trash_info(trash_directory, name) or nil
				if trash_info then trash_infos[#trash_infos + 1] = trash_info end
			end
			if schedule then schedule(read_next_info_files) end
		end
		read_next_info_files()
	end, find_trash_info = function(item_path)
		local files_path, name = item_path:match("^(.*/files)/([^/]+)$")
		if not files_path or not name then return nil end
		for _, trash_directory in ipairs(list_trash_directories()) do if trash_directory.files_path == files_path then return read_trash_info(trash_directory, name) end end
		return nil
	end, list_trash_folders = function()
		local folder_paths = {} --: is(folder_paths, List(String))
		for i, trash_directory in ipairs(list_trash_directories()) do folder_paths[i] = trash_directory.files_path end
		return folder_paths
	end, restore_from_trash = function(item_path, new_path, expected_entity_tag, callback)
		move_item(item_path, new_path, expected_entity_tag, function(error_message)
			if not error_message then remove_info_file(item_path) end
			callback(error_message)
		end)
	end, add_file_content = function(item_path, content, callback)
		reserve_name(item_path, function(trash_directory, name)
			if not trash_directory then return callback(nil, name) end
			local add_file = options.get_folder(trash_directory.files_path).add_file
			if not add_file then return callback(nil, "can't write to " .. trash_directory.files_path) end
			add_file({ name = name, content = content }, function(result)
				local trashed_path = trash_directory.files_path .. "/" .. name
				if result.discriminator == "done" then return callback(trashed_path, "") end
				remove_info_file(trashed_path)
				callback(nil, results.error_message_from_result(result))
			end)
		end)
	end, delete_permanently = function(item_path, expected_entity_tag, callback)
		return folder.remove_entry_with_contents_if_unchanged(options.get_folder(paths.dirname(item_path)), get_name(item_path), expected_entity_tag, function(removal_result)
			if removal_result.discriminator ~= "done" then return callback(results.error_message_from_result(removal_result)) end
			remove_info_file(item_path)
			callback(nil)
		end)
	end, is_in_trash = is_in_trash }
end

return create_trash
