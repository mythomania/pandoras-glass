-- A list of which any number of items can be chosen: ARIA's listbox, or its grid, whose items are rows of cells, which can hold
-- controls. With the keys of its Authoring Practices, of which it takes the way where moving also chooses, as file managers do. What it looks like isn't its business.
--
--   list.new(options) -> list; make one for each UI, outside its parts
--   list:is(): for the view; list:option(key): for the element of an item, which is all text
--   list:grid(), list:row(key): the same if the items have cells of their own
--   Keys move the active item, which has the focus as far as drawings are told, chosen or not. If it is gone, the one that
--   took its place is active, until it comes back or the person goes elsewhere.
--   What is done is done to the chosen items, never to one that is only active. list:chosen() -> the keys of the chosen items that are in the list as it is now, in its order
local choices = require("ui.choice")
local elements = require("ui.elements")
local type_ahead = require("ui.type_ahead")

local M = {}

local min, max = math.min, math.max

-- open(keys): Enter, with the chosen items, if there are any; or a double press, with the one under it. key(e): a key that a
-- list has no use for; whether it was taken.
--: Options = { name = String, source = elements.Source, choice = choices.Choice, now_ms = Function({}, { Number }), open = Function({ List(String) }, {}), key = Optional(Function({ elements.Key }, { Boolean })) }

local ListBox = {}
ListBox.__index = ListBox

function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, ahead = type_ahead.new(o.now_ms) }, ListBox)
end

local function active_now(self)
	--: is(self, ListBox)
	local source, active = self.o.source, self.o.choice.active
	if not active then return nil end
	local index, there = source.index_of(active)
	return there and active or source.key_at(min(index, source.count()))
end
--: is_function(active_now, { ListBox }, { Optional(String) })

local function go(self, e, index)
	--: is(self, ListBox)
	--: is(e, elements.Key)
	--: is(index, Number)
	local source, choice = self.o.source, self.o.choice
	local key = source.key_at(max(1, min(index, source.count())))
	if not key then return end
	if e.shift then choice:up_to(source, key) elseif e.ctrl then choice:activate(key) else choice:only({ key }) end
end

function ListBox:chosen()
	local source, keys, at = self.o.source, {}, {}
	--: is(keys, List(String))
	--: is(at, Map(String, Number))
	for key in pairs(self.o.choice:all()) do
		local index, there = source.index_of(key)
		if there then keys[#keys + 1], at[key] = key, index end
	end
	table.sort(keys, function(a, b)
		--: is(a, String)
		--: is(b, String)
		return (at[a] or 0) < (at[b] or 0)
	end)
	return keys
end
--: is_function(ListBox.chosen, { ListBox }, { List(String) })

local function key_down(self, e)
	--: is(self, ListBox)
	--: is(e, elements.Key)
	local o = self.o
	local source, choice, active, by, other, typed = o.source, o.choice, active_now(self), e.by, o.key, type_ahead.typed(e)
	if by == 0 then return true
	elseif by then
		go(self, e, (active and source.index_of(active) or 0) + by)
	elseif e.key == "home" then go(self, e, 1)
	elseif e.key == "end" then go(self, e, source.count())
	elseif e.ctrl and e.key == "a" then
		local all = {}
		--: is(all, List(String))
		for i = 1, source.count() do all[#all + 1] = source.key_at(i) end
		choice:choose(all)
	elseif e.key == "enter" and not e.again then
		local keys = self:chosen()
		if #keys > 0 then o.open(keys) end
	elseif e.text == " " and (e.ctrl or e.shift or not self.ahead:going()) then
		if active then
			if e.shift then choice:up_to(source, active) elseif e.ctrl then choice:toggle(active) else choice:only({ active }) end
		end
	elseif other and other(e) then return true
	elseif typed then
		local found = self.ahead:find(source, typed, active)
		if found then choice:only({ found }) end
	else return false end
	return true
end

function ListBox:is()
	local o = self.o
	local source, choice = o.source, o.choice
	local _, asked = choice:the_active()
	local active = active_now(self)
	return {
		role = "listbox", name = o.name, focusable = true, active = active, asked = asked,
		choice = { many = true, keys = function() return self:chosen() end, choose = function(keys) choice:choose(keys) end },
		-- Only for keys: whoever presses an item has chosen where to start, and the list mustn't move under the pointer.
		focused = function(got, by_key)
			if got and by_key and not choice.active then choice:activate(self:chosen()[1] or source.key_at(1)) end
		end,
		key = function(e) return key_down(self, e) end,
	}
end
--: is_function(ListBox.is, { ListBox }, { elements.Is })

function ListBox:option(key)
	--: is(key, String)
	local o = self.o
	local source, choice = o.source, o.choice
	return {
		role = "option", name = source.name(key), selected = choice:has(key),
		press = function(p)
			if p.count == 2 and not p.shift and not p.ctrl then o.open({ key })
			elseif p.shift then choice:up_to(source, key)
			elseif p.ctrl then choice:toggle(key)
			else choice:only({ key }) end
		end,
	}
end
--: is_function(ListBox.option, { ListBox, String }, { elements.Is })

function ListBox:grid()
	local is = self:is()
	is.role = "grid"
	return is
end
--: is_function(ListBox.grid, { ListBox }, { elements.Is })

function ListBox:row(key)
	--: is(key, String)
	local is = self:option(key)
	is.role = "row"
	return is
end
--: is_function(ListBox.row, { ListBox, String }, { elements.Is })

M.ListBox = ListBox

return M
