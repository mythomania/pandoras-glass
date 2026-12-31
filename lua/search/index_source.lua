-- The interface through which search.indexed_source gets the items of a source, such as a calendar or a folder. It isn't part of the
-- interfaces of calendars, folders and so on. Sources can implement it themselves, or have it created from their normal interface with
-- create_index_source_from_list.
local change_detection = require("search.change_detection")
local searchable = require("search.searchable")
local item_keys = require("search.item_keys")
local property = require("search.property")
local results = require("results")
local index_protocol = require("search.index_protocol")

local M = {}

--: local Operation = results.Operation
-- items_by_key: The items that currently exist. A key that is in neither items_by_key nor losses no longer exists.
-- losses: Error messages by key, for items whose state is unknown.
--: function FetchedItems(T) return { items_by_key = Map(String, change_detection.ChangedItem(T)), error_messages_by_key = Map(String, String) } end
-- callback(keys, false): These items may have changed or been removed.
-- callback(nil, was_gap): Any item may have changed. was_gap: Whether notifications were lost, as opposed to a regular check.
--: ChangeCallback = Function({ Optional(List(String)), Boolean }, {})
-- subscribe(callback, fail): fail(error_result) means that there won't be any more notifications.
--: SubscribeToChanges = Function({ ChangeCallback, Function({ results.ErrorResult }, {}) }, { Operation })
-- A stamp can be "" if fetching a single item doesn't return one.
--: function FindItemsByKeys(T) return Function({ List(String), results.ResultCallback(FetchedItems(T)) }, { Operation }) end
-- request_properties(steps, item, fail, continuation): As in searchable.create_searchable_from_requests.
--: function RequestProperties(T) return Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}) end
-- list_changes(previous_state, callback): See search.change_detection. Can be called repeatedly, at any time.
-- list_properties_found_while_reading(item): Returns further properties that were found while reading the item's unread texts. Called after
--   these were read. nil if there are never any.
-- list_unreported_changed_keys(): Returns the keys of changed items that weren't reported to the subscriber yet, because they change
--   constantly. nil if there are never any.
-- subscribe_to_item_changes: nil if the source can't report changes. It's then checked every check_interval_ms.
-- is_notified_immediately(): Returns whether each change is currently reported immediately. If not, there may be changes since the last
--   check.
-- has_hierarchical_keys: Whether the key of an item is followed by "/" in the keys of its descendants.
-- version: Has to change when the same item would be read or interpreted differently, so that everything is indexed again.
--: function IndexSource(T) return { list_changes = Function({ change_detection.PreviousState, results.ResultCallback(change_detection.ChangeSet(T)) }, { Operation }), find_items_by_keys = FindItemsByKeys(T), request_item_properties = RequestProperties(T), list_properties_found_while_reading = Optional(Function({ T }, { List(property.Property) })), list_unreported_changed_keys = Optional(Function({}, { List(String) })), subscribe_to_item_changes = Optional(SubscribeToChanges), is_notified_immediately = Function({}, { Boolean }), check_interval_ms = Number, has_hierarchical_keys = Boolean, version = String } end
-- find_item_by_key: nil if finding one item takes as long as listing all.
--: function ListSourceOptions(T) return { event_loop = results.EventLoop, list_all_items = Function({ results.ResultCallback(results.ListPage(T)) }, { Operation }), get_key = Function({ T }, { String }), find_item_by_key = Optional(Function({ String, results.ResultCallback(Optional(T)) }, { Operation })),
--:     properties_from_item = Function({ T }, { List(property.Property) }), subscribe_to_item_changes = Optional(SubscribeToChanges), is_notified_immediately = Optional(Function({}, { Boolean })), check_interval_ms = Number } end

-- For sources without notifications: often enough to find new items the same day, and rarely enough that the load isn't noticeable.
M.DEFAULT_CHECK_INTERVAL_MS = 15 * 60 * 1000
local MAX_SIMULTANEOUS_REQUESTS = 8

-- create_find_items_by_keys(find_item_by_key, max_simultaneous_requests): Returns a FindByKeys that requests each item separately, at most
--   max_simultaneous_requests (default 8) at the same time.
-- find_item_by_key(key, callback): Calls back with nil if the item doesn't exist.
function M.create_find_items_by_keys(find_one, max_simultaneous_requests)
	--: is(find_one, Function({ String, results.ResultCallback(Optional(change_detection.ChangedItem(T))) }, { Operation })); is(max_simultaneous_requests, Optional(Number))
	--: returns(FindItemsByKeys(T))
	return function(keys, callback)
		--: is(keys, List(String)); is(callback, results.ResultCallback(FetchedItems(T)))
		local fetched_items, operations_by_key, index, running_count, is_finished, is_requesting = { items_by_key = {}, error_messages_by_key = {} }, {}, 0, 0, false, false
		--: is(fetched_items, FetchedItems(T)); is(operations_by_key, Map(String, Operation)); is(is_finished, Boolean); is(is_requesting, Boolean)
		local request_next
		local function stop()
			for _, operation in pairs(operations_by_key) do operation.cancel() end
		end
		request_next = function()
			if is_requesting then return end
			is_requesting = true
			while not is_finished and running_count < (max_simultaneous_requests or MAX_SIMULTANEOUS_REQUESTS) and index < #keys do
				index, running_count = index + 1, running_count + 1
				local key, has_result = keys[index] or "", false
				--: is(has_result, Boolean)
				local operation = find_one(key, function(result)
					running_count, operations_by_key[key], has_result = running_count - 1, nil, true
					if is_finished then return end
					if result.discriminator == "failed" then fetched_items.error_messages_by_key[key] = result.error_message
					elseif result.discriminator ~= "done" then
						is_finished = true
						stop()
						return callback(result)
					else fetched_items.items_by_key[key] = result.value end
					request_next()
				end)
				if not has_result then operations_by_key[key] = operation end
			end
			is_requesting = false
			if not is_finished and running_count == 0 and index >= #keys then
				is_finished = true
				callback(results.success(fetched_items))
			end
		end
		request_next()
		return { cancel = function()
			index = #keys
			stop()
		end }
	end
end

-- Returns the subscribe_to_item_changes and the is_notified_immediately of an IndexSource, given the subscribe_to_changes of another interface.
-- get_key(event): Returns the key of the item that an event is about.
function M.create_change_subscription(subscribe_to_changes, get_key)
	--: is(subscribe_to_changes, Function({ results.EventListener(T) }, { Operation })); is(get_key, Function({ T }, { String }))
	--: returns(SubscribeToChanges, Function({}, { Boolean }))
	local is_subscribed = false
	return function(callback)
		local is_first = true
		return subscribe_to_changes({ on_started = function(subscription_start)
			is_subscribed = true
			if not is_first or subscription_start.can_have_missed_events then callback(nil, true) end
			is_first = false
		end, on_event = function(event) callback({ get_key(event) }, false) end, on_interrupted = function() is_subscribed = false end })
	end, function() return is_subscribed end
end

-- Returns an IndexSource for something that can only list all items. The stamps are derived from the properties.
function M.create_index_source_from_list(options)
	--: is(options, ListSourceOptions(T))
	--: returns(IndexSource(T))
	local event_loop, get_key, get_properties, find_one = options.event_loop, options.get_key, options.properties_from_item, options.find_item_by_key
	local function create_changed_item(item)
		--: is(item, T)
		--: returns(change_detection.ChangedItem(T))
		local property_texts = {}
		--: is(property_texts, List(String))
		index_protocol.append_properties(property_texts, get_properties(item))
		return { key = get_key(item), stamp = item_keys.key_from_content(property_texts), item = item }
	end
	local function find_by_listing(keys, callback)
		--: is(keys, List(String)); is(callback, results.ResultCallback(FetchedItems(T)))
		return results.list_all_ignoring_data_losses(options.list_all_items, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local requested_keys, fetched_items = {}, { items_by_key = {}, error_messages_by_key = {} }
			--: is(requested_keys, Set(String)); is(fetched_items, FetchedItems(T))
			for _, key in ipairs(keys) do requested_keys[key] = true end
			for _, item in ipairs(result.value) do if requested_keys[get_key(item)] then fetched_items.items_by_key[get_key(item)] = create_changed_item(item) end end
			callback(results.success(fetched_items))
		end)
	end
	--: is(find_by_listing, FindItemsByKeys(T))
	local find_by_keys = nil
	--: is(find_by_keys, Optional(FindItemsByKeys(T)))
	if find_one then
		local request_item = find_one
		find_by_keys = M.create_find_items_by_keys(function(key, callback) return request_item(key, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local item = result.value
			if item == nil then return callback(results.success(nil)) end
			callback(results.success(create_changed_item(item)))
		end) end)
	end
	local function request_properties(_, item, _, continuation) return continuation(get_properties(item), nil) end
	--: is(request_properties, RequestProperties(T))
	return { list_changes = function(previous_state, callback)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(results.list_all_with_data_losses(options.list_all_items, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local changed_items = {}
			--: is(changed_items, List(change_detection.ChangedItem(T)))
			for i, item in ipairs(result.value.value) do changed_items[i] = create_changed_item(item) end
			steps.set_current_operation(change_detection.change_set_from_all_items(changed_items, previous_state, function(changes_result)
				if changes_result.discriminator ~= "done" then return callback(changes_result) end
				changes_result.value.data_losses = result.value.data_losses
				callback(changes_result)
			end))
		end))
		return steps.operation
	end, find_items_by_keys = find_by_keys or find_by_listing, request_item_properties = request_properties, subscribe_to_item_changes = options.subscribe_to_item_changes, is_notified_immediately = options.is_notified_immediately or function() return false end, check_interval_ms = options.check_interval_ms, has_hierarchical_keys = false, version = "1" }
end

return M
