-- Keys in the order of a text, all or those whose text contains something: kept up to date from what changed, so that
-- one change among 100,000 doesn't mean looking at the others. It fits as the source of a view (ui.elements).
--
--   sorted.new(from, keys, words) -> sorted
--     from: object_store.change_tracking, which says when words or keys give something else
--     keys() -> all keys there are; words(key) -> what the key is found and sorted by, or nil if it is gone
--   sorted:count(text), sorted:key_at(text, index): of those whose words contain text, "" for all. Upper and lower case are
--     the same (only of ASCII letters). Any number of views can each ask for another text; those asked for last are quick.
--   sorted:index_of(text, key) -> index, there. If the key isn't there, the index of the one that took its place: it can be
--     one more than there are.
--   sorted.changes: "order" is written when something moves, comes or goes
local changes = require("object_store.change_tracking")
local texts = require("unicode.text_operations")

local M = {}

local floor = math.floor

-- With so many changes or fewer, each is moved for itself.
local FEW = 32

-- So many texts are remembered with what contains them.
local SEARCHES = 8

-- filed: under what words each key is sorted at the moment; those with the same words, by the key. gone: the same as it was, for
-- those that aren't there any more. all: every key in that order.
--: Filed = Map(String, String)
-- What contains a text. shown: in order. left: for keys that were shown and don't contain it any more, what they were filed
-- under then. stale: shown has to be made anew. used: larger for those asked for later.
--: Search = { wanted = String, shown = List(String), left = Filed, stale = Boolean, used = Number }

local Sorted = {}
Sorted.__index = Sorted

local function matches(wanted, words)
	--: is(wanted, String)
	--: is(words, String)
	--: returns(Boolean)
	return wanted == "" or words:find(wanted, 1, true) ~= nil
end

local function comes_before(words, key, other_words, other)
	--: is(words, String)
	--: is(key, String)
	--: is(other_words, String)
	--: is(other, String)
	--: returns(Boolean)
	if words == other_words then return key < other end
	return words < other_words
end

-- Where a key with these words is in a list, or would be.
local function place(filed, list, key, words)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(key, String)
	--: is(words, String)
	--: returns(Number)
	local low, high = 1, #list + 1
	while low < high do
		local middle = floor((low + high) / 2)
		local one = list[middle]
		if one and comes_before(filed[one] or "", one, words, key) then low = middle + 1 else high = middle end
	end
	return low
end

local function take(filed, list, key, words)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(key, String)
	--: is(words, String)
	--: returns()
	local at = place(filed, list, key, words)
	if list[at] == key then table.remove(list, at) end
end

local function put(filed, list, key, words)
	--: is(filed, Filed)
	--: is(list, List(String))
	--: is(key, String)
	--: is(words, String)
	--: returns()
	table.insert(list, place(filed, list, key, words), key)
end

-- Files key under its words of now, or as gone. Returns where it was and is filed; nil: nowhere.
local function file(self, key)
	--: is(self, Sorted)
	--: is(key, String)
	--: returns(Optional(String), Optional(String))
	local before, words = self.filed[key], self.words(key)
	local after = words and texts.fold(words)
	self.filed[key] = after
	if after then self.gone[key] = nil elseif before then self.gone[key] = before end
	for _, search in pairs(self.searches) do
		if after and matches(search.wanted, after) then search.left[key] = nil
		elseif before and matches(search.wanted, before) then search.left[key] = before end
	end
	return before, after
end

-- Whether its list has to be kept up to date by itself: all need no list of their own.
local function is_own(self, search)
	--: is(self, Sorted)
	--: is(search, Search)
	--: returns(Boolean)
	return not search.stale and search.shown ~= self.all
end

local function move(self, key)
	--: is(self, Sorted)
	--: is(key, String)
	--: returns()
	-- What is still filed the old way has to be found before it is filed anew.
	local before, words = self.filed[key], self.words(key)
	if before and words and texts.fold(words) == before then return end
	if before then
		take(self.filed, self.all, key, before)
		for _, search in pairs(self.searches) do
			if is_own(self, search) then take(self.filed, search.shown, key, before) end
		end
	end
	local _, after = file(self, key)
	if after then
		put(self.filed, self.all, key, after)
		for _, search in pairs(self.searches) do
			if is_own(self, search) and matches(search.wanted, after) then put(self.filed, search.shown, key, after) end
		end
	end
end

local function filter(self, wanted, among)
	--: is(self, Sorted)
	--: is(wanted, String)
	--: is(among, List(String))
	--: returns(List(String))
	local shown, filed = {}, self.filed
	--: is(shown, List(String))
	for _, key in ipairs(among) do
		if matches(wanted, filed[key] or "") then shown[#shown + 1] = key end
	end
	return shown
end

-- Takes keys out and puts those that there are back in, all in one go.
local function move_many(self, keys)
	--: is(self, Sorted)
	--: is(keys, List(String))
	--: returns()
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
	table.sort(fresh, function(a, b)
		--: is(a, String)
		--: is(b, String)
		return comes_before(filed[a] or "", a, filed[b] or "", b)
	end)
	local all, next_fresh = {}, 1
	--: is(all, List(String))
	for _, key in ipairs(self.all) do
		if not moved[key] then
			local text, other = filed[key] or "", fresh[next_fresh]
			while other and comes_before(filed[other] or "", other, text, key) do
				all[#all + 1] = other
				next_fresh = next_fresh + 1
				other = fresh[next_fresh]
			end
			all[#all + 1] = key
		end
	end
	for i = next_fresh, #fresh do all[#all + 1] = fresh[i] end
	self.all = all
	for _, search in pairs(self.searches) do search.stale = true end
end

-- From here on, any change makes the order one that has to be looked at again, when somebody next asks.
local function listen(self)
	--: is(self, Sorted)
	--: returns()
	self.version = self.from.version
	changes.track_reads(self.reader, function()
		self.from:record_read("*")
		return true
	end)
end

function M.new(from, keys, words)
	--: is(from, changes.ChangeLog)
	--: is(keys, Function({}, { List(String) }))
	--: is(words, Function({ String }, { Optional(String) }))
	--: returns(Sorted)
	local filed, gone, all, searches, noted = {}, {}, {}, {}, changes.create_change_log()
	--: is(filed, Filed)
	--: is(gone, Filed)
	--: is(all, List(String))
	--: is(searches, Map(String, Search))
	local self = setmetatable({ from = from, keys = keys, words = words, filed = filed, gone = gone, all = all, searches = searches,
		uses = 0, version = 0, changes = noted, reader = changes.create_change_reader(function() noted:record_change("order") end) }, Sorted)
	move_many(self, keys())
	listen(self)
	return self
end

-- Takes over what changed since the last time.
local function catch_up(self)
	--: is(self, Sorted)
	--: returns()
	if not self.reader.is_invalidated then return end
	local keys = self.from:list_changed_keys_since(self.version)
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

-- What contains text, as it is now. It isn't kept up to date for whoever holds it.
local function search_for(self, text)
	--: is(self, Sorted)
	--: is(text, String)
	--: returns(Search)
	self.changes:record_read("order")
	catch_up(self)
	local wanted = texts.fold(text)
	self.uses = self.uses + 1
	local known = self.searches[wanted]
	if known and not known.stale then
		known.used = self.uses
		return known
	end
	-- What contains it is among what contains a part of it, so going on typing only looks through what was found before.
	local among, count, oldest, used = self.all, 0, nil, self.uses
	--: is(oldest, Optional(String))
	for name, search in pairs(self.searches) do
		count = count + 1
		if search.used < used then oldest, used = name, search.used end
		if not search.stale and #search.shown < #among and wanted:find(search.wanted, 1, true) then among = search.shown end
	end
	local shown = wanted == "" and self.all or filter(self, wanted, among)
	if known then
		known.shown, known.stale, known.used = shown, false, self.uses
		return known
	end
	if count >= SEARCHES and oldest then self.searches[oldest] = nil end
	local left = {}
	--: is(left, Filed)
	local fresh = { wanted = wanted, shown = shown, left = left, stale = false, used = self.uses }
	--: is(fresh, Search)
	self.searches[wanted] = fresh
	return fresh
end

function Sorted:count(text)
	--: is(text, String)
	--: returns(Number)
	return #search_for(self, text).shown
end

function Sorted:key_at(text, index)
	--: is(text, String)
	--: is(index, Number)
	return search_for(self, text).shown[index]
end

function Sorted:index_of(text, key)
	--: is(text, String)
	--: is(key, String)
	--: returns(Number, Boolean)
	local search = search_for(self, text)
	local words = search.left[key] or self.gone[key] or self.filed[key]
	if not words then return 1, false end
	local at = place(self.filed, search.shown, key, words)
	return at, search.shown[at] == key
end

M.Sorted = Sorted

return M
