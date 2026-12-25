-- Which items of a list are chosen, by key, and which of them is the active one: where the keys act. It knows no elements,
-- so any number of UIs can show the same one. Get one from ui.kept.
--
--   choice.changes: a key is written when it starts or stops being chosen or active; "active" when that may be another,
--     or has to be shown again
--   choice.count; choice.active, choice.from: nil if there is none. from: where a range begins.
--   A chosen key stays chosen while there is no such item, so one that comes back is as it was.
--   What is too many to be listed is chosen as a set, by a name that whoever has the items gave it, and what isn't chosen of it: choice.many,
--     choice.but. choice.is_in(name, key) says whether a key is in it; whoever takes such sets has to put it there
local changes = require("things.changes")

local M = {}

-- name: what whoever has the items calls it. count: how many are in it
--: Many = { name = String, count = Number }
-- many: with that, keys are what is chosen beside it, and but what isn't, though it's in it
--: Some = { keys = List(String), many = Optional(Many), but = Optional(List(String)) }
--: Saved = { keys = List(String), many = Optional(Many), but = Optional(List(String)), active = Optional(String), from = Optional(String) }
local Choice = {}
Choice.__index = Choice

local function everything(_, _) return true end
--: is_function(everything, { String, String }, { Boolean })

function M.new(saved)
	--: is(saved, Optional(Saved))
	local keys, but, many = {}, {}, saved and saved.many
	--: is(keys, Set(String))
	--: is(but, Set(String))
	local count = many and many.count or 0
	if saved then
		for _, key in ipairs(saved.keys) do keys[key], count = true, count + 1 end
		for _, key in ipairs(many and saved.but or {}) do but[key], count = true, count - 1 end
	end
	return setmetatable({ keys = keys, many = many, but = but, count = count, active = saved and saved.active, from = saved and saved.from,
		asked = 0, changes = changes.new(), is_in = everything }, Choice)
end

local function sorted(set)
	--: is(set, Set(String))
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(set) do keys[#keys + 1] = key end
	table.sort(keys)
	return keys
end
--: is_function(sorted, { Set(String) }, { List(String) })

function Choice:out()
	local many = self.many
	local saved = { keys = sorted(self.keys), many = many, but = many and sorted(self.but), active = self.active, from = self.from }
	--: is(saved, Saved)
	return saved
end

-- What is chosen, in the order of the keys, without looking for what is in the set.
function Choice:some()
	self.changes:read("*")
	local some = { keys = sorted(self.keys), many = self.many, but = self.many and sorted(self.but) }
	--: is(some, Some)
	return some
end

local function is_of_many(self, key)
	--: is(self, Choice)
	--: is(key, String)
	local many = self.many
	return many ~= nil and not self.but[key] and self.is_in(many.name, key)
end

function Choice:has(key)
	--: is(key, String)
	self.changes:read(key)
	return self.keys[key] == true or is_of_many(self, key)
end

function Choice:is_active(key)
	--: is(key, String)
	self.changes:read(key)
	return self.active == key
end

-- The active one, and a number that is another each time it has to be brought into view.
function Choice:the_active()
	self.changes:read("active")
	return self.active, self.asked
end

function Choice:set(key, on)
	--: is(key, String)
	--: is(on, Boolean)
	if (self.keys[key] == true or is_of_many(self, key)) == on then return end
	if on and self.but[key] then self.but[key] = nil
	else
		if self.many and not on and not self.keys[key] then self.but[key] = true end
		self.keys[key] = on or nil
	end
	self.count = self.count + (on and 1 or -1)
	self.changes:wrote(key)
end

-- Makes key the active one and brings it into view.
function Choice:activate(key)
	--: is(key, Optional(String))
	local before = self.active
	self.active, self.asked = key, self.asked + 1
	if before ~= key then
		if before then self.changes:wrote(before) end
		if key then self.changes:wrote(key) end
	end
	self.changes:wrote("active")
end

-- Chooses the keys in wanted and no others.
local function set_all(self, wanted)
	--: is(self, Choice)
	--: is(wanted, Set(String))
	local before, but, was_many = self.keys, {}, self.many ~= nil
	--: is(but, Set(String))
	self.many, self.but = nil, but
	-- A new table, as one that held 100,000 keys stays that large.
	local keys, count = {}, 0
	--: is(keys, Set(String))
	for key in pairs(wanted) do keys[key], count = true, count + 1 end
	self.keys, self.count = keys, count
	-- Which those were isn't known here.
	if was_many then return self.changes:wrote_much() end
	for key in pairs(before) do
		if not wanted[key] then self.changes:wrote(key) end
	end
	for key in pairs(wanted) do
		if not before[key] then self.changes:wrote(key) end
	end
end

-- Those that are chosen, in no order, without what is chosen as a set.
function Choice:all()
	self.changes:read("*")
	return self.keys
end

-- Chooses these and no others.
function Choice:choose(chosen)
	--: is(chosen, List(String))
	local wanted = {}
	--: is(wanted, Set(String))
	for _, key in ipairs(chosen) do wanted[key] = true end
	set_all(self, wanted)
end

-- The same with what can be a set.
function Choice:take(some)
	--: is(some, Some)
	set_all(self, {})
	self:choose(some.keys)
	local many = some.many
	if not many then return end
	for _, key in ipairs(some.but or {}) do self.but[key] = true end
	self.many, self.count = many, self.count + many.count - #(some.but or {})
	self.changes:wrote_much()
end

-- Chooses these and no others, and the first of them is the active one.
function Choice:only(chosen)
	--: is(chosen, List(String))
	self:choose(chosen)
	self.from = chosen[1]
	self:activate(chosen[1])
end

function Choice:toggle(key)
	--: is(key, String)
	self:set(key, not (self.keys[key] or is_of_many(self, key)))
	self.from = key
	self:activate(key)
end


M.Choice = Choice

return M
