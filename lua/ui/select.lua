-- A drop-down list: ARIA's select-only combobox, with the keyboard behavior of its Authoring
-- Practices. Different from those, the open list has the focus, as in GTK's drop-downs, and pressing elsewhere keeps the
-- previous value, as in all desktops and browsers. It doesn't define the appearance.
--
--   select.new(options) -> select; create one for each UI, outside of its parts
--   select:is(): for the button, around the list's element. select:opened(): call it in the part that describes the list
--   select:hide(): closes the list without changing the value
--   select:list(): for the view of select.source; select:option(key): for the element of an item
--   select:is_active(key): whether this is the active item
local item_queries = require("ui.item_queries")
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- asked: ui.item_queries for source. value() -> the key of the selected item; set(key): called when another one is selected. disabled(): whether the control is disabled.
--: SelectOptions = {
--:   is_disabled = Optional(Function({}, { Boolean })), name = String, item_source = controls.ItemSource, source_queries = item_queries.ItemQueries,
--:   get_selected_key = Function({}, { Optional(String) }), on_key_selected = Function({ String }, {}),
--: }

local Select = {}
Select.__index = Select

function M.new(o)
	--: is(o, SelectOptions)
	--: returns(Select)
	return setmetatable({ o = o, source = o.item_source, changes = change_tracking.new(), is_list_open = false, active_key = nil, scroll_request_id = 0, is_focus_requested = false,
		type_ahead = type_ahead.new() }, Select)
end

function Select:is_open()
	--: returns(Boolean)
	self.changes:read("open")
	return self.is_list_open
end

function Select:is_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:read("active")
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
	set_active_key(self, self.o.get_selected_key() or self.source.find_key_at(1))
	self.changes:record_change("open")
end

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
	if key and key ~= self.o.get_selected_key() then self.o.on_key_selected(key) end
end

-- Handles Home, End and letters, for the closed and the open list.
local function handle_jump_key(self, e)
	--: is(self, Select)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local asked, key, typed = self.o.source_queries, e.key_name, type_ahead.typed_text_from_key_event(e)
	if typed == " " and not self.type_ahead:is_typing(e.time_ms) then typed = nil end
	if key ~= "home" and key ~= "end" and not typed then return false end
	if not self.is_list_open then open_list(self) end
	local function to(found)
		--: is(found, Optional(String))
		--: returns()
		set_active_key(self, found)
	end
	if key == "home" then asked.find_key_at_delta(nil, 1, to)
	elseif key == "end" then asked.find_key_at_delta(nil, huge, to)
	elseif typed then
		local text, later = self.type_ahead:add_typed_text(typed, e.time_ms)
		asked.find_next_by_name_prefix(text, self.active_key, later, to)
	end
	return true
end

function Select:get_button_control()
	--: returns(controls.ControlProperties)
	local open, value, disabled = self:is_open(), self.o.get_selected_key(), self.o.is_disabled
	return {
		is_disabled = disabled and disabled() or nil, role = "combobox", name = self.o.name, value_text = value and self.source.get_name(value) or "", is_focusable = true, popup_role = "listbox",
		is_expanded = open,
		press = function() open_list(self) end,
		on_key = function(e)
			if handle_jump_key(self, e) then return true end
			if e.key_name ~= "enter" and e.text ~= " " and e.key_name ~= "down" and e.key_name ~= "up" then return false end
			if e.is_repeat then return true end
			open_list(self)
			if e.key_name == "up" then self.o.source_queries.find_key_at_delta(nil, 1, function(found) set_active_key(self, found) end) end
			return true
		end,
	}
end

function Select:get_list_control()
	--: returns(controls.ControlProperties)
	self.changes:read("active")
	local o = self.o
	return {
		role = "listbox", name = o.name, is_focusable = true, active_item_key = self.active_key, scroll_request_id = self.scroll_request_id, is_focus_requested = self.is_focus_requested,
		-- While the list is open, these keys go to it, even if they have another function in the window.
		should_capture_key = function(e) return e.key_name == "escape" or e.key_name == "enter" end,
		item_selection = { is_multiple = false, list_selected_keys = function()
			local value = o.get_selected_key()
			return value and { value } or {}
		end, set_selected_keys = function(keys) select_key(self, keys[1]) end },
		on_focus_change = function(got)
			if got then self.is_focus_requested = false end
		end,
		on_key = function(e)
			local active, by = self.active_key, e.item_delta
			if handle_jump_key(self, e) then return true
			elseif e.key_name == "tab" then
				select_key(self, active)
				return false
			elseif e.key_name == "escape" then self:close()
			elseif e.key_name == "enter" or e.text == " " or e.key_name == "up" and e.is_alt_pressed then
				if not e.is_repeat then select_key(self, active) end
			elseif by then
				o.source_queries.find_key_at_delta(active, by, function(found) set_active_key(self, found) end)
			else return false end
			return true
		end,
	}
end

function Select:get_option_control(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	return {
		role = "option", name = self.source.get_name(key), is_selected = self.o.get_selected_key() == key,
		press = function() select_key(self, key) end,
		on_pointer_enter = function()
			if self.active_key == key then return end
			-- Sets it directly, because the item is already visible and doesn't have to be scrolled into view.
			self.active_key = key
			self.changes:record_change("active")
		end,
	}
end

M.Select = Select

return M
