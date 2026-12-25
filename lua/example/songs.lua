-- Songs that are nowhere but in memory, for the example that is a page by itself, with no computer behind it and so without a store
-- (page/example/song_program.js). Everywhere else they are those of example.stored_songs. A thing that knows of no UI. Any number of them can
-- show the same songs.
--
--   songs.invented(count) -> a list of songs, the same each time
--   songs.new(list) -> songs
--   songs:get(id) -> song or nil; songs:ids()
--   songs:rename(id, title, history), songs:delete(ids, history) -> why not, for the person, or nil. history: the things.history
--     of whoever does it, or nil if it won't have to be taken back
--   songs:undo(history, redo) -> what was taken back or done again, or nil and why not: song_handing's Undone. Only values are compared here: what
--     somebody else has made the same is taken back, too
--   songs:source(most) -> the same for example.song_handing, with a history for each place. most: how much each may take, bytes
--   songs.changes: the id of a song is written when it is another one, gone or back
local asking = require("ui.asking")
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local handed_out = require("example.song_handed")
local handings = require("example.song_handing")
local histories = require("things.history")
local sorted = require("things.sorted")
local texts = require("unicode.texts")

local M = {}

local floor = math.floor

-- So many sets are remembered, those made last.
local SETS = 16
-- At most this many characters of a title are quoted.
local QUOTED = 24

local function quote(text)
	--: is(text, String)
	local first = texts.first(text, QUOTED)
	return "“" .. first .. (first ~= text and "…" or "") .. "”"
end

--: local Song = handed_out.Song

local Songs = {}
Songs.__index = Songs

function M.new(list)
	--: is(list, List(Song))
	local order, all, gone = {}, {}, {}
	--: is(order, List(String))
	--: is(all, Map(String, Song))
	--: is(gone, Map(String, Boolean))
	for i, song in ipairs(list) do order[i], all[song.id] = song.id, song end
	local sets = {}
	--: is(sets, Map(String, Map(String, Boolean)))
	return setmetatable({ order = order, all = all, gone = gone, sets = sets, made = 0, changes = changes.new() }, Songs)
end

-- These ids, or if they are many, a set of them.
local function some_of(self, ids)
	--: is(self, Songs)
	--: is(ids, List(String))
	if #ids <= handed_out.AMOUNTS.many then return { keys = ids, many = nil, but = nil } end
	local set = {}
	--: is(set, Map(String, Boolean))
	for _, id in ipairs(ids) do set[id] = true end
	self.made = self.made + 1
	local name = tostring(self.made)
	self.sets[name], self.sets[tostring(self.made - SETS)] = set, nil
	return { keys = {}, many = { name = name, count = #ids }, but = nil }
end
--: is_function(some_of, { Songs, List(String) }, { choices.Some })

local function in_set(self, name)
	--: is(self, Songs)
	--: is(name, String)
	local set = self.sets[name]
	return function(id) return set ~= nil and set[id] == true end
end
--: is_function(in_set, { Songs, String }, { Function({ String }, { Boolean }) })

function Songs:get(id)
	--: is(id, String)
	self.changes:read(id)
	return not self.gone[id] and self.all[id] or nil
end

function Songs:ids()
	local ids = {}
	--: is(ids, List(String))
	for _, id in ipairs(self.order) do
		if not self.gone[id] then ids[#ids + 1] = id end
	end
	return ids
end

local function set(self, keys, fields)
	--: is(self, Songs)
	--: is(keys, List(String))
	--: is(fields, histories.Fields)
	local title, gone = fields.title, fields.gone
	for _, id in ipairs(keys) do
		local song = self.all[id]
		if song and type(title) == "string" then
			local new = { id = id, title = title, artist = song.artist, seconds = song.seconds }
			--: is(new, Song)
			self.all[id] = new
		end
		if gone ~= nil then self.gone[id] = gone == true or nil end
		self.changes:wrote(id)
	end
end

local function change(self, history, says, keys, before, after)
	--: is(self, Songs)
	--: is(history, Optional(histories.History))
	--: is(says, String)
	--: is(keys, List(String))
	--: is(before, histories.Fields)
	--: is(after, histories.Fields)
	set(self, keys, after)
	local step = { says = says, changes = { { keys = keys, before = before, after = after } } }
	--: is(step, histories.Step)
	if history then history:did(step) end
end

function Songs:rename(id, title, history)
	--: is(id, String)
	--: is(title, String)
	--: is(history, Optional(histories.History))
	local song = self:get(id)
	if not song then return "This song has been deleted." end
	if title:find("%S") == nil then return "A song has to have a title." end
	if song.title == title then return nil end
	change(self, history, "rename " .. quote(song.title) .. " to " .. quote(title), { id }, { title = song.title },
		{ title = title })
	return nil
end
--: is_function(Songs.rename, { Songs, String, String, Optional(histories.History) }, { Optional(String) })

function Songs:delete(ids, history)
	--: is(ids, List(String))
	--: is(history, Optional(histories.History))
	local there = {}
	--: is(there, List(String))
	for _, id in ipairs(ids) do
		if self:get(id) then there[#there + 1] = id end
	end
	local first = self:get(there[1] or "")
	if not first then return "Nothing of what is chosen is in the list." end
	change(self, history, "delete " .. (#there == 1 and quote(first.title) or ("%d songs"):format(#there)), there, { gone = false },
		{ gone = true })
	return nil
end
--: is_function(Songs.delete, { Songs, List(String), Optional(histories.History) }, { Optional(String) })

-- Whether the song is as a step has left it, so that nobody else has changed it since.
local function is_as(self, id, fields)
	--: is(self, Songs)
	--: is(id, String)
	--: is(fields, histories.Fields)
	local song, gone = self.all[id], self.gone[id] == true
	if not song then return false end
	if fields.gone ~= nil then return fields.gone == gone end
	return not gone and song.title == fields.title
end

function Songs:undo(history, redo)
	--: is(history, histories.History)
	--: is(redo, Boolean)
	local step, ids, left = nil, {}, 0
	--: is(step, Optional(histories.Step))
	--: is(ids, List(String))
	if redo then step = history:forth() else step = history:back() end
	if not step then return nil, redo and "There is nothing to do again." or "There is nothing to take back." end
	local done = {}
	--: is(done, List(histories.Change))
	for _, one in ipairs(step.changes) do
		local from, to, keys = redo and one.before or one.after, redo and one.after or one.before, {}
		--: is(keys, List(String))
		for _, id in ipairs(one.keys) do
			if is_as(self, id, from) then keys[#keys + 1], ids[#ids + 1] = id, id else left = left + 1 end
		end
		if #keys > 0 then
			set(self, keys, to)
			local part = { keys = keys, before = one.before, after = one.after }
			--: is(part, histories.Change)
			done[#done + 1] = part
		end
	end
	if #ids == 0 then
		history:instead(redo, nil)
		return nil, "This has been changed since: " .. step.says
	end
	if left > 0 then history:instead(redo, { says = step.says, changes = done }) end
	return { says = step.says, some = some_of(self, ids), first = ids[1], left = handings.left(left, 0, 0) }, nil
end
--: is_function(Songs.undo, { Songs, histories.History, Boolean }, { Optional(handings.Undone), Optional(String) })

function Songs:source(most)
	--: is(most, Number)
	local shown = sorted.new(self.changes, function() return self:ids() end, function(id)
		local song = self:get(id)
		return song and song.title
	end)
	local places = {}
	--: is(places, Map(String, histories.History))
	local function history(place)
		--: is(place, String)
		local one = places[place] or histories.new(most, nil)
		places[place] = one
		return one
	end
	local function controls_of(text)
		--: is(text, String)
		return {
			count = function() return shown:count(text) end,
			key_at = function(i) return shown:key_at(text, i) end,
			index_of = function(id) return shown:index_of(text, id) end,
			name = function(id)
				local song = self:get(id)
				return song and song.title .. ", " .. song.artist or ""
			end,
		}
	end
	--: is_function(controls_of, { String }, { controls.Source })
	local function list_for(text)
		--: is(text, String)
		local all = controls_of(text)
		local now = asking.answers(all)
		return { count = all.count, key_at = all.key_at, index_of = all.index_of, is_done = function() return true end,
			step = now.step, between = now.between, next = now.next, among = now.among }
	end
	--: is_function(list_for, { String }, { handings.Listed })
	local source = {
		get = function(id) return self:get(id) end,
		list = list_for,
		rename = function(place, id, title, ended) ended(self:rename(id, title, history(place))) end,
		delete = function(place, text, some, ended)
			local list, many, ids = list_for(text), some.many, some.keys
			if many then
				local wanted, is_in = {}, in_set(self, many.name)
				--: is(wanted, Map(String, Boolean))
				for i = 1, list.count() do
					local id = list.key_at(i)
					if id and is_in(id) then wanted[id] = true end
				end
				for _, id in ipairs(some.but or {}) do wanted[id] = nil end
				for _, id in ipairs(ids) do wanted[id] = true end
				ids = {}
				for id in pairs(wanted) do ids[#ids + 1] = id end
			end
			ended(self:delete(list.among(ids), history(place)))
		end,
		all = function(text) return some_of(self, asking.answers(controls_of(text)).all()) end,
		which = function(name) return in_set(self, name) end,
		undo = function(place, redo, ended)
			local undone, why = self:undo(history(place), redo)
			ended(why, undone)
		end,
		says = function(place)
			local back, forth = history(place):says()
			return back, forth
		end,
	}
	--: is(source, handings.Source)
	return source
end
--: is_function(Songs.source, { Songs, Number }, { handings.Source })

local FIRST = { "Blue", "Night", "Slow", "Paper", "Glass", "Winter", "Golden", "Lost", "Silent", "Electric", "Salt", "Northern" }
local SECOND = { "River", "Train", "Garden", "Letters", "Machine", "Harbor", "Mirrors", "Sunday", "Orchard", "Signal", "Lanterns" }
local ARTISTS = { "Mara Lind", "The Oaks", "Yuki Arai", "Tomas Reyes", "Field & Wire", "Ada Moss", "Low Tide", "Ines Okafor" }

function M.invented(count)
	--: is(count, Number)
	local list = {}
	--: is(list, List(Song))
	for i = 1, count do
		local k = i * 7919
		list[i] = { id = "s" .. i, seconds = 90 + k % 300, artist = ARTISTS[floor(k / 5) % #ARTISTS + 1] or "",
			title = (FIRST[k % #FIRST + 1] or "") .. " " .. (SECOND[floor(k / 12) % #SECOND + 1] or "") .. " " .. i }
	end
	return list
end

M.Songs = Songs

return M
