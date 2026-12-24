-- Keys in the order of a text, all or those whose text contains something: kept up to date from what changed, so that
-- one change among 100,000 doesn't mean looking at the others. It fits as the source of a view (ui.elements).
--
--   sorted.new(from, keys, words) -> sorted
--     from: things.changes, which says when words or keys give something else
--     keys() -> all keys there are; words(key) -> what the key is found and sorted by, or nil if it is gone
--   sorted:find(text): shows only what contains text; upper and lower case are the same (only of ASCII letters)
--   sorted:looks_for() -> that text, "" for all
--   sorted:count(); sorted:key_at(index)
--   sorted:index_of(key) -> index, there. If the key isn't there, the index of the one that took its place: it can be one
--     more than there are.
--   sorted.changes: "order" is written when something moves, comes or goes
local changes = require("things.changes")

local M = {}

local floor = math.floor

-- With so many changes or fewer, each is moved for itself.
local FEW = 32

-- filed: under what each key is sorted at the moment, its words and then itself. gone: for those that were shown and
-- aren't any more, the same as it was then. all: every key in that order; shown: those that match.
--: Filed = Map(String, String)

local Sorted = {}
Sorted.__index = Sorted

local function matches(self, key, text)
	--: is(self, Sorted)
	--: is(key, String)
	--: is(text, String)
	if self.wanted == "" then return true end
	local _, last = text:find(self.wanted, 1, true)
	return last ~= nil and last < #text - #key
end

-- Where a text is in a list, or would be.
local function place(filed, list, text)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(text, String)
	local low, high = 1, #list + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local key = list[middle]
		if key and (filed[key] or "") < text then low = middle + 1 else high = middle end
	end
	return low
end

local function take(filed, list, key, text)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(key, String)
	--: is(text, String)
	local at = place(filed, list, text)
	if list[at] == key then table.remove(list, at) end
end

local function put(filed, list, key, text)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(key, String)
	--: is(text, String)
	table.insert(list, place(filed, list, text), key)
end

-- Files key under its words of now, or as gone. Returns where it was and is filed; nil: nowhere.
local function file(self, key)
	--: is(self, Sorted)
	--: is(key, String)
	local before, words = self.filed[key], self.words(key)
	local after = words and words:lower() .. "\0" .. key
	self.filed[key] = after
	if after and matches(self, key, after) then self.gone[key] = nil
	elseif before and (not after or matches(self, key, before)) then self.gone[key] = before end
	return before, after
end
--: is_function(file, { Sorted, String }, { Optional(String), Optional(String) })

local function move(self, key)
	--: is(self, Sorted)
	--: is(key, String)
	-- What is still filed the old way has to be found before it is filed anew.
	local before, words = self.filed[key], self.words(key)
	if before and words and words:lower() .. "\0" .. key == before then return end
	if before then
		take(self.filed, self.all, key, before)
		take(self.filed, self.shown, key, before)
	end
	local _, after = file(self, key)
	if after then
		put(self.filed, self.all, key, after)
		if matches(self, key, after) then put(self.filed, self.shown, key, after) end
	end
end

local function filter(self, among)
	--: is(self, Sorted)
	--: is(among, List(String))
	local shown, filed = {}, self.filed
	--: is(shown, List(String))
	for _, key in ipairs(among) do
		if matches(self, key, filed[key] or "") then shown[#shown + 1] = key end
	end
	self.shown = shown
end

-- Takes keys out and puts those that there are back in, all in one go.
local function move_many(self, keys)
	--: is(self, Sorted)
	--: is(keys, List(String))
	local moved, fresh, filed = {}, {}, self.filed
	--: is(moved, Map(String, Boolean))
	--: is(fresh, List(String))
	for _, key in ipairs(keys) do
		if not moved[key] then
			moved[key] = true
			local _, after = file(self, key)
			if after then fresh[#fresh + 1] = key end
		end
	end
	table.sort(fresh, function(a, b) return (filed[a] or "") < (filed[b] or "") end)
	local all, next_fresh = {}, 1
	--: is(all, List(String))
	for _, key in ipairs(self.all) do
		if not moved[key] then
			local text, other = filed[key] or "", fresh[next_fresh]
			while other and (filed[other] or "") < text do
				all[#all + 1] = other
				next_fresh = next_fresh + 1
				other = fresh[next_fresh]
			end
			all[#all + 1] = key
		end
	end
	for i = next_fresh, #fresh do all[#all + 1] = fresh[i] end
	self.all = all
	filter(self, all)
end

-- From here on, any change makes the order one that has to be looked at again, when somebody next asks.
local function listen(self)
	--: is(self, Sorted)
	self.version = self.from.version
	changes.reading(self.reader, function()
		self.from:read("*")
		return true
	end)
end

function M.new(from, keys, words)
	--: is(from, changes.Changes)
	--: is(keys, Function({}, { List(String) }))
	--: is(words, Function({ String }, { Optional(String) }))
	local filed, gone, all, shown, noted = {}, {}, {}, {}, changes.new()
	--: is(filed, Filed)
	--: is(gone, Filed)
	--: is(all, List(String))
	--: is(shown, List(String))
	local self = setmetatable({ from = from, keys = keys, words = words, filed = filed, gone = gone, all = all, shown = shown,
		wanted = "", version = 0, changes = noted, reader = changes.reader(function() noted:wrote("order") end) }, Sorted)
	move_many(self, keys())
	listen(self)
	return self
end

-- Takes over what changed since the last time.
local function catch_up(self)
	--: is(self, Sorted)
	if not self.reader.changed then return end
	local keys = self.from:since(self.version)
	listen(self)
	if keys and #keys <= FEW then
		for _, key in ipairs(keys) do move(self, key) end
	elseif keys then
		move_many(self, keys)
	else
		-- Nobody knows any more what changed: all that there was and that there is.
		local every = self.keys()
		for _, key in ipairs(self.all) do every[#every + 1] = key end
		move_many(self, every)
	end
end

function Sorted:find(text)
	--: is(text, String)
	text = text:lower()
	if text == self.wanted then return end
	catch_up(self)
	-- Going on typing only looks through what was found before.
	local among = self.wanted ~= "" and text:sub(1, #self.wanted) == self.wanted and self.shown or self.all
	self.wanted = text
	filter(self, among)
	-- Those that are there but were left out by the last search were shown in another list than this one.
	for key in pairs(self.gone) do
		if self.filed[key] then self.gone[key] = nil end
	end
	self.changes:wrote("order")
end

function Sorted:looks_for()
	self.changes:read("order")
	return self.wanted
end

function Sorted:count()
	self.changes:read("order")
	catch_up(self)
	return #self.shown
end

function Sorted:key_at(index)
	--: is(index, Number)
	self.changes:read("order")
	catch_up(self)
	return self.shown[index]
end

function Sorted:index_of(key)
	--: is(key, String)
	self.changes:read("order")
	catch_up(self)
	local text = self.gone[key] or self.filed[key]
	if not text then return 1, false end
	local at = place(self.filed, self.shown, text)
	return at, self.shown[at] == key
end

M.Sorted = Sorted

return M
