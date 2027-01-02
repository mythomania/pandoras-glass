-- Searches a source with an index: the properties of its items are indexed once, and updated when they change. See docs/finding.md for the
-- design.
--
-- Indexing starts immediately and is done in small steps: first a pass that lists all items, then the texts that have to be read. Requests
-- for searches take precedence.
local change_detection = require("search.change_detection")
local index_file = require("search.index_file")
local index_process = require("search.index_process")
local searchable = require("search.searchable")
local property = require("search.property")
local results = require("results")
local index_source = require("search.index_source")
local permanent_drives = require("files.permanent_drives")

local M = {}

--: local Operation = results.Operation
-- now_unix_seconds(): Returns the current time in Unix seconds.
local EventLoopWithUnixTime = {} --: is_interface(EventLoopWithUnixTime)
function EventLoopWithUnixTime.now_ms()
	--: returns(Number)
end
function EventLoopWithUnixTime.now_unix_seconds()
	--: returns(Number)
end
function EventLoopWithUnixTime.schedule(handler, time_ms)
	--: is(handler, Function({}, {})); is(time_ms, Optional(Number))
	--: returns()
end
--: extends(EventLoopWithUnixTime, results.EventLoop)
--: extends(IndexStateWithDataLosses, IndexState)
-- get_storage_properties(path, index_directory, permanent_drives): Compares the disk of the path with the disk of the directory where the
--   index would be stored. If both are on the same encrypted or removable disk, neither counts as encrypted or removable. If
--   permanent_drives is given, disks that are marked as permanent don't count as removable.
--: GetStorageProperties = Function({ String, String, Optional(permanent_drives.PermanentDrives) }, { StorageProperties })
-- Describes where the items are stored. A value is nil if it's unknown.
-- disk: The ID of the disk in files.permanent_drives, also nil if the items aren't on a disk. If the user revokes that this disk is
--   permanent, the owner of the index has to call delete_index.
--: StorageProperties = { is_encrypted = Optional(Boolean), is_removable = Optional(Boolean), needs_password = Optional(Boolean), disk_id = Optional(String) }
-- has_completed_pass: Whether all items have been listed at least once, so that the index has everything except later changes.
-- is_up_to_date: Whether all changes since then are known. is_notified_immediately: Whether later changes will be known as well.
-- error_message: Why indexing can't continue at the moment, or nil.
--: IndexState = { has_completed_pass = Boolean, is_up_to_date = Boolean, is_notified_immediately = Boolean, is_working = Boolean, error_message = Optional(String) }
-- losses: What couldn't be listed in the last pass.
--: IndexStateWithDataLosses = { has_completed_pass = Boolean, is_up_to_date = Boolean, is_notified_immediately = Boolean, is_working = Boolean, error_message = Optional(String), data_losses = List(results.DataLoss) }
-- Keeps the index of the same source and file up to date in another process (search.index_maintenance).
-- request_pending_keys(max_count, callback): As IndexedSource.list_pending_keys. The other functions are those of IndexedSource.
local RemoteIndexer = {} --: is_interface(RemoteIndexer)
function RemoteIndexer.get_index_state_with_data_losses()
	--: returns(IndexStateWithDataLosses)
end
function RemoteIndexer.request_pending_keys(max_key_count, on_keys_listed)
	--: is(max_key_count, Number); is(on_keys_listed, results.ResultCallback(List(String)))
	--: returns(Operation)
end
function RemoteIndexer.queue_keys(item_keys)
	--: is(item_keys, List(String))
	--: returns()
end
function RemoteIndexer.refresh(on_refreshed)
	--: is(on_refreshed, results.ResultCallback(results.NoValue))
	--: returns(Operation)
end
function RemoteIndexer.set_indexing_paused(is_paused)
	--: is(is_paused, Boolean)
	--: returns()
end
function RemoteIndexer.close()
	--: returns()
end
-- remote_indexer: If set, this IndexedSource only searches, and passes everything that concerns indexing on to it. nil: this one does the
--   indexing.
-- on_state_changed(): Called when the state may have changed. log(line): The line never has any content of items.
-- is_indexing_private_storage_allowed: Whether the user has allowed an index for this source although its storage is private, see M.new.
--: function IndexedSourceOptions(T) return { remote_indexer = Optional(RemoteIndexer), on_state_changed = Optional(Function({}, {})), event_loop = EventLoopWithUnixTime, storage_properties = StorageProperties, is_indexing_private_storage_allowed = Boolean, index_file = index_process.IndexFileClient, source = index_source.IndexSource(T), log = Function({ String }, {}) } end
-- is_complete: Whether these are all matches.
--: FoundKeys = { keys = List(String), is_complete = Boolean }
-- findable: Returns the same results as checking each item. Each result has just been fetched from the source again and still matches. The
--   data losses say what isn't indexed yet and, if there may be changes since the last check, the time of that check.
-- find_items_by_key_prefix(key_prefix, conditions, callback): Like findable, only for items whose keys start with key_prefix.
-- find_items_by_key_prefix_without_rechecking(key_prefix, conditions, callback): Returns the items that matched when they were indexed. For
--   properties from the source's list_properties_found_while_reading.
-- find_indexed_keys(key_prefix, conditions, max_count, callback): Returns the keys of items that matched when they were indexed. Doesn't access the
--   source, so it's fast. Suitable if the keys themselves have what is needed, such as a file name.
-- list_keys_not_indexed(max_count, callback): Returns the keys of items whose current texts aren't in the index. To search these, they have
--   to be read.
-- list_pending_keys(): Returns the keys of items that may have changed and whose current state isn't in the index.
-- queue_keys(keys): These items may have changed, so they are checked again.
-- read_indexed_items(keys, names, callback): Returns what was indexed for each key, without accessing the source: the stamp, and the
--   properties with these names. The stamp is "" if the item isn't indexed, or was indexed by another version of the source.
-- set_indexing_paused(is_paused): While paused, texts aren't read, and a first pass isn't started. Steps that are already running finish.
--   Changes are still detected, so list_keys_not_indexed stays complete.
-- refresh(callback): Calls back when a new pass has checked the source for all changes.
-- erase_deleted_items(keys, callback): For items that were just permanently deleted. Calls back when their data can't be recovered from the
--   index file anymore.
-- delete_index(callback): Closes the index and deletes its file. close(): Stops indexing, but keeps the file for the next time.
--: function IndexedSource(T) return { get_index_state_with_data_losses = Function({}, { IndexStateWithDataLosses }), list_pending_keys = Function({}, { List(String) }), queue_keys = Function({ List(String) }, {}), find_indexed_keys = Function({ String, List(property.Condition), Number, results.ResultCallback(FoundKeys) }, { Operation }), find_items_by_key_prefix = Function({ String, List(property.Condition), results.ResultCallback(results.ListPage(T)) }, { Operation }), find_items_by_key_prefix_without_rechecking = Function({ String, List(property.Condition), results.ResultCallback(results.ListPage(T)) }, { Operation }), get_index_state = Function({}, { IndexState }), list_keys_not_indexed = Function({ Number, results.ResultCallback(List(String)) }, { Operation }),
--:     count_items = Function({ List(String), results.ResultCallback(index_process.IndexedItemCounts) }, { Operation }), set_indexing_paused = Function({ Boolean }, {}), find_items_by_keys = index_source.FindItemsByKeys(T), searchable_source = searchable.SearchableSource(T), refresh = Function({ results.ResultCallback(results.NoValue) }, { Operation }), erase_deleted_items = Function({ List(String), results.ResultCallback(results.NoValue) }, { Operation }),
--:     delete_index = Function({ results.ResultCallback(results.NoValue) }, { Operation }), close = Function({}, {}),
--:     read_indexed_items = Function({ List(String), List(String), results.ResultCallback(List(index_file.IndexedItem)) }, { Operation }) } end

-- Returns why the content shouldn't be copied to this computer's own disk, or nil if there is no reason.
local function find_privacy_reason(storage_properties)
	--: is(storage_properties, StorageProperties)
	--: returns(Optional(String))
	if storage_properties.is_encrypted then return "it's on an encrypted disk" end
	if storage_properties.is_removable then return "it's on a removable disk" end
	if storage_properties.needs_password then return "it needs a password" end
	if storage_properties.is_encrypted == nil or storage_properties.is_removable == nil or storage_properties.needs_password == nil then return "unknown whether it's encrypted, removable or needs a password" end
	return nil
end

-- MAX_BYTES_PER_BATCH only counts texts.
local MAX_ITEMS_PER_BATCH, MAX_BYTES_PER_BATCH = 32, 2 ^ 20
-- The maximum number of items whose texts are read for one transaction.
local MAX_ITEMS_PER_TEXT_BATCH = 256
-- The delay before retrying after an error, if the source doesn't specify one.
local RETRY_MS = 60 * 1000

-- Returns nil and an error message if the items are on encrypted, removable or password-protected storage, or if any of these is unknown,
-- unless the user has allowed it: their content could then be read from this computer's own disk.
function M.create_indexed_source(options)
	--: is(options, IndexedSourceOptions(T))
	--: returns(Optional(IndexedSource(T)), Optional(String))
	local reason = find_privacy_reason(options.storage_properties)
	if reason and not options.is_indexing_private_storage_allowed then return nil, reason .. ": its content isn't indexed without your permission" end
	local event_loop, index_client, source, remote_indexer = options.event_loop, options.index_file, options.source, options.remote_indexer
	-- is_up_to_date is false until the first complete pass since the start, and after a gap in change notifications. has_completed_pass is
	-- only known once has_started_pass is true. current_keys were taken from the queue and aren't in the index yet.
	local is_up_to_date, has_completed_pass, is_paused, has_started_pass, current_keys = false, false, false, false, {}
	--: is(has_completed_pass, Boolean); is(is_paused, Boolean); is(has_started_pass, Boolean); is(current_keys, List(String))
	local is_closed, is_busy, needs_pass, has_unread_texts, steps, last_error_message, subscription = false, false, true, true, results.create_operation_sequence(), nil, nil
	--: is(is_closed, Boolean); is(is_busy, Boolean); is(needs_pass, Boolean); is(has_unread_texts, Boolean); is(last_error_message, Optional(String)); is(subscription, Optional(Operation))
	local function notify_state_changed()
		local on_state_changed = options.on_state_changed
		if on_state_changed and not is_closed then on_state_changed() end
	end
	-- The keys of items that may have changed, without duplicates.
	local queue, is_queued, listing_losses = {}, {}, {}
	--: is(queue, List(String)); is(is_queued, Set(String)); is(listing_losses, List(results.DataLoss))
	-- The callbacks of refresh: those that wait for the next pass, and those that were there before the current pass started.
	local waiting_callbacks, current_pass_callbacks = {}, {}
	--: is(waiting_callbacks, List(results.ResultCallback(results.NoValue))); is(current_pass_callbacks, List(results.ResultCallback(results.NoValue)))
	local run_next_step

	local function schedule_next_step(delay_ms)
		--: is(delay_ms, Number)
		--: returns()
		event_loop.schedule(run_next_step, event_loop.now_ms() + delay_ms)
	end
	local function queue_keys(keys)
		--: is(keys, List(String))
		--: returns()
		if remote_indexer then return remote_indexer.queue_keys(keys) end
		for _, key in ipairs(keys) do
			if not is_queued[key] then
				is_queued[key] = true
				queue[#queue + 1] = key
			end
		end
		if not is_busy then schedule_next_step(0) end
	end

	-- Stamps in the file start with the version of the source, so a new version changes all of them.
	local stamp_prefix = source.version .. "\0"
	local function remove_stamp_prefix(text)
		--: is(text, String)
		--: returns(String)
		return text:sub(1, #stamp_prefix) == stamp_prefix and text:sub(#stamp_prefix + 1) or ""
	end
	local function add_stamp_prefix(stamp)
		--: is(stamp, String)
		--: returns(String)
		return stamp ~= "" and stamp_prefix .. stamp or ""
	end

	local function finish_step()
		is_busy, last_error_message, current_keys = false, nil, {}
		schedule_next_step(0)
		notify_state_changed()
	end
	local function fail(error_result)
		--: is(error_result, results.ErrorResult)
		--: returns()
		is_busy = false
		if is_closed or error_result.discriminator == "stopped" then return end
		local error_message = results.error_message_from_result(error_result)
		if error_message ~= last_error_message then options.log("the index isn't complete for now: " .. error_message) end
		last_error_message = error_message
		-- The index may have been created again, or another copy of the program may have written to it.
		needs_pass = true
		notify_state_changed()
		schedule_next_step(error_result.discriminator == "not now" and error_result.retry_after_ms or RETRY_MS)
	end

	local function continue_or_fail(continuation)
		--: is(continuation, Function({}, {}))
		--: returns(results.ResultCallback(results.NoValue))
		return function(result)
			--: is(result, results.Result(results.NoValue))
			if result.discriminator == "done" then continuation() else fail(result) end
		end
	end

	-- Indexes the properties of each item, without the texts that have to be read.
	local function index_items(changed_items, continuation)
		--: is(changed_items, List(change_detection.ChangedItem(T))); is(continuation, Function({}, {}))
		--: returns()
		local index = 0
		local function index_next_batch()
			--: returns()
			local batch, batch_bytes = {}, 0
			--: is(batch, List(index_file.ItemToIndex))
			local function add_to_batch(item)
				--: is(item, index_file.ItemToIndex)
				--: returns()
				batch[#batch + 1] = item
				for _, item_property in ipairs(item.properties or {}) do batch_bytes = batch_bytes + (item_property.discriminator == "text" and #item_property.text or 0) end
			end
			local function add_next_item()
				--: returns()
				index = index + 1
				local changed_item = changed_items[index]
				-- It will be processed from the queue anyway, and may have been removed since it was listed.
				if changed_item and is_queued[changed_item.key] then return add_next_item() end
				if not changed_item or #batch >= MAX_ITEMS_PER_BATCH or batch_bytes > MAX_BYTES_PER_BATCH then
					index = index - 1
					if #batch == 0 then return continuation() end
					return steps.set_current_operation(index_client.put_items(batch, continue_or_fail(index_next_batch)))
				end
				local source_item = changed_item.item
				if source_item == nil then
					add_to_batch({ key = changed_item.key, stamp = add_stamp_prefix(changed_item.stamp), properties = nil, unread_text_names = {} })
					return add_next_item()
				end
				return source.request_item_properties(steps, source_item, function(error_result)
					if error_result.discriminator ~= "failed" then return fail(error_result) end
					local loss = { lost_item_description = "an item's properties", reason = error_result.error_message } --: is(loss, results.DataLoss)
					listing_losses[#listing_losses + 1] = loss
					add_to_batch({ key = changed_item.key, stamp = "", properties = {}, unread_text_names = {} })
					return add_next_item()
				end, function(properties, unread)
					local names = {}
					--: is(names, List(String))
					for i, text in ipairs(unread or {}) do names[i] = text.name end
					has_unread_texts = has_unread_texts or #names > 0
					add_to_batch({ key = changed_item.key, stamp = add_stamp_prefix(changed_item.stamp), properties = properties, unread_text_names = names })
					return add_next_item()
				end)
			end
			add_next_item()
		end
		index_next_batch()
	end

	local function check_again()
		needs_pass = true
		if not is_busy then run_next_step() end
	end
	local function notify_pass_callbacks(result)
		--: is(result, results.Result(results.NoValue))
		--: returns()
		local callbacks = current_pass_callbacks
		current_pass_callbacks = {}
		for _, callback in ipairs(callbacks) do callback(result) end
	end

	local function list_changes()
		--: returns()
		needs_pass = false
		current_pass_callbacks, waiting_callbacks = waiting_callbacks, {}
		local started_unix_seconds = event_loop.now_unix_seconds()
		local function fail_pass(error_result)
			--: is(error_result, results.ErrorResult)
			--: returns()
			needs_pass, is_up_to_date = true, false
			notify_pass_callbacks(error_result)
			fail(error_result)
		end
		local losses, is_complete = {}, true
		--: is(losses, List(results.DataLoss)); is(is_complete, Boolean)
		steps.set_current_operation(index_client.begin_pass(function(result)
			if result.discriminator ~= "done" then return fail_pass(result) end
			has_completed_pass = result.value.was_pass_completed
			if is_paused and not has_completed_pass then
				needs_pass, is_busy = true, false
				notify_pass_callbacks({ discriminator = "not now", error_message = "indexing is paused", retry_after_ms = RETRY_MS })
				return notify_state_changed()
			end
			notify_state_changed()
			local previous_state = { token = remove_stamp_prefix(result.value.token), list_stamps = function(keys, callback)
				return index_client.read_stamps(keys, function(stamps_result)
					if stamps_result.discriminator ~= "done" then return callback(stamps_result) end
					local source_stamps = {}
					--: is(source_stamps, List(String))
					for i, stamp in ipairs(stamps_result.value) do source_stamps[i] = remove_stamp_prefix(stamp) end
					callback(results.success(source_stamps))
				end)
			end } --: is(previous_state, change_detection.PreviousState)
			local function handle_change_set(change_set_result)
				--: is(change_set_result, results.Result(change_detection.ChangeSet(T)))
				if change_set_result.discriminator ~= "done" then return fail_pass(change_set_result) end
				local change_set = change_set_result.value
				for _, loss in ipairs(change_set.data_losses) do losses[#losses + 1] = loss end
				is_complete = is_complete and change_set.is_complete
				index_items(change_set.changed_items, function()
					local existing_keys = change_set.unchanged_keys
					for _, changed_item in ipairs(change_set.changed_items) do if is_queued[changed_item.key] then existing_keys[#existing_keys + 1] = changed_item.key end end
					steps.set_current_operation(index_client.mark_as_existing(existing_keys, continue_or_fail(function()
						steps.set_current_operation(index_client.mark_prefixes_as_existing(change_set.unknown_key_prefixes, continue_or_fail(function()
							steps.set_current_operation(index_client.remove_items(change_set.deleted_keys, source.has_hierarchical_keys, continue_or_fail(function()
								local list_more = change_set.list_more
								if list_more then return steps.set_current_operation(list_more(handle_change_set)) end
								steps.set_current_operation(index_client.end_pass(add_stamp_prefix(change_set.token), is_complete, started_unix_seconds, continue_or_fail(function()
									listing_losses, is_up_to_date, has_completed_pass = losses, not needs_pass, true
									if not subscription then event_loop.schedule(check_again, event_loop.now_ms() + source.check_interval_ms) end
									finish_step()
									notify_pass_callbacks(results.success_without_value)
								end)))
							end)))
						end)))
					end)))
				end)
			end
			--: is(handle_change_set, results.ResultCallback(change_detection.ChangeSet(T)))
			steps.set_current_operation(source.list_changes(previous_state, handle_change_set))
		end))
	end

	local function recheck_keys(keys)
		--: is(keys, List(String))
		--: returns()
		steps.set_current_operation(source.find_items_by_keys(keys, function(result)
			if result.discriminator ~= "done" then
				queue_keys(keys)
				return fail(result)
			end
			local deleted_keys, existing_items = {}, {}
			--: is(deleted_keys, List(String)); is(existing_items, List(change_detection.ChangedItem(T)))
			for _, key in ipairs(keys) do
				local changed_item = result.value.items_by_key[key]
				if changed_item then existing_items[#existing_items + 1] = { key = key, stamp = changed_item.stamp, item = changed_item.item } elseif not result.value.error_messages_by_key[key] then deleted_keys[#deleted_keys + 1] = key end
			end
			index_items(existing_items, function()
				if #deleted_keys == 0 then return finish_step() end
				steps.set_current_operation(index_client.remove_items(deleted_keys, source.has_hierarchical_keys, continue_or_fail(finish_step)))
			end)
		end))
	end

	-- Reads the texts of a limited number of items, because each put_items is a transaction and each request occupies the indexing process.
	local function read_texts()
		--: returns()
		steps.set_current_operation(index_client.list_unread_keys(MAX_ITEMS_PER_TEXT_BATCH, function(list_result)
			if list_result.discriminator ~= "done" then return fail(list_result) end
			local keys = list_result.value
			if #keys == 0 then
				has_unread_texts = false
				return finish_step()
			end
			steps.set_current_operation(source.find_items_by_keys(keys, function(fetch_result)
				if fetch_result.discriminator ~= "done" then return fail(fetch_result) end
				local batch, deleted_keys, failed_keys, batch_bytes, index = {}, {}, {}, 0, 0
				--: is(batch, List(index_file.ItemToIndex)); is(deleted_keys, List(String)); is(failed_keys, List(String))
				local function mark_next_failed(failed_index)
					--: is(failed_index, Number)
					--: returns()
					local key = failed_keys[failed_index]
					if not key then return finish_step() end
					steps.set_current_operation(index_client.mark_texts_as_failed(key, continue_or_fail(function() mark_next_failed(failed_index + 1) end)))
				end
				local function remove_deleted()
					if #deleted_keys == 0 then return mark_next_failed(1) end
					steps.set_current_operation(index_client.remove_items(deleted_keys, source.has_hierarchical_keys, continue_or_fail(function() mark_next_failed(1) end)))
				end
				local function write_batch()
					if #batch == 0 then return remove_deleted() end
					steps.set_current_operation(index_client.put_items(batch, continue_or_fail(remove_deleted)))
				end
				local function read_next_key()
					--: returns()
					index = index + 1
					local key = keys[index]
					-- Texts beyond the limit stay unread until the next batch.
					if not key or batch_bytes > MAX_BYTES_PER_BATCH then return write_batch() end
					local changed_item = fetch_result.value.items_by_key[key]
					if fetch_result.value.error_messages_by_key[key] then
						failed_keys[#failed_keys + 1] = key
						return read_next_key()
					end
					local source_item = changed_item and changed_item.item
					if not changed_item or source_item == nil then
						deleted_keys[#deleted_keys + 1] = key
						return read_next_key()
					end
					local stamp = changed_item.stamp
					local function handle_error(result)
						--: is(result, results.ErrorResult)
						--: returns()
						if result.discriminator ~= "failed" then return fail(result) end
						failed_keys[#failed_keys + 1] = key
						read_next_key()
					end
					source.request_item_properties(steps, source_item, handle_error, function(properties, unread)
						local all_properties, text_index = {}, 0
						--: is(all_properties, List(property.Property))
						for i, source_property in ipairs(properties) do all_properties[i] = source_property end
						local function read_next_text()
							--: returns()
							text_index = text_index + 1
							local text = (unread or {})[text_index]
							local list_found_properties = source.list_properties_found_while_reading
							if not text and list_found_properties then for _, found_property in ipairs(list_found_properties(source_item)) do all_properties[#all_properties + 1] = found_property end end
							if not text then
								batch[#batch + 1] = { key = key, stamp = add_stamp_prefix(stamp), properties = all_properties, unread_text_names = {} }
								return read_next_key()
							end
							return steps.set_current_operation(text.read(function(text_result)
								if text_result.discriminator ~= "done" then return handle_error(text_result) end
								local text_value = text_result.value
								if text_value then all_properties[#all_properties + 1], batch_bytes = { discriminator = "text", name = text.name, text = text_value }, batch_bytes + #text_value end
								read_next_text()
							end))
						end
						read_next_text()
					end)
				end
				read_next_key()
			end))
		end))
	end

	run_next_step = function()
		if is_closed or is_busy then return end
		if is_paused and needs_pass and not has_completed_pass and has_started_pass then return end
		if not needs_pass and #queue == 0 and (is_paused or not has_unread_texts) then return end
		is_busy = true
		if needs_pass then
			has_started_pass = true
			return list_changes()
		end
		if #queue == 0 then return read_texts() end
		local batch_keys = {}
		--: is(batch_keys, List(String))
		while #queue > 0 and #batch_keys < MAX_ITEMS_PER_BATCH do
			local key = table.remove(queue) or ""
			is_queued[key] = nil
			batch_keys[#batch_keys + 1] = key
		end
		current_keys = batch_keys
		recheck_keys(batch_keys)
	end

	local function get_state_with_losses()
		--: returns(IndexStateWithDataLosses)
		if remote_indexer then return remote_indexer.get_index_state_with_data_losses() end
		local state = { has_completed_pass = has_completed_pass, is_up_to_date = is_up_to_date, is_notified_immediately = source.is_notified_immediately(), is_working = is_busy, error_message = last_error_message, data_losses = listing_losses } --: is(state, IndexStateWithDataLosses)
		return state
	end
	local function find_by_prefix(accepts_indexed_state, key_prefix, conditions, callback)
		--: is(accepts_indexed_state, Boolean); is(key_prefix, String); is(conditions, List(property.Condition)); is(callback, results.ResultCallback(results.ListPage(T)))
		--: returns(Operation)
		local function create_search_callback(operation_sequence, page_callback, is_first)
			--: is(operation_sequence, results.OperationSequence); is(page_callback, results.ResultCallback(results.ListPage(T))); is(is_first, Boolean)
			--: returns(results.ResultCallback(index_process.SearchResponse))
			return function(result)
				--: is(result, results.Result(index_process.SearchResponse))
				if result.discriminator ~= "done" then return page_callback(result) end
				local search_response, request_more = result.value, result.value.request_more_results
				local losses, matching_items, keys = {}, {}, {}
				--: is(losses, List(results.DataLoss)); is(matching_items, List(T)); is(keys, List(String))
				local state = get_state_with_losses()
				if is_first then for i, loss in ipairs(state.data_losses) do losses[i] = loss end end
				for i, found_item in ipairs(search_response.found_items) do keys[i] = found_item.key end
				-- Skips empty pages.
				if #keys + #losses == 0 and request_more then return operation_sequence.set_current_operation(request_more(create_search_callback(operation_sequence, page_callback, false))) end
				if not request_more then
					local since_unix_seconds = search_response.last_pass_started_unix_seconds
					if not since_unix_seconds then losses[#losses + 1] = { lost_item_description = "items not indexed yet", reason = "the index is being created" } end
					if since_unix_seconds and not state.is_up_to_date then losses[#losses + 1] = { lost_item_description = "anything added or changed since the last check", reason = state.error_message or "it's being checked again", changes_missing_since_unix_seconds = since_unix_seconds }
					elseif since_unix_seconds and not state.is_notified_immediately then losses[#losses + 1] = { lost_item_description = "anything added or changed since the last check", reason = "no change notifications; it's checked periodically", changes_missing_since_unix_seconds = since_unix_seconds } end
					for _, text_count in ipairs(search_response.unread_text_counts) do
						local is_affected = false
						for _, condition in ipairs(conditions) do is_affected = is_affected or property.condition_depends_on_text(condition, text_count.name) end
						if is_affected and text_count.unread_count > 0 then losses[#losses + 1] = { lost_item_description = ('items whose "%s" hasn\'t been read yet: %d'):format(text_count.name, text_count.unread_count), reason = "the index is still being created" } end
						if is_affected and text_count.failed_count > 0 then losses[#losses + 1] = { lost_item_description = ('items whose "%s" can\'t be read: %d'):format(text_count.name, text_count.failed_count), reason = "it's damaged, locked, too large, or you don't have permission to read it" } end
					end
				end
				local index = 0
				local function finish()
					page_callback(results.success_with_list_page(matching_items, request_more and function(more_callback)
						local later_sequence = results.create_operation_sequence()
						later_sequence.set_current_operation(request_more(create_search_callback(later_sequence, more_callback, false)))
						return later_sequence.operation
					end or nil, losses))
				end
				if #keys == 0 then return finish() end
				operation_sequence.set_current_operation(source.find_items_by_keys(keys, function(fetch_result)
					if fetch_result.discriminator ~= "done" then return page_callback(fetch_result) end
					local changed_keys = {}
					--: is(changed_keys, List(String))
					local function check_next_item()
						--: returns()
						index = index + 1
						local key = keys[index]
						if not key then
							if #changed_keys > 0 then queue_keys(changed_keys) end
							return finish()
						end
						local changed_item, error_message, found_item = fetch_result.value.items_by_key[key], fetch_result.value.error_messages_by_key[key], search_response.found_items[index]
						if error_message then losses[#losses + 1] = { lost_item_description = "a previous result", reason = error_message } end
						local source_item = changed_item and changed_item.item
						if not changed_item or source_item == nil then
							if not error_message then changed_keys[#changed_keys + 1] = key end
							return check_next_item()
						end
						if accepts_indexed_state or changed_item.stamp ~= "" and found_item and add_stamp_prefix(changed_item.stamp) == found_item.stamp then
							matching_items[#matching_items + 1] = source_item
							return check_next_item()
						end
						if changed_item.stamp ~= "" then changed_keys[#changed_keys + 1] = key end
						return source.request_item_properties(operation_sequence, source_item, function(error_result)
							if error_result.discriminator ~= "failed" then return page_callback(error_result) end
							losses[#losses + 1] = { lost_item_description = "an item's properties", reason = error_result.error_message }
							return check_next_item()
						end, function(properties, unread)
							return searchable.check_conditions(operation_sequence, properties, unread, conditions, page_callback, function(is_match, loss)
								if is_match then matching_items[#matching_items + 1] = source_item end
								losses[#losses + 1] = loss
								return check_next_item()
							end)
						end)
					end
					check_next_item()
				end))
			end
		end
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(index_client.search_items(conditions, key_prefix, create_search_callback(operation_sequence, callback, true)))
		return operation_sequence.operation
	end
	local function find_items(conditions, callback)
		--: is(conditions, List(property.Condition)); is(callback, results.ResultCallback(results.ListPage(T)))
		--: returns(Operation)
		return find_by_prefix(false, "", conditions, callback)
	end
	local function list_keys(key_prefix, conditions, max_count, callback)
		--: is(key_prefix, String); is(conditions, List(property.Condition)); is(max_count, Number); is(callback, results.ResultCallback(FoundKeys))
		--: returns(Operation)
		local operation_sequence, keys = results.create_operation_sequence(), {} --: is(keys, List(String))
		local function handle_response(result)
			--: is(result, results.Result(index_process.SearchResponse))
			if result.discriminator ~= "done" then return callback(result) end
			for _, found_item in ipairs(result.value.found_items) do if #keys < max_count then keys[#keys + 1] = found_item.key end end
			local request_more = result.value.request_more_results
			if request_more and #keys < max_count then return operation_sequence.set_current_operation(request_more(handle_response)) end
			local found_keys = { keys = keys, is_complete = request_more == nil } --: is(found_keys, FoundKeys)
			callback(results.success(found_keys))
		end
		--: is(handle_response, results.ResultCallback(index_process.SearchResponse))
		operation_sequence.set_current_operation(index_client.search_items(conditions, key_prefix, handle_response))
		return operation_sequence.operation
	end

	local subscribe_to_changes = source.subscribe_to_item_changes
	if subscribe_to_changes and not remote_indexer then
		subscription = subscribe_to_changes(function(keys, was_gap)
			if is_closed then return end
			if keys then return queue_keys(keys) end
			needs_pass, is_up_to_date = true, is_up_to_date and not was_gap
			if not is_busy then schedule_next_step(0) end
		end, function()
			subscription, needs_pass, is_up_to_date = nil, true, false
			if not is_busy then schedule_next_step(0) end
		end)
	end
	if not remote_indexer then schedule_next_step(0) end
	local function list_pending_keys()
		--: returns(List(String))
		local pending_keys, list_unreported_changed_keys = {}, source.list_unreported_changed_keys --: is(pending_keys, List(String))
		for _, list in ipairs({ queue, current_keys, list_unreported_changed_keys and list_unreported_changed_keys() or {} }) do
			for _, key in ipairs(list) do pending_keys[#pending_keys + 1] = key end
		end
		return pending_keys
	end
	local function close()
		is_closed = true
		if remote_indexer then remote_indexer.close() end
		event_loop.schedule(run_next_step, nil)
		event_loop.schedule(check_again, nil)
		steps.operation.cancel()
		if subscription then subscription.cancel() end
		local callbacks = waiting_callbacks
		waiting_callbacks = {}
		for _, callback in ipairs(callbacks) do callback({ discriminator = "stopped" }) end
		notify_pass_callbacks({ discriminator = "stopped" })
	end
	return { get_index_state_with_data_losses = get_state_with_losses, list_pending_keys = list_pending_keys, queue_keys = queue_keys, find_indexed_keys = list_keys, find_items_by_keys = source.find_items_by_keys, find_items_by_key_prefix = function(key_prefix, conditions, callback) return find_by_prefix(false, key_prefix, conditions, callback) end, find_items_by_key_prefix_without_rechecking = function(key_prefix, conditions, callback) return find_by_prefix(true, key_prefix, conditions, callback) end, get_index_state = function()
		local state = get_state_with_losses()
		return { has_completed_pass = state.has_completed_pass, is_up_to_date = state.is_up_to_date, is_notified_immediately = state.is_notified_immediately, is_working = state.is_working, error_message = state.error_message }
	end, count_items = index_client.count_items, read_indexed_items = function(keys, names, callback)
		return index_client.read_indexed_items(keys, names, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local indexed_items = {} --: is(indexed_items, List(index_file.IndexedItem))
			for i, indexed_item in ipairs(result.value) do indexed_items[i] = { stamp = remove_stamp_prefix(indexed_item.stamp), properties = indexed_item.properties } end
			callback(results.success(indexed_items))
		end)
	end, set_indexing_paused = function(is_indexing_paused)
		if remote_indexer then return remote_indexer.set_indexing_paused(is_indexing_paused) end
		is_paused = is_indexing_paused
		if not is_busy then schedule_next_step(0) end
	end, list_keys_not_indexed = function(max_count, callback)
		local operation_sequence = results.create_operation_sequence()
		local function add_unread_keys(pending_keys)
			--: is(pending_keys, List(String))
			--: returns()
			operation_sequence.set_current_operation(index_client.list_unread_keys_urgently(max_count, function(list_result)
				if list_result.discriminator ~= "done" then return callback(list_result) end
				local keys, seen_keys = {}, {}
				--: is(keys, List(String)); is(seen_keys, Set(String))
				for _, list in ipairs({ pending_keys, list_result.value }) do
					for _, key in ipairs(list) do
						if not seen_keys[key] and #keys < max_count then keys[#keys + 1], seen_keys[key] = key, true end
					end
				end
				callback(results.success(keys))
			end))
		end
		if remote_indexer then
			operation_sequence.set_current_operation(remote_indexer.request_pending_keys(max_count, function(list_result)
				if list_result.discriminator ~= "done" then return callback(list_result) end
				add_unread_keys(list_result.value)
			end))
		else add_unread_keys(list_pending_keys()) end
		return operation_sequence.operation
	end, searchable_source = { find_items = find_items }, refresh = function(callback)
		if remote_indexer then return remote_indexer.refresh(callback) end
		waiting_callbacks[#waiting_callbacks + 1] = callback
		needs_pass = true
		if not is_busy then schedule_next_step(0) end
		return { cancel = function()
			for _, callbacks in ipairs({ waiting_callbacks, current_pass_callbacks }) do
				for i, pending_callback in ipairs(callbacks) do
					if pending_callback == callback then
						local stopped = { discriminator = "stopped" } --: is(stopped, results.Result(results.NoValue))
						table.remove(callbacks, i)
						return callback(stopped)
					end
				end
			end
		end }
	end, erase_deleted_items = function(keys, callback)
		-- The items may be in the batch that is being indexed right now, so they are checked again afterwards.
		queue_keys(keys)
		return index_client.remove_items(keys, source.has_hierarchical_keys, callback)
	end, delete_index = function(callback)
		close()
		return index_client.delete_index_file(callback)
	end, close = function()
		close()
		index_client.close()
	end }, nil
end

M.EventLoopWithUnixTime = EventLoopWithUnixTime
M.RemoteIndexer = RemoteIndexer
return M
