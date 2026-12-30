-- Finding in a folder and all its subfolders.
--
--   finding.findable(tools, folder, read_text, read_properties) -> a finding.Findable(Found) (docs/finding.md). read_text: a files.file_search.ReadText for search in texts; nil: none. read_properties: a files.file_search.ReadProperties; nil: none. It only reads files whose name and listed properties don't already match
--     Found: entry: a folders.Entry. folder_names: the folders that lead to it, outermost first
--     Properties: "title": its name. "is_folder". For files also "size_bytes", "changed_at", "is_program", "text", and those of the file
--   finding.list_below(tools, folder) -> a function that returns everything in Parts: first the direct content of a folder by name, then that of its subfolders
--   finding.asking(read_text, read_properties, wanted) -> a search.index_source AskFor(Found): gets the properties of one, for finding.by_asking
--   finding.source({ tools, folder, read_text, read_properties }) -> a search.index_source Source(Found) for the index. A key is the path relative to the folder. Each subfolder is watched separately, as far
--     as the system allows
--     about(entry) (optional): what else is part of its version. Folders for which it isn't "" aren't followed. most_followed (optional): how many folders are followed at most
--   finding.read_text_if(is_opened, read_text) -> read_text, or nil: whether the texts of a place's files are indexed
--
-- Links are found, but not followed. A subfolder that can't be listed is a loss.
local change_detection = require("search.change_detection")
local file_search = require("files.file_search")
local searchable = require("search.searchable")
local folders = require("folders.folder")
local property = require("search.property")
local results = require("results")
local index_source = require("search.index_source")

local M = {}

--: local Operation = results.Operation
--: FolderSearchResult = { entry = folders.Entry, folder_names = List(String) }
--: FolderSearchEventLoop = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(FolderSearchEventLoop, results.EventLoop)
--: FolderSourceOptions = { get_entry_skip_reasons = Optional(Function({ folders.Entry }, { String })), max_subscribed_folders = Optional(Number), event_loop = FolderSearchEventLoop, folder = folders.Folder, read_text = Optional(file_search.ReadText), read_properties = Optional(file_search.ReadProperties) }
-- ms: how long a name isn't reported again. is_again: whether it changed again in that time
--: PendingChange = { delay_ms = Number, has_changed_again = Boolean }
--: RequestEntryPage = Function({ results.ResultCallback(results.ListPage(folders.Entry)) }, { Operation })
-- The remaining work: a folder to list, or known items from `at` on. Immutable, so that the next Part can be requested more than once.
--: RemainingWork = { folder_names = List(String), list = Optional(RequestEntryPage), search_results = List(FolderSearchResult), start_index = Number, next_work = Optional(RemainingWork) }

-- The `what` of the loss for a folder that can't be listed. content: its path.
M.UNREADABLE_FOLDER_DESCRIPTION = "the content of a folder"

-- The version of what files.file_search's ask_for gives of a file's own properties: since 2 with what their texts are written as. An index reads its files again when it changes.
local FILE_PROPERTIES_VERSION = " own 2"

-- Files are read one at a time, so small parts give results early.
local PAGE_SIZE = 8
-- How many files are asked for at the same time.
local MAX_CONCURRENT_LOOKUPS = 64
-- A folder that is looked up: folder: nil if there's none. waiting: until it's known
--: FolderLookup = { folder = Optional(folders.Folder), error_result = Optional(results.ErrorResult), waiting_callbacks = Optional(List(Function({ FolderLookup }, {}))) }

function M.create_recursive_lister(event_loop, folder)
	--: is(event_loop, results.EventLoop); is(folder, folders.Folder)
	--: returns(Function({ results.ResultCallback(results.ListPage(FolderSearchResult)) }, { Operation }))
	local list_remaining = nil
	--: is(list_remaining, Optional(Function({ RemainingWork, results.ResultCallback(results.ListPage(FolderSearchResult)) }, { Operation })))
	local function create_page(remaining_work, data_losses)
		--: is(remaining_work, Optional(RemainingWork)); is(data_losses, List(results.DataLoss))
		--: returns(results.Result(results.ListPage(FolderSearchResult)))
		local items, list_next = {}, list_remaining
		--: is(items, List(FolderSearchResult))
		if remaining_work and not remaining_work.list then
			for i = remaining_work.start_index, math.min(remaining_work.start_index + PAGE_SIZE - 1, #remaining_work.search_results) do items[#items + 1] = remaining_work.search_results[i] end
			if remaining_work.start_index + PAGE_SIZE > #remaining_work.search_results then remaining_work = remaining_work.next_work
			else remaining_work = { folder_names = remaining_work.folder_names, list = nil, search_results = remaining_work.search_results, start_index = remaining_work.start_index + PAGE_SIZE, next_work = remaining_work.next_work } end
		end
		local next_work = remaining_work
		return results.list_page_result(items, next_work and list_next and function(page_callback) return list_next(next_work, page_callback) end or nil, data_losses)
	end
	list_remaining = function(remaining_work, callback)
		local list_entries, folder_names, no_data_losses = remaining_work.list, remaining_work.folder_names, {}
		--: is(no_data_losses, List(results.DataLoss))
		if not list_entries then return results.deliver_later(event_loop, callback, create_page(remaining_work, no_data_losses)) end
		return list_entries(function(result)
			--: is(result, results.Result(results.ListPage(folders.Entry)))
			if result.discriminator == "stopped" then return callback(result) end
			if result.discriminator ~= "done" then
				if #folder_names == 0 then return callback(result) end
				return callback(create_page(remaining_work.next_work, { { lost_item_description = M.UNREADABLE_FOLDER_DESCRIPTION, content = table.concat(folder_names, "/"), reason = results.error_message_from_result(result) } }))
			end
			local entry_page = result.value
			--: is(entry_page, results.ListPage(folders.Entry))
			local entries, folder_search_results, next_work, list_more = {}, {}, remaining_work.next_work, entry_page.list_more
			--: is(entries, List(folders.Entry)); is(folder_search_results, List(FolderSearchResult)); is(next_work, Optional(RemainingWork))
			for i, entry in ipairs(entry_page.items) do entries[i] = entry end
			table.sort(entries, function(a, b) return a.name < b.name end)
			for i = #entries, 1, -1 do
				local entry = entries[i]
				if entry then
					folder_search_results[i] = { entry = entry, folder_names = folder_names }
					if entry.discriminator == "folder" then
						local subfolder_names = {}
						--: is(subfolder_names, List(String))
						for name_index, name in ipairs(folder_names) do subfolder_names[name_index] = name end
						subfolder_names[#subfolder_names + 1] = entry.name
						next_work = { folder_names = subfolder_names, list = function(page_callback) return entry.list(page_callback) end, search_results = {}, start_index = 1, next_work = next_work }
					else continue end
				end
			end
			if list_more then next_work = { folder_names = folder_names, list = function(page_callback) return list_more(page_callback) end, search_results = {}, start_index = 1, next_work = next_work } end
			callback(create_page({ folder_names = folder_names, list = nil, search_results = folder_search_results, start_index = 1, next_work = next_work }, entry_page.data_losses))
		end)
	end
	local list_all = list_remaining
	return function(callback) return list_all({ folder_names = {}, list = function(page_callback) return folder.list(page_callback) end, search_results = {}, start_index = 1, next_work = nil }, callback) end
end

-- wanted: properties are only read from files that don't match these conditions without them; nil: from all
local function create_property_reader(read_text, read_properties, conditions)
	--: is(read_text, Optional(file_search.ReadText)); is(read_properties, Optional(file_search.ReadProperties)); is(conditions, Optional(List(property.Condition)))
	--: returns(index_source.RequestProperties(FolderSearchResult))
	return function(operation_sequence, folder_search_result, on_error, continuation)
		--: is(operation_sequence, results.OperationSequence); is(folder_search_result, FolderSearchResult); is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
		local entry = folder_search_result.entry
		local properties = { property.create_title_property(entry.name), { discriminator = "yes or no", name = "is_folder", is_true = entry.discriminator == "folder" } }
		--: is(properties, List(property.Property))
		if entry.discriminator ~= "file" then return continuation(properties, nil) end
		local file = entry.file
		local size_bytes, changed_at_unix_seconds, is_program = file.size_bytes, file.changed_at_unix_seconds, file.is_program
		if size_bytes then properties[#properties + 1] = { discriminator = "number", name = "size_bytes", number = size_bytes } end
		if changed_at_unix_seconds then properties[#properties + 1] = { discriminator = "time", name = "changed_at", unix_seconds = changed_at_unix_seconds } end
		if is_program ~= nil then properties[#properties + 1] = { discriminator = "yes or no", name = "is_program", is_true = is_program } end
		local properties_reader = read_properties
		if conditions and property.matches_conditions(properties, conditions) then properties_reader = nil end
		return file_search.ask_for(operation_sequence, file, entry.name, read_text, on_error, function(file_properties, unread_texts)
			for _, file_property in ipairs(file_properties) do properties[#properties + 1] = file_property end
			return continuation(properties, unread_texts)
		end, properties_reader)
	end
end

M.create_property_reader = create_property_reader

function M.create_searchable_source(event_loop, folder, read_text, read_properties)
	--: is(read_properties, Optional(file_search.ReadProperties))
	--: is(event_loop, results.EventLoop); is(folder, folders.Folder); is(read_text, Optional(file_search.ReadText))
	--: returns(searchable.SearchableSource(FolderSearchResult))
	return { find_items = function(conditions, callback)
		--: is(conditions, List(property.Condition))
		return searchable.create_searchable_from_requests(M.create_recursive_lister(event_loop, folder), create_property_reader(read_text, read_properties, conditions)).find_items(conditions, callback)
	end }
end

-- By default, only for places that the user has opened as a source (docs/finding.md). This is the only place that decides it.
function M.read_text_if_opened(is_opened, read_text)
	--: is(is_opened, Boolean); is(read_text, file_search.ReadText)
	--: returns(Optional(file_search.ReadText))
	return is_opened and read_text or nil
end

-- A file that is being written is reported at once and then in these intervals, doubling each time. The first is long enough for modification times to differ (search.change_detection).
local MIN_REPORT_INTERVAL_MS, MAX_REPORT_INTERVAL_MS = 3000, 5 * 60 * 1000
-- Systems limit the number of watched folders. The others are listed again from time to time.
local MAX_WATCHED_FOLDERS = 20000

local function join_path(folder_path, name)
	--: is(folder_path, String); is(name, String)
	--: returns(String)
	return folder_path == "" and name or folder_path .. "/" .. name
end

function M.source(options)
	--: is(options, FolderSourceOptions)
	--: returns(index_source.IndexSource(FolderSearchResult))
	local event_loop, root_folder = options.event_loop, options.folder
	local can_subscribe = root_folder.follow_changes ~= nil
	local notify_listener, subscriptions_by_path, watched_folder_count, has_unwatched_folders, is_retry_scheduled, pending_changes_by_path = nil, {}, 0, false, false, {}
	--: is(notify_listener, Optional(index_source.ChangeCallback)); is(subscriptions_by_path, Map(String, Operation)); is(has_unwatched_folders, Boolean); is(is_retry_scheduled, Boolean); is(pending_changes_by_path, Map(String, PendingChange))

	local get_entry_skip_reasons, max_subscribed_folders = options.get_entry_skip_reasons or function() return "" end, options.max_subscribed_folders or MAX_WATCHED_FOLDERS
	local function stamp_from_entry(entry)
		--: is(entry, folders.Entry)
		--: returns(String)
		local entry_stamp = entry.discriminator == "file" and change_detection.stamp_from_file(entry.file, event_loop.unix_time()) or entry.discriminator ~= "file" and entry.discriminator or ""
		return entry_stamp ~= "" and entry_stamp .. get_entry_skip_reasons(entry) or ""
	end
	local function path_from_search_result(folder_search_result)
		--: is(folder_search_result, FolderSearchResult)
		--: returns(String)
		return join_path(table.concat(folder_search_result.folder_names, "/"), folder_search_result.entry.name)
	end

	local function unsubscribe_below(path)
		--: is(path, String)
		--: returns()
		for watched_path, subscription in pairs(subscriptions_by_path) do
			if watched_path == path or watched_path:sub(1, #path + 1) == path .. "/" then
				subscriptions_by_path[watched_path], watched_folder_count = nil, watched_folder_count - 1
				subscription.cancel()
			end
		end
	end
	local subscribe_to_folder
	-- For the content of a new folder.
	local function subscribe_below(path, folder)
		--: is(path, String); is(folder, folders.Folder)
		--: returns()
		subscribe_to_folder(path, folder)
		local function add_page(page_result)
			--: is(page_result, results.Result(results.ListPage(FolderSearchResult)))
			local report_keys = notify_listener
			if page_result.discriminator ~= "done" or not report_keys then return end
			local keys, list_more = {}, page_result.value.list_more
			--: is(keys, List(String))
			for i, item in ipairs(page_result.value.items) do
				local entry = item.entry
				keys[i] = join_path(path, path_from_search_result(item))
				if entry.discriminator == "folder" and get_entry_skip_reasons(entry) == "" then subscribe_to_folder(keys[i] or "", entry) else continue end
			end
			if #keys > 0 then report_keys(keys, false) end
			if list_more then list_more(add_page) end
		end
		--: is(add_page, results.ResultCallback(results.ListPage(FolderSearchResult)))
		M.create_recursive_lister(event_loop, folder)(add_page)
	end
	local function schedule_repeated_report(path, pending_change)
		--: is(path, String); is(pending_change, PendingChange)
		--: returns()
		event_loop.schedule(function()
			local report_keys = notify_listener
			if not report_keys then return end
			report_keys({ path }, false)
			if not pending_change.has_changed_again then
				pending_changes_by_path[path] = nil
				return
			end
			pending_change.has_changed_again, pending_change.delay_ms = false, math.min(pending_change.delay_ms * 2, MAX_REPORT_INTERVAL_MS)
			schedule_repeated_report(path, pending_change)
		end, event_loop.now_ms() + pending_change.delay_ms)
	end
	local function handle_change(path, folder, name)
		--: is(path, String); is(folder, folders.Folder); is(name, String)
		--: returns()
		local changed_path, report_keys = join_path(path, name), notify_listener
		if not report_keys then return end
		local pending_change = pending_changes_by_path[changed_path]
		if pending_change then pending_change.has_changed_again = true
		else
			local new_pending_change = { delay_ms = MIN_REPORT_INTERVAL_MS, has_changed_again = false } --: is(new_pending_change, PendingChange)
			pending_changes_by_path[changed_path] = new_pending_change
			report_keys({ changed_path }, false)
			schedule_repeated_report(changed_path, new_pending_change)
		end
		folder.find_one(name, function(entry_result)
			if entry_result.discriminator ~= "done" or not notify_listener then return end
			local entry = entry_result.value
			if not entry then return unsubscribe_below(changed_path) end
			if entry.discriminator ~= "folder" or get_entry_skip_reasons(entry) ~= "" then return unsubscribe_below(changed_path) end
			if not subscriptions_by_path[changed_path] then subscribe_below(changed_path, entry) end
		end)
	end
	subscribe_to_folder = function(path, folder)
		--: is(path, String); is(folder, folders.Folder)
		--: returns()
		local follow_changes = folder.follow_changes
		if not notify_listener or subscriptions_by_path[path] then return end
		if not follow_changes or watched_folder_count >= max_subscribed_folders then
			has_unwatched_folders = true
			return
		end
		local is_first_start = true
		watched_folder_count = watched_folder_count + 1
		subscriptions_by_path[path] = follow_changes({ on_started = function(subscription_start)
			local report_keys = notify_listener
			if report_keys and subscription_start.can_have_missed_events and not is_first_start then report_keys(nil, true) end
			is_first_start = false
		end, on_event = function(name) handle_change(path, folder, name) end, on_interrupted = function()
			-- It was removed, or the system's limit is reached.
			if path ~= "" then unsubscribe_below(path) end
			has_unwatched_folders = true
		end })
	end

	return { list_changes = function(previous_state, callback)
		local operation_sequence, current_folder_paths = results.create_operation_sequence(), { [""] = true }
		--: is(current_folder_paths, Set(String))
		has_unwatched_folders = false
		subscribe_to_folder("", root_folder)
		local function create_page_callback(change_set_callback)
			--: is(change_set_callback, results.ResultCallback(change_detection.ChangeSet(FolderSearchResult)))
			--: returns(results.ResultCallback(results.ListPage(FolderSearchResult)))
			return function(page_result)
				--: is(page_result, results.Result(results.ListPage(FolderSearchResult)))
				if page_result.discriminator ~= "done" then return change_set_callback(page_result) end
				local stamped_keys, search_results_by_path, change_set, list_more = {}, {}, change_detection.create_empty_change_set(true), page_result.value.list_more
				--: is(stamped_keys, List(change_detection.StampedKey)); is(search_results_by_path, Map(String, FolderSearchResult)); is(change_set, change_detection.ChangeSet(FolderSearchResult))
				change_set.losses = page_result.value.data_losses
				for _, data_loss in ipairs(page_result.value.data_losses) do
					if data_loss.lost_item_description == M.UNREADABLE_FOLDER_DESCRIPTION and data_loss.content then change_set.unknown_key_prefixes[#change_set.unknown_key_prefixes + 1] = data_loss.content .. "/" else change_set.is_complete = false end
				end
				for i, item in ipairs(page_result.value.items) do
					local path, entry = path_from_search_result(item), item.entry
					stamped_keys[i], search_results_by_path[path] = { key = path, stamp = stamp_from_entry(item.entry) }, item
					if entry.discriminator == "folder" and get_entry_skip_reasons(entry) == "" then
						current_folder_paths[path] = true
						subscribe_to_folder(path, entry)
					else continue end
				end
				if list_more then change_set.list_more = function(more_callback)
					operation_sequence.set_current_operation(list_more(create_page_callback(more_callback)))
					return operation_sequence.operation
				end
				else
					for path in pairs(subscriptions_by_path) do if not current_folder_paths[path] and subscriptions_by_path[path] then unsubscribe_below(path) end end
					if notify_listener and has_unwatched_folders and not is_retry_scheduled then
						is_retry_scheduled = true
						event_loop.schedule(function()
							is_retry_scheduled = false
							local report_keys = notify_listener
							if report_keys then report_keys(nil, false) end
						end, event_loop.now_ms() + index_source.DEFAULT_CHECK_INTERVAL_MS)
					end
				end
				operation_sequence.set_current_operation(change_detection.compare_stamps(previous_state, stamped_keys, change_set_callback, function(unchanged_keys, changed_keys)
					change_set.unchanged_keys = unchanged_keys
					for index, stamped_key in ipairs(changed_keys) do change_set.changed_items[index] = { key = stamped_key.key, stamp = stamped_key.stamp, item = search_results_by_path[stamped_key.key] } end
					change_set_callback(results.success(change_set))
				end))
			end
		end
		operation_sequence.set_current_operation(M.create_recursive_lister(event_loop, root_folder)(create_page_callback(callback)))
		return operation_sequence.operation
	end, find_by_keys = function(keys, callback)
		-- Each folder is only looked up once for all that are in it.
		local lookups_by_path, lookup_operations = { [""] = { folder = root_folder, error_result = nil, waiting_callbacks = nil } }, {} --: is(lookups_by_path, Map(String, FolderLookup)); is(lookup_operations, List(Operation))
		local function find_folder(path, continuation)
			--: is(path, String); is(continuation, Function({ FolderLookup }, {}))
			--: returns()
			local lookup = lookups_by_path[path]
			if lookup then
				local waiting_callbacks = lookup.waiting_callbacks
				if waiting_callbacks then waiting_callbacks[#waiting_callbacks + 1] = continuation else continuation(lookup) end
				return
			end
			local new_lookup = { folder = nil, error_result = nil, waiting_callbacks = { continuation } } --: is(new_lookup, FolderLookup)
			lookups_by_path[path] = new_lookup
			local function complete_lookup()
				local waiting_callbacks = new_lookup.waiting_callbacks
				new_lookup.waiting_callbacks = nil
				for _, waiting_callback in ipairs(waiting_callbacks or {}) do waiting_callback(new_lookup) end
			end
			find_folder(path:match("^(.*)/[^/]*$") or "", function(parent_lookup)
				local folder = parent_lookup.folder
				if not folder then
					new_lookup.error_result = parent_lookup.error_result
					return complete_lookup()
				end
				lookup_operations[#lookup_operations + 1] = folder.find_one(path:match("[^/]*$") or "", function(entry_result)
					if entry_result.discriminator ~= "done" then new_lookup.error_result = entry_result else
						local entry = entry_result.value
						new_lookup.folder = entry and entry.discriminator == "folder" and entry or nil
					end
					complete_lookup()
				end)
			end)
		end
		local lookup_operation = index_source.create_find_by_keys(function(key, lookup_callback)
			local operation_sequence, path = results.create_operation_sequence(), key:match("^(.*)/[^/]*$") or ""
			find_folder(path, function(lookup)
				local folder = lookup.folder
				if not folder then return lookup_callback(lookup.error_result or results.success(nil)) end
				operation_sequence.set_current_operation(folder.find_one(key:match("[^/]*$") or "", function(entry_result)
					if entry_result.discriminator ~= "done" then return lookup_callback(entry_result) end
					local entry, folder_names = entry_result.value, {} --: is(folder_names, List(String))
					if not entry then return lookup_callback(results.success(nil)) end
					for name in path:gmatch("[^/]+") do folder_names[#folder_names + 1] = tostring(name) end
					local changed_item = { key = key, stamp = stamp_from_entry(entry), item = { entry = entry, folder_names = folder_names } } --: is(changed_item, change_detection.ChangedItem(FolderSearchResult))
					lookup_callback(results.success(changed_item))
				end))
			end)
			return operation_sequence.operation
		end, MAX_CONCURRENT_LOOKUPS)(keys, callback)
		return { cancel = function()
			lookup_operation.cancel()
			for _, lookup in ipairs(lookup_operations) do lookup.cancel() end
		end }
	end, request_item_properties = create_property_reader(options.read_text, options.read_properties, nil), subscribe_to_item_changes = can_subscribe and function(callback)
		notify_listener = callback
		return { cancel = function()
			notify_listener = nil
			for path, subscription in pairs(subscriptions_by_path) do
				subscriptions_by_path[path] = nil
				subscription.cancel()
			end
			watched_folder_count = 0
		end }
	end or nil, list_unreported_changed_keys = function()
		local pending_paths = {}
		--: is(pending_paths, List(String))
		for path, pending_change in pairs(pending_changes_by_path) do if pending_change.has_changed_again then pending_paths[#pending_paths + 1] = path end end
		return pending_paths
	end, is_notified_immediately = function() return notify_listener ~= nil and not has_unwatched_folders end, check_interval_ms = index_source.DEFAULT_CHECK_INTERVAL_MS, has_hierarchical_keys = true, version = (options.read_text and "texts 1" or "1") .. FILE_PROPERTIES_VERSION .. (options.read_properties and " " .. options.read_properties.version or "") }
end

return M
