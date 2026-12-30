-- Finds everything that was done with one file in a log of folders.folder_observer, also under earlier or later names.
--
--   file_log.about(file) -> is_about(call): whether the call was on the file or one of its places, created it, or received it as an argument. Listing a folder that contains it doesn't
--     count, and neither do operations on that folder. A file that another program has renamed counts as another file, unless the disk identifies it
local files = require("files.file")
local folder_observer = require("folders.folder_observer")

local M = {}

function M.create_file_filter(file)
	--: is(file, files.File)
	--: returns(Function({ folder_observer.Call }, { Boolean }))
	return function(call)
		if call.does == "folder.Folder.list" or call.does == "folder.Subfolder.list" then return false end
		local is_about = false
		folder_observer.visit(call, { File = function(visited_file) is_about = is_about or visited_file.is_same_as(file) end })
		return is_about
	end
end

return M
