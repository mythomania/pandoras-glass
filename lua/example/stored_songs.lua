-- Songs, for the examples: things in the program's own store (example.own; docs/store.md, "A program's own store"). Nothing here knows of a UI. Any
-- number of them can show the same songs.
--
--   stored_songs.new(own, count) -> songs. count: so many are invented and brought in, by songs:work, if they aren't there yet
--   songs:source() -> the songs for example.song_handing
--   songs:work(ms) -> whether there is more to do: goes on bringing them in, for about so long
--   stored_songs.id(own, i) -> the id of the i-th that is brought in, of any store
local asking = require("ui.asking")
local changes = require("things.changes")
local choices = require("ui.choice")
local fold = require("unicode.folding")
local found = require("things.found")
local handed_out = require("example.song_handed")
local handings = require("example.song_handing")
local owns = require("example.own")
local property = require("finding.property")
local texts = require("unicode.texts")
local things = require("things.store")

--: extends(handings.Ended, things.Ended)

local M = {}

local floor = math.floor

-- At most this many characters of a title are quoted.
local QUOTED = 24
-- So many are brought in with one change.
local AT_ONCE = 50
-- With more ids than that, the list is gone through once instead of looking each of them up. The same for changes since a set was made.
local FEW = 1000
-- So many searches are held on to, those made last: the store forgets one that nobody has, and would begin anew with each question.
local SEARCHES = 8

local Songs = {}
Songs.__index = Songs

function M.new(own, count)
	--: is(own, owns.Own)
	--: is(count, Number)
	-- How many of them it has brought in.
	local notes = own.program.named("songs of the example")
	return setmetatable({ own = own, count = count, notes = notes, brought = notes.number("brought") or 0, is_waiting = false }, Songs)
end

function M.id(own, i)
	--: is(own, owns.Own)
	--: is(i, Number)
	return own.program.named("song " .. i).id
end
--: is_function(M.id, { owns.Own, Number }, { String })

local function get(person, id)
	--: is(person, things.Store)
	--: is(id, String)
	local thing = person.thing(id)
	if not thing or thing.is_gone() then return nil end
	local title, artist = thing.text("title"), thing.link("artist")
	if not title or thing.text("kind") ~= "song" then return nil end
	return { id = id, title = title, artist = artist and artist.text("title") or "", seconds = thing.number("seconds") or 0 }
end
--: is_function(get, { things.Store, String }, { Optional(handed_out.Song) })

-- The first in the list that comes after all titles before this one, which is folded. One more than there are if none does.
local function first_from(list, wanted)
	--: is(list, found.Result)
	--: is(wanted, String)
	local low, high = 1, list.count() + 1
	while low < high do
		local middle = floor((low + high) / 2)
		if fold(list.name(list.key_at(middle) or "")) < wanted then low = middle + 1 else high = middle end
	end
	return low
end
--: is_function(first_from, { found.Result, String }, { Number })

-- The next one in the list whose title begins with the text. As they are in the order of their titles, those are side by side.
local function next_in(list, text, from, later)
	--: is(list, found.Result)
	--: is(text, String)
	--: is(from, Optional(String))
	--: is(later, Boolean)
	local wanted, count = fold(text), list.count()
	local low = first_from(list, wanted)
	local function begins(i)
		--: is(i, Number)
		return i <= count and texts.starts(fold(list.name(list.key_at(i) or "")), wanted)
	end
	local at = from and list.index_of(from) or 0
	local i = at + (later and 1 or 0)
	if i <= low or not begins(i) then i = low end
	if not begins(i) then return nil, 0 end
	return list.key_at(i), i
end
--: is_function(next_in, { found.Result, String, Optional(String), Boolean }, { Optional(String), Number })

-- Where a song is in the list for that text. If a new title has taken it out, it's where it was with the last one that was in there: the store
-- says where the new one would stand.
local function place_in(person, list, text, id)
	--: is(person, things.Store)
	--: is(list, found.Result)
	--: is(text, String)
	--: is(id, String)
	local index, there = list.index_of(id)
	if there or text == "" then return index, there end
	local thing, wanted = person.thing(id), property.typed(text)
	for _, was in ipairs(thing and thing.was("title") or {}) do
		local title = was.value()
		if type(title) == "string" and property.fits({ property.title(title) }, wanted) then return first_from(list, fold(title)), false end
	end
	return index, false
end
--: is_function(place_in, { things.Store, found.Result, String, String }, { Optional(Number), Boolean })

local function list_of(person, text)
	--: is(person, things.Store)
	--: is(text, String)
	local list = person.find({ kind = "song", conditions = property.typed(text) })
	local function index_of(id)
		--: is(id, String)
		return place_in(person, list, text, id)
	end
	local now = asking.answers({ count = list.count, key_at = list.key_at, index_of = index_of, name = list.name })
	return { count = list.count, key_at = list.key_at, index_of = index_of, is_done = list.is_done,
		step = now.step, between = now.between,
		next = function(begins, from, later) return next_in(list, begins, from, later) end,
		among = function(ids)
			if #ids <= FEW then return now.among(ids) end
			local wanted, there = {}, {}
			--: is(wanted, Map(String, Boolean))
			--: is(there, List(String))
			for _, id in ipairs(ids) do wanted[id] = true end
			for _, id in ipairs(list.ids()) do
				if wanted[id] then there[#there + 1] = id end
			end
			return there
		end }
end
--: is_function(list_of, { things.Store, String }, { handings.Listed })

local GONE = "This song has been deleted."
local NOTHING = "Nothing of what is chosen is in the list."

local function rename(own, place, id, title, ended)
	--: is(own, owns.Own)
	--: is(place, String)
	--: is(id, String)
	--: is(title, String)
	--: is(ended, handings.Ended)
	local person = own.person
	local thing = person.thing(id)
	if not thing then return ended(GONE) end
	own:change(person.doing(place), { "rename “", thing.before("title"), "” to “", thing.after("title"), "”" }, function(refuse)
		local song = get(person, id)
		if not song then return refuse(GONE) end
		if title:find("%S") == nil then return refuse("A song has to have a title.") end
		-- The same as before is no change, so there is nothing to take back.
		if song.title ~= title then thing.set("title", title) end
	end, ended, place)
end

-- Sets of songs are what was in a list after some change, "list 12 1760000000 winter", or what one change was about, "change 12 1760000000". So their
-- names say the same after a start, and nothing has to be kept of them. The time of the change is there as well, as after a power cut
-- another one can get its number.
-- before: nil for the newest change, else the one after it. text: nil for what the change was about
local function set_of(person, before, text, count)
	--: is(person, things.Store)
	--: is(before, Optional(Number))
	--: is(text, Optional(String))
	--: is(count, Number)
	local entry = person.log(before, 1)[1]
	local at = ("%.0f %.17g"):format(entry and entry.change or 0, entry and entry.time or 0)
	return { keys = {}, many = { name = text and "list " .. at .. " " .. text or "change " .. at, count = count }, but = nil }
end
--: is_function(set_of, { things.Store, Optional(Number), Optional(String), Number }, { choices.Some })

-- Whether a song was in the list for that text after that change
local function was_in(person, change, text)
	--: is(person, things.Store)
	--: is(change, Number)
	--: is(text, String)
	local wanted, was = property.typed(text), person.at(change)
	return function(id)
		--: is(id, String)
		local look = was.thing(id)
		local title = look and look.text("title")
		if not look or not title or look.is_gone() or look.text("kind") ~= "song" then return false end
		return property.fits({ property.title(title) }, wanted) == true
	end
end
--: is_function(was_in, { things.Store, Number, String }, { Function({ String }, { Boolean }) })

-- Whether that change wrote something of a song, for few of them: all that a large one wrote takes 300 ms to list.
local function was_changed(person, change)
	--: is(person, things.Store)
	--: is(change, Number)
	local before, after = person.at(change - 1), person.at(change)
	return function(id)
		--: is(id, String)
		local a, b = before.thing(id), after.thing(id)
		if not a or not b then return a ~= b end
		return a.is_gone() ~= b.is_gone() or a.text("title") ~= b.text("title")
	end
end
--: is_function(was_changed, { things.Store, Number }, { Function({ String }, { Boolean }) })

-- What the person or a program has written to after that change, or nil if that's too much to look at
local function touched_since(person, change)
	--: is(person, things.Store)
	--: is(change, Number)
	local touched, before, count = {}, nil, 0
	--: is(touched, Map(String, Boolean))
	--: is(before, Optional(Number))
	while true do
		local entries = person.log(before, 100)
		for _, entry in ipairs(entries) do
			if entry.change <= change then return touched end
			for _, id in ipairs(entry.things()) do touched[id] = true end
			before, count = entry.change, count + 1
		end
		if #entries == 0 then return touched end
		if count >= FEW then return nil end
	end
end
--: is_function(touched_since, { things.Store, Number }, { Optional(Map(String, Boolean)) })

local function none() return false end
--: is_function(none, { String }, { Boolean })

-- shown: the text of a list, if all that is in that one now will be asked for: then most of it needn't be looked up. nil if it's some songs
local function set_named(person, name, shown)
	--: is(person, things.Store)
	--: is(name, String)
	--: is(shown, Optional(String))
	local what, number, when, text = name:match("^(%l+) (%d+) (%S+) ?(.*)$")
	local change, time = tonumber(number or ""), tonumber(when or "")
	if not text or not change or change >= 2 ^ 53 then return none end
	local entry = person.log(change + 1, 1)[1]
	if not entry or entry.change ~= change or entry.time ~= time then return none end
	if what ~= "list" then
		if not shown then return was_changed(person, change) end
		local of = {}
		--: is(of, Map(String, Boolean))
		for _, id in ipairs(entry.things()) do of[id] = true end
		return function(id) return of[id] == true end
	end
	local was = was_in(person, change, text)
	local touched = (text == "" or text == shown) and shown and touched_since(person, change)
	if not touched then return was end
	return function(id) return not touched[id] or was(id) end
end
--: is_function(set_named, { things.Store, String, Optional(String) }, { Function({ String }, { Boolean }) })

-- Those of some that are in the list, in its order
local function chosen_in(person, text, some)
	--: is(person, things.Store)
	--: is(text, String)
	--: is(some, choices.Some)
	local list, many = list_of(person, text), some.many
	if not many then return list.among(some.keys) end
	local is_in, but, beside, there = set_named(person, many.name, text), {}, {}, {}
	--: is(but, Map(String, Boolean))
	--: is(beside, Map(String, Boolean))
	--: is(there, List(String))
	for _, id in ipairs(some.but or {}) do but[id] = true end
	for _, id in ipairs(some.keys) do beside[id] = true end
	local query = { kind = "song", conditions = property.typed(text) }
	--: is(query, things.Query)
	for _, id in ipairs(person.find(query).ids()) do
		if beside[id] or not but[id] and is_in(id) then there[#there + 1] = id end
	end
	return there
end
--: is_function(chosen_in, { things.Store, String, choices.Some }, { List(String) })

local function delete(own, place, text, some, ended)
	--: is(own, owns.Own)
	--: is(place, String)
	--: is(text, String)
	--: is(some, choices.Some)
	--: is(ended, handings.Ended)
	local person, says = own.person, {}
	--: is(says, List(things.Word))
	-- What is there is looked up only in the change, as something may be written before it.
	own:change(person.doing(place), says, function(refuse, tell)
		local there = chosen_in(person, text, some)
		local count, only = #there, person.thing(there[1] or "")
		if count == 0 or not only then return refuse(NOTHING) end
		if count == 1 then
			says[1], says[2], says[3] = "delete “", only.before("title"), "”"
		else
			says[1] = ("delete %d songs"):format(count)
		end
		for i, id in ipairs(there) do
			local thing = person.thing(id)
			if thing then thing.delete() end
			tell(i / count)
		end
	end, ended, place)
end

-- The words of a change quote more of a title than there is room for where they are shown.
local function short(says)
	--: is(says, Optional(String))
	if not says then return nil end
	return (says:gsub("“(.-)”", function(title)
		--: is(title, String)
		local first = texts.first(title, QUOTED)
		return "“" .. first .. (first ~= title and "…" or "") .. "”"
	end))
end
--: is_function(short, { Optional(String) }, { Optional(String) })

local function says_of(own, place)
	--: is(own, owns.Own)
	--: is(place, String)
	local back, forth = own.person.doing(place).says()
	return short(back), short(forth)
end
--: is_function(says_of, { owns.Own, String }, { Optional(String), Optional(String) })

local function undo(own, place, redo, ended)
	--: is(own, owns.Own)
	--: is(place, String)
	--: is(redo, Boolean)
	--: is(ended, Function({ Optional(String), Optional(handings.Undone) }, {}))
	local before, after = says_of(own, place)
	-- What waits may still change what it's about.
	local tried = not own:is_waiting() and (redo and after or not redo and before) or ""
	own:step(own.person.doing(place), redo, function(why, done)
		if not done then return ended(why or "", nil) end
		-- What was taken back can be done again now, and the other way round.
		local back, forth = says_of(own, place)
		local says = redo and back or not redo and forth or ""
		local changed, deleted, same, seen = 0, 0, 0, {}
		--: is(seen, Map(String, Boolean))
		for _, one in ipairs(done.left) do
			-- Of what already is as it's to be, there's nothing to say.
			if not seen[one.id] and one.why ~= "already" then
				seen[one.id] = true
				if one.why == "said" then same = same + 1 elseif one.why == "deleted" then deleted = deleted + 1 else changed = changed + 1 end
			end
		end
		local left, change = handings.left(changed, deleted, same), done.change
		if change then
			local count = #done.changed
			local some = count > handed_out.AMOUNTS.many and set_of(own.person, change + 1, nil, count) or { keys = done.changed, many = nil, but = nil }
			--: is(some, choices.Some)
			return ended(nil, { says = says, some = some, first = done.changed[1], left = left })
		end
		if left then return ended((deleted > 0 and changed == 0 and "This has been deleted since: " or "This has been changed since: ") .. tried, nil) end
		ended(redo and "There is nothing to do again." or "There is nothing to take back.", nil)
	end, place)
end

function Songs:source()
	local own, lists, texts_asked, known = self.own, {}, {}, nil
	--: is(lists, Map(String, handings.Listed))
	--: is(texts_asked, List(String))
	-- The set that was asked for last, as each part of a list asks for it.
	--: is(known, Optional({ name = String, is_in = Function({ String }, { Boolean }) }))
	local function list_for(text)
		--: is(text, String)
		local list = lists[text] or list_of(own.person, text)
		lists[text] = list
		if texts_asked[#texts_asked] ~= text then
			for i, other in ipairs(texts_asked) do
				if other == text then
					table.remove(texts_asked, i)
					break
				end
			end
			texts_asked[#texts_asked + 1] = text
			if #texts_asked > SEARCHES then lists[table.remove(texts_asked, 1) or ""] = nil end
		end
		return list
	end
	--: is_function(list_for, { String }, { handings.Listed })
	local source = {
		get = function(id) return get(own.person, id) end,
		list = list_for,
		rename = function(place, id, title, ended) rename(own, place, id, title, ended) end,
		delete = function(place, text, some, ended) delete(own, place, text, some, ended) end,
		all = function(text)
			local query = { kind = "song", conditions = property.typed(text) }
			--: is(query, things.Query)
			local ids = own.person.find(query).ids()
			if #ids <= handed_out.AMOUNTS.many then return { keys = ids, many = nil, but = nil } end
			return set_of(own.person, nil, text, #ids)
		end,
		which = function(name)
			if not known or known.name ~= name then
				-- What was so never changes, so nobody has to be told of it.
				known = { name = name, is_in = changes.aside(function() return set_named(own.person, name, nil) end) }
			end
			return known.is_in
		end,
		undo = function(place, redo, ended) undo(own, place, redo, ended) end,
		says = function(place) return says_of(own, place) end,
	}
	--: is(source, handings.Source)
	return source
end
--: is_function(Songs.source, { Songs }, { handings.Source })

local FIRST = { "Blue", "Night", "Slow", "Paper", "Glass", "Winter", "Golden", "Lost", "Silent", "Electric", "Salt", "Northern" }
local SECOND = { "River", "Train", "Garden", "Letters", "Machine", "Harbor", "Mirrors", "Sunday", "Orchard", "Signal", "Lanterns" }
local ARTISTS = { "Mara Lind", "The Oaks", "Yuki Arai", "Tomas Reyes", "Field & Wire", "Ada Moss", "Low Tide", "Ines Okafor" }

function Songs:work(ms)
	--: is(ms, Number)
	local own, from = self.own, self.own.now_ms()
	while self.brought < self.count and not self.is_waiting do
		local first, last = self.brought + 1, math.min(self.brought + AT_ONCE, self.count)
		self.is_waiting = true
		own:change(own.program, {}, function()
			local artists = {}
			--: is(artists, List(things.Thing))
			for i, name in ipairs(ARTISTS) do
				local artist = own.program.named("artist " .. name)
				artists[i] = artist
				if first == 1 then
					artist.set("kind", "artist")
					artist.set("title", name)
				end
			end
			for i = first, last do
				local k = i * 7919
				local song = own.program.named("song " .. i)
				song.set("kind", "song")
				song.set("title", (FIRST[k % #FIRST + 1] or "") .. " " .. (SECOND[floor(k / 12) % #SECOND + 1] or "") .. " " .. i)
				song.set_link("artist", artists[floor(k / 5) % #ARTISTS + 1])
				song.set("seconds", 90 + k % 300)
			end
			self.notes.set("brought", last)
		end, function(why)
			self.is_waiting = false
			-- The next start goes on with it.
			self.brought = why and self.count or last
		end)
		if own.now_ms() - from >= ms then break end
	end
	return self.brought < self.count
end
--: is_function(Songs.work, { Songs, Number }, { Boolean })

M.Songs = Songs

return M
