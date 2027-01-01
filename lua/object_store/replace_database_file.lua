-- Replaces a file with a copy of a store (object_store.store) or any other SQLite database, completely or not at all.
local c_sqlite = require("c.sqlite")
local file_system = require("files.file_system")
local paths = require("path")
local sqlite_database = require("object_store.sqlite_database")

-- Copies the database at source_path, including what is only in its write-ahead log, to target_path. The source isn't changed. Returns
-- true, or nil and an error message. No other process may have the target open.
-- on_before_rename(path): Called right before the finished copy at this path is renamed to target_path.
local function replace_database_file(library, files, source_path, target_path, on_before_rename)
	--: is(library, c_sqlite.Library); is(files, file_system.FileSystem); is(source_path, String); is(target_path, String); is(on_before_rename, Function({ String }, {}))
	--: returns(Optional(Boolean), Optional(String))
	-- Returns nil, or an error message.
	local function execute_in_database(path, sql)
		--: is(path, String); is(sql, String)
		--: returns(Optional(String))
		local database, open_error = sqlite_database.open_database(library, path)
		if not database then return open_error or "it can't be opened" end
		local is_done, execute_error = pcall(function()
			database:execute(sql)
		end)
		database:close()
		return not is_done and (execute_error or "it can't be read") or nil
	end
	local is_created, create_error = files.create_private_directories(paths.dirname(target_path))
	if not is_created then return nil, create_error end
	local temporary_path = target_path .. ".tmp"
	files.remove_file_or_link(temporary_path)
	local error_message = execute_in_database(source_path, "vacuum into '" .. temporary_path:gsub("'", "''") .. "'")
	-- SQLite removes the write-ahead log when the last connection is closed. If the log of the old file remained, SQLite would apply it to
	-- the new one and damage it.
	if not error_message and files.find_file_type(target_path) then error_message = execute_in_database(target_path, "pragma wal_checkpoint(truncate)") end
	if not error_message and files.find_file_type(target_path .. "-wal") then error_message = target_path .. " is still open elsewhere" end
	if not error_message then
		local file, open_error = files.open_file_for_reading(temporary_path)
		if file then
			local is_synced, sync_error = file:sync()
			file:close()
			if not is_synced then error_message = sync_error or "it can't be written" end
		else error_message = open_error or "it can't be opened" end
	end
	if error_message then
		files.remove_file_or_link(temporary_path)
		return nil, error_message
	end
	on_before_rename(temporary_path)
	local is_renamed, rename_error = files.rename_and_replace(temporary_path, target_path)
	if not is_renamed then
		files.remove_file_or_link(temporary_path)
		return nil, rename_error
	end
	return files.sync_directory(paths.dirname(target_path))
end

return replace_database_file
