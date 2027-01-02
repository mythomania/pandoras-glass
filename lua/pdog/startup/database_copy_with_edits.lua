-- The bytes of a database file with changes that aren't saved (pdog.viewers.table). SQLite makes the changes in a private copy.
local file_systems = require("files.file_system")
local private_database_copies = require("pdog.startup.private_database_copies")
local results = require("results")
local sqlite = require("tables.sqlite")
--: local tables = require("tables.table")
--: local table_viewers = require("pdog.viewers.table")

return function(event_loop, open_database, database_file_copier, file_system)
	--: is(event_loop, results.EventLoop); is(open_database, Function({ String }, { sqlite.DatabaseClient }))
	--: is(database_file_copier, private_database_copies.DatabaseFileCopier); is(file_system, file_systems.FileSystem)
	--: returns(table_viewers.CreateDatabaseCopyWithEdits)
	return function(database_path, table_edits, on_copy_read)
		--: is(database_path, String); is(table_edits, List(tables.TableChanges)); is(on_copy_read, results.ResultCallback(String))
		--: returns()
		local copy, why = database_file_copier.copy_database_file(database_path)
		if not copy then return on_copy_read(results.failed(why or "it can't be read")) end
		local copied_path = copy.private_database_path
		local change = sqlite.tables({ event_loop = event_loop, database_client = open_database(copied_path) }).change
		if not change then
			copy.remove_private_database_copy()
			return on_copy_read(results.failed("this database can't be changed"))
		end
		change(table_edits, function(changed)
			local bytes, read_error = file_system.read_file(copied_path)
			-- SQLite writes what its log holds into the file when the only connection to it is closed (https://sqlite.org/wal.html).
			local log_stat = file_system.stat(copied_path .. "-wal")
			copy.remove_private_database_copy()
			if changed.discriminator ~= "done" then return on_copy_read(changed) end
			if log_stat and log_stat.size > 0 then return on_copy_read(results.failed("its log couldn't be written into the copy")) end
			on_copy_read(bytes and results.success(bytes) or results.failed(read_error or "the copy can't be read"))
		end)
	end
end
