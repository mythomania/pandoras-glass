-- A drop-down list: ARIA's select-only combobox, with the keyboard behavior of its Authoring
-- Practices. Different from those, the open list has the focus, as in GTK's drop-downs, and pressing elsewhere keeps the
-- previous value, as in all desktops and browsers. It doesn't define the appearance.
--
--   select.new(options) -> select; create one for each UI, outside of its parts
--   select:is(): for the button, around the list's element. select:opened(): call it in the part that describes the list
--   select:hide(): closes the list without changing the value
--   select:list(): for the view of select.source; select:option(key): for the element of an item
--   select:is_active(key): whether this is the active item
local asking = require("ui.item_queries")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- asked: ui.item_queries for source. value() -> the key of the selected item; set(key): called when another one is selected. disabled(): whether the control is disabled.
--: Options = {
--:   disabled = Optional(Function({}, { Boolean })), name = String, source = controls.ItemSource, asked = asking.ItemQueries,
--:   value = Function({}, { Optional(String) }), set = Function({ String }, {}),
--: }

local Select = {}
Select.__index = Select

function M.new(o)
	--: is(o, Options)
	--: returns(Select)
	return setmetatable({ o = o, source = o.source, changes = changes.new(), open = false, active = nil, asked = 0, asks = false,
		ahead = type_ahead.new() }, Select)
end

function Select:opened()
	self.changes:read("open")
	return self.open
end

function Select:is_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:read("active")
	return self.active == key
end

local function go(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	--: returns()
	if not key then return end
	self.active, self.asked = key, self.asked + 1
	self.changes:record_change("active")
end

local function show(self)
	--: is(self, Select)
	--: returns()
	self.open, self.asks = true, true
	go(self, self.o.value() or self.source.find_key_at(1))
	self.changes:record_change("open")
end

function Select:hide()
	if not self.open then return end
	self.open = false
	self.changes:record_change("open")
end

local function take(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	--: returns()
	self:hide()
	if key and key ~= self.o.value() then self.o.set(key) end
end

-- Handles Home, End and letters, for the closed and the open list.
local function jump(self, e)
	--: is(self, Select)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local asked, key, typed = self.o.asked, e.key_name, type_ahead.typed_text_from_key_event(e)
	if typed == " " and not self.ahead:is_typing(e.time_ms) then typed = nil end
	if key ~= "home" and key ~= "end" and not typed then return false end
	if not self.open then show(self) end
	local function to(found)
		--: is(found, Optional(String))
		--: returns()
		go(self, found)
	end
	if key == "home" then asked.find_key_at_delta(nil, 1, to)
	elseif key == "end" then asked.find_key_at_delta(nil, huge, to)
	elseif typed then
		local text, later = self.ahead:add_typed_text(typed, e.time_ms)
		asked.find_next_by_name_prefix(text, self.active, later, to)
	end
	return true
end

function Select:is()
	--: returns(controls.ControlProperties)
	local open, value, disabled = self:opened(), self.o.value(), self.o.disabled
	return {
		is_disabled = disabled and disabled() or nil, role = "combobox", name = self.o.name, value_text = value and self.source.get_name(value) or "", is_focusable = true, popup_role = "listbox",
		is_expanded = open,
		press = function() show(self) end,
		on_key = function(e)
			if jump(self, e) then return true end
			if e.key_name ~= "enter" and e.text ~= " " and e.key_name ~= "down" and e.key_name ~= "up" then return false end
			if e.is_repeat then return true end
			show(self)
			if e.key_name == "up" then self.o.asked.find_key_at_delta(nil, 1, function(found) go(self, found) end) end
			return true
		end,
	}
end

function Select:list()
	--: returns(controls.ControlProperties)
	self.changes:read("active")
	local o = self.o
	return {
		role = "listbox", name = o.name, is_focusable = true, active_item_key = self.active, scroll_request_id = self.asked, is_focus_requested = self.asks,
		-- While the list is open, these keys go to it, even if they have another function in the window.
		should_capture_key = function(e) return e.key_name == "escape" or e.key_name == "enter" end,
		item_selection = { is_multiple = false, list_selected_keys = function()
			local value = o.value()
			return value and { value } or {}
		end, set_selected_keys = function(keys) take(self, keys[1]) end },
		on_focus_change = function(got)
			if got then self.asks = false end
		end,
		on_key = function(e)
			local active, by = self.active, e.item_delta
			if jump(self, e) then return true
			elseif e.key_name == "tab" then
				take(self, active)
				return false
			elseif e.key_name == "escape" then self:hide()
			elseif e.key_name == "enter" or e.text == " " or e.key_name == "up" and e.is_alt_pressed then
				if not e.is_repeat then take(self, active) end
			elseif by then
				o.asked.find_key_at_delta(active, by, function(found) go(self, found) end)
			else return false end
			return true
		end,
	}
end

function Select:option(key)
	--: is(key, String)
	--: returns(controls.ControlProperties)
	return {
		role = "option", name = self.source.get_name(key), is_selected = self.o.value() == key,
		press = function() take(self, key) end,
		on_pointer_enter = function()
			if self.active == key then return end
			-- Sets it directly, because the item is already visible and doesn't have to be scrolled into view.
			self.active = key
			self.changes:record_change("active")
		end,
	}
end

M.Select = Select

return M
