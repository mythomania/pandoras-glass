-- Songs, for the examples: a thing that knows of no UI. Any number of them can show the same songs.
--
--   songs.invented(count) -> a list of songs, the same each time
--   songs.new(list) -> songs
--   songs:restore(saved): what out() gave, for the same list
--   songs:get(id) -> song or nil; songs:ids()
--   songs:rename(id, title, history), songs:delete(ids, history) -> why not, for the person, or nil. history: the things.history
--     of whoever does it, or nil if it won't have to be taken back
--   songs:undo(history, redo) -> what was taken back or done again, or nil and why not: { says, ids: those that changed, left: how
--     many it left as they are, as somebody else has changed them since }
--   songs:out() -> what is different from the list, as plain data. No history is in it
--   songs.changes: the id of a song is written when it is another one, gone or back
local changes = require("things.changes")
local handed_out = require("example.song_handed")
local histories = require("things.history")
local texts = require("unicode.texts")

local M = {}

local floor = math.floor

-- At most this many characters of a title are quoted.
local QUOTED = 24

local function quote(text)
	--: is(text, String)
	local first = texts.first(text, QUOTED)
	return "“" .. first .. (first ~= text and "…" or "") .. "”"
end

--: local Song = handed_out.Song
--: Saved = { titles = Map(String, String), gone = List(String) }
--: Undone = { says = String, ids = List(String), left = Number }

local Songs = {}
Songs.__index = Songs

function M.new(list)
	--: is(list, List(Song))
	local order, all, gone, titles = {}, {}, {}, {}
	--: is(order, List(String))
	--: is(all, Map(String, Song))
	--: is(gone, Map(String, Boolean))
	--: is(titles, Map(String, String))
	for i, song in ipairs(list) do order[i], all[song.id] = song.id, song end
	return setmetatable({ order = order, all = all, gone = gone, titles = titles, changes = changes.new() }, Songs)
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

function Songs:restore(saved)
	--: is(saved, Saved)
	for id, title in pairs(saved.titles) do set(self, { id }, { title = title }) end
	set(self, saved.gone, { gone = true })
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
	if not first then return "There is nothing of that any more." end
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
	return { says = step.says, ids = ids, left = left }, nil
end
--: is_function(Songs.undo, { Songs, histories.History, Boolean }, { Optional(Undone), Optional(String) })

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
