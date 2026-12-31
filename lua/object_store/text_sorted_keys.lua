-- Keeps keys sorted by a text, and filters them by a text that this one contains. Updates itself from a change log, so a change to one of
-- 100,000 keys doesn't require looking at the others. For the data source of a view (ui.elements).
--
-- The field `changes` is a ChangeLog that records a change of "order" when a key is added, removed or moved.
local changes = require("object_store.change_tracking")
local texts = require("unicode.text_operations")

local M = {}

local floor = math.floor

-- Up to so many changed keys are moved one by one. More are sorted and merged in one pass.
local MAX_SINGLE_MOVES = 32

-- For how many filter texts the matching keys are cached.
local MAX_FILTERS = 8

-- The case-folded text that each key is sorted by. Keys with the same text are sorted by the key.
--: SortTextByKey = Map(String, String)
-- matching_keys: in order
-- removed_sort_texts: the last matching sort text of each key that doesn't match anymore
-- is_stale: matching_keys has to be computed again
-- last_use_number: higher for filters that were used more recently
--: TextFilter = { filter_text = String, matching_keys = List(String), removed_sort_texts = SortTextByKey, is_stale = Boolean, last_use_number = Number }

local TextSortedKeys = {}
TextSortedKeys.__index = TextSortedKeys

local function matches(filter_text, sort_text)
	--: is(filter_text, String)
	--: is(sort_text, String)
	--: returns(Boolean)
	return filter_text == "" or sort_text:find(filter_text, 1, true) ~= nil
end

local function comes_before(sort_text, key, other_sort_text, other_key)
	--: is(sort_text, String)
	--: is(key, String)
	--: is(other_sort_text, String)
	--: is(other_key, String)
	--: returns(Boolean)
	if sort_text == other_sort_text then return key < other_key end
	return sort_text < other_sort_text
end

-- Returns the index of a key with this sort text in a sorted list, or the index where it would have to be inserted.
local function find_insertion_index(sort_texts, list, key, sort_text)
	--: is(sort_texts, SortTextByKey)
	--: is(list, List(String))
	--: is(key, String)
	--: is(sort_text, String)
	--: returns(Number)
	local low, high = 1, #list + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local middle_key = list[middle]
		if middle_key and comes_before(sort_texts[middle_key] or "", middle_key, sort_text, key) then low = middle + 1 else high = middle end
	end
	return low
end

local function remove_from_list(sort_texts, list, key, sort_text)
	--: is(sort_texts, SortTextByKey)
	--: is(list, List(String))
	--: is(key, String)
	--: is(sort_text, String)
	--: returns()
	local index = find_insertion_index(sort_texts, list, key, sort_text)
	if list[index] == key then table.remove(list, index) end
end

local function insert_into_list(sort_texts, list, key, sort_text)
	--: is(sort_texts, SortTextByKey)
	--: is(list, List(String))
	--: is(key, String)
	--: is(sort_text, String)
	--: returns()
	table.insert(list, find_insertion_index(sort_texts, list, key, sort_text), key)
end

-- Updates the sort text of a key, without moving the key. Returns the previous and the new one. nil: the key wasn't there, or isn't
-- anymore.
local function update_sort_text(self, key)
	--: is(self, TextSortedKeys)
	--: is(key, String)
	--: returns(Optional(String), Optional(String))
	local previous_sort_text, new_text = self.sort_texts[key], self.get_text(key)
	local new_sort_text = new_text and texts.fold(new_text)
	self.sort_texts[key] = new_sort_text
	if new_sort_text then self.removed_sort_texts[key] = nil elseif previous_sort_text then self.removed_sort_texts[key] = previous_sort_text end
	for _, filter in pairs(self.filters) do
		if new_sort_text and matches(filter.filter_text, new_sort_text) then filter.removed_sort_texts[key] = nil
		elseif previous_sort_text and matches(filter.filter_text, previous_sort_text) then filter.removed_sort_texts[key] = previous_sort_text end
	end
	return previous_sort_text, new_sort_text
end

-- Without a filter text, matching_keys is the list of all keys itself, which is updated anyway.
local function has_own_current_list(self, filter)
	--: is(self, TextSortedKeys)
	--: is(filter, TextFilter)
	--: returns(Boolean)
	return not filter.is_stale and filter.matching_keys ~= self.all_keys
end

local function move_key(self, key)
	--: is(self, TextSortedKeys)
	--: is(key, String)
	--: returns()
	-- The key has to be found by its previous sort text, so it is removed from the lists before that is replaced.
	local previous_sort_text, new_text = self.sort_texts[key], self.get_text(key)
	if previous_sort_text and new_text and texts.fold(new_text) == previous_sort_text then return end
	if previous_sort_text then
		remove_from_list(self.sort_texts, self.all_keys, key, previous_sort_text)
		for _, filter in pairs(self.filters) do
			if has_own_current_list(self, filter) then remove_from_list(self.sort_texts, filter.matching_keys, key, previous_sort_text) end
		end
	end
	local _, new_sort_text = update_sort_text(self, key)
	if new_sort_text then
		insert_into_list(self.sort_texts, self.all_keys, key, new_sort_text)
		for _, filter in pairs(self.filters) do
			if has_own_current_list(self, filter) and matches(filter.filter_text, new_sort_text) then insert_into_list(self.sort_texts, filter.matching_keys, key, new_sort_text) end
		end
	end
end

local function filter_keys(self, filter_text, candidate_keys)
	--: is(self, TextSortedKeys)
	--: is(filter_text, String)
	--: is(candidate_keys, List(String))
	--: returns(List(String))
	local matching_keys, sort_texts = {}, self.sort_texts
	--: is(matching_keys, List(String))
	for _, key in ipairs(candidate_keys) do
		if matches(filter_text, sort_texts[key] or "") then matching_keys[#matching_keys + 1] = key end
	end
	return matching_keys
end

-- Moves, adds or removes many keys in one pass.
local function move_keys(self, keys)
	--: is(self, TextSortedKeys)
	--: is(keys, List(String))
	--: returns()
	local is_moved, keys_to_insert, sort_texts = {}, {}, self.sort_texts
	--: is(is_moved, Map(String, Boolean))
	--: is(keys_to_insert, List(String))
	for _, key in ipairs(keys) do
		if not is_moved[key] then
			is_moved[key] = true
			local _, new_sort_text = update_sort_text(self, key)
			if new_sort_text then keys_to_insert[#keys_to_insert + 1] = key end
		end
	end
	table.sort(keys_to_insert, function(a, b)
		--: is(a, String)
		--: is(b, String)
		return comes_before(sort_texts[a] or "", a, sort_texts[b] or "", b)
	end)
	local sorted_keys, next_insertion = {}, 1
	--: is(sorted_keys, List(String))
	for _, key in ipairs(self.all_keys) do
		if not is_moved[key] then
			local sort_text, key_to_insert = sort_texts[key] or "", keys_to_insert[next_insertion]
			while key_to_insert and comes_before(sort_texts[key_to_insert] or "", key_to_insert, sort_text, key) do
				sorted_keys[#sorted_keys + 1] = key_to_insert
				next_insertion = next_insertion + 1
				key_to_insert = keys_to_insert[next_insertion]
			end
			sorted_keys[#sorted_keys + 1] = key
		end
	end
	for i = next_insertion, #keys_to_insert do sorted_keys[#sorted_keys + 1] = keys_to_insert[i] end
	self.all_keys = sorted_keys
	for _, filter in pairs(self.filters) do filter.is_stale = true end
end

-- Any later change in the source records a change of "order". What it means is only worked out when the order is read again.
local function watch_source(self)
	--: is(self, TextSortedKeys)
	--: returns()
	self.version = self.source_changes.version
	changes.track_reads(self.reader, function()
		self.source_changes:record_read("*")
		return true
	end)
end

-- source_changes: records a change of a key when get_text returns something else for it, or when it is added or removed.
-- list_keys(): Returns all keys.
-- get_text(key): Returns the text that the key is sorted and filtered by, or nil if the key doesn't exist anymore.
function M.create_sorted_keys(source_changes, list_keys, get_text)
	--: is(source_changes, changes.ChangeLog)
	--: is(list_keys, Function({}, { List(String) }))
	--: is(get_text, Function({ String }, { Optional(String) }))
	--: returns(TextSortedKeys)
	local sort_texts, removed_sort_texts, all_keys, filters, order_changes = {}, {}, {}, {}, changes.create_change_log()
	--: is(sort_texts, SortTextByKey)
	--: is(removed_sort_texts, SortTextByKey)
	--: is(all_keys, List(String))
	--: is(filters, Map(String, TextFilter))
	local self = setmetatable({ source_changes = source_changes, list_keys = list_keys, get_text = get_text, sort_texts = sort_texts,
		removed_sort_texts = removed_sort_texts, all_keys = all_keys, filters = filters,
		use_count = 0, version = 0, changes = order_changes, reader = changes.create_change_reader(function() order_changes:record_change("order") end) }, TextSortedKeys)
	move_keys(self, list_keys())
	watch_source(self)
	return self
end

local function catch_up(self)
	--: is(self, TextSortedKeys)
	--: returns()
	if not self.reader.is_invalidated then return end
	local keys = self.source_changes:list_changed_keys_since(self.version)
	watch_source(self)
	if keys and #keys <= MAX_SINGLE_MOVES then
		for _, key in ipairs(keys) do move_key(self, key) end
	elseif keys then
		move_keys(self, keys)
	else
		-- The log doesn't go back far enough, so any key may have changed, including those that don't exist anymore.
		local keys_to_move = self.list_keys()
		for _, key in ipairs(self.all_keys) do keys_to_move[#keys_to_move + 1] = key end
		move_keys(self, keys_to_move)
	end
end

-- Returns the current result for a filter text. Later changes don't update a result that isn't cached anymore.
local function get_filter(self, text)
	--: is(self, TextSortedKeys)
	--: is(text, String)
	--: returns(TextFilter)
	self.changes:record_read("order")
	catch_up(self)
	local filter_text = texts.fold(text)
	self.use_count = self.use_count + 1
	local existing_filter = self.filters[filter_text]
	if existing_filter and not existing_filter.is_stale then
		existing_filter.last_use_number = self.use_count
		return existing_filter
	end
	-- Keys that contain the text also contain each part of it. So while a user types, only the previous result has to be searched.
	local candidate_keys, count, oldest_filter_text, oldest_use_number = self.all_keys, 0, nil, self.use_count
	--: is(oldest_filter_text, Optional(String))
	for filter_text_key, filter in pairs(self.filters) do
		count = count + 1
		if filter.last_use_number < oldest_use_number then oldest_filter_text, oldest_use_number = filter_text_key, filter.last_use_number end
		if not filter.is_stale and #filter.matching_keys < #candidate_keys and filter_text:find(filter.filter_text, 1, true) then candidate_keys = filter.matching_keys end
	end
	local matching_keys = filter_text == "" and self.all_keys or filter_keys(self, filter_text, candidate_keys)
	if existing_filter then
		existing_filter.matching_keys, existing_filter.is_stale, existing_filter.last_use_number = matching_keys, false, self.use_count
		return existing_filter
	end
	if count >= MAX_FILTERS and oldest_filter_text then self.filters[oldest_filter_text] = nil end
	local removed_sort_texts = {}
	--: is(removed_sort_texts, SortTextByKey)
	local new_filter = { filter_text = filter_text, matching_keys = matching_keys, removed_sort_texts = removed_sort_texts, is_stale = false, last_use_number = self.use_count }
	--: is(new_filter, TextFilter)
	self.filters[filter_text] = new_filter
	return new_filter
end

-- These methods consider the keys whose text contains `text`, or all if it is "". Upper and lower case ASCII letters are equal.
function TextSortedKeys:count(text)
	--: is(text, String)
	--: returns(Number)
	return #get_filter(self, text).matching_keys
end

function TextSortedKeys:key_at(text, index)
	--: is(text, String)
	--: is(index, Number)
	--: returns(Optional(String))
	return get_filter(self, text).matching_keys[index]
end

-- Returns the index of a key, and whether it is there. If it isn't there anymore, returns the index of the key that took its place, which
-- can be count(text) + 1.
function TextSortedKeys:index_of(text, key)
	--: is(text, String)
	--: is(key, String)
	--: returns(Number, Boolean)
	local text_filter = get_filter(self, text)
	local sort_text = text_filter.removed_sort_texts[key] or self.removed_sort_texts[key] or self.sort_texts[key]
	if not sort_text then return 1, false end
	local index = find_insertion_index(self.sort_texts, text_filter.matching_keys, key, sort_text)
	return index, text_filter.matching_keys[index] == key
end

M.TextSortedKeys = TextSortedKeys

return M
