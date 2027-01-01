-- The selected keys of a list and its active item, which key presses act on. The state is independent of elements, so several views can
-- share it. Get one from ui.persistent_state.
local change_tracking = require("object_store.change_tracking")

local M = {}

--: SavedListSelection = { selected_keys = List(String), active_key = Optional(String), range_start_key = Optional(String) }

local ListSelection = {}
ListSelection.__index = ListSelection

-- A key stays selected while its item doesn't exist, so an item that reappears is still selected.
-- range_start_key: where a range starts that the user selects with Shift. scroll_request_id: changes each time the active item has to be
-- scrolled into view.
-- changes: records a key when it's selected or deselected, or becomes active or inactive, and "active" when the active item or
-- scroll_request_id changes. Readers of all selected keys read "*".
function M.new(saved_state)
	--: is(saved_state, Optional(SavedListSelection))
	--: returns(ListSelection)
	local selected_keys, count = {}, 0
	--: is(selected_keys, Set(String))
	if saved_state then
		for _, key in ipairs(saved_state.selected_keys) do selected_keys[key], count = true, count + 1 end
	end
	return setmetatable({ selected_keys = selected_keys, selected_count = count, active_key = saved_state and saved_state.active_key,
		range_start_key = saved_state and saved_state.range_start_key, scroll_request_id = 0, changes = change_tracking.create_change_log() }, ListSelection)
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
	--: returns(SavedListSelection)
	return { selected_keys = list_sorted_keys(self.selected_keys), active_key = self.active_key, range_start_key = self.range_start_key }
end

function ListSelection:is_key_selected(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:record_read(key)
	return self.selected_keys[key] == true
end

function ListSelection:is_key_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:record_read(key)
	return self.active_key == key
end

-- Returns the active key and scroll_request_id.
function ListSelection:get_active_key()
	--: returns(Optional(String), Number)
	self.changes:record_read("active")
	return self.active_key, self.scroll_request_id
end

function ListSelection:set_key_selected(key, is_selected)
	--: is(key, String)
	--: is(is_selected, Boolean)
	--: returns()
	if (self.selected_keys[key] == true) == is_selected then return end
	self.selected_keys[key] = is_selected or nil
	self.selected_count = self.selected_count + (is_selected and 1 or -1)
	self.changes:record_change(key)
end

-- Makes the item with this key active and scrolls it into view. nil: no item is active.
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

-- Returns the selected keys, which the caller must not change.
function ListSelection:get_selected_key_set()
	--: returns(Set(String))
	self.changes:record_read("*")
	return self.selected_keys
end

-- Selects exactly these keys.
function ListSelection:set_selected_keys(keys)
	--: is(keys, List(String))
	--: returns()
	local previous_keys, new_keys, count = self.selected_keys, {}, 0
	--: is(new_keys, Set(String))
	for _, key in ipairs(keys) do
		if not new_keys[key] then new_keys[key], count = true, count + 1 end
	end
	self.selected_keys, self.selected_count = new_keys, count
	for key in pairs(previous_keys) do
		if not new_keys[key] then self.changes:record_change(key) end
	end
	for key in pairs(new_keys) do
		if not previous_keys[key] then self.changes:record_change(key) end
	end
end

-- Selects exactly these keys, and makes the first one active.
function ListSelection:set_selected_keys_and_activate_first(keys)
	--: is(keys, List(String))
	--: returns()
	self:set_selected_keys(keys)
	self.range_start_key = keys[1]
	self:set_active_key(keys[1])
end

-- Selects or deselects the item, makes it active, and makes it the start of a range.
function ListSelection:toggle_key(key)
	--: is(key, String)
	--: returns()
	self:set_key_selected(key, not self.selected_keys[key])
	self.range_start_key = key
	self:set_active_key(key)
end

M.ListSelection = ListSelection

return M
