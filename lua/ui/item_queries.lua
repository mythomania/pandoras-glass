-- Queries that lists, selects and menus make about their items, some of which may not be loaded: the position of End,
-- the items between two others, or the next one that starts with the typed text. Results are never delivered immediately, even if they are known, but
-- after the current event has been processed. So the callers work the same if the answer takes time.
--
--   asking.new() -> asking; get the one of a UI from ui.persistent_state
--   asking:of(source) -> asked: gets results from the source, which has all of its items loaded
--   asking:asked(answers) -> asked: gets results from functions with the same parameters as asked.step etc., which call back now or later
--   asking:answer(): ui.input calls it after each event, before it processes the next one. A result that arrives later calls it by itself
--   asking:let_go(): cancels all queries and waiting functions, because a result won't arrive
--   asking:is_busy() -> whether something is waiting or unfinished, so that the available actions may still change
--   asking.answers(source) -> the same queries with immediate results. step and next also return the index
--
--   asked.step(from, by, f): f(the key `by` items after `from`), or counted from before the first item if from is nil; limited to
--     the ends; nil if there are no items
--   asked.between(a, b, f): f(the keys from a to b, in either order)
--   asked.all(f): f(all keys, or a set of them, as in ui.choice)
--   asked.next(text, from, later, f): f(the key of the next item whose name starts with text, beginning at `from` and wrapping around),
--     or nil. text: case-folded, see texts.fold. later: `from` itself is tried last.
--   asked.among(keys, f): f(the keys that exist, in the order of the items)
--   asked.turn(f): calls f() once all previous queries have been answered; immediately if none are waiting. Everything that uses the active item or the selection has to do so
--     in f. Otherwise the second of two quick keys would use the state before the first.
--   asked.act(f): the same, but following queries also wait until the function passed to f is called: for changes whose
--     result isn't known yet
--   If a key no longer exists, the item that took its place is used. Results are delivered in the order of the queries. Queries made
--   in a callback are processed before all others that are waiting.
local change_tracking = require("object_store.change_tracking")
local list_selections = require("ui.choice")
local controls = require("ui.control")
local text_operations = require("unicode.text_operations")

local M = {}

local huge, max, min = math.huge, math.max, math.min

--: FindKeyAtDelta = Function({ Optional(String), Number, Function({ Optional(String) }, {}) }, {})
--: ListKeysBetween = Function({ String, String, Function({ List(String) }, {}) }, {})
--: GetAllItems = Function({ Function({ list_selections.SelectedItems }, {}) }, {})
--: FindNextByNamePrefix = Function({ String, Optional(String), Boolean, Function({ Optional(String) }, {}) }, {})
--: ListExistingKeys = Function({ List(String), Function({ List(String) }, {}) }, {})
--: ItemQueryFunctions = { find_key_at_delta = FindKeyAtDelta, list_keys_between = ListKeysBetween, get_all_items = GetAllItems, find_next_by_name_prefix = FindNextByNamePrefix, list_existing_keys = ListExistingKeys }
--: ItemQueries = {
--:   find_key_at_delta = FindKeyAtDelta, list_keys_between = ListKeysBetween, get_all_items = GetAllItems, find_next_by_name_prefix = FindNextByNamePrefix, list_existing_keys = ListExistingKeys, run_after_pending_queries = Function({ Function({}, {}) }, {}),
--:   run_blocking_change = Function({ Function({ Function({}, {}) }, {}) }, {}),
--: }

-- Calls the function it's given, once, with a function that processes the result.
--: PendingQuery = Function({ Function({ Function({}, {}) }, {}) }, {})

--: ImmediateItemQueries = {
--:   find_key_at_delta = Function({ Optional(String), Number }, { Optional(String), Number }), list_keys_between = Function({ String, String }, { List(String) }),
--:   list_all_keys = Function({}, { List(String) }), find_next_by_name_prefix = Function({ String, Optional(String), Boolean }, { Optional(String), Number }),
--:   list_existing_keys = Function({ List(String) }, { List(String) }),
--: }
local function create_immediate_queries(source)
	--: is(source, controls.Source)
	--: returns(ImmediateItemQueries)
	-- 0 is before the first item.
	local function place(key)
		--: is(key, Optional(String))
		--: returns(Number)
		if not key then return 0 end
		return (source.index_of(key)) or 0
	end
	local function from_to(a, b)
		--: is(a, Number)
		--: is(b, Number)
		--: returns(List(String))
		local keys = {}
		--: is(keys, List(String))
		for i = a, b do
			local key = source.key_at(i)
			if key then keys[#keys + 1] = key end
		end
		return keys
	end
	local now = {
		find_key_at_delta = function(from, by)
			local index = max(1, min(place(from) + by, source.count()))
			return source.key_at(index), index
		end,
		list_keys_between = function(a, b)
			local x, y = place(a), place(b)
			return from_to(min(x, y), max(x, y))
		end,
		list_all_keys = function() return from_to(1, source.count()) end,
		find_next_by_name_prefix = function(text, from, later)
			local count, at = source.count(), place(from)
			if not later then at = at - 1 end
			for i = 1, count do
				local index = (at + i - 1) % count + 1
				local key = source.key_at(index)
				if key and text_operations.starts(text_operations.fold(source.name(key)), text) then return key, index end
			end
			return nil, 0
		end,
		list_existing_keys = function(keys)
			local there, at = {}, {}
			--: is(there, List(String))
			--: is(at, Map(String, Number))
			for _, key in ipairs(keys) do
				local index, is_there = source.index_of(key)
				if is_there then there[#there + 1], at[key] = key, index or huge end
			end
			table.sort(there, function(a, b)
				--: is(a, String)
				--: is(b, String)
				return (at[a] or 0) < (at[b] or 0)
			end)
			return there
		end,
	}
	--: is(now, ImmediateItemQueries)
	return now
end
M.create_immediate_queries = create_immediate_queries

local ItemQueryQueue = {}
ItemQueryQueue.__index = ItemQueryQueue

function M.new()
	local pending_queries = {}
	--: is(pending_queries, List(PendingQuery))
	-- waits: whether the first query has been started, but has no result yet. round: incremented by let_go, to recognize late results.
	-- changes: "busy" is written when it changes.
	local query_queue = setmetatable({ pending_queries = pending_queries, is_waiting_for_result = false, is_processing = false, cancellation_count = 0, nested_queries = nil, has_unfinished_work = false, changes = change_tracking.new() }, ItemQueryQueue)
	--: is(query_queue.nested_queries, Optional(List(PendingQuery)))
	return query_queue
end

function ItemQueryQueue:is_busy()
	self.changes:read("busy")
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

function ItemQueryQueue:cancel_all_queries()
	local pending_queries = {}
	--: is(pending_queries, List(PendingQuery))
	self.pending_queries, self.is_waiting_for_result, self.cancellation_count = pending_queries, false, self.cancellation_count + 1
	set_has_unfinished_work(self, false)
end

function ItemQueryQueue:create_queries(functions)
	--: is(functions, ItemQueryFunctions)
	--: returns(ItemQueries)
	local item_queries = {
		find_key_at_delta = function(from, by, f)
			add_query(self, function(answer)
				functions.find_key_at_delta(from, by, function(key) answer(function() f(key) end) end)
			end)
		end,
		list_keys_between = function(a, b, f)
			add_query(self, function(answer)
				functions.list_keys_between(a, b, function(keys) answer(function() f(keys) end) end)
			end)
		end,
		get_all_items = function(f)
			add_query(self, function(answer)
				functions.get_all_items(function(some) answer(function() f(some) end) end)
			end)
		end,
		find_next_by_name_prefix = function(text, from, later, f)
			add_query(self, function(answer)
				functions.find_next_by_name_prefix(text, from, later, function(key) answer(function() f(key) end) end)
			end)
		end,
		list_existing_keys = function(keys, f)
			add_query(self, function(answer)
				functions.list_existing_keys(keys, function(there) answer(function() f(there) end) end)
			end)
		end,
		run_after_pending_queries = function(f)
			if is_idle(self) then return f() end
			set_has_unfinished_work(self, true)
			add_query(self, function(answer) answer(f) end)
		end,
		run_blocking_change = function(f)
			local is_now = is_idle(self)
			add_query(self, function(answer)
				f(function() answer(function() end) end)
			end)
			if is_now then self:process_queries() end
			if not is_idle(self) then set_has_unfinished_work(self, true) end
		end,
	}
	--: is(item_queries, ItemQueries)
	return item_queries
end

function ItemQueryQueue:create_queries_for_source(source)
	--: is(source, controls.Source)
	--: returns(ItemQueries)
	local immediate_queries = create_immediate_queries(source)
	local functions = {
		find_key_at_delta = function(from, by, f)
			local key = immediate_queries.find_key_at_delta(from, by)
			f(key)
		end,
		list_keys_between = function(a, b, f) f(immediate_queries.list_keys_between(a, b)) end,
		get_all_items = function(f) f({ selected_keys = immediate_queries.list_all_keys(), many = nil, but = nil }) end,
		find_next_by_name_prefix = function(text, from, later, f)
			local key = immediate_queries.find_next_by_name_prefix(text, from, later)
			f(key)
		end,
		list_existing_keys = function(keys, f) f(immediate_queries.list_existing_keys(keys)) end,
	}
	--: is(functions, ItemQueryFunctions)
	return self:create_queries(functions)
end

M.Asking = ItemQueryQueue

return M
