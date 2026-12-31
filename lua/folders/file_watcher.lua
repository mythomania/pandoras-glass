-- Reports which files were created, changed or deleted in a folder and its subfolders. Hidden and ignored folders (folders.ignore_rules)
-- aren't watched.
local commands = require("commands.process_runner")
local folder_search = require("folders.folder_search")
local change_detection = require("search.change_detection")
local ignore_rules = require("folders.ignore_rules")
local results = require("results")

-- Changes within this time are reported together.
local BATCH_DELAY_MS = 200

-- Calls back with a batch of changes, whose paths are relative to the folder, or with nil if changes were missed. Returns a function that
-- stops watching.
--: WatchFiles = Function({ Function({ Optional(List(commands.ProcessFileChange)) }, {}) }, { Function({}, {}) })

-- get_file_type(path): Returns the type as in files.file_system, or nil if nothing exists there.
-- max_watched_folders: Further folders aren't watched.
return function(event_loop, get_folder, folder_path, get_file_type, max_watched_folders)
	--: is(event_loop, folder_search.FolderSearchEventLoop); is(get_folder, ignore_rules.GetFolder); is(folder_path, String); is(get_file_type, Function({ String }, { Optional(String) })); is(max_watched_folders, Number)
	local function start_watching(callback)
		--: is(callback, Function({ Optional(List(commands.ProcessFileChange)) }, {}))
		local is_stopped = false
		local entry_filter = ignore_rules.create_annotated_folder({ event_loop = event_loop, get_folder = get_folder, root_folder_path = folder_path, private_file_rules = {} })
		local source = folder_search.create_index_source({ event_loop = event_loop, folder = entry_filter.folder, read_text = nil, read_properties = nil, get_entry_skip_reasons = entry_filter.get_entry_skip_reasons, max_watched_folders = max_watched_folders })
		local known_file_paths, pending_paths, is_notification_scheduled = {}, {}, false --: is(known_file_paths, Set(String)); is(pending_paths, Set(String))
		local function notify_listener()
			is_notification_scheduled = false
			local changed_paths, changes = pending_paths, {} --: is(changes, List(commands.ProcessFileChange))
			pending_paths = {}
			if is_stopped then return end
			for changed_path in pairs(changed_paths) do
				local file_type = get_file_type(folder_path .. "/" .. changed_path)
				if file_type == "file" then
					changes[#changes + 1] = { path = changed_path, change_type = known_file_paths[changed_path] and "changed" or "new" }
					known_file_paths[changed_path] = true
				elseif not file_type then
					-- Also covers the files in a deleted or moved folder.
					local folder_prefix = changed_path .. "/"
					for known_path in pairs(known_file_paths) do
						if known_path == changed_path or known_path:sub(1, #folder_prefix) == folder_prefix then
							changes[#changes + 1] = { path = known_path, change_type = "gone" }
							known_file_paths[known_path] = nil
						end
					end
				end
			end
			if #changes > 0 then callback(changes) end
		end
		local subscribe_to_source = source.subscribe_to_item_changes
		local subscription = subscribe_to_source and subscribe_to_source(function(changed_keys, has_missed_changes)
			if is_stopped then return end
			-- If no changes were missed, this only requests that unwatched folders are listed again.
			if not changed_keys then
				if has_missed_changes then callback(nil) end
				return
			end
			for _, key in ipairs(changed_keys) do pending_paths[key] = true end
			if is_notification_scheduled then return end
			is_notification_scheduled = true
			event_loop.schedule(notify_listener, event_loop.now_ms() + BATCH_DELAY_MS)
		end, function() end)
		-- Folders are only watched once they were listed.
		local operation_sequence = results.create_operation_sequence()
		local function add_listed_files(result)
			--: is(result, results.Result(change_detection.ChangeSet(folder_search.FolderSearchResult)))
			if is_stopped or result.discriminator ~= "done" then return end
			for _, changed_item in ipairs(result.value.changed_items) do
				local folder_search_result = changed_item.item
				if folder_search_result and folder_search_result.entry.discriminator == "file" then known_file_paths[changed_item.key] = true end
			end
			local list_more = result.value.list_more
			if list_more then operation_sequence.set_current_operation(list_more(add_listed_files)) end
		end
		--: is(add_listed_files, results.ResultCallback(change_detection.ChangeSet(folder_search.FolderSearchResult)))
		if subscription then operation_sequence.set_current_operation(source.list_changes(change_detection.create_empty_previous_state(event_loop), add_listed_files)) end
		return function()
			is_stopped = true
			operation_sequence.operation.cancel()
			if subscription then subscription.cancel() end
		end
	end
	--: is(start_watching, WatchFiles)
	return start_watching
end
