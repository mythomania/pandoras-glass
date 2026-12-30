-- A folder in which only one entry of another one can be seen, for whoever may reach that and nothing else.
--
--   single(folder, name) -> a folder.Folder that only reads. The entry itself can do all that it can in its own folder
local folders = require("folders.folder")
local results = require("results")

local function create_single_entry_folder(folder, visible_name)
	--: is(folder, folders.Folder); is(visible_name, String)
	--: returns(folders.Folder)
	return { list = function(callback)
		return folder.find_one(visible_name, function(entry_result)
			if entry_result.discriminator ~= "done" then return callback(entry_result) end
			local entries = {} --: is(entries, List(folders.Entry))
			entries[1] = entry_result.value
			callback(results.list_page_result(entries))
		end)
	end, find_one = function(requested_name, callback)
		if requested_name ~= visible_name then return folder.find_one(visible_name, function(entry_result) callback(entry_result.discriminator == "done" and results.success(nil) or entry_result) end) end
		return folder.find_one(visible_name, callback)
	end, follow_changes = folder.follow_changes }
end

return create_single_entry_folder
