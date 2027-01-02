-- A menu with submenus, like `menu` and `menubutton` in ARIA, with the keyboard behavior from the ARIA Authoring Practices. It defines
-- neither the appearance nor the position. Create it once for each UI, outside of parts.
--
-- The active item is the one with the focus. Moving the pointer over an item makes it active. After a delay, its submenu opens, or that of
-- another item closes. A submenu that was opened by the pointer has no active item until the pointer is over one.
local item_queries = require("ui.item_queries")
local change_tracking = require("object_store.change_tracking")
local controls = require("ui.control")
local timers = require("ui.timer")
local type_ahead = require("ui.type_ahead")

local M = {}

-- How long the pointer has to be over an item before a submenu opens or closes. Other toolkits: GTK 0, web libraries 100 to 200, Qt 256,
-- Chromium and WinUI 400.
local SUBMENU_DELAY_MS = 250

-- run(): called when the user chooses the item. list_submenu_items: the item opens a submenu. checked_state: "true" or "false" for items
-- that can be checked. has_separator_above: the separator isn't part of any item.
--: MenuItem = {
--:   state_names = Optional(List(String)), key = String, name = String, run = Optional(Function({}, {})),
--:   list_submenu_items = Optional(Function({}, { List(MenuItem) })), checked_state = Optional(controls.CheckedState), is_disabled = Optional(Boolean),
--:   has_separator_above = Optional(Boolean),
--: }
--: is_data_type(MenuItem)
-- item_query_queue, timer_queue: those of the UI.
--: MenuOptions = { name = String, list_items = Function({}, { List(MenuItem) }), item_query_queue = item_queries.ItemQueryQueue, timer_queue = timers.TimerQueue, is_right_to_left = Boolean }
--: is_data_type(MenuOptions)

local Menu = {}
Menu.__index = Menu

local function create_menu(options)
	--: is(options, MenuOptions)
	--: returns(Menu)
	local subs = {}
	--: is(subs, Map(String, Menu))
	return setmetatable({ menu_options = options, items = options.list_items, changes = change_tracking.create_change_log(), is_menu_open = false, open_x = nil, open_y = nil, active_key = nil, is_focus_requested = false,
		parent_menu = nil, submenus = subs, type_ahead = type_ahead.new(), timer = nil, pending_item_key = nil, previous_pointer = nil, key_with_closed_submenu = nil, parent_item_key = nil }, Menu)
end
M.new = create_menu

-- Returns whether the menu is open, and the position relative to the button if it was opened at a point. The part that creates the open
-- menu must call this.
function Menu:get_open_state()
	--: returns(Boolean, Optional(Number), Optional(Number))
	self.changes:record_read("open")
	return self.is_menu_open, self.open_x, self.open_y
end

local function cancel_timer(self)
	--: is(self, Menu)
	--: returns()
	if self.timer then self.menu_options.timer_queue:cancel_timer(self.timer) end
	self.timer = nil
end

-- Only the submenu of the active item can be open.
local function set_active_item(self, key)
	--: is(self, Menu)
	--: is(key, Optional(String))
	--: returns()
	cancel_timer(self)
	for item_key, submenu in pairs(self.submenus) do
		if item_key ~= key then submenu:close() end
	end
	local previous_active_key = self.active_key
	self.active_key, self.is_focus_requested = key, true
	if previous_active_key then self.changes:record_change(previous_active_key) end
	if key then self.changes:record_change(key) end
end

function Menu:close()
	--: returns()
	if not self.is_menu_open then return end
	cancel_timer(self)
	for _, submenu in pairs(self.submenus) do submenu:close() end
	self.is_menu_open, self.active_key, self.pending_item_key, self.previous_pointer = false, nil, nil, nil
	self.changes:record_change("open")
end

-- should_activate_last: make the last item active instead of the first.
function Menu:open_menu(should_activate_last)
	--: is(should_activate_last, Optional(Boolean))
	--: returns()
	local items = self.items()
	local active_item = items[should_activate_last and #items or 1]
	self.open_x, self.open_y, self.is_menu_open = nil, nil, true
	set_active_item(self, active_item and active_item.key)
	self.changes:record_change("open")
end

function Menu:open_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self:open_menu()
	self.open_x, self.open_y = x, y
end

-- Returns the submenu of an item, which must be displayed inside of the item in the same way.
function Menu:get_submenu(item)
	--: is(item, MenuItem)
	--: returns(Menu)
	local submenu, options = self.submenus[item.key], self.menu_options
	if not submenu then
		submenu = create_menu({ name = item.name, list_items = function() return item.list_submenu_items and item.list_submenu_items() or {} end, item_query_queue = options.item_query_queue, timer_queue = options.timer_queue, is_right_to_left = options.is_right_to_left })
		submenu.parent_menu, submenu.parent_item_key = self, item.key
		self.submenus[item.key] = submenu
	end
	return submenu
end

local function close_all(self)
	--: is(self, Menu)
	--: returns()
	local top = self
	while top.parent_menu do top = top.parent_menu or top end
	top:close()
end

-- The pointer determines the active item.
local function open_without_active_item(self)
	--: is(self, Menu)
	--: returns()
	if self.is_menu_open then return end
	self.open_x, self.open_y, self.is_menu_open, self.active_key, self.is_focus_requested = nil, nil, true, nil, false
	self.changes:record_change("open")
end

local function press_submenu_item(self, item, device)
	--: is(self, Menu)
	--: is(item, MenuItem)
	--: is(device, String)
	--: returns()
	local sub, by_pointer = self:get_submenu(item), device == "mouse" or device == "pen"
	cancel_timer(self)
	-- A click with a mouse never closes the submenu, because moving the pointer there has often opened it just before the click. Touch
	-- users have no other way to close it.
	if sub.is_menu_open and not by_pointer and device ~= "keyboard" then
		sub:close()
		set_active_item(self, item.key)
	elseif by_pointer or device == "touch" then open_without_active_item(sub)
	else sub:open_menu() end
end

-- should_stay_open: keep the menu open, for items that can be checked.
local function run_item(self, item, should_stay_open, device)
	--: is(self, Menu)
	--: is(item, MenuItem)
	--: is(should_stay_open, Boolean)
	--: is(device, String)
	--: returns()
	if item.is_disabled then return end
	if item.list_submenu_items then return press_submenu_item(self, item, device) end
	if not should_stay_open then close_all(self) end
	if item.run then item.run() end
end

-- Returns whether the pointer moves toward a box beside it, within the triangle between its first position and the closest edge of the box.
local function is_moving_toward(start_position, current_position, box)
	--: is(start_position, controls.PointerPosition)
	--: is(current_position, controls.PointerPosition)
	--: is(box, controls.Box)
	--: returns(Boolean)
	local near_edge = nil
	--: is(near_edge, Optional(Number))
	if box.x >= start_position.x then near_edge = box.x elseif box.x + box.width <= start_position.x then near_edge = box.x + box.width end
	if not near_edge or near_edge == start_position.x then return false end
	local fraction = (current_position.x - start_position.x) / (near_edge - start_position.x)
	if fraction <= 0 or fraction > 1 then return false end
	return current_position.y >= start_position.y + (box.y - start_position.y) * fraction and current_position.y <= start_position.y + (box.y + box.height - start_position.y) * fraction
end

-- Makes the item active and opens its submenu after the delay.
local function schedule_submenu(self, item)
	--: is(self, Menu)
	--: is(item, MenuItem)
	--: returns()
	cancel_timer(self)
	self.pending_item_key = item.key
	self.timer = self.menu_options.timer_queue:schedule_after(SUBMENU_DELAY_MS, function()
		self.timer = nil
		if self.active_key ~= item.key then set_active_item(self, item.key) end
		if item.list_submenu_items and not item.is_disabled then open_without_active_item(self:get_submenu(item)) end
	end)
end

-- The pointer has arrived in a submenu, so the timers of its parents must not close it anymore.
local function cancel_parent_timers(self)
	--: is(self, Menu)
	--: returns()
	local parent_menu = self.parent_menu
	while parent_menu do
		cancel_timer(parent_menu)
		parent_menu.pending_item_key, parent_menu.previous_pointer = nil, nil
		parent_menu = parent_menu.parent_menu
	end
end

local function handle_pointer_over_item(self, item, pointer_position)
	--: is(self, Menu)
	--: is(item, MenuItem)
	--: is(pointer_position, controls.PointerPosition)
	--: returns()
	local key, previous_pointer, open_item_key, is_moving_to_submenu = item.key, self.previous_pointer, nil, false
	--: is(open_item_key, Optional(String))
	cancel_parent_timers(self)
	self.previous_pointer = pointer_position
	-- If the user has closed the submenu with a key while the pointer was over the item, keep it closed until the pointer has left the
	-- item.
	if self.key_with_closed_submenu == key and pointer_position.was_over_element then self.pending_item_key = key end
	self.key_with_closed_submenu = nil
	for item_key, submenu in pairs(self.submenus) do
		if submenu.is_menu_open then open_item_key = item_key end
	end
	if open_item_key == key then
		-- Makes the item with the open submenu active again, and no item in the submenu.
		cancel_timer(self)
		local submenu = self:get_submenu(item)
		if submenu.active_key then
			set_active_item(submenu, nil)
			set_active_item(self, key)
		end
		return
	elseif open_item_key then
		for _, box in ipairs(pointer_position.open_overlay_boxes) do is_moving_to_submenu = is_moving_to_submenu or previous_pointer ~= nil and is_moving_toward(previous_pointer, pointer_position, box) end
		if is_moving_to_submenu or self.pending_item_key ~= key then schedule_submenu(self, item) end
		return
	end
	if self.active_key ~= key then set_active_item(self, key) end
	if item.list_submenu_items and self.pending_item_key ~= key then schedule_submenu(self, item) end
end

local function find_item_index(items, key)
	--: is(items, List(MenuItem))
	--: is(key, Optional(String))
	--: returns(Number)
	for i, item in ipairs(items) do
		if item.key == key then return i end
	end
	return 0
end

local function handle_key(self, key_event)
	--: is(self, Menu)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local items = self.items()
	local index, count, key, typed = find_item_index(items, self.active_key), #items, key_event.key_name, type_ahead.typed_text_from_key_event(key_event)
	local item = items[index]
	local opening_key, closing_key = self.menu_options.is_right_to_left and "left" or "right", self.menu_options.is_right_to_left and "right" or "left"
	local has_open_submenu = item and item.list_submenu_items and self:get_submenu(item).is_menu_open
	cancel_timer(self)
	cancel_parent_timers(self)
	if key == "tab" then
		close_all(self)
		return false
	elseif item and has_open_submenu and (key == "escape" or key == closing_key) then
		self:get_submenu(item):close()
		self.key_with_closed_submenu = item.key
	elseif key == "escape" or key == closing_key and self.parent_menu then
		self:close()
		local parent_menu = self.parent_menu
		if parent_menu then parent_menu.key_with_closed_submenu = self.parent_item_key end
	elseif count == 0 then return true
	elseif key == "down" or key == "up" then
		local target_item = items[key == "down" and index % count + 1 or (index - 2) % count + 1]
		set_active_item(self, target_item and target_item.key)
	elseif key == "home" or key == "end" then
		local target_item = items[key == "home" and 1 or count]
		set_active_item(self, target_item and target_item.key)
	elseif item and (key == "enter" or key_event.text == " " and not self.type_ahead:is_typing(key_event.time_ms)) then
		if not key_event.is_repeat then run_item(self, item, key_event.text == " " and item.checked_state ~= nil, "keyboard") end
	elseif item and key == opening_key and item.list_submenu_items then run_item(self, item, false, "keyboard")
	elseif typed then
		local source = { count_items = function() return count end,
			find_key_at = function(i)
				local menu_item = items[i]
				return menu_item and menu_item.key
			end,
			find_index_of = function(item_key) return find_item_index(items, item_key), true end,
			get_name = function(item_key)
				local menu_item = items[find_item_index(items, item_key)]
				return menu_item and menu_item.name or ""
			end }
		--: is(source, controls.ItemSource)
		local text, should_try_active_last = self.type_ahead:add_typed_text(typed, key_event.time_ms)
		self.menu_options.item_query_queue:create_queries_for_source(source).find_next_by_name_prefix(text, self.active_key, should_try_active_last, function(found_key)
			if found_key and self.is_menu_open then set_active_item(self, found_key) end
		end)
	end
	return true
end

-- Returns the control for the button that opens the menu, which must contain the element of the menu.
function Menu:get_button_control()
	--: returns(controls.ControlProperties)
	local is_open = self:get_open_state()
	return {
		role = "button", name = self.menu_options.name, is_focusable = true, popup_role = "menu", is_expanded = is_open,
		press = function() self:open_menu() end,
		on_key = function(key_event)
			if key_event.key_name ~= "enter" and key_event.text ~= " " and key_event.key_name ~= "down" and key_event.key_name ~= "up" then return false end
			if not key_event.is_repeat then self:open_menu(key_event.key_name == "up") end
			return true
		end,
	}
end

function Menu:get_menu_control()
	--: returns(controls.ControlProperties)
	return { role = "menu", name = self.menu_options.name, on_key = function(key_event) return handle_key(self, key_event) end }
end

-- Returns the control for the element of an item, whose key must be that of the item.
function Menu:get_item_control(item)
	--: is(item, MenuItem)
	--: returns(controls.ControlProperties)
	local key = item.key
	self.changes:record_read(key)
	local submenu, is_submenu_open = item.list_submenu_items and self:get_submenu(item), nil
	--: is(is_submenu_open, Optional(Boolean))
	if submenu then is_submenu_open = submenu:get_open_state() end
	return {
		role = item.checked_state and "menuitemcheckbox" or "menuitem", name = item.name, is_disabled = item.is_disabled, checked_state = item.checked_state, is_focusable = true,
		popup_role = submenu and "menu" or nil, is_expanded = is_submenu_open,
		is_focus_requested = self.is_focus_requested and self.active_key == key,
		on_focus_change = function(focus_change)
			if not focus_change.is_focused then return end
			self.is_focus_requested = false
			if self.active_key ~= key then set_active_item(self, key) end
		end,
		on_pointer_enter = function(pointer_position) handle_pointer_over_item(self, item, pointer_position) end,
		on_pointer_leave = function()
			cancel_timer(self)
			self.pending_item_key = nil
		end,
		press = function(press_event) run_item(self, item, false, press_event.device) end,
	}
end

M.Menu = Menu

return M
