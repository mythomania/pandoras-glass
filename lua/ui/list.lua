-- A list of which any number of items can be chosen: ARIA's listbox, with the keys of its Authoring Practices for one of
-- many. What it looks like isn't its business.
--
--   list.new(options) -> list; make one for each UI, outside its parts
--   list:is(): for the view; list:option(key): for the element of an item
--   list:active(key): whether this item is where the keys act. If the one that was is gone, it is the one that took its
--     place, until that one comes back or the person goes elsewhere.
local changes = require("things.changes")
local choices = require("ui.choice")
local elements = require("ui.elements")
local here = require("ui.here")

local M = {}

local min, max = math.min, math.max

-- open(key): Enter, F2 or a double press. remove(keys): Delete; only of items that are in the list as it is now, so not of
-- chosen ones that a search leaves out. undo: what undo means in the list.
--: Options = { name = String, source = elements.Source, choice = choices.Choice, open = Function({ String }, {}), remove = Optional(Function({ List(String) }, {})), undo = Optional(Function({}, { here.Undo })) }

local ListBox = {}
ListBox.__index = ListBox

-- stands: the item that stands in for the active one while that isn't there.
function M.new(o)
	--: is(o, Options)
	return setmetatable({ o = o, stands = nil, changes = changes.new() }, ListBox)
end

local function active_now(self)
	--: is(self, ListBox)
	local source, active = self.o.source, self.o.choice.active
	if not active then return nil end
	local index, there = source.index_of(active)
	return there and active or source.key_at(min(index, source.count()))
end
--: is_function(active_now, { ListBox }, { Optional(String) })

function ListBox:active(key)
	--: is(key, String)
	self.changes:read(key)
	return self.stands == key or self.o.choice:is_active(key)
end

local function stand_in(self, key)
	--: is(self, ListBox)
	--: is(key, Optional(String))
	local before = self.stands
	if before == key then return end
	self.stands = key
	if before then self.changes:wrote(before) end
	if key then self.changes:wrote(key) end
end

local function go(self, e, index)
	--: is(self, ListBox)
	--: is(e, elements.Key)
	--: is(index, Number)
	local source, choice = self.o.source, self.o.choice
	local key = source.key_at(max(1, min(index, source.count())))
	if not key then return end
	if e.shift then choice:up_to(source, key) elseif e.ctrl then choice:activate(key) else choice:only({ key }) end
end

-- Those of the chosen ones that are in the list, in its order, if the active one is among them; or else that one.
local function meant(self, active)
	--: is(self, ListBox)
	--: is(active, String)
	local source, keys, at = self.o.source, {}, {}
	--: is(keys, List(String))
	--: is(at, Map(String, Number))
	local chosen = self.o.choice.keys
	if not chosen[active] then return { active } end
	for key in pairs(chosen) do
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
--: is_function(meant, { ListBox, String }, { List(String) })

local function key_down(self, e)
	--: is(self, ListBox)
	--: is(e, elements.Key)
	local o = self.o
	local source, choice, active, by, remove = o.source, o.choice, active_now(self), e.by, o.remove
	if by then
		go(self, e, (active and source.index_of(active) or 0) + by)
	elseif e.key == "home" then go(self, e, 1)
	elseif e.key == "end" then go(self, e, source.count())
	elseif e.ctrl and e.key == "a" then
		local all = {}
		--: is(all, List(String))
		for i = 1, source.count() do all[i] = source.key_at(i) or "" end
		choice:choose(all)
	elseif active and e.text == " " then choice:toggle(active)
	elseif active and (e.key == "enter" or e.key == "f2") and not e.again then o.open(active)
	elseif active and e.key == "delete" and remove then remove(meant(self, active))
	else return false end
	return true
end

function ListBox:is()
	local o = self.o
	local source, choice, undo = o.source, o.choice, o.undo
	local wanted, asked = choice:the_active()
	local active = active_now(self)
	stand_in(self, active ~= wanted and active or nil)
	return {
		role = "listbox", name = o.name, focusable = true, active = active, asked = asked, undo = undo and undo(),
		-- Only for keys: whoever presses an item has chosen where to start, and the list mustn't move under the pointer.
		focused = function(got, by_key)
			if got and by_key and not choice.active then choice:activate(source.key_at(1)) end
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
			if p.count == 2 then o.open(key)
			elseif p.shift then choice:up_to(source, key)
			elseif p.ctrl or p.device == "touch" and choice.count > 1 then choice:toggle(key)
			else choice:only({ key }) end
		end,
	}
end
--: is_function(ListBox.option, { ListBox, String }, { elements.Is })

M.ListBox = ListBox

return M
