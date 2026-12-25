-- The songs as they are handed out (example.song_handed), and what belongs to each place where somebody uses them: a history
-- of its own, and what is open there.
--
--   handing.new({ songs, most, saved }) -> handing. songs: example.songs', before they are restored, so that it's known where
--     those were that are deleted. most: how much the history of a place may take, bytes. saved: what out() gave some time, or nil
--   handing.handed: what is handed out, song_handed.Handed
--   handing:let_in(place): from now on something can be done there. Whoever names another place is refused
--   handing:let_out(place): what belongs to it is forgotten
--   handing:places() -> list; handing:open(place, window) -> form, saved: what kept.save was given last, or "list" and nil
--   handing:out() -> plain data, to be kept together with the songs
--   handing.changes: "kept" is written when something else is open somewhere
local asking = require("ui.asking")
local changes = require("things.changes")
local controls = require("ui.control")
local handed_out = require("example.song_handed")
local histories = require("things.history")
local keeping = require("ui.kept")
local sorted = require("things.sorted")
local songs_of = require("example.songs")

local M = {}

-- What is open is remembered of so many windows of a place, those used last. A browser doesn't say that one won't come back.
local WINDOWS = 16
-- So many parts of lists are remembered, as a window asks for the same one for each song.
local PARTS = 32

--: Open = { form = String, saved = keeping.Saved, used = Number }
--: Place = { history = histories.History, windows = Map(String, Open), undone = Optional(songs_of.Undone) }
--: SavedPlace = { history = histories.Saved, windows = Map(String, Open) }
--: Saved = Map(String, SavedPlace)
--: Options = { songs = songs_of.Songs, most = Number, saved = Optional(Saved) }

local Handing = {}
Handing.__index = Handing

local function told(ended, why)
	--: is(ended, handed_out.End)
	--: is(why, Optional(String))
	if why then ended({ is = "refused", why = why }) else ended({ is = "done" }) end
end

local function place_of(places, name)
	--: is(places, Map(String, Place))
	--: is(name, String)
	return places[name] or error("nobody was let in there", 0)
end

local function place(most, saved)
	--: is(most, Number)
	--: is(saved, Optional(SavedPlace))
	local windows = {}
	--: is(windows, Map(String, Open))
	for name, one in pairs(saved and saved.windows or {}) do windows[name] = one end
	local new = { history = histories.new(most, saved and saved.history), windows = windows }
	--: is(new, Place)
	return new
end

local function songs_handed(songs, places)
	--: is(songs, songs_of.Songs)
	--: is(places, Map(String, Place))
	local shown = sorted.new(songs.changes, function() return songs:ids() end, function(id)
		local song = songs:get(id)
		return song and song.title
	end)
	local function list(text)
		--: is(text, String)
		local source = {
			count = function() return shown:count(text) end,
			key_at = function(i) return shown:key_at(text, i) end,
			index_of = function(id) return shown:index_of(text, id) end,
			name = function(id)
				local song = songs:get(id)
				return song and song.title .. ", " .. song.artist or ""
			end,
		}
		--: is(source, controls.Source)
		return asking.answers(source)
	end
	--: is_function(list, { String }, { asking.Now })
	local function found(id, index)
		--: is(id, Optional(String))
		--: is(index, Number)
		if not id then return nil end
		local one = { id = id, index = index }
		--: is(one, handed_out.Found)
		return one
	end
	--: is_function(found, { Optional(String), Number }, { Optional(handed_out.Found) })

	local parts, count, version = {}, 0, songs.changes.version
	--: is(parts, Map(String, Map(Number, handed_out.Part)))
	local handed = {
		count = function(text) return shown:count(text) end,
		part = function(text, n)
			-- It says that somebody wants to know when any song is another one.
			shown:count(text)
			if count >= PARTS or version ~= songs.changes.version then parts, count, version = {}, 0, songs.changes.version end
			local of = parts[text] or {}
			--: is(of, Map(Number, handed_out.Part))
			local known = of[n]
			if known then return known end
			local songs_there = {}
			--: is(songs_there, List(handed_out.Song))
			local part = { is = "here", songs = songs_there }
			--: is(part, handed_out.Part)
			changes.aside(function()
				for i = (n - 1) * handed_out.PART + 1, n * handed_out.PART do
					local id = shown:key_at(text, i)
					local song = id and songs:get(id)
					if not song then break end
					songs_there[#songs_there + 1] = song
				end
				return true
			end)
			of[n], parts[text], count = part, of, count + 1
			return part
		end,
		where = function(text, id)
			local index, there = shown:index_of(text, id)
			return { is = "here", index = index, there = there }
		end,
		get = function(id)
			local song = songs:get(id)
			if song then return { is = "here", song = song } end
			return { is = "gone" }
		end,
		says = function(name)
			local back, forth = place_of(places, name).history:says()
			return { is = "here", back = back, forth = forth }
		end,
		step = function(text, from, by, f)
			local id, index = list(text).step(from, by)
			f(found(id, index))
		end,
		between = function(text, a, b, f) f(list(text).between(a, b)) end,
		all = function(text, f) f(list(text).all()) end,
		next = function(text, begins, from, later, f)
			local id, index = list(text).next(begins, from, later)
			f(found(id, index))
		end,
		among = function(text, ids, f) f(list(text).among(ids)) end,
		took = function(name, text, f)
			local undone = place_of(places, name).undone
			local first = undone and undone.ids[1]
			if not undone or not first then return f(nil) end
			local index, there = shown:index_of(text, first)
			f({ says = undone.says, ids = undone.ids, left = undone.left, index = index, there = there, gone = songs:get(first) == nil })
		end,
		rename = function(name, id, title, ended) told(ended, songs:rename(id, title, place_of(places, name).history)) end,
		delete = function(name, text, ids, ended)
			local history, there = place_of(places, name).history, list(text).among(ids)
			told(ended, #there > 0 and songs:delete(there, history) or #there == 0 and "Nothing of what is chosen is in the list." or nil)
		end,
		undo = function(name, redo, ended)
			local at = place_of(places, name)
			local undone, why = songs:undo(at.history, redo)
			at.undone = undone
			told(ended, why)
		end,
	}
	--: is(handed, handed_out.Songs)
	return handed
end
--: is_function(songs_handed, { songs_of.Songs, Map(String, Place) }, { handed_out.Songs })

local function kept_handed(places, noted)
	--: is(places, Map(String, Place))
	--: is(noted, changes.Changes)
	local handed = {
		saved = function(name, window)
			noted:read("kept")
			local open = place_of(places, name).windows[window]
			return { is = "here", form = open and open.form or "list", open = open and open.saved }
		end,
		save = function(name, window, form, saved)
			local windows = place_of(places, name).windows
			local count, oldest, used, newest = 0, nil, math.huge, 0
			--: is(oldest, Optional(String))
			for other, open in pairs(windows) do
				if other ~= window then
					count, newest = count + 1, math.max(newest, open.used)
					if open.used < used then oldest, used = other, open.used end
				end
			end
			if count >= WINDOWS and oldest then windows[oldest] = nil end
			windows[window] = { form = form == "tiles" and form or "list", saved = saved, used = newest + 1 }
			noted:wrote("kept")
		end,
	}
	--: is(handed, handed_out.Kept)
	return handed
end
--: is_function(kept_handed, { Map(String, Place), changes.Changes }, { handed_out.Kept })

function M.new(o)
	--: is(o, Options)
	local places, noted = {}, changes.new()
	--: is(places, Map(String, Place))
	for name, saved in pairs(o.saved or {}) do places[name] = place(o.most, saved) end
	local handed = { songs = songs_handed(o.songs, places), kept = kept_handed(places, noted) }
	--: is(handed, handed_out.Handed)
	return setmetatable({ handed = handed, by_name = places, most = o.most, changes = noted }, Handing)
end

function Handing:let_in(name)
	--: is(name, String)
	if not self.by_name[name] then self.by_name[name] = place(self.most, nil) end
end

function Handing:let_out(name)
	--: is(name, String)
	self.by_name[name] = nil
end

function Handing:places()
	local names = {}
	--: is(names, List(String))
	for name in pairs(self.by_name) do names[#names + 1] = name end
	table.sort(names)
	return names
end

function Handing:open(name, window)
	--: is(name, String)
	--: is(window, String)
	local open = place_of(self.by_name, name).windows[window]
	return open and open.form or "list", open and open.saved
end
--: is_function(Handing.open, { Handing, String, String }, { String, Optional(keeping.Saved) })

function Handing:out()
	local all = {}
	--: is(all, Saved)
	for name, one in pairs(self.by_name) do
		local windows = {}
		--: is(windows, Map(String, Open))
		for window, open in pairs(one.windows) do windows[window] = open end
		local saved = { history = one.history:out(), windows = windows }
		--: is(saved, SavedPlace)
		all[name] = saved
	end
	return all
end
--: is_function(Handing.out, { Handing }, { Saved })

M.Handing = Handing

return M
