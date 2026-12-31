-- Reports which files were created, changed or deleted in a folder and its subfolders. Hidden and ignored folders (folders.ignore_rules)
-- aren't watched.
local commands = require("commands.process_runner")
local folder_search = require("folders.folder_search")
local change_detection = require("search.change_detection")
local ignore_rules = require("folders.ignore_rules")
local results = require("results")

-- Changes within this time are reported together.
local BATCH_DELAY_MS = 200

-- Calls back with a batch of changes, whose paths are relative to the folder, or with nil if changes were missed: if the folder couldn't
-- be listed at first, nobody knows what changed until it could. Returns a function that stops watching.
--: WatchFiles = Function({ Function({ Optional(List(commands.ProcessFileChange)) }, {}) }, { Function({}, {}) })

-- get_file_type(path): Returns the type as in files.file_system, or nil if nothing exists there.
-- max_watched_folders: Further folders aren't watched, but listed again every check_interval_ms (search.index_source). So are all folders
--   while the system doesn't report their changes, or if listing them has failed. A file can then be reported as changed twice.
return function(event_loop, get_folder, folder_path, get_file_type, max_watched_folders)
	--: is(event_loop, folder_search.FolderSearchEventLoop); is(get_folder, ignore_rules.GetFolder); is(folder_path, String); is(get_file_type, Function({ String }, { Optional(String) })); is(max_watched_folders, Number)
	--: returns(WatchFiles)
	local function start_watching(callback)
		--: is(callback, Function({ Optional(List(commands.ProcessFileChange)) }, {}))
		local is_stopped = false
		local entry_filter = ignore_rules.create_annotated_folder({ event_loop = event_loop, get_folder = get_folder, root_folder_path = folder_path, private_file_rules = {} })
		local source = folder_search.create_index_source({ event_loop = event_loop, folder = entry_filter.folder, read_text = nil, read_properties = nil, get_entry_skip_reasons = entry_filter.get_entry_skip_reasons, max_watched_folders = max_watched_folders })
		-- known_file_stamps: By path, the stamps of search.change_detection, "" if unknown. They are as of the last listing.
		local known_file_stamps, pending_paths, is_notification_scheduled = {}, {}, false --: is(known_file_stamps, Map(String, String)); is(pending_paths, Set(String))
		-- has_listed: Whether the folder was listed completely at least once. Changes are reported from then on.
		local has_listed, has_failed, is_listing, has_to_list_again = false, false, false, false
		local function notify_listener()
			is_notification_scheduled = false
			local changed_paths, changes = pending_paths, {} --: is(changes, List(commands.ProcessFileChange))
			pending_paths = {}
			if is_stopped then return end
			for changed_path in pairs(changed_paths) do
				local file_type = get_file_type(folder_path .. "/" .. changed_path)
				if file_type == "file" then
					changes[#changes + 1] = { path = changed_path, change_type = known_file_stamps[changed_path] and "changed" or "new" }
					known_file_stamps[changed_path] = known_file_stamps[changed_path] or ""
				elseif not file_type then
					-- Also covers the files in a deleted or moved folder.
					local folder_prefix = changed_path .. "/"
					for known_path in pairs(known_file_stamps) do
						if known_path == changed_path or known_path:sub(1, #folder_prefix) == folder_prefix then
							changes[#changes + 1] = { path = known_path, change_type = "gone" }
							known_file_stamps[known_path] = nil
						end
					end
				end
			end
			if #changes > 0 then callback(changes) end
		end
		local function schedule_notification()
			if is_notification_scheduled or not has_listed or not next(pending_paths) then return end
			is_notification_scheduled = true
			event_loop.schedule(notify_listener, event_loop.now_ms() + BATCH_DELAY_MS)
		end
		local operation_sequence = results.create_operation_sequence()
		-- Lists all files, and reports what has changed since the last time.
		local function list_files()
			if is_stopped then return end
			if is_listing then
				has_to_list_again = true
				return
			end
			is_listing, has_to_list_again = true, false
			local listed_stamps, unknown_key_prefixes = {}, {} --: is(listed_stamps, Map(String, String)); is(unknown_key_prefixes, List(String))
			local function is_unknown(path)
				--: is(path, String)
				--: returns(Boolean)
				for _, prefix in ipairs(unknown_key_prefixes) do if path:sub(1, #prefix) == prefix then return true end end
				return false
			end
			local function finish()
				for path in pairs(known_file_stamps) do
					if not listed_stamps[path] and not is_unknown(path) then pending_paths[path] = true end
				end
				if has_listed then
					for path, stamp in pairs(listed_stamps) do
						if known_file_stamps[path] then known_file_stamps[path] = stamp end
					end
					-- A new file isn't known until it's reported, so that it's reported as new.
				else
					-- What was reported while listing can be about files that had already been listed, so it's kept.
					has_listed, known_file_stamps = true, listed_stamps
					if has_failed then callback(nil) end
				end
				has_failed = false
				schedule_notification()
			end
			local function add_listed_files(result)
				--: is(result, results.Result(change_detection.ChangeSet(folder_search.FolderSearchResult)))
				if is_stopped then return end
				if result.discriminator == "done" then
					local change_set = result.value
					for _, prefix in ipairs(change_set.unknown_key_prefixes) do unknown_key_prefixes[#unknown_key_prefixes + 1] = prefix end
					for _, key in ipairs(change_set.unchanged_keys) do listed_stamps[key] = known_file_stamps[key] end
					for _, changed_item in ipairs(change_set.changed_items) do
						local folder_search_result = changed_item.item
						if folder_search_result and folder_search_result.entry.discriminator == "file" then
							listed_stamps[changed_item.key] = changed_item.stamp
							if has_listed then pending_paths[changed_item.key] = true end
						end
					end
					local list_more = change_set.list_more
					if list_more then return operation_sequence.set_current_operation(list_more(add_listed_files)) end
					finish()
				else has_failed = true end
				is_listing = false
				if has_to_list_again then list_files() end
			end
			--: is(add_listed_files, results.ResultCallback(change_detection.ChangeSet(folder_search.FolderSearchResult)))
			operation_sequence.set_current_operation(source.list_changes(change_detection.previous_state_from_stamps(event_loop, "", known_file_stamps), add_listed_files))
		end
		local subscribe_to_source = source.subscribe_to_item_changes
		local subscription = subscribe_to_source and subscribe_to_source(function(changed_keys, _)
			if is_stopped then return end
			if not changed_keys then return list_files() end
			for _, key in ipairs(changed_keys) do pending_paths[key] = true end
			schedule_notification()
		end, function() end)
		-- Folders are only watched once they were listed.
		list_files()
		local function check_regularly()
			if is_stopped then return end
			if has_failed or not source.is_notified_immediately() then list_files() end
			event_loop.schedule(check_regularly, event_loop.now_ms() + source.check_interval_ms)
		end
		event_loop.schedule(check_regularly, event_loop.now_ms() + source.check_interval_ms)
		return function()
			is_stopped = true
			operation_sequence.operation.cancel()
			if subscription then subscription.cancel() end
		end
	end
	--: is(start_watching, WatchFiles)
	return start_watching
end
