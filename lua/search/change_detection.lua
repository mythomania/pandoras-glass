-- Detects what changed in a source since a previous state, without reading unchanged items again. Used to index or observe a source; it
-- isn't part of the interfaces of calendars, notes and so on.
--
-- A stamp is an opaque text that changes whenever its item does. "" means unknown.
local files = require("files.file")
local results = require("results")

local M = {}

-- token: The token of the ChangeSet that the source returned then.
-- list_stamps(keys, callback): Calls back with the stamp that each item had then, "" for items that are new.
--: PreviousState = { token = String, list_stamps = Function({ List(String), results.ResultCallback(List(String)) }, { results.Operation }) }
--: is_data_type(PreviousState)
--: StampedKey = { key = String, stamp = String }
-- stamp: If it's "", the item is reported again the next time. item: nil if it doesn't have the requested type.
--: function ChangedItem(T) return { key = String, stamp = String, item = Optional(T) } end
-- token: To be passed in the next PreviousState. changed_items: Items that are new or have changed.
-- is_complete: Whether all items that are in neither unchanged_keys nor changed_items have been deleted. If false, only deleted_keys have
--   been deleted, and nothing is known about other items. Applies to all pages together.
-- unknown_key_prefixes: Items whose keys start with one of these couldn't be examined, so their state is unknown.
-- losses: What couldn't be read or parsed, including the items of unknown_key_prefixes. list_more: Requests the next page.
--: function ChangeSet(T) return { token = String, is_complete = Boolean, unchanged_keys = List(String), changed_items = List(ChangedItem(T)), deleted_keys = List(String), unknown_key_prefixes = List(String), data_losses = List(results.DataLoss), list_more = Optional(Function({ results.ResultCallback(ChangeSet(T)) }, { results.Operation })) } end

function M.create_empty_change_set(is_complete)
	--: is(is_complete, Boolean)
	--: returns(ChangeSet(T))
	return { token = "", is_complete = is_complete, unchanged_keys = {}, changed_items = {}, deleted_keys = {}, unknown_key_prefixes = {}, data_losses = {}, list_more = nil }
end

-- stamps: By key.
function M.previous_state_from_stamps(event_loop, token, stamps)
	--: is(event_loop, results.EventLoop); is(token, String); is(stamps, Map(String, String))
	--: returns(PreviousState)
	return { token = token, list_stamps = function(keys, callback)
		local listed_stamps = {}
		--: is(listed_stamps, List(String))
		for i, key in ipairs(keys) do listed_stamps[i] = stamps[key] or "" end
		return results.deliver_later(event_loop, callback, results.success(listed_stamps))
	end }
end
function M.create_empty_previous_state(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(PreviousState)
	return M.previous_state_from_stamps(event_loop, "", {})
end

-- If a file is changed again within this time, its timestamp can stay the same.
local TOO_NEW_SECONDS = 2

-- stamp_from_metadata(changed_at_unix_seconds, size_bytes, version, unix_seconds): Returns the stamp of a file, or "" if its time or size
--   is unknown or if it was changed too recently. unix_seconds: The current time.
function M.stamp_from_metadata(changed_at_unix_seconds, size_bytes, version, unix_seconds)
	--: is(changed_at_unix_seconds, Optional(Number)); is(size_bytes, Optional(Number)); is(version, Optional(String)); is(unix_seconds, Number)
	--: returns(String)
	return changed_at_unix_seconds and size_bytes and unix_seconds - changed_at_unix_seconds > TOO_NEW_SECONDS and ("%.9f %.0f %s"):format(changed_at_unix_seconds, size_bytes, version or "") or ""
end

-- file: A files.file File. unix_seconds: The current time.
function M.stamp_from_file(file, unix_seconds)
	--: is(file, files.File); is(unix_seconds, Number)
	--: returns(String)
	return M.stamp_from_metadata(file.changed_at_unix_seconds, file.size_bytes, file.version, unix_seconds)
end

-- compare_stamps(previous_state, stamped_keys, fail, continuation): Compares all existing items with the previous state.
-- continuation(unchanged_keys, changed_stamped_keys): changed_stamped_keys are the entries of stamped_keys that are new or have changed.
function M.compare_stamps(previous_state, stamped_keys, fail, continuation)
	--: is(previous_state, PreviousState); is(stamped_keys, List(StampedKey)); is(fail, Function({ results.ErrorResult }, {})); is(continuation, Function({ List(String), List(StampedKey) }, {}))
	--: returns(results.Operation)
	local keys = {}
	--: is(keys, List(String))
	for i, stamped_key in ipairs(stamped_keys) do keys[i] = stamped_key.key end
	return previous_state.list_stamps(keys, function(stamps)
		if stamps.discriminator ~= "done" then return fail(stamps) end
		local unchanged_keys, changed_stamped_keys = {}, {}
		--: is(unchanged_keys, List(String)); is(changed_stamped_keys, List(StampedKey))
		for i, stamped_key in ipairs(stamped_keys) do
			if stamped_key.stamp ~= "" and stamps.value[i] == stamped_key.stamp then unchanged_keys[#unchanged_keys + 1] = stamped_key.key else changed_stamped_keys[#changed_stamped_keys + 1] = stamped_key end
		end
		continuation(unchanged_keys, changed_stamped_keys)
	end)
end

-- Calls back with the change set of a source that can only list everything. changed_items: All existing items.
function M.change_set_from_all_items(changed_items, previous_state, callback)
	--: is(changed_items, List(ChangedItem(T))); is(previous_state, PreviousState); is(callback, results.ResultCallback(ChangeSet(T)))
	--: returns(results.Operation)
	local stamped_keys, changed_items_by_key = {}, {}
	--: is(stamped_keys, List(StampedKey)); is(changed_items_by_key, Map(String, ChangedItem(T)))
	for i, changed_item in ipairs(changed_items) do stamped_keys[i], changed_items_by_key[changed_item.key] = { key = changed_item.key, stamp = changed_item.stamp }, changed_item end
	return M.compare_stamps(previous_state, stamped_keys, callback, function(unchanged_keys, changed_stamped_keys)
		local change_set = M.create_empty_change_set(true) --: is(change_set, ChangeSet(T))
		change_set.unchanged_keys = unchanged_keys
		for _, stamped_key in ipairs(changed_stamped_keys) do change_set.changed_items[#change_set.changed_items + 1] = changed_items_by_key[stamped_key.key] end
		callback(results.success(change_set))
	end)
end

-- Returns the same change set with map_item applied to each item. map_item(item): Returns nil if the item doesn't have the requested type.
function M.map_items(change_set, map_item)
	--: is(change_set, ChangeSet(T)); is(map_item, Function({ T }, { Optional(U) }))
	--: returns(ChangeSet(U))
	local mapped_items, list_more = {}, change_set.list_more
	--: is(mapped_items, List(ChangedItem(U)))
	for i, changed_item in ipairs(change_set.changed_items) do
		local item, mapped_item = changed_item.item, nil
		--: is(mapped_item, Optional(U))
		if item ~= nil then mapped_item = map_item(item) end
		mapped_items[i] = { key = changed_item.key, stamp = changed_item.stamp, item = mapped_item }
	end
	local mapped_change_set = { token = change_set.token, is_complete = change_set.is_complete, unchanged_keys = change_set.unchanged_keys, changed_items = mapped_items, deleted_keys = change_set.deleted_keys, unknown_key_prefixes = change_set.unknown_key_prefixes, data_losses = change_set.data_losses, list_more = nil } --: is(mapped_change_set, ChangeSet(U))
	if list_more then mapped_change_set.list_more = function(callback) return list_more(function(next_result) if next_result.discriminator == "done" then callback(results.success(M.map_items(next_result.value, map_item))) else callback(next_result) end end) end end
	return mapped_change_set
end

return M
