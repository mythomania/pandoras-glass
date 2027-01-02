-- Finds all logged calls that concerned one file, including calls made while it had another name.
local files = require("files.file")
local folders = require("folders.folder")

local M = {}

-- One logged call of a member of an interface.
-- files_involved_in_call: The file that it was made on, the file of the entry that it was made on, and the files among its argument and
--   result, including those of entries.
--: LoggedInterfaceMemberCall = { called_interface_member = InterfaceMember, files_involved_in_call = List(files.File) }

-- create_file_filter(file): Returns a function that returns whether a call was made on the file or on one of its entries, created it, or
--   received it as an argument. Listing a folder that contains the file doesn't count, and neither do other operations on that folder.
--   A file that another program has renamed counts as a different file, unless the storage identifies files independently of their path.
function M.create_file_filter(file)
	--: is(file, files.File)
	--: returns(Function({ LoggedInterfaceMemberCall }, { Boolean }))
	return function(call)
		-- Subfolder.list is the same member.
		if call.called_interface_member == folders.Folder.list then return false end
		for _, involved_file in ipairs(call.files_involved_in_call) do
			if involved_file.is_same_as(file) then return true end
		end
		return false
	end
end

return M
