-- A folder in which only one entry of another one can be seen, for whoever may reach that and nothing else.
--
--   single(folder, name) -> a folder.Folder that only reads. The entry itself can do all that it can in its own folder
local folders = require("folders.folder")
local results = require("results")

local function single(folder, name)
	--: is(folder, folders.Folder); is(name, String)
	--: returns(folders.Folder)
	return { list = function(told)
		return folder.find_one(name, function(result)
			if result.discriminator ~= "done" then return told(result) end
			local all = {} --: is(all, List(folders.Entry))
			all[1] = result.value
			told(results.list_page_result(all))
		end)
	end, find_one = function(asked, told)
		if asked ~= name then return folder.find_one(name, function(result) told(result.discriminator == "done" and results.success(nil) or result) end) end
		return folder.find_one(name, told)
	end, follow_changes = folder.follow_changes }
end

return single
