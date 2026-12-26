-- Finds in a log of folders (folders.folder_watched) what was done with one file, under whatever name it had by then.
--
--   file_log.about(file) -> is_about(call): whether the call was on the file, or on a place that it had, made it, or was given it. That a folder told it in a list
--     doesn't count, and neither does what was done with the folder that it's in. What another program renamed is another file, unless the disk says that it's the same
local files = require("files.file")
local watched = require("folders.folder_watched")

local M = {}

function M.about(file)
	--: is(file, files.File)
	return function(call)
		if call.does == "folder.Folder.list" or call.does == "folder.Subfolder.list" then return false end
		local is_about = false
		watched.visit(call, { File = function(one) is_about = is_about or one.is_same_as(file) end })
		return is_about
	end
end
--: is_function(M.about, { files.File }, { Function({ watched.Call }, { Boolean }) })

return M
