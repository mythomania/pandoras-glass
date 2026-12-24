-- Songs, for the examples: a thing that knows of no UI. Any number of them can show the same songs.
--
--   songs.invented(count) -> a list of songs, the same each time
--   songs.new(list, history) -> songs. history: a things.history, or nil if nothing has to be taken back
--   songs:restore(saved): what out() gave, for the same list
--   songs:get(id) -> song or nil; songs:ids()
--   songs:rename(id, title), songs:delete(ids)
--   songs:says() -> what undo would take back and redo would do again, or nil; songs:undo(redo) -> the ids that changed
--   songs:out() -> what is different from the list, as plain data. The history isn't in it
--   songs.changes: the id of a song is written when it is another one, gone or back
local changes = require("things.changes")
local histories = require("things.history")
local utf8 = require("unicode.utf8")

local M = {}

local floor = math.floor

-- At most this many characters of a title are quoted.
local QUOTED = 24

local function quote(text)
	--: is(text, String)
	local _, starts = utf8.decode(text)
	local past = starts[QUOTED + 1]
	return "“" .. (past and past < #text and text:sub(1, past) .. "…" or text) .. "”"
end

--: Song = { id = String, title = String, artist = String, seconds = Number }
--: Saved = { titles = Map(String, String), gone = List(String) }

local Songs = {}
Songs.__index = Songs

function M.new(list, history)
	--: is(list, List(Song))
	--: is(history, Optional(histories.History))
	local order, all, gone, titles = {}, {}, {}, {}
	--: is(order, List(String))
	--: is(all, Map(String, Song))
	--: is(gone, Map(String, Boolean))
	--: is(titles, Map(String, String))
	for i, song in ipairs(list) do order[i], all[song.id] = song.id, song end
	return setmetatable({ order = order, all = all, gone = gone, titles = titles, history = history, changes = changes.new() },
		Songs)
end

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
			self.all[id], self.titles[id] = new, title
		end
		if gone ~= nil then self.gone[id] = gone == true or nil end
		self.changes:wrote(id)
	end
end

local function change(self, says, keys, before, after)
	--: is(self, Songs)
	--: is(says, String)
	--: is(keys, List(String))
	--: is(before, histories.Fields)
	--: is(after, histories.Fields)
	set(self, keys, after)
	local history = self.history
	local step = { says = says, changes = { { keys = keys, before = before, after = after } } }
	--: is(step, histories.Step)
	if history then history:did(step) end
end

function Songs:restore(saved)
	--: is(saved, Saved)
	for id, title in pairs(saved.titles) do set(self, { id }, { title = title }) end
	set(self, saved.gone, { gone = true })
end

function Songs:rename(id, title)
	--: is(id, String)
	--: is(title, String)
	local song = self:get(id)
	if not song or song.title == title then return end
	change(self, "rename " .. quote(song.title) .. " to " .. quote(title), { id }, { title = song.title },
		{ title = title })
end

function Songs:delete(ids)
	--: is(ids, List(String))
	local first = self:get(ids[1] or "")
	if not first then return end
	change(self, "delete " .. (#ids == 1 and quote(first.title) or #ids .. " songs"), ids, { gone = false },
		{ gone = true })
end

function Songs:says()
	local history = self.history
	if not history then return nil, nil end
	return history:says()
end
--: is_function(Songs.says, { Songs }, { Optional(String), Optional(String) })

function Songs:undo(redo)
	--: is(redo, Boolean)
	local ids, history = {}, self.history
	--: is(ids, List(String))
	if not history then return ids end
	local step = nil
	--: is(step, Optional(histories.Step))
	if redo then step = history:forth() else step = history:back() end
	for _, one in ipairs(step and step.changes or {}) do
		set(self, one.keys, redo and one.after or one.before)
		for _, id in ipairs(one.keys) do ids[#ids + 1] = id end
	end
	return ids
end

function Songs:out()
	local titles, gone = {}, {}
	--: is(titles, Map(String, String))
	--: is(gone, List(String))
	for id, title in pairs(self.titles) do titles[id] = title end
	for id in pairs(self.gone) do gone[#gone + 1] = id end
	table.sort(gone)
	local saved = { titles = titles, gone = gone }
	--: is(saved, Saved)
	return saved
end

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
