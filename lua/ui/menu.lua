-- A menu with submenus: ARIA's menu and menu button, with the keyboard behavior of its Authoring Practices. It doesn't define its
-- appearance or position.
--
--   menu.new(options) -> menu; create one for each UI, outside of its parts
--   menu:button(): for the button that opens it, around the menu's element
--   menu:opened() -> whether it is open, and the position in the button if it was opened at a point; call it in the part that
--     describes the open menu
--   menu:show(), menu:show_at(x, y), menu:hide()
--   menu:is(): for the menu; menu:items(); menu:item(item): for the element of an item, which has its key
--   menu:sub(item) -> the submenu of an item, to be described inside of the item in the same way
--   The active item is the one that has the focus. Hovering over an item makes it active. After a delay, its submenu opens, or
--   that of another item closes. A submenu opened by the pointer has no active item until one is hovered over.
local asking = require("ui.item_queries")
local changes = require("object_store.change_tracking")
local controls = require("ui.control")
local timers = require("ui.timer")
local type_ahead = require("ui.type_ahead")

local M = {}

-- The delay before hovering opens or closes a submenu. GTK has none, web libraries use 100 to 200, Qt
-- 256, Chromium and WinUI 400.
local REST_MS = 250

-- run(): called when it's chosen. items: opens a submenu with these. checked: "true" or "false" for a toggle. line: shows a separator
-- above it, which isn't part of any item.
--: Item = {
--:   states = Optional(List(String)), key = String, name = String, run = Optional(Function({}, {})),
--:   items = Optional(Function({}, { List(Item) })), checked_state = Optional(String), disabled = Optional(Boolean),
--:   line = Optional(Boolean),
--: }
-- asking, timers: the ones of the UI.
--: Options = { name = String, items = Function({}, { List(Item) }), item_queries = asking.ItemQueryQueue, timers = timers.TimerQueue, rtl = Boolean }

local Menu = {}
Menu.__index = Menu

local function new(o)
	--: is(o, Options)
	--: returns(Menu)
	local subs = {}
	--: is(subs, Map(String, Menu))
	return setmetatable({ o = o, items = o.items, changes = changes.new(), open = false, x = nil, y = nil, active = nil, is_focus_requested = false,
		above = nil, subs = subs, ahead = type_ahead.new(), timer = nil, rested = nil, from = nil, closed = nil, of = nil }, Menu)
end
M.new = new

function Menu:opened()
	self.changes:read("open")
	return self.open, self.x, self.y
end

local function stop(self)
	--: is(self, Menu)
	--: returns()
	if self.timer then self.o.timers:cancel_timer(self.timer) end
	self.timer = nil
end

-- Only the submenu of the active item can be open.
local function go(self, key)
	--: is(self, Menu)
	--: is(key, Optional(String))
	--: returns()
	stop(self)
	for of, sub in pairs(self.subs) do
		if of ~= key then sub:hide() end
	end
	local before = self.active
	self.active, self.is_focus_requested = key, true
	if before then self.changes:record_change(before) end
	if key then self.changes:record_change(key) end
end

function Menu:hide()
	if not self.open then return end
	stop(self)
	for _, sub in pairs(self.subs) do sub:hide() end
	self.open, self.active, self.rested, self.from = false, nil, nil, nil
	self.changes:record_change("open")
end

-- last: whether the last item becomes active instead of the first.
function Menu:show_menu(last)
	--: is(last, Optional(Boolean))
	--: returns()
	local items = self.items()
	local first = items[last and #items or 1]
	self.x, self.y, self.open = nil, nil, true
	go(self, first and first.key)
	self.changes:record_change("open")
end

function Menu:show_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self:show_menu()
	self.x, self.y = x, y
end

function Menu:get_submenu(item)
	--: is(item, Item)
	--: returns(Menu)
	local sub, o = self.subs[item.key], self.o
	if not sub then
		sub = new({ name = item.name, items = function() return item.items and item.items() or {} end, item_queries = o.item_queries, timers = o.timers, rtl = o.rtl })
		sub.above, sub.of = self, item.key
		self.subs[item.key] = sub
	end
	return sub
end

local function hide_all(self)
	--: is(self, Menu)
	--: returns()
	local top = self
	while top.above do top = top.above or top end
	top:hide()
end

-- Opens it without an active item, because the pointer determines that.
local function show_quietly(self)
	--: is(self, Menu)
	--: returns()
	if self.open then return end
	self.x, self.y, self.open, self.active, self.is_focus_requested = nil, nil, true, nil, false
	self.changes:record_change("open")
end

local function sub_pressed(self, item, device)
	--: is(self, Menu)
	--: is(item, Item)
	--: is(device, String)
	--: returns()
	local sub, by_pointer = self:get_submenu(item), device == "mouse" or device == "pen"
	stop(self)
	-- With a pointer, a click never closes the submenu, because hovering has often opened it just before the click. Touch users have no
	-- other way to close it.
	if sub.open and not by_pointer and device ~= "keyboard" then
		sub:hide()
		go(self, item.key)
	elseif by_pointer or device == "touch" then show_quietly(sub)
	else sub:show_menu() end
end

-- stays: whether the menu stays open, for toggles.
local function choose(self, item, stays, device)
	--: is(self, Menu)
	--: is(item, Item)
	--: is(stays, Boolean)
	--: is(device, String)
	--: returns()
	if item.disabled then return end
	if item.items then return sub_pressed(self, item, device) end
	if not stays then hide_all(self) end
	if item.run then item.run() end
end

-- Whether the pointer moves toward a box beside it, that is, within the triangle between the first point
-- and the near edge of the box.
local function goes_to(from, to, box)
	--: is(from, controls.PointerPosition)
	--: is(to, controls.PointerPosition)
	--: is(box, controls.Box)
	--: returns(Boolean)
	local edge = nil
	--: is(edge, Optional(Number))
	if box.x >= from.x then edge = box.x elseif box.x + box.width <= from.x then edge = box.x + box.width end
	if not edge or edge == from.x then return false end
	local part = (to.x - from.x) / (edge - from.x)
	if part <= 0 or part > 1 then return false end
	return to.y >= from.y + (box.y - from.y) * part and to.y <= from.y + (box.y + box.height - from.y) * part
end

-- After the delay, makes the item active and opens its submenu.
local function rest(self, item)
	--: is(self, Menu)
	--: is(item, Item)
	--: returns()
	stop(self)
	self.rested = item.key
	self.timer = self.o.timers:schedule_after(REST_MS, function()
		self.timer = nil
		if self.active ~= item.key then go(self, item.key) end
		if item.items and not item.disabled then show_quietly(self:get_submenu(item)) end
	end)
end

-- Called for activity in a submenu: the pointer has arrived there, so the timers of its parents are stopped.
local function stop_above(self)
	--: is(self, Menu)
	--: returns()
	local above = self.above
	while above do
		stop(above)
		above.rested, above.from = nil, nil
		above = above.above
	end
end

local function pointed(self, item, at)
	--: is(self, Menu)
	--: is(item, Item)
	--: is(at, controls.PointerPosition)
	--: returns()
	local key, from, opened, on_way = item.key, self.from, nil, false
	--: is(opened, Optional(String))
	stop_above(self)
	self.from = at
	-- If the submenu was closed by key and the pointer was already over the item, it stays closed until the pointer has left the item.
	if self.closed == key and at.was_over_element then self.rested = key end
	self.closed = nil
	for of, sub in pairs(self.subs) do
		if sub.open then opened = of end
	end
	if opened == key then
		-- Makes the item with the open submenu active again, and nothing in the submenu.
		stop(self)
		local sub = self:get_submenu(item)
		if sub.active then
			go(sub, nil)
			go(self, key)
		end
		return
	elseif opened then
		for _, box in ipairs(at.open_overlay_boxes) do on_way = on_way or from ~= nil and goes_to(from, at, box) end
		if on_way or self.rested ~= key then rest(self, item) end
		return
	end
	if self.active ~= key then go(self, key) end
	if item.items and self.rested ~= key then rest(self, item) end
end

local function index_of(items, key)
	--: is(items, List(Item))
	--: is(key, Optional(String))
	--: returns(Number)
	for i, item in ipairs(items) do
		if item.key == key then return i end
	end
	return 0
end

local function key_down(self, e)
	--: is(self, Menu)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local items = self.items()
	local index, count, key, typed = index_of(items, self.active), #items, e.key_name, type_ahead.typed_text_from_key_event(e)
	local item = items[index]
	local into, out = self.o.rtl and "left" or "right", self.o.rtl and "right" or "left"
	local opened = item and item.items and self:get_submenu(item).open
	stop(self)
	stop_above(self)
	if key == "tab" then
		hide_all(self)
		return false
	elseif item and opened and (key == "escape" or key == out) then
		self:get_submenu(item):hide()
		self.closed = item.key
	elseif key == "escape" or key == out and self.above then
		self:hide()
		local above = self.above
		if above then above.closed = self.of end
	elseif count == 0 then return true
	elseif key == "down" or key == "up" then
		local to = items[key == "down" and index % count + 1 or (index - 2) % count + 1]
		go(self, to and to.key)
	elseif key == "home" or key == "end" then
		local to = items[key == "home" and 1 or count]
		go(self, to and to.key)
	elseif item and (key == "enter" or e.text == " " and not self.ahead:is_typing(e.time_ms)) then
		if not e.is_repeat then choose(self, item, e.text == " " and item.checked_state ~= nil, "keyboard") end
	elseif item and key == into and item.items then choose(self, item, false, "keyboard")
	elseif typed then
		local source = { count_items = function() return count end,
			find_key_at = function(i)
				local one = items[i]
				return one and one.key
			end,
			find_index_of = function(one) return index_of(items, one), true end,
			get_name = function(one)
				local found = items[index_of(items, one)]
				return found and found.name or ""
			end }
		--: is(source, controls.ItemSource)
		local text, later = self.ahead:add_typed_text(typed, e.time_ms)
		self.o.item_queries:create_queries_for_source(source).find_next_by_name_prefix(text, self.active, later, function(found)
			if found and self.open then go(self, found) end
		end)
	end
	return true
end

function Menu:button()
	--: returns(controls.ControlProperties)
	local open = self:opened()
	return {
		role = "button", name = self.o.name, is_focusable = true, popup_role = "menu", is_expanded = open,
		press = function() self:show_menu() end,
		on_key = function(e)
			if e.key_name ~= "enter" and e.text ~= " " and e.key_name ~= "down" and e.key_name ~= "up" then return false end
			if not e.is_repeat then self:show_menu(e.key_name == "up") end
			return true
		end,
	}
end

function Menu:is()
	--: returns(controls.ControlProperties)
	return { role = "menu", name = self.o.name, on_key = function(e) return key_down(self, e) end }
end

function Menu:item(item)
	--: is(item, Item)
	--: returns(controls.ControlProperties)
	local key = item.key
	self.changes:read(key)
	local sub, open = item.items and self:get_submenu(item), nil
	--: is(open, Optional(Boolean))
	if sub then open = sub:opened() end
	return {
		role = item.checked_state and "menuitemcheckbox" or "menuitem", name = item.name, is_disabled = item.disabled, checked_state = item.checked_state, is_focusable = true,
		popup_role = sub and "menu" or nil, is_expanded = open,
		is_focus_requested = self.is_focus_requested and self.active == key,
		on_focus_change = function(got)
			if not got then return end
			self.is_focus_requested = false
			if self.active ~= key then go(self, key) end
		end,
		on_pointer_enter = function(at) pointed(self, item, at) end,
		on_pointer_leave = function()
			stop(self)
			self.rested = nil
		end,
		press = function(p) choose(self, item, false, p.device) end,
	}
end

M.Menu = Menu

return M
