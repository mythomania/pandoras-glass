-- The songs as they are handed out (example.song_handed), and what belongs to each place where somebody uses them: what was done
-- there, to be taken back, and what is open there.
--
--   handing.new({ songs, opened, storing }) -> handing. songs: where they are, a Source: example.stored_songs or example.songs.
--     opened: what remembers what is open for the next start, an Opened (example.song_opened), or nil. storing() -> what the person has to
--     know about it right now, or nil; how far a large change is that is under way, or nil; and the place where that was made. Without it there is nothing to know
--   handing:of(place) -> what is handed out there, song_handed.Handed: whoever has it does all in that place and in no other.
--     From now on, that place is one of places()
--   handing:let_out(place): what is open there is forgotten. What was handed out there must not be used any more
--   handing:places() -> list; handing:open(place, window) -> form, saved: what kept.save was given last, or "list" and nil
--   handing:windows(place) -> the names of those of which something is remembered
--   handing.changes: "kept" is written when something else is open somewhere
local changes = require("things.changes")
local choices = require("ui.choice")
local handed_out = require("example.song_handed")
local keeping = require("ui.kept")

local M = {}

-- What is open is remembered of so many windows of a place, those used last. A browser doesn't say that one won't come back.
local WINDOWS = 16
-- So many parts of lists are remembered, as a window asks for the same one for each song.
local PARTS = 32

-- The songs whose title contains a text, in the order of their titles. Until is_done, more can come. step and next also give the index.
--: Listed = { count = Function({}, { Number }), key_at = Function({ Number }, { Optional(String) }), index_of = Function({ String }, { Optional(Number), Boolean }), is_done = Function({}, { Boolean }),
--:     step = Function({ Optional(String), Number }, { Optional(String), Number }), between = Function({ String, String }, { List(String) }),
--:     next = Function({ String, Optional(String), Boolean }, { Optional(String), Number }), among = Function({ List(String) }, { List(String) }) }
-- some: those that look different now. first: one of them, if there are any. left: what it left as it is, and why, for the person
--: Undone = { says = String, some = choices.Some, first = Optional(String), left = Optional(String) }
-- Why it wasn't done, for the person, or nil
--: Ended = Function({ Optional(String) }, {})
-- Changes are done by a place, which can take back what was done there and nothing else; the last argument hears how one ended, now or later.
-- delete(place, text, some, ended): what of that is in the list for that text when it's done. says: what undo would take back there, and redo do again
-- all(text): what is in that list now; sets have names that mean something only to this source. which(name) -> whether an id is in it
--: Source = { get = Function({ String }, { Optional(handed_out.Song) }), list = Function({ String }, { Listed }),
--:     rename = Function({ String, String, String, Ended }, {}), delete = Function({ String, String, choices.Some, Ended }, {}),
--:     all = Function({ String }, { choices.Some }), which = Function({ String }, { Function({ String }, { Boolean }) }),
--:     undo = Function({ String, Boolean, Function({ Optional(String), Optional(Undone) }, {}) }, {}), says = Function({ String }, { Optional(String), Optional(String) }) }

--: Open = { form = String, saved = keeping.Saved, used = Number }
-- all() -> by place, and there by window
--: Opened = { all = Function({}, { Map(String, Map(String, Open)) }), put = Function({ String, String, Open }, {}), forget = Function({ String, String }, {}) }
--: Storing = Function({}, { Optional(String), Optional(Number), Optional(String) })
-- undoing: how many steps there haven't ended yet. asked: what waits for them
--: Place = { name = String, windows = Map(String, Open), undone = Optional(Undone), undoing = Number, asked = List(Function({}, {})) }
--: Options = { songs = Source, opened = Optional(Opened), storing = Optional(Storing) }

local Handing = {}
Handing.__index = Handing

-- What undo left as it is, for the person, or nil. changed, deleted: how many somebody has changed or deleted since. same: how many somebody
-- else has changed in the same way, so that they stay like that
function M.left(changed, deleted, same)
	--: is(changed, Number)
	--: is(deleted, Number)
	--: is(same, Number)
	local parts = {}
	--: is(parts, List(String))
	local function say(count, one, several)
		--: is(count, Number)
		--: is(one, String)
		--: is(several, String)
		if count > 0 then parts[#parts + 1] = count == 1 and "one " .. one or ("%d "):format(count) .. several end
	end
	say(changed, "of these has been changed since and stays as it is", "of these have been changed since and stay as they are")
	say(deleted, "has been deleted since", "have been deleted since")
	say(same, "stays as it is, as somebody else has done the same", "stay as they are, as somebody else has done the same")
	return parts[1] and table.concat(parts, "; ") or nil
end
--: is_function(M.left, { Number, Number, Number }, { Optional(String) })

local function told(ended, why)
	--: is(ended, Function({ handed_out.Ended }, {}))
	--: is(why, Optional(String))
	if why then ended({ is = "refused", why = why }) else ended({ is = "done" }) end
end

local function count_of(list)
	--: is(list, Listed)
	return list.is_done() and list.count() or { is = "waiting" }
end
--: is_function(count_of, { Listed }, { handed_out.Count })

local function where_of(list, id)
	--: is(list, Listed)
	--: is(id, String)
	if not list.is_done() then return { is = "waiting" } end
	local index, there = list.index_of(id)
	return { is = "here", index = index or list.count() + 1, there = there }
end
--: is_function(where_of, { Listed, String }, { handed_out.Where })

local function part_of(songs, text, n)
	--: is(songs, Source)
	--: is(text, String)
	--: is(n, Number)
	local list, first, all = songs.list(text), (n - 1) * handed_out.PART, {}
	--: is(all, List(handed_out.Song))
	-- What it has until it's done is in its place already.
	if not list.is_done() and list.count() < first + handed_out.PART then return { is = "waiting" } end
	for i = first + 1, first + handed_out.PART do
		local id = list.key_at(i)
		local song = id and songs.get(id)
		if not song then break end
		all[#all + 1] = song
	end
	return { is = "here", songs = all }
end
--: is_function(part_of, { Source, String, Number }, { handed_out.Part })

-- out: which of the part aren't in a set, by their number in it
--: Made = { part = handed_out.Part, out = List(Number) }
-- Parts of lists, each for as long as nothing in it is another one. set: the name of a set, or "" for none
local function parts_of(songs)
	--: is(songs, Source)
	local noted, parts, count = changes.new(), {}, 0
	--: is(parts, Map(String, { part = Made, reader = changes.Reader }))
	return function(text, n, set)
		--: is(text, String)
		--: is(set, String)
		--: is(n, Number)
		-- Neither has a line break, unless a page makes that up, and then it only gets other songs than it asked for.
		local name = n .. " " .. set .. "\n" .. text
		noted:read(name)
		local known = parts[name]
		if known then return known.part end
		if count >= PARTS then
			local unused = {}
			--: is(unused, List(String))
			for other in pairs(parts) do
				if not noted.readers[other] then unused[#unused + 1] = other end
			end
			for _, other in ipairs(unused) do
				local one = parts[other]
				if one then changes.forget(one.reader) end
				parts[other], count = nil, count - 1
			end
		end
		local reader = changes.reader(function(reader)
			changes.forget(reader)
			if parts[name] then parts[name], count = nil, count - 1 end
			noted:wrote(name)
		end)
		local part, why = changes.reading(reader, function()
			local made, out = part_of(songs, text, n), {}
			--: is(out, List(Number))
			local is_in = set ~= "" and songs.which(set) or nil
			for k, song in ipairs(is_in and made.is == "here" and made.songs or {}) do
				if is_in and not is_in(song.id) then out[#out + 1] = k end
			end
			local all = { part = made, out = out }
			--: is(all, Made)
			return all
		end)
		if part == nil then error(why or "", 0) end
		if reader.changed then return part end
		parts[name], count = { part = part, reader = reader }, count + 1
		return part
	end
end
--: is_function(parts_of, { Source }, { Function({ String, Number, String }, { Made }) })

local function found(id, index)
	--: is(id, Optional(String))
	--: is(index, Number)
	if not id then return nil end
	return { id = id, index = index }
end
--: is_function(found, { Optional(String), Number }, { Optional(handed_out.Found) })

local function songs_for(self, mine)
	--: is(self, Handing)
	--: is(mine, Place)
	local songs, storing, place = self.songs, self.storing, mine.name
	local handed = {
		count = function(text) return count_of(songs.list(text)) end,
		part = function(text, n) return self.part(text, n, "").part end,
		where = function(text, id) return where_of(songs.list(text), id) end,
		get = function(id)
			local song = songs.get(id)
			if song then return { is = "here", song = song } end
			return { is = "gone" }
		end,
		says = function()
			local back, forth = songs.says(place)
			return { is = "here", back = back, forth = forth }
		end,
		which = function(name, text, n)
			local made = self.part(text, n, name)
			if made.part.is == "waiting" then return { is = "waiting" } end
			return { is = "here", out = made.out }
		end,
		storing = function()
			if not storing then return { is = "here", why = nil, done = nil, mine = false } end
			local why, done, who = storing()
			return { is = "here", why = why, done = done, mine = who == place }
		end,
		step = function(text, from, by, f)
			local id, index = songs.list(text).step(from, by)
			f(found(id, index))
		end,
		between = function(text, a, b, f) f(songs.list(text).between(a, b)) end,
		all = function(text, f) f(songs.all(text)) end,
		next = function(text, begins, from, later, f)
			local id, index = songs.list(text).next(begins, from, later)
			f(found(id, index))
		end,
		among = function(text, ids, f) f(songs.list(text).among(ids)) end,
		took = function(text, f)
			local function answer()
				local undone, list = mine.undone, songs.list(text)
				if not undone then return f(nil) end
				local first, index, there = undone.first, nil, false
				--: is(index, Optional(Number))
				if first then index, there = list.index_of(first) end
				f({ says = undone.says, some = undone.some, first = first, left = undone.left, index = index or list.count() + 1, there = there, gone = not first or songs.get(first) == nil })
			end
			if mine.undoing > 0 then mine.asked[#mine.asked + 1] = answer else answer() end
		end,
		rename = function(id, title, ended) songs.rename(place, id, title, function(why) told(ended, why) end) end,
		delete = function(text, some, ended) songs.delete(place, text, some, function(why) told(ended, why) end) end,
		undo = function(redo, ended)
			mine.undoing = mine.undoing + 1
			songs.undo(place, redo, function(why, undone)
				mine.undoing, mine.undone = mine.undoing - 1, undone
				told(ended, why)
				if mine.undoing > 0 then return end
				local asked, none = mine.asked, {}
				--: is(none, List(Function({}, {})))
				mine.asked = none
				for _, answer in ipairs(asked) do answer() end
			end)
		end,
	}
	--: is(handed, handed_out.Songs)
	return handed
end
--: is_function(songs_for, { Handing, Place }, { handed_out.Songs })

local function kept_for(self, mine)
	--: is(self, Handing)
	--: is(mine, Place)
	local noted, opened = self.changes, self.opened
	local handed = {
		saved = function(window)
			noted:read("kept")
			local open = mine.windows[window]
			return { is = "here", form = open and open.form or "list", open = open and open.saved }
		end,
		save = function(window, form, saved)
			local windows = mine.windows
			local count, oldest, used, newest = 0, nil, math.huge, 0
			--: is(oldest, Optional(String))
			for other, open in pairs(windows) do
				if other ~= window then
					count, newest = count + 1, math.max(newest, open.used)
					if open.used < used then oldest, used = other, open.used end
				end
			end
			if count >= WINDOWS and oldest then
				windows[oldest] = nil
				if opened then opened.forget(mine.name, oldest) end
			end
			local open = { form = form == "tiles" and form or "list", saved = saved, used = newest + 1 }
			--: is(open, Open)
			windows[window] = open
			if opened then opened.put(mine.name, window, open) end
			noted:wrote("kept")
		end,
	}
	--: is(handed, handed_out.Kept)
	return handed
end
--: is_function(kept_for, { Handing, Place }, { handed_out.Kept })

local function place_of(name, windows)
	--: is(name, String)
	--: is(windows, Map(String, Open))
	local asked = {}
	--: is(asked, List(Function({}, {})))
	local place = { name = name, windows = windows, undone = nil, undoing = 0, asked = asked }
	--: is(place, Place)
	return place
end
--: is_function(place_of, { String, Map(String, Open) }, { Place })

function M.new(o)
	--: is(o, Options)
	local places = {}
	--: is(places, Map(String, Place))
	for name, windows in pairs(o.opened and o.opened.all() or {}) do places[name] = place_of(name, windows) end
	return setmetatable({ songs = o.songs, part = parts_of(o.songs), storing = o.storing, opened = o.opened, by_name = places, changes = changes.new() }, Handing)
end

function Handing:of(name)
	--: is(name, String)
	local windows = {}
	--: is(windows, Map(String, Open))
	local mine = self.by_name[name] or place_of(name, windows)
	self.by_name[name] = mine
	return { songs = songs_for(self, mine), kept = kept_for(self, mine) }
end
--: is_function(Handing.of, { Handing, String }, { handed_out.Handed })

function Handing:let_out(name)
	--: is(name, String)
	local opened = self.opened
	if opened then
		for _, window in ipairs(self:windows(name)) do opened.forget(name, window) end
	end
	self.by_name[name] = nil
end

function Handing:places()
	local names = {}
	--: is(names, List(String))
	for name in pairs(self.by_name) do names[#names + 1] = name end
	table.sort(names)
	return names
end

function Handing:windows(place)
	--: is(place, String)
	local names, mine = {}, self.by_name[place]
	--: is(names, List(String))
	for window in pairs(mine and mine.windows or {}) do names[#names + 1] = window end
	table.sort(names)
	return names
end
--: is_function(Handing.windows, { Handing, String }, { List(String) })

function Handing:open(name, window)
	--: is(name, String)
	--: is(window, String)
	local mine = self.by_name[name]
	local open = mine and mine.windows[window]
	return open and open.form or "list", open and open.saved
end
--: is_function(Handing.open, { Handing, String, String }, { String, Optional(keeping.Saved) })

M.Handing = Handing

return M
