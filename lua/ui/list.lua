-- A list of which any number of items can be chosen: ARIA's listbox, or its grid, whose items are rows of cells, which can hold
-- controls. With the keys of its Authoring Practices, of which it takes the way where moving also chooses, as file managers do. What it looks like isn't its business.
--
--   list.new(options) -> list; make one for each UI, outside its parts
--   list:is(): for the view; list:option(key): for the element of an item, which is all text
--   list:grid(), list:row(key): the same if the items have cells of their own; with `level`, ARIA's treegrid
--   Keys move the active item, which has the focus as far as drawings are told, chosen or not. If it is gone, the one that
--   took its place is active, until it comes back or the person goes elsewhere.
--   A press on it where no item is takes the choice away, and so does Escape
--   list:ask(): it wants the focus; list.asks: until it has it
--   What is done is done to the chosen items, never to one that is only active. list:chosen() -> the keys of the chosen items that are in the list as it is now, in its order
local asking = require("ui.asking")
local choices = require("ui.choice")
local controls = require("ui.control")
local type_ahead = require("ui.type_ahead")

local M = {}

local huge = math.huge

-- asked: ui.asking about source. What the keys and presses do comes in the order in which they came. open(keys): Enter, with the chosen items, if there are any; or a double press, with the one under it. key(e): a key that a
-- list has no use for; whether it was taken.
-- first(e): before anything else is made of a key; whether it was taken. keeps(e): as that of controls.Is. copy, paste: what is chosen, as those of controls.Is.
-- level(key) -> where in the tree a row is, and whether it's open; nil for one that can't be. pressed(key, press): before anything else is made of a press on a row; whether it was taken.
-- opens(press): whether that press on an item opens it; nil: a double press does. opens_at_once: a single press opens, too, as in what is only there for something to be picked from.
--: Options = { opens = Optional(Function({ controls.Press }, { Boolean })), opens_at_once = Optional(Boolean), name = String, source = controls.Source, asked = asking.Asked, choice = choices.Choice, open = Function({ List(String) }, {}), key = Optional(Function({ controls.Key }, { Boolean })), first = Optional(Function({ controls.Key }, { Boolean })), keeps = Optional(Function({ controls.Key }, { Boolean })), copy = Optional(Function({ Boolean }, { Optional(String) })), paste = Optional(Function({ String }, {})), level = Optional(Function({ String }, { Optional(controls.Level), Optional(Boolean) })), pressed = Optional(Function({ String, controls.Press }, { Boolean })) }

local ListBox = {}
ListBox.__index = ListBox

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, ahead = type_ahead.new(), asks = false }, ListBox)
end

local function active_now(self)
	--: is(self, ListBox)
	local source, active = self.o.source, self.o.choice.active
	if not active then return nil end
	local index, there = source.index_of(active)
	-- Until it's known whether it is there, it is taken to be.
	return (there or not index) and active or source.key_at(math.min(index or 1, source.count()))
end
--: is_function(active_now, { ListBox }, { Optional(String) })

-- The keys that are chosen, in no order, also those that aren't in the list. Not what is chosen as a set.
local function all_chosen(self)
	--: is(self, ListBox)
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(self.o.choice:all()) do keys[#keys + 1] = key end
	return keys
end
--: is_function(all_chosen, { ListBox }, { List(String) })

-- From where the last choice was made to key, and nothing else.
local function up_to(self, key)
	--: is(self, ListBox)
	--: is(key, String)
	local choice = self.o.choice
	self.o.asked.between(choice.from or key, key, function(keys)
		choice:choose(keys)
		choice:activate(key)
	end)
end

-- by: from the active one, or if is_from_start, from before the first.
local function go(self, e, is_from_start, by)
	--: is(self, ListBox)
	--: is(e, controls.Key)
	--: is(is_from_start, Boolean)
	--: is(by, Number)
	local choice = self.o.choice
	local from = nil
	--: is(from, Optional(String))
	if not is_from_start then from = active_now(self) end
	self.o.asked.step(from, by, function(key)
		if not key then return end
		if e.shift then up_to(self, key) elseif e.ctrl then choice:activate(key) else choice:only({ key }) end
	end)
end

function ListBox:ask()
	self.asks = true
	self.o.choice.changes:wrote("active")
end

function ListBox:chosen()
	local source, choice = self.o.source, self.o.choice
	if choice.many then
		local keys = {}
		--: is(keys, List(String))
		for i = 1, source.count() do
			local key = source.key_at(i)
			if key and choice:has(key) then keys[#keys + 1] = key end
		end
		return keys
	end
	return asking.answers(self.o.source).among(all_chosen(self))
end
--: is_function(ListBox.chosen, { ListBox }, { List(String) })

local function key_down(self, e)
	--: is(self, ListBox)
	--: is(e, controls.Key)
	local first = self.o.first
	if first and first(e) then return true end
	-- With Alt no key means anything in a list, so it's for what is around it, as Alt+Up for what something is in.
	if e.alt then return false end
	local o = self.o
	local choice, turn, by, other, typed = o.choice, o.asked.turn, e.by, o.key, type_ahead.typed(e)
	if by then
		turn(function()
			local now = e.by_then and e.by_then(active_now(self)) or by
			if now ~= 0 then go(self, e, false, now) end
		end)
	elseif e.key == "home" then turn(function() go(self, e, true, 1) end)
	elseif e.key == "end" then turn(function() go(self, e, true, huge) end)
	elseif e.ctrl and e.key == "a" then
		o.asked.all(function(some) choice:take(some) end)
	elseif e.key == "enter" and not e.again then
		turn(function()
			o.asked.among(all_chosen(self), function(keys)
				if #keys > 0 then o.open(keys) end
			end)
		end)
	elseif e.text == " " and (e.ctrl or e.shift or not self.ahead:going(e.time)) then
		turn(function()
			local active = active_now(self)
			if not active then return end
			if e.shift then up_to(self, active) elseif e.ctrl then choice:toggle(active) else choice:only({ active }) end
		end)
	elseif e.key == "escape" and not o.opens_at_once and choice.count > 0 then turn(function() choice:choose({}) end)
	elseif other and other(e) then return true
	elseif typed then
		local text, later = self.ahead:add(typed, e.time)
		turn(function()
			o.asked.next(text, active_now(self), later, function(found)
				if found then choice:only({ found }) end
			end)
		end)
	else return false end
	return true
end

function ListBox:is()
	local o = self.o
	local source, choice = o.source, o.choice
	local _, asked = choice:the_active()
	local active = active_now(self)
	local press = nil --: is(press, Optional(Function({ controls.Press }, {})))
	-- With Shift or Ctrl somebody wants more, and has missed.
	if not o.opens_at_once then press = function(p) if not p.shift and not p.ctrl then o.asked.turn(function() choice:choose({}) end) end end end
	return {
		press = press, role = "listbox", name = o.name, focusable = true, active = active, asked = asked, asks = self.asks, keeps = o.keeps, copy = o.copy, paste = o.paste,
		choice = { many = true, keys = function() return self:chosen() end, choose = function(keys) choice:choose(keys) end },
		-- Only for keys: whoever presses an item has chosen where to start, and the list mustn't move under the pointer.
		focused = function(got, by_key)
			if got then self.asks = false end
			if not got or not by_key or choice.active then return end
			o.asked.among(all_chosen(self), function(keys)
				--: is(keys, List(String))
				if not choice.active then choice:activate(keys[1] or source.key_at(1)) end
			end)
		end,
		key = function(e) return key_down(self, e) end,
	}
end
--: is_function(ListBox.is, { ListBox }, { controls.Is })

function ListBox:option(key)
	--: is(key, String)
	local o = self.o
	local source, choice = o.source, o.choice
	return {
		role = "option", name = source.name(key), selected = choice:has(key),
		press = function(p)
			local pressed = o.pressed
			if pressed and pressed(key, p) then return end
			o.asked.turn(function()
				local opens = o.opens
				if (o.opens_at_once or opens and opens(p) or not opens and p.count == 2) and not p.shift and not p.ctrl then o.open({ key })
				elseif p.shift then up_to(self, key)
				elseif p.ctrl then choice:toggle(key)
				else choice:only({ key }) end
			end)
		end,
	}
end
--: is_function(ListBox.option, { ListBox, String }, { controls.Is })

function ListBox:grid()
	local is = self:is()
	is.role = self.o.level and "treegrid" or "grid"
	return is
end
--: is_function(ListBox.grid, { ListBox }, { controls.Is })

function ListBox:row(key)
	--: is(key, String)
	local is = self:option(key)
	is.role = "row"
	local level = self.o.level
	if level then is.level, is.expanded = level(key) end
	return is
end
--: is_function(ListBox.row, { ListBox, String }, { controls.Is })

M.ListBox = ListBox

return M
