-- Finds all calls that concerned one file in a log of folders.folder_observer, including calls made while it had another name.
local files = require("files.file")
local folder_observer = require("folders.folder_observer")

local M = {}
-- create_file_filter(file): Returns a function that returns whether a call was made on the file or on one of its entries, created it, or
--   received it as an argument. Listing a folder that contains the file doesn't count, and neither do other operations on that folder.
--   A file that another program has renamed counts as a different file, unless the storage identifies files independently of their path.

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
