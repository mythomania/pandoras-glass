-- One out of several, behind a button that says which: ARIA's combobox that takes no text, with the keys of its Authoring
-- Practices. Unlike there, the open list has the focus itself, as in GTK's drop-downs, and a press elsewhere leaves the
-- value as it was, as in every desktop and browser. What it looks like isn't its business.
--
--   select.new(options) -> select; make one for each UI, outside its parts
--   select:is(): for the button, around the list's element. select:opened(): to be read in the part that describes the list
--   select:hide(): without another value
--   select:list(): for the view of select.source; select:option(key): for the element of an item
--   select:is_active(key): whether the keys act on it
local changes = require("things.changes")
local elements = require("ui.elements")
local type_ahead = require("ui.type_ahead")

local M = {}

local max, min = math.max, math.min

-- value() -> the key of what is chosen; set(key): something else is.
--: Options = { name = String, source = elements.Source, value = Function({}, { Optional(String) }), set = Function({ String }, {}), now_ms = Function({}, { Number }) }

local Select = {}
Select.__index = Select

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, source = o.source, changes = changes.new(), open = false, active = nil, asked = 0, asks = false,
		ahead = type_ahead.new(o.now_ms) }, Select)
end

function Select:opened()
	self.changes:read("open")
	return self.open
end

function Select:is_active(key)
	--: is(key, String)
	self.changes:read("active")
	return self.active == key
end

local function go(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	if not key then return end
	self.active, self.asked = key, self.asked + 1
	self.changes:wrote("active")
end

local function show(self)
	--: is(self, Select)
	self.open, self.asks = true, true
	go(self, self.o.value() or self.source.key_at(1))
	self.changes:wrote("open")
end

function Select:hide()
	if not self.open then return end
	self.open = false
	self.changes:wrote("open")
end

local function take(self, key)
	--: is(self, Select)
	--: is(key, Optional(String))
	self:hide()
	if key and key ~= self.o.value() then self.o.set(key) end
end

-- What Home, End and letters do, whether it was open or not.
local function jump(self, e)
	--: is(self, Select)
	--: is(e, elements.Key)
	local source, key, typed = self.source, e.key, type_ahead.typed(e)
	if typed == " " and not self.ahead:going() then typed = nil end
	if key ~= "home" and key ~= "end" and not typed then return false end
	if not self.open then show(self) end
	if key == "home" then go(self, source.key_at(1))
	elseif key == "end" then go(self, source.key_at(source.count()))
	elseif typed then go(self, self.ahead:find(source, typed, self.active)) end
	return true
end
--: is_function(jump, { Select, elements.Key }, { Boolean })

function Select:is()
	local open, value = self:opened(), self.o.value()
	return {
		role = "combobox", name = self.o.name, value = value and self.source.name(value) or "", focusable = true, popup = "listbox",
		expanded = open,
		press = function() show(self) end,
		key = function(e)
			if jump(self, e) then return true end
			if e.key ~= "enter" and e.text ~= " " and e.key ~= "down" and e.key ~= "up" then return false end
			if e.again then return true end
			show(self)
			if e.key == "up" then go(self, self.source.key_at(1)) end
			return true
		end,
	}
end
--: is_function(Select.is, { Select }, { elements.Is })

function Select:list()
	self.changes:read("active")
	local o, source = self.o, self.source
	return {
		role = "listbox", name = o.name, focusable = true, active = self.active, asked = self.asked, asks = self.asks,
		choice = { many = false, keys = function()
			local value = o.value()
			return value and { value } or {}
		end, choose = function(keys) take(self, keys[1]) end },
		focused = function(got)
			if got then self.asks = false end
		end,
		key = function(e)
			local active, by = self.active, e.by
			if jump(self, e) then return true
			elseif e.key == "tab" then
				take(self, active)
				return false
			elseif e.key == "escape" then self:hide()
			elseif e.key == "enter" or e.text == " " or e.key == "up" and e.alt then
				if not e.again then take(self, active) end
			elseif by then
				go(self, source.key_at(max(1, min((active and source.index_of(active) or 0) + by, source.count()))))
			else return false end
			return true
		end,
	}
end
--: is_function(Select.list, { Select }, { elements.Is })

function Select:option(key)
	--: is(key, String)
	return {
		role = "option", name = self.source.name(key), selected = self.o.value() == key,
		press = function() take(self, key) end,
		entered = function()
			if self.active == key then return end
			-- It is in view already.
			self.active = key
			self.changes:wrote("active")
		end,
	}
end
--: is_function(Select.option, { Select, String }, { elements.Is })

M.Select = Select

return M
