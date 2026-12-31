-- Puts a store (object_store.store), or any other SQLite database, in the place of another file, whole or not at all.
--
--   moved_store(library, files, from, to, coming) -> true, or nil and why; library: c.sqlite; files: files.file_system's Files
--     from: stays as it is. What is only in its log comes along. to: what was there is replaced. If nil is returned, it's there as it was. Nobody else may have it open
--     coming(path): called right before the file with this path gets the name `to`
local c_sqlite = require("c.sqlite")
local on_disk = require("files.file_system")
local paths = require("path")
local rows = require("object_store.sqlite_database")

local function moved_store(library, files, from, to, coming)
	--: is(library, c_sqlite.Library); is(files, on_disk.Files); is(from, String); is(to, String); is(coming, Function({ String }, {}))
	--: returns(Optional(Boolean), Optional(String))
	-- Runs sql in the database at `path` -> nil, or what went wrong.
	local function run(path, sql)
		--: is(path, String); is(sql, String)
		--: returns(Optional(String))
		local database, why = rows.open_database(library, path)
		if not database then return why or "it can't be opened" end
		local is_done, trouble = pcall(function()
			database:execute(sql)
		end)
		database:close()
		return not is_done and (trouble or "it can't be read") or nil
	end
	local ok, trouble = files.make_private(paths.dirname(to))
	if not ok then return nil, trouble end
	local new = to .. ".tmp"
	files.remove(new)
	local why = run(from, "vacuum into '" .. new:gsub("'", "''") .. "'")
	-- SQLite puts its log back into the file when the last one closes it. With a log of the file before beside it, the new one would be damaged.
	if not why and files.find_file_type(to) then why = run(to, "pragma wal_checkpoint(truncate)") end
	if not why and files.find_file_type(to .. "-wal") then why = to .. " is still open elsewhere" end
	if not why then
		local file, reason = files.open(new)
		if file then
			local is_kept, unkept = file:sync()
			file:close()
			if not is_kept then why = unkept or "it can't be written" end
		else why = reason or "it can't be opened" end
	end
	if why then
		files.remove(new)
		return nil, why
	end
	coming(new)
	local is_named, unnamed = files.rename(new, to)
	if not is_named then
		files.remove(new)
		return nil, unnamed
	end
	return files.sync_dir(paths.dirname(to))
end

return moved_store
