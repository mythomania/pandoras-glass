-- The selection of a list, by key, and its active item, which keys act on. It's independent of elements,
-- so several UIs can share one. Get one from ui.persistent_state.
--
--   choice.changes: a key is written when it's selected, deselected, or becomes active or inactive; "active" when the active item may have
--     changed, or has to be scrolled into view again
--   choice.count; choice.active, choice.from: nil if there is none. from: the start of a range.
--   Keys stay selected while their item doesn't exist, so an item that reappears is still selected.
--   Selections that are too large to list are stored as a set, with a name given by the owner of the items, and the keys that are excluded from it: choice.many,
--     choice.but. choice.is_in(name, key) says whether a key is in the set; code that uses such sets has to assign it
local change_tracking = require("object_store.change_tracking")

local M = {}

-- name: chosen by the owner of the items. count: the number of items in it
--: Many = { name = String, count = Number }
-- many: a selected set. In that case, keys has the items selected in addition to it, and but the ones excluded from it
--: SelectedItems = { selected_keys = List(String), many = Optional(Many), but = Optional(List(String)) }
--: SavedListSelection = { selected_keys = List(String), many = Optional(Many), but = Optional(List(String)), active_key = Optional(String), range_start_key = Optional(String) }
local ListSelection = {}
ListSelection.__index = ListSelection

local function everything(_, _)
	--: is(_, String); is(_, String)
	--: returns(Boolean)
	return true
end

function M.new(saved_state)
	--: is(saved_state, Optional(SavedListSelection))
	--: returns(ListSelection)
	local selected_keys, but, many = {}, {}, saved_state and saved_state.many
	--: is(selected_keys, Set(String))
	--: is(but, Set(String))
	local count = many and many.count or 0
	if saved_state then
		for _, key in ipairs(saved_state.selected_keys) do selected_keys[key], count = true, count + 1 end
		for _, key in ipairs(many and saved_state.but or {}) do but[key], count = true, count - 1 end
	end
	return setmetatable({ selected_keys = selected_keys, many = many, but = but, selected_count = count, active_key = saved_state and saved_state.active_key, range_start_key = saved_state and saved_state.range_start_key,
		scroll_request_id = 0, changes = change_tracking.new(), is_in = everything }, ListSelection)
end

local function list_sorted_keys(key_set)
	--: is(key_set, Set(String))
	--: returns(List(String))
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(key_set) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

function ListSelection:create_saved_state()
	local many = self.many
	local saved_state = { selected_keys = list_sorted_keys(self.selected_keys), many = many, but = many and list_sorted_keys(self.but), active_key = self.active_key, range_start_key = self.range_start_key }
	--: is(saved_state, SavedListSelection)
	return saved_state
end

-- The selection, with keys sorted, without looking up what is in the set.
function ListSelection:get_selected_items()
	self.changes:read("*")
	local selected_items = { selected_keys = list_sorted_keys(self.selected_keys), many = self.many, but = self.many and list_sorted_keys(self.but) }
	--: is(selected_items, SelectedItems)
	return selected_items
end

local function is_of_many(self, key)
	--: is(self, ListSelection)
	--: is(key, String)
	--: returns(Boolean)
	local many = self.many
	return many ~= nil and not self.but[key] and self.is_in(many.name, key)
end

function ListSelection:is_key_selected(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:read(key)
	return self.selected_keys[key] == true or is_of_many(self, key)
end

function ListSelection:is_key_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:read(key)
	return self.active_key == key
end

-- The active key, and a number that changes each time it should be scrolled into view.
function ListSelection:get_active_key()
	self.changes:read("active")
	return self.active_key, self.scroll_request_id
end

function ListSelection:set_key_selected(key, is_selected)
	--: is(key, String)
	--: is(is_selected, Boolean)
	--: returns()
	if (self.selected_keys[key] == true or is_of_many(self, key)) == is_selected then return end
	if is_selected and self.but[key] then self.but[key] = nil
	else
		if self.many and not is_selected and not self.selected_keys[key] then self.but[key] = true end
		self.selected_keys[key] = is_selected or nil
	end
	self.selected_count = self.selected_count + (is_selected and 1 or -1)
	self.changes:record_change(key)
end

-- Makes key the active one and scrolls it into view.
function ListSelection:set_active_key(key)
	--: is(key, Optional(String))
	--: returns()
	local previous_key = self.active_key
	self.active_key, self.scroll_request_id = key, self.scroll_request_id + 1
	if previous_key ~= key then
		if previous_key then self.changes:record_change(previous_key) end
		if key then self.changes:record_change(key) end
	end
	self.changes:record_change("active")
end

-- Selects exactly the keys in wanted.
local function replace_selected_keys(self, new_keys)
	--: is(self, ListSelection)
	--: is(new_keys, Set(String))
	local previous_keys, but, was_many = self.selected_keys, {}, self.many ~= nil
	--: is(but, Set(String))
	self.many, self.but = nil, but
	-- Creates a new table, because one that had 100,000 keys doesn't shrink.
	local copied_keys, count = {}, 0
	--: is(copied_keys, Set(String))
	for key in pairs(new_keys) do copied_keys[key], count = true, count + 1 end
	self.selected_keys, self.selected_count = copied_keys, count
	-- The keys in the previous set are unknown.
	if was_many then return self.changes:wrote_much() end
	for key in pairs(previous_keys) do
		if not new_keys[key] then self.changes:record_change(key) end
	end
	for key in pairs(new_keys) do
		if not previous_keys[key] then self.changes:record_change(key) end
	end
end

-- The selected keys, without order and without those in a set.
function ListSelection:get_individually_selected_keys()
	self.changes:read("*")
	return self.selected_keys
end

-- Selects exactly these keys.
function ListSelection:set_selected_keys(keys)
	--: is(keys, List(String))
	--: returns()
	local key_set = {}
	--: is(key_set, Set(String))
	for _, key in ipairs(keys) do key_set[key] = true end
	replace_selected_keys(self, key_set)
end

-- The same for a selection that may include a set.
function ListSelection:set_selected_items(selected_items)
	--: is(selected_items, SelectedItems)
	--: returns()
	replace_selected_keys(self, {})
	self:set_selected_keys(selected_items.selected_keys)
	local many = selected_items.many
	if not many then return end
	for _, key in ipairs(selected_items.but or {}) do self.but[key] = true end
	self.many, self.selected_count = many, self.selected_count + many.count - #(selected_items.but or {})
	self.changes:wrote_much()
end

-- Selects exactly these keys, and makes the first one active.
function ListSelection:set_selected_keys_and_activate_first(keys)
	--: is(keys, List(String))
	--: returns()
	self:set_selected_keys(keys)
	self.range_start_key = keys[1]
	self:set_active_key(keys[1])
end

function ListSelection:toggle_key(key)
	--: is(key, String)
	--: returns()
	self:set_key_selected(key, not (self.selected_keys[key] or is_of_many(self, key)))
	self.range_start_key = key
	self:set_active_key(key)
end


M.Choice = ListSelection

return M
