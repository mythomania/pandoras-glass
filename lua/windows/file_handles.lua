-- What windows.files has of a file that it opened, for what starts processes with it. Whoever has the file elsewhere can only read it.
local on_disk = require("files.file_system")
local win = require("c.win")

-- Calls the given function with it, also if the file is only in memory. Returns why it can't, or nil.
--: Lend = Function({ Function({ win.win_file }, {}) }, { Optional(String) })
local lends = weak_map() --: is(lends, Map(on_disk.OpenFile, Lend))
local M = {}

function M.register_handle_access(file, lend)
	--: is(file, on_disk.OpenFile); is(lend, Lend)
	--: returns()
	lends[file] = lend
end

-- nil if it wasn't opened here
function M.lend_of(file)
	--: is(file, on_disk.OpenFile)
	--: returns(Optional(Lend))
	return lends[file]
end

return M
