-- The selection of a list, by key, and its active item, which keys act on. It's independent of elements,
-- so several UIs can share one. Get one from ui.persistent_state.
--
--   choice.changes: a key is written when it's selected, deselected, or becomes active or inactive; "active" when the active item may have
--     changed, or has to be scrolled into view again
--   choice.count; choice.active, choice.from: nil if there is none. from: the start of a range.
--   Keys stay selected while their item doesn't exist, so an item that reappears is still selected.
--   Selections that are too large to list are stored as a set, with a name given by the owner of the items, and the keys that are excluded from it: choice.many,
--     choice.but. choice.is_in(name, key) says whether a key is in the set; code that uses such sets has to assign it
local changes = require("object_store.change_tracking")

local M = {}

-- name: chosen by the owner of the items. count: the number of items in it
--: Many = { name = String, count = Number }
-- many: a selected set. In that case, keys has the items selected in addition to it, and but the ones excluded from it
--: Some = { keys = List(String), many = Optional(Many), but = Optional(List(String)) }
--: Saved = { keys = List(String), many = Optional(Many), but = Optional(List(String)), active = Optional(String), from = Optional(String) }
local Choice = {}
Choice.__index = Choice

local function everything(_, _)
	--: is(_, String); is(_, String)
	--: returns(Boolean)
	return true
end

function M.new(saved)
	--: is(saved, Optional(Saved))
	--: returns(Choice)
	local keys, but, many = {}, {}, saved and saved.many
	--: is(keys, Set(String))
	--: is(but, Set(String))
	local count = many and many.count or 0
	if saved then
		for _, key in ipairs(saved.keys) do keys[key], count = true, count + 1 end
		for _, key in ipairs(many and saved.but or {}) do but[key], count = true, count - 1 end
	end
	return setmetatable({ keys = keys, many = many, but = but, count = count, active = saved and saved.active, from = saved and saved.from,
		asked = 0, changes = changes.create_change_log(), is_in = everything }, Choice)
end

local function sorted(set)
	--: is(set, Set(String))
	--: returns(List(String))
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(set) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end

function Choice:out()
	local many = self.many
	local saved = { keys = sorted(self.keys), many = many, but = many and sorted(self.but), active = self.active, from = self.from }
	--: is(saved, Saved)
	return saved
end

-- The selection, with keys sorted, without looking up what is in the set.
function Choice:some()
	self.changes:record_read("*")
	local some = { keys = sorted(self.keys), many = self.many, but = self.many and sorted(self.but) }
	--: is(some, Some)
	return some
end

local function is_of_many(self, key)
	--: is(self, Choice)
	--: is(key, String)
	--: returns(Boolean)
	local many = self.many
	return many ~= nil and not self.but[key] and self.is_in(many.name, key)
end

function Choice:is_key_selected(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:record_read(key)
	return self.keys[key] == true or is_of_many(self, key)
end

function Choice:is_active(key)
	--: is(key, String)
	--: returns(Boolean)
	self.changes:record_read(key)
	return self.active == key
end

-- The active key, and a number that changes each time it should be scrolled into view.
function Choice:the_active()
	self.changes:record_read("active")
	return self.active, self.asked
end

function Choice:set(key, on)
	--: is(key, String)
	--: is(on, Boolean)
	--: returns()
	if (self.keys[key] == true or is_of_many(self, key)) == on then return end
	if on and self.but[key] then self.but[key] = nil
	else
		if self.many and not on and not self.keys[key] then self.but[key] = true end
		self.keys[key] = on or nil
	end
	self.count = self.count + (on and 1 or -1)
	self.changes:record_change(key)
end

-- Makes key the active one and scrolls it into view.
function Choice:activate(key)
	--: is(key, Optional(String))
	--: returns()
	local before = self.active
	self.active, self.asked = key, self.asked + 1
	if before ~= key then
		if before then self.changes:record_change(before) end
		if key then self.changes:record_change(key) end
	end
	self.changes:record_change("active")
end

-- Selects exactly the keys in wanted.
local function set_all(self, wanted)
	--: is(self, Choice)
	--: is(wanted, Set(String))
	local before, but, was_many = self.keys, {}, self.many ~= nil
	--: is(but, Set(String))
	self.many, self.but = nil, but
	-- Creates a new table, because one that had 100,000 keys doesn't shrink.
	local keys, count = {}, 0
	--: is(keys, Set(String))
	for key in pairs(wanted) do keys[key], count = true, count + 1 end
	self.keys, self.count = keys, count
	-- The keys in the previous set are unknown.
	if was_many then return self.changes:record_change_to_all_keys() end
	for key in pairs(before) do
		if not wanted[key] then self.changes:record_change(key) end
	end
	for key in pairs(wanted) do
		if not before[key] then self.changes:record_change(key) end
	end
end

-- The selected keys, without order and without those in a set.
function Choice:get_selected_keys()
	self.changes:record_read("*")
	return self.keys
end

-- Selects exactly these keys.
function Choice:choose(chosen)
	--: is(chosen, List(String))
	--: returns()
	local wanted = {}
	--: is(wanted, Set(String))
	for _, key in ipairs(chosen) do wanted[key] = true end
	set_all(self, wanted)
end

-- The same for a selection that may include a set.
function Choice:take(some)
	--: is(some, Some)
	--: returns()
	set_all(self, {})
	self:choose(some.keys)
	local many = some.many
	if not many then return end
	for _, key in ipairs(some.but or {}) do self.but[key] = true end
	self.many, self.count = many, self.count + many.count - #(some.but or {})
	self.changes:record_change_to_all_keys()
end

-- Selects exactly these keys, and makes the first one active.
function Choice:select_only(chosen)
	--: is(chosen, List(String))
	--: returns()
	self:choose(chosen)
	self.from = chosen[1]
	self:activate(chosen[1])
end

function Choice:toggle(key)
	--: is(key, String)
	--: returns()
	self:set(key, not (self.keys[key] or is_of_many(self, key)))
	self.from = key
	self:activate(key)
end


M.Choice = Choice

return M
