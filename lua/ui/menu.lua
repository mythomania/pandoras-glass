-- A menu and its submenus: ARIA's menu and menu button, with the keys of its Authoring Practices. What it looks like and
-- where it is put isn't its business.
--
--   menu.new(options) -> menu; make one for each UI, outside its parts
--   menu:button(): for the button that opens it, around the menu's element
--   menu:opened() -> whether it is open, and where in the button if it was opened at a place; to be read in the part that
--     describes the menu if it is open
--   menu:show(), menu:show_at(x, y), menu:hide()
--   menu:is(): for the menu; menu:items(); menu:item(item): for the element of an item, which has its key
--   menu:sub(item) -> the menu of an item that has one, to be described inside the item in the same way
--   The active item is the one that has the focus. Pointing at an item makes it active, unless a submenu is open.
local asking = require("ui.asking")
local changes = require("things.changes")
local elements = require("ui.elements")
local type_ahead = require("ui.type_ahead")

local M = {}

-- run(): it was chosen. items: it opens a submenu of these. checked: "true" or "false", for one that is on or off. line: a
-- line above it, which belongs to nobody.
--: Item = { key = String, name = String, run = Optional(Function({}, {})), items = Optional(Function({}, { List(Item) })), checked = Optional(String), disabled = Optional(Boolean), line = Optional(Boolean) }
-- asking: the one of the UI.
--: Options = { name = String, items = Function({}, { List(Item) }), asking = asking.Asking, rtl = Boolean }

local Menu = {}
Menu.__index = Menu

local function new(o)
	--: is(o, Options)
	local subs = {}
	--: is(subs, Map(String, Menu))
	return setmetatable({ o = o, items = o.items, changes = changes.new(), open = false, x = nil, y = nil, active = nil, asks = false,
		above = nil, subs = subs, ahead = type_ahead.new() }, Menu)
end
M.new = new

function Menu:opened()
	self.changes:read("open")
	return self.open, self.x, self.y
end

local function go(self, key)
	--: is(self, Menu)
	--: is(key, Optional(String))
	local before = self.active
	self.active, self.asks = key, true
	if before then self.changes:wrote(before) end
	if key then self.changes:wrote(key) end
end

function Menu:hide()
	if not self.open then return end
	for _, sub in pairs(self.subs) do sub:hide() end
	self.open, self.active = false, nil
	self.changes:wrote("open")
end

-- last: with the last item active, not the first.
function Menu:show(last)
	--: is(last, Optional(Boolean))
	local items = self.items()
	local first = items[last and #items or 1]
	self.x, self.y, self.open = nil, nil, true
	go(self, first and first.key)
	self.changes:wrote("open")
end

function Menu:show_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	self:show()
	self.x, self.y = x, y
end

function Menu:sub(item)
	--: is(item, Item)
	local sub, o = self.subs[item.key], self.o
	if not sub then
		sub = new({ name = item.name, items = function() return item.items and item.items() or {} end, asking = o.asking, rtl = o.rtl })
		sub.above = self
		self.subs[item.key] = sub
	end
	return sub
end
--: is_function(Menu.sub, { Menu, Item }, { Menu })

local function hide_all(self)
	--: is(self, Menu)
	local top = self
	while top.above do top = top.above or top end
	top:hide()
end

-- stays: a choice of on or off can be made without closing the menu.
local function choose(self, item, stays)
	--: is(self, Menu)
	--: is(item, Item)
	--: is(stays, Boolean)
	if item.disabled then return end
	if item.items then return self:sub(item):show() end
	if not stays then hide_all(self) end
	if item.run then item.run() end
end

local function index_of(items, key)
	--: is(items, List(Item))
	--: is(key, Optional(String))
	for i, item in ipairs(items) do
		if item.key == key then return i end
	end
	return 0
end
--: is_function(index_of, { List(Item), Optional(String) }, { Number })

local function key_down(self, e)
	--: is(self, Menu)
	--: is(e, elements.Key)
	local items = self.items()
	local at, count, key, typed = index_of(items, self.active), #items, e.key, type_ahead.typed(e)
	local item = items[at]
	local into, out = self.o.rtl and "left" or "right", self.o.rtl and "right" or "left"
	if key == "tab" then
		hide_all(self)
		return false
	elseif key == "escape" or key == out and self.above then self:hide()
	elseif count == 0 then return true
	elseif key == "down" or key == "up" then
		local to = items[key == "down" and at % count + 1 or (at - 2) % count + 1]
		go(self, to and to.key)
	elseif key == "home" or key == "end" then
		local to = items[key == "home" and 1 or count]
		go(self, to and to.key)
	elseif item and (key == "enter" or e.text == " " and not self.ahead:going(e.time)) then
		if not e.again then choose(self, item, e.text == " " and item.checked ~= nil) end
	elseif item and key == into and item.items then choose(self, item, false)
	elseif typed then
		local source = { count = function() return count end,
			key_at = function(i)
				local one = items[i]
				return one and one.key
			end,
			index_of = function(one) return index_of(items, one), true end,
			name = function(one)
				local found = items[index_of(items, one)]
				return found and found.name or ""
			end }
		--: is(source, elements.Source)
		local text, later = self.ahead:add(typed, e.time)
		self.o.asking:of(source).next(text, self.active, later, function(found)
			if found and self.open then go(self, found) end
		end)
	end
	return true
end
--: is_function(key_down, { Menu, elements.Key }, { Boolean })

function Menu:button()
	local open = self:opened()
	return {
		role = "button", name = self.o.name, focusable = true, popup = "menu", expanded = open,
		press = function() self:show() end,
		key = function(e)
			if e.key ~= "enter" and e.text ~= " " and e.key ~= "down" and e.key ~= "up" then return false end
			if not e.again then self:show(e.key == "up") end
			return true
		end,
	}
end
--: is_function(Menu.button, { Menu }, { elements.Is })

function Menu:is()
	return { role = "menu", name = self.o.name, key = function(e) return key_down(self, e) end }
end
--: is_function(Menu.is, { Menu }, { elements.Is })

function Menu:item(item)
	--: is(item, Item)
	local key = item.key
	self.changes:read(key)
	local sub, open = item.items and self:sub(item), nil
	--: is(open, Optional(Boolean))
	if sub then open = sub:opened() end
	return {
		role = item.checked and "menuitemcheckbox" or "menuitem", name = item.name, disabled = item.disabled, checked = item.checked, focusable = true,
		popup = sub and "menu" or nil, expanded = open,
		asks = self.asks and self.active == key,
		focused = function(got)
			if not got then return end
			self.asks = false
			if self.active ~= key then go(self, key) end
		end,
		entered = function()
			for _, other in pairs(self.subs) do
				if other.open then return end
			end
			if self.active ~= key then go(self, key) end
		end,
		press = function() choose(self, item, false) end,
	}
end
--: is_function(Menu.item, { Menu, Item }, { elements.Is })

M.Menu = Menu

return M
