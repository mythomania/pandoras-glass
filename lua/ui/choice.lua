-- Which items of a list are chosen, by key, and which of them is the active one: where the keys act. It knows no elements,
-- so any number of UIs can show the same one. Get one from ui.kept.
--
--   choice.changes: a key is written when it starts or stops being chosen or active; "active" when that may be another,
--     or has to be shown again
--   choice.count; choice.active, choice.from: nil if there is none. from: where a range begins.
--   A chosen key stays chosen while there is no such item, so one that comes back is as it was.
local changes = require("things.changes")
local elements = require("ui.elements")

local M = {}

local min, max = math.min, math.max

--: Saved = { keys = List(String), active = Optional(String), from = Optional(String) }
local Choice = {}
Choice.__index = Choice

function M.new(saved)
	--: is(saved, Optional(Saved))
	local keys, count = {}, 0
	--: is(keys, Map(String, Boolean))
	if saved then
		for _, key in ipairs(saved.keys) do keys[key], count = true, count + 1 end
	end
	return setmetatable({ keys = keys, count = count, active = saved and saved.active, from = saved and saved.from,
		asked = 0, changes = changes.new() }, Choice)
end

function Choice:out()
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(self.keys) do keys[#keys + 1] = key end
	table.sort(keys)
	local saved = { keys = keys, active = self.active, from = self.from }
	--: is(saved, Saved)
	return saved
end

function Choice:has(key)
	--: is(key, String)
	self.changes:read(key)
	return self.keys[key] == true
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
	if (self.keys[key] == true) == on then return end
	self.keys[key] = on or nil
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
	--: is(wanted, Map(String, Boolean))
	local before = self.keys
	-- A new table, as one that held 100,000 keys stays that large.
	local keys, count = {}, 0
	--: is(keys, Map(String, Boolean))
	for key in pairs(wanted) do keys[key], count = true, count + 1 end
	self.keys, self.count = keys, count
	for key in pairs(before) do
		if not wanted[key] then self.changes:wrote(key) end
	end
	for key in pairs(wanted) do
		if not before[key] then self.changes:wrote(key) end
	end
end

-- Those that are chosen, in no order.
function Choice:all()
	self.changes:read("*")
	return self.keys
end

-- Chooses these and no others.
function Choice:choose(chosen)
	--: is(chosen, List(String))
	local wanted = {}
	--: is(wanted, Map(String, Boolean))
	for _, key in ipairs(chosen) do wanted[key] = true end
	set_all(self, wanted)
end

-- The same, and the first of them is the active one.
function Choice:only(chosen)
	--: is(chosen, List(String))
	self:choose(chosen)
	self.from = chosen[1]
	self:activate(chosen[1])
end

function Choice:toggle(key)
	--: is(key, String)
	self:set(key, not self.keys[key])
	self.from = key
	self:activate(key)
end

-- From where the last choice was made to key, and nothing else.
function Choice:up_to(source, key)
	--: is(source, elements.Source)
	--: is(key, String)
	local a, b = source.index_of(self.from or key), source.index_of(key)
	local wanted = {}
	--: is(wanted, Map(String, Boolean))
	for i = min(a, b), max(a, b) do
		local k = source.key_at(i)
		if k then wanted[k] = true end
	end
	set_all(self, wanted)
	self:activate(key)
end

M.Choice = Choice

return M
