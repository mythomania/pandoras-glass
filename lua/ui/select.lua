-- A dropdown list, like the select-only combobox in ARIA, with the keyboard behavior from the ARIA Authoring Practices. There are two
-- differences: the open list has the focus, as in GTK, and a press elsewhere keeps the previous value, as in all desktops and browsers. It
-- doesn't define the appearance. Create it once for each UI, outside of parts.
local item_queries = require("ui.item_queries")
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- source_queries: those of ui.item_queries for item_source. on_key_selected: called when the user has selected a different item.
--: SelectOptions = {
--:   is_disabled = Optional(Function({}, { Boolean })), name = String, item_source = controls.ItemSource, source_queries = item_queries.ItemQueries,
--:   get_selected_key = Function({}, { Optional(String) }), on_key_selected = Function({ String }, {}),
--: }
--: is_data_type(SelectOptions)

local Select = {}
Select.__index = Select

function M.new(options)
	--: is(options, SelectOptions)
	--: returns(Select)
	return setmetatable({ select_options = options, source = options.item_source, changes = change_tracking.create_change_log(), is_list_open = false, active_key = nil, scroll_request_id = 0, is_focus_requested = false,
		type_ahead = type_ahead.new() }, Select)
end

-- Must be called by the part that creates the list.
function Select:is_open()
	--: returns(Boolean)
	self.changes:record_read("open")
	return self.is_list_open
end

function Select:is_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:record_read("active")
	return self.active_key == key
end

local function set_active_key(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	--: returns()
	if not key then return end
	self.active_key, self.scroll_request_id = key, self.scroll_request_id + 1
	self.changes:record_change("active")
end

local function open_list(self)
	--: is(self, Select)
	--: returns()
	self.is_list_open, self.is_focus_requested = true, true
	set_active_key(self, self.select_options.get_selected_key() or self.source.find_key_at(1))
	self.changes:record_change("open")
end

-- Closes the list without changing the value.
function Select:close()
	--: returns()
	if not self.is_list_open then return end
	self.is_list_open = false
	self.changes:record_change("open")
end

local function select_key(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	--: returns()
	self:close()
	if key and key ~= self.select_options.get_selected_key() then self.select_options.on_key_selected(key) end
end

-- Handles Home, End and letters, for both the closed and the open list.
local function handle_jump_key(self, key_event)
	--: is(self, Select)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local source_queries, key_name, typed = self.select_options.source_queries, key_event.key_name, type_ahead.typed_text_from_key_event(key_event)
	if typed == " " and not self.type_ahead:is_typing(key_event.time_ms) then typed = nil end
	if key_name ~= "home" and key_name ~= "end" and not typed then return false end
	if not self.is_list_open then open_list(self) end
	local function activate_found_key(found_key)
		--: is(found_key, Optional(String))
		--: returns()
		set_active_key(self, found_key)
	end
	if key_name == "home" then source_queries.find_key_at_delta(nil, 1, activate_found_key)
	elseif key_name == "end" then source_queries.find_key_at_delta(nil, huge, activate_found_key)
	elseif typed then
		local text, should_try_active_last = self.type_ahead:add_typed_text(typed, key_event.time_ms)
		source_queries.find_next_by_name_prefix(text, self.active_key, should_try_active_last, activate_found_key)
	end
	return true
end

-- Returns the control for the button, which must contain the element of the list.
function Select:get_button_control()
	--: returns(controls.ControlProperties)
	local is_open, selected_key, is_disabled = self:is_open(), self.select_options.get_selected_key(), self.select_options.is_disabled
	return {
		is_disabled = is_disabled and is_disabled() or nil, role = "combobox", name = self.select_options.name, value_text = selected_key and self.source.get_name(selected_key) or "", is_focusable = true, popup_role = "listbox",
		is_expanded = is_open,
		press = function() open_list(self) end,
		on_key = function(key_event)
			if handle_jump_key(self, key_event) then return true end
			if key_event.key_name ~= "enter" and key_event.text ~= " " and key_event.key_name ~= "down" and key_event.key_name ~= "up" then return false end
			if key_event.is_repeat then return true end
			open_list(self)
			if key_event.key_name == "up" then self.select_options.source_queries.find_key_at_delta(nil, 1, function(found_key) set_active_key(self, found_key) end) end
			return true
		end,
	}
end

function Select:get_list_control()
	--: returns(controls.ControlProperties)
	self.changes:record_read("active")
	local select_options = self.select_options
	return {
		role = "listbox", name = select_options.name, is_focusable = true, active_item_key = self.active_key, scroll_request_id = self.scroll_request_id, is_focus_requested = self.is_focus_requested,
		-- While the list is open, it receives these keys even if the window uses them for something else.
		should_capture_key = function(key_event) return key_event.key_name == "escape" or key_event.key_name == "enter" end,
		item_selection = { is_multiple = false, list_selected_keys = function()
			local value = select_options.get_selected_key()
			return value and { value } or {}
		end, set_selected_keys = function(keys) select_key(self, keys[1]) end },
		on_focus_change = function(focus_change)
			if focus_change.is_focused then self.is_focus_requested = false end
		end,
		on_key = function(key_event)
			local active, item_delta = self.active_key, key_event.item_delta
			if handle_jump_key(self, key_event) then return true
			elseif key_event.key_name == "tab" then
				select_key(self, active)
				return false
			elseif key_event.key_name == "escape" then self:close()
			elseif key_event.key_name == "enter" or key_event.text == " " or key_event.key_name == "up" and key_event.is_alt_pressed then
				if not key_event.is_repeat then select_key(self, active) end
			elseif item_delta then
				select_options.source_queries.find_key_at_delta(active, item_delta, function(found_key) set_active_key(self, found_key) end)
			else return false end
			return true
		end,
	}
end

function Select:get_option_control(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	return {
		role = "option", name = self.source.get_name(key), is_selected = self.select_options.get_selected_key() == key,
		press = function() select_key(self, key) end,
		on_pointer_enter = function()
			if self.active_key == key then return end
			-- The item is already visible, so it doesn't have to be scrolled into view.
			self.active_key = key
			self.changes:record_change("active")
		end,
	}
end

M.Select = Select

return M
