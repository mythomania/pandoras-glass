-- Gives the modules that start processes the Win32 handles behind the files of windows.files. The File itself only offers reading and
-- writing, so that other code can't get at the handle.
local on_disk = require("files.file_system")
local win = require("c.win")

-- handle_access(callback): Calls callback(win_file) before it returns. A file that is only in memory gets a real file first. Returns an
-- error message if that fails, otherwise nil.
--: HandleAccess = Function({ Function({ win.win_file }, {}) }, { Optional(String) })
local handle_access_by_file = weak_map() --: is(handle_access_by_file, Map(on_disk.OpenFile, HandleAccess))
local M = {}

function M.register_handle_access(file, handle_access)
	--: is(file, on_disk.OpenFile); is(handle_access, HandleAccess)
	--: returns()
	handle_access_by_file[file] = handle_access
end

-- Returns nil if windows.files didn't open the file.
function M.find_handle_access(file)
	--: is(file, on_disk.OpenFile)
	--: returns(Optional(HandleAccess))
	return handle_access_by_file[file]
end

return M
