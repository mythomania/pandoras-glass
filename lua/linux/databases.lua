-- Opens SQLite databases that may be untrusted, each in processes of its own (tables.sqlite_apart).
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")
local sqlite = require("tables.sqlite")
local sqlite_apart = require("tables.sqlite_apart")

local M = {}

-- Returns open_database(path).
function M.create_database_opener(options)
	--: is(options, libraries.LibraryStarterOptions)
	--: returns(Function({ String }, { sqlite.DatabaseClient }))
	local start_library = nil --: is(start_library, Optional(Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) })))
	return function(path)
		--: is(path, String)
		--: returns(sqlite.DatabaseClient)
		local files = linux_files(options.c, options.memory)
		local root = files.realpath(options.root) or options.root
		local start = start_library or libraries.libraries({ c = options.c, memory = options.memory, architecture = options.architecture, root = root, socket = options.socket, now_ms = options.now_ms, log = options.log })
		start_library = start
		return sqlite_apart.new({ event_loop = { now_ms = options.now_ms, schedule = options.socket.schedule }, start = start, library = files.realpath(root .. "/native/linux-" .. options.architecture .. "/libsqlite.so") or "",
			files = { find_file_type = files.find_file_type, realpath = function(file_path) return (files.realpath(file_path)) end }, path = path })
	end
end

return M
