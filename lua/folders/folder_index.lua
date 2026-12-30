-- An index of the texts and names in a folder, for searches that find the same as reading all files would (pdog.file_search, pdog.open_folder_search). docs/finding.md, "Indexed folders".
--
--   indexed.open(options) -> Index, or nil and why. options:
--     path; folder_at(path): the folder there; for work that nobody waits for. private: ignoring's Rules: names of files whose texts aren't indexed
--     filed, place, is_wanted, log, changed: as search.indexed_source has them. most_followed: how many folders are followed at most
--     read_text(bytes) -> the text, or nil and what it is instead: "binary" or "encoded". most_bytes: larger texts aren't indexed. most_searched: larger ones aren't searched either
--     kept_apart: the text that `private` was typed as, if the index is kept up to date in the process that writes it (search.index_maintenance), by what `keeper` makes there. Then this one only searches.
--       filed has to be one with `kept`. nil: this one indexes
--   Index:
--     find(below, conditions, told): what the index says, from the folder at `below`: "" or "a/b/". With list_unread, all things that match. Nothing hidden or ignored
--     list_unread(below, told): files whose texts have to be read to know whether they match, as the index doesn't have them: new and changed ones, those that may have passwords or keys, and large ones.
--       nil: there are too many, or the index doesn't know the folder yet, so all have to be read. Ask for this before `find`, as a file can move from here to there
--     find_names(below, words, most, told): search.indexed_source's Keys: the paths from `below` of what has one of these words in its name, as the index has it, without a look at the disk. Nothing hidden or ignored
--     fetch(below, paths, told): those of them that are there, in that order
--     look_up(below, paths, names, told): search.indexed_source's, of each path from `below`, without a look at the disk. A file's stamp is search.change_detection' stamp of it as it was indexed;
--       one that is hidden, ignored or private has more behind it
--     list_skipped(below, what, told): entries that are left out; what: "hidden" or "ignored". about(entry): as left_out's Noted. Both can be true of one
--     count(told): Counts of what isn't searched
--     state, look_again, hold, take_out, give_up, close: search.indexed_source's. keeper: search.index_maintenance's, of one that indexes
--   indexed.keeper({ tools, folder_at, read_text, read_properties }) -> search.index_maintenance's Make: opens what a `kept_apart` one asks for, in the process that writes the index
--   indexed.findable({ tools, index, below, walk, read_text, read_properties }) -> a finding.Findable(Found) that puts these together. walk: one that reads all files, for as long as the index can't be used
local file_search = require("files.file_search")
local index_file = require("search.index_file")
local index_process = require("search.index_process")
local searchable = require("search.searchable")
local indexed_source = require("search.indexed_source")
local folder_search = require("folders.folder_search")
local folders = require("folders.folder")
local gitignore = require("files.gitignore")
local index_maintenance = require("search.index_maintenance")
local ignore_rules = require("folders.ignore_rules")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: local Found = folder_search.FolderSearchResult
--: extends(indexed_source.EventLoopWithUnixTime, folder_search.FolderSearchEventLoop)
--: IndexCounts = { count = Number, count_unread = Number, count_failed = Number, hidden = Number, ignored = Number, private = Number, binary = Number, encoded = Number, too_large_count = Number }
--: FolderIndexOptions = { indexer_private_rules_text = Optional(String), dependencies = indexed_source.EventLoopWithUnixTime, path = String, get_folder = ignore_rules.GetFolder, private_file_rules = gitignore.Rules, index_file = index_process.IndexFileClient, storage_properties = indexed_source.StorageProperties, is_index_allowed = Boolean, log = Function({ String }, {}), on_index_state_changed = Function({}, {}),
--:     max_watched_folders = Number, read_text = Function({ String }, { Optional(String), String }), max_indexed_bytes = Number, max_searched_bytes = Number, read_properties = Optional(file_search.ReadProperties) }
--: FolderIndex = { index_maintainer = index_maintenance.IndexMaintainer, find_names = Function({ String, List(String), Number, results.ResultCallback(indexed_source.FoundKeys) }, { Operation }), find_entries_by_paths = Function({ String, List(String), results.ResultCallback(List(Found)) }, { Operation }), find_entries = Function({ String, List(property.Condition), results.ResultCallback(results.ListPage(Found)) }, { Operation }), list_unread = Function({ String, results.ResultCallback(Optional(List(Found))) }, { Operation }),
--:     list_skipped = Function({ String, String, results.ResultCallback(List(Found)) }, { Operation }), get_skip_reasons = Function({ folders.Entry }, { String }), count = Function({ results.ResultCallback(IndexCounts) }, { Operation }), state = Function({}, { indexed_source.IndexState }),
--:     refresh = Function({ results.ResultCallback(results.NoValue) }, { Operation }), set_indexing_paused = Function({ Boolean }, {}), erase_deleted_items = Function({ List(String), results.ResultCallback(results.NoValue) }, { Operation }), delete_index = Function({ results.ResultCallback(results.NoValue) }, { Operation }), close = Function({}, {}),
--:     look_up = Function({ String, List(String), List(String), results.ResultCallback(List(index_file.IndexedItem)) }, { Operation }) }

-- With more files to read than this, going through the folder is faster than finding each by its path.
local MAX_UNREAD_FILES = 500
-- A property for each reason why a text isn't in the index, so that these can be counted and found. "directly": it's large, and searched without the index.
local SKIP_REASONS = { "hidden", "ignored", "private", "binary", "encoded", "large", "directly" }
local function property_name_from_skip_reason(skip_reason)
	--: is(skip_reason, String)
	--: returns(String)
	return "skipped_" .. skip_reason
end
-- A key that somebody has pasted into a file with another name (RFC 7468).
local PRIVATE_KEY_PATTERN = "%-%-%-%-%-BEGIN [A-Z ]*PRIVATE KEY"
-- Changes when the same file would give another text or other properties.
local SKIP_RULES_VERSION = " left out 1"

-- Whether what is left out may be something else if this changes.
local function is_ignore_rules_path(relative_path)
	--: is(relative_path, String)
	--: returns(Boolean)
	local name = relative_path:match("[^/]*$")
	return name == ".gitignore" or name == ".git"
end

function M.open(options)
	--: is(options, FolderIndexOptions)
	--: returns(Optional(FolderIndex), Optional(String))
	local event_loop = options.dependencies
	local annotated_folder = ignore_rules.create_annotated_folder({ event_loop = event_loop, get_folder = options.get_folder, root_folder_path = options.path, private_file_rules = options.private_file_rules })
	-- What was found out while reading a file, until it's put into the index.
	local skip_reasons_from_content = weak_map() --: is(skip_reasons_from_content, Map(folders.Entry, String))

	local source = folder_search.source({ event_loop = event_loop, folder = annotated_folder.folder, read_properties = options.read_properties, get_entry_skip_reasons = function(entry)
		local skip_reasons = annotated_folder.get_entry_skip_reasons(entry)
		return skip_reasons ~= "" and " " .. skip_reasons or ""
	end, max_subscribed_folders = options.max_watched_folders })
	local request_folder_properties, list_folder_changes, subscribe_to_folder_changes = source.request_item_properties, source.list_changes, source.subscribe_to_item_changes
	source.version = source.version .. SKIP_RULES_VERSION
	source.request_item_properties = function(operation_sequence, folder_search_result, on_error, continuation)
		local entry, skip_reasons = folder_search_result.entry, annotated_folder.get_entry_skip_reasons(folder_search_result.entry)
		if skip_reasons:find("hidden", 1, true) or skip_reasons:find("ignored", 1, true) then
			local properties = { property.create_title_property(entry.name) } --: is(properties, List(property.Property))
			for _, skip_reason in ipairs({ "hidden", "ignored" }) do if skip_reasons:find(skip_reason, 1, true) then properties[#properties + 1] = { discriminator = "yes or no", name = property_name_from_skip_reason(skip_reason), is_true = true } end end
			return continuation(properties, nil)
		end
		return request_folder_properties(operation_sequence, folder_search_result, on_error, function(properties, _)
			if entry.discriminator ~= "file" then return continuation(properties, nil) end
			local file = entry.file
			local size_bytes = file.size_bytes
			local reason = skip_reasons ~= "" and skip_reasons or not size_bytes and "large" or nil
			if size_bytes and size_bytes > options.max_searched_bytes then reason = reason or "large" elseif size_bytes and size_bytes > options.max_indexed_bytes then reason = reason or "directly" end
			if reason then
				local marked_properties = {} --: is(marked_properties, List(property.Property))
				for index, folder_property in ipairs(properties) do marked_properties[index] = folder_property end
				marked_properties[#marked_properties + 1] = { discriminator = "yes or no", name = property_name_from_skip_reason(reason), is_true = true }
				return continuation(marked_properties, nil)
			end
			return continuation(properties, { { name = property.names.text, read = function(callback)
				return file.read(function(content_result)
					if content_result.discriminator ~= "done" then return callback(content_result) end
					if content_result.value:find(PRIVATE_KEY_PATTERN) then
						skip_reasons_from_content[entry] = "private"
						return callback(results.success(nil))
					end
					local text, unsupported_reason = options.read_text(content_result.value)
					if not text then skip_reasons_from_content[entry] = unsupported_reason end
					callback(results.success(text))
				end)
			end } })
		end)
	end
	source.list_properties_found_while_reading = function(folder_search_result)
		local skip_reason = skip_reasons_from_content[folder_search_result.entry]
		skip_reasons_from_content[folder_search_result.entry] = nil
		return skip_reason and { { discriminator = "yes or no", name = property_name_from_skip_reason(skip_reason), is_true = true } } or {}
	end
	-- How often what is left out has been forgotten: the other half of a `kept_apart` one forgets with it.
	local invalidation_count = 0
	local function invalidate_rules()
		invalidation_count = invalidation_count + 1
		annotated_folder.invalidate_rules()
	end
	source.list_changes = function(previous_state, callback)
		invalidate_rules()
		return list_folder_changes(previous_state, callback)
	end
	if subscribe_to_folder_changes then
		source.subscribe_to_item_changes = function(callback, on_error)
			return subscribe_to_folder_changes(function(keys, has_missed_changes)
				local has_changed_rules = false
				for _, key in ipairs(keys or {}) do
					has_changed_rules = has_changed_rules or is_ignore_rules_path(key)
				end
				if has_changed_rules then invalidate_rules() end
				callback(keys, has_missed_changes)
				-- Which other files are left out may have changed.
				if has_changed_rules then callback(nil, false) end
			end, on_error)
		end
	end

	local private_rules_text = options.indexer_private_rules_text
	local remote_indexer = private_rules_text and index_maintenance.create_client({ event_loop = event_loop, index_file = options.index_file, index_maintainer_arguments = { options.path, private_rules_text, ("%d"):format(options.max_watched_folders), ("%d"):format(options.max_indexed_bytes), ("%d"):format(options.max_searched_bytes) }, on_state_changed = options.on_index_state_changed, log = options.log, on_source_revision_changed = annotated_folder.invalidate_rules }) or nil
	local new_index, error_message = indexed_source.new({ event_loop = event_loop, storage_properties = options.storage_properties, is_allowed_by_user = options.is_index_allowed, index_file = options.index_file, source = source, log = options.log, on_state_changed = options.on_index_state_changed, remote_indexer = remote_indexer })
	if not new_index then
		if remote_indexer then remote_indexer.close() end
		return nil, error_message
	end
	local opened_index = new_index

	local function is_not_skipped(folder_search_result)
		--: is(folder_search_result, Found)
		--: returns(Boolean)
		local skip_reasons = annotated_folder.get_entry_skip_reasons(folder_search_result.entry)
		return not skip_reasons:find("hidden", 1, true) and not skip_reasons:find("ignored", 1, true)
	end
	-- As they are from the folder at `below`.
	local function results_relative_to(folder_prefix, search_results, is_included)
		--: is(folder_prefix, String); is(search_results, List(Found)); is(is_included, Optional(Function({ Found }, { Boolean })))
		--: returns(List(Found))
		local _, depth = folder_prefix:gsub("/", "")
		local folder_search_results = {} --: is(folder_search_results, List(Found))
		for _, folder_search_result in ipairs(search_results) do
			if is_included and not is_included(folder_search_result) then continue end
			local names = {} --: is(names, List(String))
			for i = depth + 1, #folder_search_result.folder_names do names[#names + 1] = folder_search_result.folder_names[i] end
			folder_search_results[#folder_search_results + 1] = { entry = folder_search_result.entry, folder_names = names }
		end
		return folder_search_results
	end
	local function find_entries(folder_prefix, conditions, callback)
		--: is(folder_prefix, String); is(conditions, List(property.Condition)); is(callback, results.ResultCallback(results.ListPage(Found)))
		--: returns(Operation)
		local function create_page_callback(page_callback)
			--: is(page_callback, results.ResultCallback(results.ListPage(Found)))
			--: returns(results.ResultCallback(results.ListPage(Found)))
			return function(page_result)
				--: is(page_result, results.Result(results.ListPage(Found)))
				if page_result.discriminator ~= "done" then return page_callback(page_result) end
				local list_more = page_result.value.list_more
				page_callback(results.list_page_result(results_relative_to(folder_prefix, page_result.value.items, is_not_skipped), list_more and function(more_callback) return list_more(create_page_callback(more_callback)) end or nil, page_result.value.data_losses))
			end
		end
		return opened_index.find_items_below(folder_prefix, conditions, create_page_callback(callback))
	end
	local function list_with_skip_reasons(folder_prefix, skip_reasons, callback)
		--: is(folder_prefix, String); is(skip_reasons, List(String)); is(callback, results.ResultCallback(List(Found)))
		--: returns(Operation)
		local reason_conditions = {} --: is(reason_conditions, List(property.Condition))
		for condition_index, skip_reason in ipairs(skip_reasons) do reason_conditions[condition_index] = { discriminator = "is so", name = property_name_from_skip_reason(skip_reason), is_true = true } end
		return results.list_all(function(page_callback) return opened_index.find_items_below(folder_prefix, { { discriminator = "any of", conditions = reason_conditions } }, page_callback, true) end, callback)
	end

	local function find_names(folder_prefix, words, max_keys, callback)
		--: is(folder_prefix, String); is(words, List(String)); is(max_keys, Number); is(callback, results.ResultCallback(indexed_source.FoundKeys))
		--: returns(Operation)
		local word_conditions = {} --: is(word_conditions, List(property.Condition))
		for i, word in ipairs(words) do word_conditions[i] = { discriminator = "text has", name = property.names.title, text = word } end
		local conditions = { { discriminator = "any of", conditions = word_conditions } } --: is(conditions, List(property.Condition))
		for _, skip_reason in ipairs({ "hidden", "ignored" }) do conditions[#conditions + 1] = { discriminator = "not", condition = { discriminator = "is so", name = property_name_from_skip_reason(skip_reason), is_true = true } } end
		return opened_index.list_keys(folder_prefix, conditions, max_keys, function(keys_result)
			if keys_result.discriminator ~= "done" then return callback(keys_result) end
			local keys = {} --: is(keys, List(String))
			for i, key in ipairs(keys_result.value.keys) do keys[i] = key:sub(#folder_prefix + 1) end
			local relative_keys = { keys = keys, is_complete = keys_result.value.is_complete } --: is(relative_keys, indexed_source.FoundKeys)
			callback(results.success(relative_keys))
		end)
	end
	local function find_entries_by_paths(folder_prefix, paths, callback)
		--: is(folder_prefix, String); is(paths, List(String)); is(callback, results.ResultCallback(List(Found)))
		--: returns(Operation)
		local keys = {} --: is(keys, List(String))
		for i, path in ipairs(paths) do keys[i] = folder_prefix .. path end
		return opened_index.find_by_keys(keys, function(items_result)
			if items_result.discriminator ~= "done" then return callback(items_result) end
			local search_results = {} --: is(search_results, List(Found))
			for _, key in ipairs(keys) do
				local changed_item = items_result.value.items_by_key[key]
				local search_result = changed_item and changed_item.item
				if search_result then search_results[#search_results + 1] = search_result end
			end
			callback(results.success(results_relative_to(folder_prefix, search_results, is_not_skipped)))
		end)
	end

	local index_maintainer = { get_state_with_data_losses = opened_index.get_state_with_data_losses, list_pending_keys = opened_index.list_pending_keys, queue_keys = opened_index.queue_keys, refresh = opened_index.refresh, set_indexing_paused = opened_index.set_indexing_paused, close = opened_index.close, get_source_revision = function() return tostring(invalidation_count) end } --: is(index_maintainer, index_maintenance.IndexMaintainer)
	return { index_maintainer = index_maintainer, get_skip_reasons = annotated_folder.get_entry_skip_reasons, find_names = find_names, find_entries_by_paths = find_entries_by_paths, find_entries = find_entries, list_unread = function(folder_prefix, callback)
		if not opened_index.get_index_state().has_completed_pass then return results.deliver_later(event_loop, callback, results.success(nil)) end
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(opened_index.list_keys_not_indexed(MAX_UNREAD_FILES + 1, function(unread_result)
			if unread_result.discriminator ~= "done" then return callback(unread_result) end
			if #unread_result.value > MAX_UNREAD_FILES then return callback(results.success(nil)) end
			for _, key in ipairs(unread_result.value) do if is_ignore_rules_path(key) then return callback(results.success(nil)) end end
			local keys = {} --: is(keys, List(String))
			for _, key in ipairs(unread_result.value) do if key:sub(1, #folder_prefix) == folder_prefix then keys[#keys + 1] = key end end
			operation_sequence.set_current_operation(opened_index.find_by_keys(keys, function(items_result)
				if items_result.discriminator ~= "done" then return callback(items_result) end
				operation_sequence.set_current_operation(list_with_skip_reasons(folder_prefix, { "private", "directly" }, function(skipped_result)
					if skipped_result.discriminator ~= "done" then return callback(skipped_result) end
					local search_results = {} --: is(search_results, List(Found))
					for _, key in ipairs(keys) do
						local changed_item = items_result.value.items_by_key[key]
						local search_result = changed_item and changed_item.item
						if search_result then search_results[#search_results + 1] = search_result end
					end
					for _, folder_search_result in ipairs(skipped_result.value) do search_results[#search_results + 1] = folder_search_result end
					callback(results.success(results_relative_to(folder_prefix, search_results, is_not_skipped)))
				end))
			end))
		end))
		return operation_sequence.operation
	end, list_skipped = function(folder_prefix, skip_reason, callback)
		return list_with_skip_reasons(folder_prefix, { skip_reason }, function(skipped_result)
			if skipped_result.discriminator ~= "done" then return callback(skipped_result) end
			callback(results.success(results_relative_to(folder_prefix, skipped_result.value, nil)))
		end)
	end, count = function(callback)
		local names = {} --: is(names, List(String))
		for reason_index, skip_reason in ipairs(SKIP_REASONS) do names[reason_index] = property_name_from_skip_reason(skip_reason) end
		return opened_index.count_items(names, function(counts_result)
			if counts_result.discriminator ~= "done" then return callback(counts_result) end
			local property_counts = counts_result.value
			local function count_skipped(skip_reason)
				--: is(skip_reason, String)
				--: returns(Number)
				return property_counts.true_counts_by_name[property_name_from_skip_reason(skip_reason)] or 0
			end
			local index_counts = { count = property_counts.item_count, count_unread = property_counts.unread_text_count, count_failed = property_counts.failed_text_count, hidden = count_skipped("hidden"), ignored = count_skipped("ignored"), private = count_skipped("private"), binary = count_skipped("binary"), encoded = count_skipped("encoded"), too_large_count = count_skipped("large") } --: is(index_counts, IndexCounts)
			callback(results.success(index_counts))
		end)
	end, look_up = function(folder_prefix, paths, names, callback)
		local keys = {} --: is(keys, List(String))
		for path_index, path in ipairs(paths) do keys[path_index] = folder_prefix .. path end
		return opened_index.read_indexed_items(keys, names, callback)
	end, state = opened_index.get_index_state, refresh = opened_index.refresh, set_indexing_paused = opened_index.set_indexing_paused, erase_deleted_items = opened_index.erase_deleted_items, delete_index = opened_index.delete_index, close = opened_index.close }, nil
end

--: IndexMaintainerDependencies = { dependencies = indexed_source.EventLoopWithUnixTime, get_folder = ignore_rules.GetFolder, read_text = Function({ String }, { Optional(String), String }), read_properties = Optional(file_search.ReadProperties) }
function M.create_index_maintainer(dependencies)
	--: is(dependencies, IndexMaintainerDependencies)
	--: returns(index_maintenance.CreateIndexMaintainer)
	return function(index_file_client, arguments, on_index_state_changed)
		--: is(index_file_client, index_process.IndexFileClient); is(arguments, List(String)); is(on_index_state_changed, Function({}, {}))
		local path, max_watched_folders, max_indexed_bytes, max_searched_bytes = arguments[1], tonumber(arguments[3]), tonumber(arguments[4]), tonumber(arguments[5])
		if not path or not max_watched_folders or not max_indexed_bytes or not max_searched_bytes then return nil, "what to index wasn't said" end
		-- Whether its texts may be kept on this computer was decided by whoever asked.
		local storage_properties = { is_encrypted = false, is_removable = false, needs_password = false, disk = nil } --: is(storage_properties, indexed_source.StorageProperties)
		local index, error_message = M.open({ dependencies = dependencies.dependencies, path = path, get_folder = dependencies.get_folder, private_file_rules = gitignore.parse_comma_separated(arguments[2] or ""), index_file = index_file_client, storage_properties = storage_properties, is_index_allowed = true, log = function(_) end, on_index_state_changed = on_index_state_changed,
			max_watched_folders = max_watched_folders, read_text = dependencies.read_text, max_indexed_bytes = max_indexed_bytes, max_searched_bytes = max_searched_bytes, read_properties = dependencies.read_properties, indexer_private_rules_text = nil })
		if not index then return nil, error_message end
		return index.index_maintainer, nil
	end
end

--: SearchableFolderOptions = { event_loop = results.EventLoop, index = FolderIndex, path_prefix = String, unindexed_source = searchable.SearchableSource(Found), read_text = file_search.ReadText, read_properties = Optional(file_search.ReadProperties) }
function M.create_searchable_source(options)
	--: is(options, SearchableFolderOptions)
	--: returns(searchable.SearchableSource(Found))
	return { find_items = function(conditions, callback)
		--: is(conditions, List(property.Condition))
		local operation_sequence, reported_paths = results.create_operation_sequence(), {} --: is(reported_paths, Set(String))
		-- As they come, but each only once: a file can be in both.
		local function skip_reported(page_callback, list_next_source)
			--: is(page_callback, results.ResultCallback(results.ListPage(Found))); is(list_next_source, Optional(Function({ results.ResultCallback(results.ListPage(Found)) }, {})))
			--: returns(results.ResultCallback(results.ListPage(Found)))
			return function(page_result)
				--: is(page_result, results.Result(results.ListPage(Found)))
				if page_result.discriminator ~= "done" then return page_callback(page_result) end
				local folder_search_results, list_more = {}, page_result.value.list_more --: is(folder_search_results, List(Found))
				for _, item in ipairs(page_result.value.items) do
					local relative_path = table.concat(item.folder_names, "/") .. "/" .. item.entry.name
					if not reported_paths[relative_path] then folder_search_results[#folder_search_results + 1], reported_paths[relative_path] = item, true end
				end
				local list_remaining = nil --: is(list_remaining, Optional(Function({ results.ResultCallback(results.ListPage(Found)) }, { Operation })))
				if list_more or list_next_source then list_remaining = function(more_callback)
					local remaining_operations = results.create_operation_sequence()
					if list_more then remaining_operations.set_current_operation(list_more(skip_reported(more_callback, list_next_source))) elseif list_next_source then list_next_source(more_callback) end
					return remaining_operations.operation
				end end
				page_callback(results.list_page_result(folder_search_results, list_remaining, page_result.value.data_losses))
			end
		end
		operation_sequence.set_current_operation(options.index.list_unread(options.path_prefix, function(unread_result)
			if unread_result.discriminator == "stopped" then return callback(unread_result) end
			local unread_files = unread_result.discriminator == "done" and unread_result.value or nil
			if not unread_files then return operation_sequence.set_current_operation(options.unindexed_source.find_items(conditions, callback)) end
			local listed_files = unread_files
			operation_sequence.set_current_operation(searchable.create_searchable_from_requests(function(list_callback) return results.deliver_later(options.event_loop, list_callback, results.list_page_result(listed_files, nil, {})) end, folder_search.create_property_reader(options.read_text, options.read_properties, conditions)).find_items(conditions, skip_reported(callback, function(more_callback)
				operation_sequence.set_current_operation(options.index.find_entries(options.path_prefix, conditions, skip_reported(more_callback, nil)))
			end)))
		end))
		return operation_sequence.operation
	end }
end

return M
