-- One out of several, behind a button that says which: ARIA's combobox that takes no text, with the keys of its Authoring
-- Practices. Unlike there, the open list has the focus itself, as in GTK's drop-downs, and a press elsewhere leaves the
-- value as it was, as in every desktop and browser. What it looks like isn't its business.
--
--   select.new(options) -> select; make one for each UI, outside its parts
--   select:is(): for the button, around the list's element. select:opened(): to be read in the part that describes the list
--   select:hide(): without another value
--   select:list(): for the view of select.source; select:option(key): for the element of an item
--   select:is_active(key): whether the keys act on it
local asking = require("ui.asking")
local changes = require("things.changes")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- asked: ui.asking about source. value() -> the key of what is chosen; set(key): something else is. disabled(): it does nothing at the moment.
--: Options = { disabled = Optional(Function({}, { Boolean })), name = String, source = controls.Source, asked = asking.Asked, value = Function({}, { Optional(String) }), set = Function({ String }, {}) }

local Select = {}
Select.__index = Select

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, source = o.source, changes = changes.new(), open = false, active = nil, asked = 0, asks = false,
		ahead = type_ahead.new() }, Select)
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
	--: is(e, controls.Key)
	local asked, key, typed = self.o.asked, e.key, type_ahead.typed(e)
	if typed == " " and not self.ahead:going(e.time) then typed = nil end
	if key ~= "home" and key ~= "end" and not typed then return false end
	if not self.open then show(self) end
	local function to(found) go(self, found) end
	--: is_function(to, { Optional(String) }, {})
	if key == "home" then asked.step(nil, 1, to)
	elseif key == "end" then asked.step(nil, huge, to)
	elseif typed then
		local text, later = self.ahead:add(typed, e.time)
		asked.next(text, self.active, later, to)
	end
	return true
end
--: is_function(jump, { Select, controls.Key }, { Boolean })

function Select:is()
	local open, value, disabled = self:opened(), self.o.value(), self.o.disabled
	return {
		disabled = disabled and disabled() or nil, role = "combobox", name = self.o.name, value = value and self.source.name(value) or "", focusable = true, popup = "listbox",
		expanded = open,
		press = function() show(self) end,
		key = function(e)
			if jump(self, e) then return true end
			if e.key ~= "enter" and e.text ~= " " and e.key ~= "down" and e.key ~= "up" then return false end
			if e.again then return true end
			show(self)
			if e.key == "up" then self.o.asked.step(nil, 1, function(found) go(self, found) end) end
			return true
		end,
	}
end
--: is_function(Select.is, { Select }, { controls.Is })

function Select:list()
	self.changes:read("active")
	local o = self.o
	return {
		role = "listbox", name = o.name, focusable = true, active = self.active, asked = self.asked, asks = self.asks,
		-- They are for the list as long as it's open, whatever they do in the window.
		keeps = function(e) return e.key == "escape" or e.key == "enter" end,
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
				o.asked.step(active, by, function(found) go(self, found) end)
			else return false end
			return true
		end,
	}
end
--: is_function(Select.list, { Select }, { controls.Is })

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
--: is_function(Select.option, { Select, String }, { controls.Is })

M.Select = Select

return M
