-- Creates a read-only folder that shows a single entry of another folder, for access that is limited to this entry. The entry itself
-- supports all operations that it supports in its own folder.
local folders = require("folders.folder")
local results = require("results")

local function create_single_entry_folder(folder, visible_name)
	--: is(folder, folders.Folder); is(visible_name, String)
	--: returns(folders.Folder)
	local follow_folder_changes = folder.subscribe_to_changes
	return { list = function(callback)
		return folder.find_entry_by_name(visible_name, function(entry_result)
			if entry_result.discriminator ~= "done" then return callback(entry_result) end
			local entries = {} --: is(entries, List(folders.Entry))
			entries[1] = entry_result.value
			callback(results.success_with_list_page(entries))
		end)
	end, find_entry_by_name = function(requested_name, callback)
		if requested_name ~= visible_name then return folder.find_entry_by_name(visible_name, function(entry_result) callback(entry_result.discriminator == "done" and results.success(nil) or entry_result) end) end
		return folder.find_entry_by_name(visible_name, callback)
	end, subscribe_to_changes = follow_folder_changes and function(listener)
		--: is(listener, results.EventListener(String))
		-- The names of other entries stay private.
		return follow_folder_changes({ on_started = listener.on_started, on_interrupted = listener.on_interrupted, on_event = function(changed_name)
			if changed_name == visible_name then listener.on_event(changed_name) end
		end })
	end or nil }
end

return create_single_entry_folder
