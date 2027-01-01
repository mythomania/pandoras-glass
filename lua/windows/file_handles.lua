-- What windows.files has of a file that it opened, for what starts processes with it. Whoever has the file elsewhere can only read it.
local on_disk = require("files.file_system")
local win = require("c.win")

-- Calls the given function with it, also if the file is only in memory. Returns why it can't, or nil.
--: HandleAccess = Function({ Function({ win.win_file }, {}) }, { Optional(String) })
local handle_access_by_file = weak_map() --: is(handle_access_by_file, Map(on_disk.File, HandleAccess))
local M = {}

function M.register_handle_access(file, handle_access)
	--: is(file, on_disk.File); is(handle_access, HandleAccess)
	--: returns()
	handle_access_by_file[file] = handle_access
end

-- nil if it wasn't opened here
function M.find_handle_access(file)
	--: is(file, on_disk.File)
	--: returns(Optional(HandleAccess))
	return handle_access_by_file[file]
end

return M
