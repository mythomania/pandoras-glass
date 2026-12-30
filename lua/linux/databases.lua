-- SQLite databases of any origin, each opened in processes of its own (tables.sqlite_apart).
--
--   databases(opts) -> open; opts: { c, memory, architecture, root, socket, now_ms, log }, as for library_process.libraries. open(path) -> a tables.sqlite Asking
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")
local sqlite = require("tables.sqlite")
local sqlite_apart = require("tables.sqlite_apart")

return function(opts)
	--: is(opts, libraries.LibraryStarterOptions)
	local start = nil --: is(start, Optional(Function({ libraries.LibraryDescription }, { Optional(libraries.Library), Optional(String) })))
	local function open(path)
		--: is(path, String)
		--: returns(sqlite.DatabaseClient)
		local files = linux_files(opts.c, opts.memory)
		local root = files.realpath(opts.root) or opts.root
		local begin = start or libraries.libraries({ c = opts.c, memory = opts.memory, architecture = opts.architecture, root = root, socket = opts.socket, now_ms = opts.now_ms, log = opts.log })
		start = begin
		return sqlite_apart.new({ event_loop = { now_ms = opts.now_ms, schedule = opts.socket.schedule }, start = begin, library = files.realpath(root .. "/native/linux-" .. opts.architecture .. "/libsqlite.so") or "",
			files = { find_file_type = files.find_file_type, realpath = function(p) return (files.realpath(p)) end }, path = path })
	end
	return open
end
