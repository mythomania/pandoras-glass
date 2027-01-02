-- Queries that lists, selects and menus make about their items, some of which may not be loaded, such as the item at the end or the next
-- one whose name starts with the typed text.
--
-- Results are never delivered immediately, even if they are known, but after the current event has been processed. So the callers work the
-- same if a result takes time. Results are delivered in the order of the queries; queries that are made in a callback are processed before
-- all others that are pending. If a key no longer exists, the item that took its place is used.
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local text_operations = require("unicode.text_operations")

local M = {}

local huge, max, min = math.huge, math.max, math.min

-- Finds the key that is this many items after the given key, limited to the first and the last item. nil as the key: counts from before the
-- first item. The result is nil if there are no items.
--: FindKeyAtDelta = Function({ Optional(String), Number, Function({ Optional(String) }, {}) }, {})
-- Lists the keys from one key to the other, which can be given in either order.
--: ListKeysBetween = Function({ String, String, Function({ List(String) }, {}) }, {})
--: ListAllKeys = Function({ Function({ List(String) }, {}) }, {})
-- Finds the next item whose name starts with a text, wrapping around at the end. Parameters: the case-folded text (text_operations.fold),
-- the key at which the search starts, and whether the item with that key is tried last.
--: FindNextByNamePrefix = Function({ String, Optional(String), Boolean, Function({ Optional(String) }, {}) }, {})
-- Lists those of the given keys that exist, in the order of the items.
--: ListExistingKeys = Function({ List(String), Function({ List(String) }, {}) }, {})
-- The implementation of the queries by the owner of the items. The functions call the callback immediately or later.
local ItemQueryFunctions = {} --: is_interface(ItemQueryFunctions)
ItemQueryFunctions.find_key_at_delta = {} --: is_interface_field(ItemQueryFunctions.find_key_at_delta, FindKeyAtDelta)
ItemQueryFunctions.list_keys_between = {} --: is_interface_field(ItemQueryFunctions.list_keys_between, ListKeysBetween)
ItemQueryFunctions.list_all_keys = {} --: is_interface_field(ItemQueryFunctions.list_all_keys, ListAllKeys)
ItemQueryFunctions.find_next_by_name_prefix = {} --: is_interface_field(ItemQueryFunctions.find_next_by_name_prefix, FindNextByNamePrefix)
ItemQueryFunctions.list_existing_keys = {} --: is_interface_field(ItemQueryFunctions.list_existing_keys, ListExistingKeys)
-- The queries for the items of one list.
-- run_after_pending_queries: runs a function after all previous queries have been answered, or immediately if there are none. Everything
-- that uses the active item or the selection has to be run this way.
-- run_blocking_change: does the same, but following queries also wait until the function passed to the callback is called. This is for
-- changes whose result takes time.
--: ItemQueries = {
--:   find_key_at_delta = FindKeyAtDelta, list_keys_between = ListKeysBetween, list_all_keys = ListAllKeys, find_next_by_name_prefix = FindNextByNamePrefix, list_existing_keys = ListExistingKeys, run_after_pending_queries = Function({ Function({}, {}) }, {}),
--:   run_blocking_change = Function({ Function({ Function({}, {}) }, {}) }, {}),
--: }

-- Calls the function it's given, once, with a function that processes the result.
--: PendingQuery = Function({ Function({ Function({}, {}) }, {}) }, {})

-- The queries with immediate results, for items that are all loaded. The number is the index of the found item, 0 if there is none.
--: ImmediateItemQueries = {
--:   find_key_at_delta = Function({ Optional(String), Number }, { Optional(String), Number }), list_keys_between = Function({ String, String }, { List(String) }),
--:   list_all_keys = Function({}, { List(String) }), find_next_by_name_prefix = Function({ String, Optional(String), Boolean }, { Optional(String), Number }),
--:   list_existing_keys = Function({ List(String) }, { List(String) }),
--: }
local function create_immediate_queries(source)
	--: is(source, controls.ItemSource)
	--: returns(ImmediateItemQueries)
	-- Returns 0 for the place before the first item.
	local function get_index(key)
		--: is(key, Optional(String))
		--: returns(Number)
		if not key then return 0 end
		return (source.find_index_of(key)) or 0
	end
	local function list_keys_in_range(first_index, last_index)
		--: is(first_index, Number)
		--: is(last_index, Number)
		--: returns(List(String))
		local keys = {}
		--: is(keys, List(String))
		for index = first_index, last_index do
			local key = source.find_key_at(index)
			if key then keys[#keys + 1] = key end
		end
		return keys
	end
	local immediate_queries = {
		find_key_at_delta = function(start_key, item_delta)
			local index = max(1, min(get_index(start_key) + item_delta, source.count_items()))
			return source.find_key_at(index), index
		end,
		list_keys_between = function(first_key, last_key)
			local first_index, last_index = get_index(first_key), get_index(last_key)
			return list_keys_in_range(min(first_index, last_index), max(first_index, last_index))
		end,
		list_all_keys = function() return list_keys_in_range(1, source.count_items()) end,
		find_next_by_name_prefix = function(prefix, start_key, is_start_last)
			local count, start_index = source.count_items(), get_index(start_key)
			if not is_start_last then start_index = start_index - 1 end
			for i = 1, count do
				local index = (start_index + i - 1) % count + 1
				local key = source.find_key_at(index)
				if key and text_operations.starts_with(text_operations.lowercase_ascii(source.get_name(key)), prefix) then return key, index end
			end
			return nil, 0
		end,
		list_existing_keys = function(keys)
			local existing_keys, index_by_key = {}, {}
			--: is(existing_keys, List(String))
			--: is(index_by_key, Map(String, Number))
			for _, key in ipairs(keys) do
				local index, does_exist = source.find_index_of(key)
				if does_exist then existing_keys[#existing_keys + 1], index_by_key[key] = key, index or huge end
			end
			table.sort(existing_keys, function(key, other_key)
				--: is(key, String)
				--: is(other_key, String)
				return (index_by_key[key] or 0) < (index_by_key[other_key] or 0)
			end)
			return existing_keys
		end,
	}
	--: is(immediate_queries, ImmediateItemQueries)
	return immediate_queries
end
M.create_immediate_queries = create_immediate_queries

local ItemQueryQueue = {}
ItemQueryQueue.__index = ItemQueryQueue

function M.new()
	--: returns(ItemQueryQueue)
	local pending_queries = {}
	--: is(pending_queries, List(PendingQuery))
	-- is_waiting_for_result: a query has been started, but has no result yet. cancellation_count: recognizes results that arrive after
	-- cancel_all_queries.
	-- nested_queries: the queries that the current callback has made. changes: records "busy" when is_busy() changes.
	local query_queue = setmetatable({ pending_queries = pending_queries, is_waiting_for_result = false, is_processing = false, cancellation_count = 0, nested_queries = nil, has_unfinished_work = false, changes = change_tracking.create_change_log() }, ItemQueryQueue)
	--: is(query_queue.nested_queries, Optional(List(PendingQuery)))
	return query_queue
end

-- Returns whether a query or a change is unfinished, so that the available actions may still change.
function ItemQueryQueue:is_busy()
	--: returns(Boolean)
	self.changes:record_read("busy")
	return self.has_unfinished_work
end

local function set_has_unfinished_work(self, has_unfinished_work)
	--: is(self, ItemQueryQueue)
	--: is(has_unfinished_work, Boolean)
	--: returns()
	if self.has_unfinished_work == has_unfinished_work then return end
	self.has_unfinished_work = has_unfinished_work
	self.changes:record_change("busy")
end

local function add_query(self, query)
	--: is(self, ItemQueryQueue)
	--: is(query, PendingQuery)
	--: returns()
	local queries = self.nested_queries or self.pending_queries
	queries[#queries + 1] = query
end

-- Processes a result. Queries made while doing so are inserted before the waiting ones.
local function process_result(self, process)
	--: is(self, ItemQueryQueue)
	--: is(process, Function({}, {}))
	--: returns()
	local nested_queries, cancellation_count = {}, self.cancellation_count
	--: is(nested_queries, List(PendingQuery))
	self.nested_queries = nested_queries
	local is_successful, error_message = pcall(function()
		process()
	end)
	self.nested_queries = nil
	if cancellation_count == self.cancellation_count then
		local queries = {}
		--: is(queries, List(PendingQuery))
		for _, query in ipairs(nested_queries) do queries[#queries + 1] = query end
		for _, query in ipairs(self.pending_queries) do queries[#queries + 1] = query end
		self.pending_queries, self.is_waiting_for_result = queries, false
	end
	if not is_successful then error(error_message, 0) end
end

-- Processes the pending queries. ui.input calls this after each event, before it processes the next one. A result that arrives later calls
-- it by itself.
function ItemQueryQueue:process_queries()
	--: returns()
	if self.is_processing then return end
	self.is_processing = true
	local is_successful, error_message = pcall(function()
		while not self.is_waiting_for_result do
			local query = table.remove(self.pending_queries, 1)
			if not query then break end
			self.is_waiting_for_result = true
			local cancellation_count, is_unanswered = self.cancellation_count, true
			query(function(process)
				--: is(process, Function({}, {}))
				if not is_unanswered or cancellation_count ~= self.cancellation_count then return end
				is_unanswered = false
				process_result(self, process)
				if not self.is_processing then self:process_queries() end
			end)
		end
	end)
	self.is_processing = false
	if not self.is_waiting_for_result then set_has_unfinished_work(self, false) end
	if not is_successful then
		self:cancel_all_queries()
		error(error_message, 0)
	end
end

local function is_idle(self)
	--: is(self, ItemQueryQueue)
	--: returns(Boolean)
	return not self.nested_queries and not self.is_waiting_for_result and #self.pending_queries == 0
end

-- Cancels all queries and the functions that wait for them, because a result won't arrive.
function ItemQueryQueue:cancel_all_queries()
	--: returns()
	local pending_queries = {}
	--: is(pending_queries, List(PendingQuery))
	self.pending_queries, self.is_waiting_for_result, self.cancellation_count = pending_queries, false, self.cancellation_count + 1
	set_has_unfinished_work(self, false)
end

-- Creates the queries for items that may not be loaded.
function ItemQueryQueue:create_queries(functions)
	--: is(functions, ItemQueryFunctions)
	--: returns(ItemQueries)
	local item_queries = {
		find_key_at_delta = function(start_key, item_delta, callback)
			add_query(self, function(answer)
				functions.find_key_at_delta(start_key, item_delta, function(key) answer(function() callback(key) end) end)
			end)
		end,
		list_keys_between = function(first_key, last_key, callback)
			add_query(self, function(answer)
				functions.list_keys_between(first_key, last_key, function(keys) answer(function() callback(keys) end) end)
			end)
		end,
		list_all_keys = function(callback)
			add_query(self, function(answer)
				functions.list_all_keys(function(keys) answer(function() callback(keys) end) end)
			end)
		end,
		find_next_by_name_prefix = function(prefix, start_key, is_start_last, callback)
			add_query(self, function(answer)
				functions.find_next_by_name_prefix(prefix, start_key, is_start_last, function(key) answer(function() callback(key) end) end)
			end)
		end,
		list_existing_keys = function(keys, callback)
			add_query(self, function(answer)
				functions.list_existing_keys(keys, function(existing_keys) answer(function() callback(existing_keys) end) end)
			end)
		end,
		run_after_pending_queries = function(callback)
			if is_idle(self) then return callback() end
			set_has_unfinished_work(self, true)
			add_query(self, function(answer) answer(callback) end)
		end,
		run_blocking_change = function(callback)
			local is_now = is_idle(self)
			add_query(self, function(answer)
				callback(function() answer(function() end) end)
			end)
			if is_now then self:process_queries() end
			if not is_idle(self) then set_has_unfinished_work(self, true) end
		end,
	}
	--: is(item_queries, ItemQueries)
	return item_queries
end

-- Creates the queries for a source whose items are all loaded.
function ItemQueryQueue:create_queries_for_source(source)
	--: is(source, controls.ItemSource)
	--: returns(ItemQueries)
	local immediate_queries = create_immediate_queries(source)
	local functions = {
		find_key_at_delta = function(start_key, item_delta, callback)
			local key = immediate_queries.find_key_at_delta(start_key, item_delta)
			callback(key)
		end,
		list_keys_between = function(first_key, last_key, callback) callback(immediate_queries.list_keys_between(first_key, last_key)) end,
		list_all_keys = function(callback) callback(immediate_queries.list_all_keys()) end,
		find_next_by_name_prefix = function(prefix, start_key, is_start_last, callback)
			local key = immediate_queries.find_next_by_name_prefix(prefix, start_key, is_start_last)
			callback(key)
		end,
		list_existing_keys = function(keys, callback) callback(immediate_queries.list_existing_keys(keys)) end,
	}
	--: is(functions, ItemQueryFunctions)
	return self:create_queries(functions)
end

M.ItemQueryQueue = ItemQueryQueue

M.ItemQueryFunctions = ItemQueryFunctions

return M
