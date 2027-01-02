-- Private copies of SQLite database files, for reading or changing what a database holds without touching its file: SQLite takes locks
-- on a file that it opens, which another program would wait for, and can write beside it.
local file_systems = require("files.file_system")
local path_types = require("path")

local M = {}

-- remove_private_database_copy(): removes the copy and what SQLite wrote beside it.
--: PrivateDatabaseCopy = { private_database_path = String, remove_private_database_copy = Function({}, {}) }
-- copy_database_file(database_path) -> the copy, or nil and why not. It holds what the database held at one moment.
--: DatabaseFileCopier = { copy_database_file = Function({ String }, { Optional(PrivateDatabaseCopy), Optional(String) }) }

-- A file that is larger isn't copied, as the copy is in memory once.
local MAX_FILE_BYTES = 1024 * 1024 * 1024
local MAX_READ_ATTEMPTS = 3

local function is_same_file_version(one, other)
	--: is(one, Optional(path_types.Stat)); is(other, Optional(path_types.Stat))
	--: returns(Boolean)
	if not one or not other then return one == other end
	return one.size == other.size and one.mtime == other.mtime and one.mtime_nsec == other.mtime_nsec
end

-- parent_folder_path: a folder of the app's own, for what can be removed at any time.
function M.create_database_file_copier(file_system, parent_folder_path, generate_random_bytes)
	--: is(file_system, file_systems.FileSystem); is(parent_folder_path, String); is(generate_random_bytes, Function({ Number }, { String }))
	--: returns(DatabaseFileCopier)

	-- The file and its write-ahead log as they were together: neither changed while both were read. The third is why there are none.
	local function read_database_file(database_path)
		--: is(database_path, String)
		--: returns(Optional(String), Optional(String), Optional(String))
		local log_path = database_path .. "-wal"
		for _ = 1, MAX_READ_ATTEMPTS do
			local stat_before, why = file_system.stat(database_path)
			if not stat_before then return nil, nil, why end
			if stat_before.size > MAX_FILE_BYTES then return nil, nil, "it is larger than 1 GiB" end
			local log_stat_before = file_system.stat(log_path)
			if log_stat_before and log_stat_before.size > MAX_FILE_BYTES then return nil, nil, "its log is larger than 1 GiB" end
			local has_log = log_stat_before ~= nil and log_stat_before.size > 0
			local database_bytes, read_error = file_system.read_file(database_path)
			if not database_bytes then return nil, nil, read_error end
			local log_bytes = has_log and file_system.read_file(log_path) or nil
			if is_same_file_version(stat_before, (file_system.stat(database_path))) and is_same_file_version(log_stat_before, (file_system.stat(log_path))) and (log_bytes or not has_log) then return database_bytes, log_bytes, nil end
		end
		return nil, nil, "another program kept writing to it"
	end

	return { copy_database_file = function(database_path)
		local database_bytes, log_bytes, why = read_database_file(database_path)
		if not database_bytes then return nil, why or "it can't be read" end
		local folder_path = parent_folder_path .. "/database copy " .. generate_random_bytes(8):gsub(".", function(character)
			--: is(character, String)
			return ("%02x"):format(character:byte() or 0)
		end)
		local copy_path = folder_path .. "/" .. (database_path:match("[^/]*$") or "")
		local function remove()
			for _, ending in ipairs({ "", "-wal", "-shm", "-journal" }) do file_system.remove_file_or_link(copy_path .. ending) end
			file_system.remove_empty_directory(folder_path)
		end
		local is_written, write_error = file_system.create_private_directories(folder_path)
		if is_written then is_written, write_error = file_system.replace_file_without_sync(copy_path, database_bytes) end
		if is_written and log_bytes then is_written, write_error = file_system.replace_file_without_sync(copy_path .. "-wal", log_bytes) end
		if not is_written then
			remove()
			return nil, write_error or "the copy can't be written"
		end
		return { private_database_path = copy_path, remove_private_database_copy = remove }, nil
	end }
end

return M
