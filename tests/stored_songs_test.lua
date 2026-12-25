-- The songs in the store (example.stored_songs), and what else a program keeps in its own (example.own, song_opened, line_records).
-- SEED chooses the random steps, COUNT how many.
local handings = require("example.song_handing")
local songs_in_memory = require("example.songs")
local stored = require("stored")
local support = ...

local eq = support.eq

local T = {}

local function with(count, f, log)
	local all = stored.new(support, count, log)
	local ok, why = xpcall(function() f(all) end, support.traceback)
	all.remove()
	if not ok then error(why, 0) end
end

local function did(call)
	local times, why = 0, nil
	call(function(because) times, why = times + 1, because end)
	eq(times, 1, "it says once how it ended")
	return why
end

local function these(ids) return { keys = ids } end

function T.they_are_the_same_as_in_memory()
	with(300, function(all)
		local now, memory = all.start(), songs_in_memory.new(songs_in_memory.invented(300)):source(1e6)
		for _, text in ipairs({ "", "winter", "RIVER", "nothing" }) do
			local a, b = now.source.list(text), memory.list(text)
			now.work()
			eq(a.count(), b.count(), text)
			for i = 1, a.count() do
				local one, other = now.source.get(a.key_at(i)), memory.get(b.key_at(i))
				eq(one.title, other.title) eq(one.artist, other.artist) eq(one.seconds, other.seconds)
			end
			for _, begins in ipairs({ "s", "lost m", "zz", "" }) do
				for _, from in ipairs({ 1, 7, 20 }) do
					for _, later in ipairs({ true, false }) do
						local _, i = a.next(begins, a.key_at(from), later)
						local _, k = b.next(begins, b.key_at(from), later)
						eq(i, k, text .. "/" .. begins)
					end
				end
			end
		end
	end)
end

function T.only_what_was_done_here_is_taken_back()
	with(5, function(all)
		local now = all.start()
		local s, id = now.source, all.id
		local function title(i) return (s.get(id(i)) or {}).title end
		local function undo(place, redo)
			local undone, why
			s.undo(place, redo or false, function(because, one) undone, why = one, because end)
			return undone, why
		end
		local first = title(3)
		s.rename("a", id(1), "Mine", eq) s.rename("b", id(2), "Theirs", eq)
		eq(undo("a").first, id(1)) eq(title(2), "Theirs") assert(title(1) ~= "Mine")
		local undone, why = undo("a")
		eq(undone, nil) eq(why, "There is nothing to take back.")
		s.rename("a", id(3), "First", eq) s.rename("a", id(1), "Mine", eq) s.rename("b", id(1), "Theirs", eq)
		undone, why = undo("a")
		eq(undone, nil) eq(why:sub(1, 29), "This has been changed since: ") eq(title(1), "Theirs")
		undone = undo("a") eq(undone.first, id(3)) eq(undone.left, nil) eq(title(3), first)
		s.delete("a", "", these({ id(1), id(2), id(3) }), eq) undo("a") s.delete("b", "", these({ id(2) }), eq)
		-- What somebody else has deleted since is theirs, and only they take it back.
		undone = undo("a", true) eq(#undone.some.keys, 2) eq(undone.says, "delete 3 songs")
		undone = undo("a") eq(#undone.some.keys, 2) eq(undone.left, "one has been deleted since") eq(title(2), nil)
		undone = undo("b") eq(undone.first, id(2)) assert(title(2)) s.delete("b", "", these({ id(2) }), eq)
		eq(did(function(ended) s.rename("a", id(2), "No", ended) end), "This song has been deleted.")
		eq(did(function(ended) s.rename("a", id(1), "  ", ended) end), "A song has to have a title.")
		eq(did(function(ended) s.delete("a", "", these({ id(2), "nothing" }), ended) end), "Nothing of what is chosen is in the list.")
	end)
end

function T.long_titles_are_cut_where_a_step_is_said()
	with(5, function(all)
		local s = all.start().source
		s.rename("a", all.id(1), ("Ä"):rep(100), eq)
		s.rename("a", all.id(1), "Short", eq)
		eq((s.says("a")), "rename “" .. ("Ä"):rep(24) .. "…” to “Short”")
	end)
end

-- The program ended while they came in.
function T.bringing_them_in_goes_on_after_a_start()
	with(0, function(all)
		local songs_of = require("example.stored_songs")
		local now = all.start()
		local songs = songs_of.new(now.own, 230)
		songs:work(0) songs:work(0)
		now.work() eq(now.source.list("").count(), 100)
		now.source.rename("a", all.id(1), "Mine", eq)
		all.cut()
		now = all.start()
		songs = songs_of.new(now.own, 230)
		while songs:work(0) do end
		now.work() eq(now.source.list("").count(), 230) eq(now.source.get(all.id(1)).title, "Mine")
		eq(songs_of.new(now.own, 230):work(0), false)
	end)
end

-- Another process is writing: another connection to the same file does as well.
local function while_writing(all, f)
	local other = assert(require("things.store").open({ library = support.rows, memory = support.memory, path = all.path, random = function(n) return ("o"):rep(n) end,
		clock = function() return 1 end, now_ms = support.now_ms, log = function() end }))
	other.person.change({ "other" }, function()
		other.person.named("other").set("title", "Other")
		f()
	end)
	other.close()
end

function T.what_waits_is_done_in_its_order_and_said()
	with(5, function(all)
		local now, ends = all.start(), {}
		local s, id = now.source, all.id
		local own = now.own
		while_writing(all, function()
			s.rename("a", id(1), "One", function(why) ends[#ends + 1] = why or "renamed" end)
			s.rename("a", id(1), "Two", function(why) ends[#ends + 1] = why or "renamed again" end)
			s.undo("a", false, function(why, undone) ends[#ends + 1] = why or undone.says end)
			s.rename("a", id(1), "", function(why) ends[#ends + 1] = why or "?" end)
			eq(#ends, 0) eq(own:says(), nil)
			now.tick(900) eq(own:says(), nil)
			now.tick(200) eq(own:says(), "Something else is storing. This will be done after it.")
		end)
		while now.keeper.waiting() > 0 do now.keeper.work(5) end
		eq(table.concat(ends, "; "), "renamed; renamed again; rename “One” to “Two”; A song has to have a title.")
		eq(s.get(id(1)).title, "One") eq(own:says(), nil)
	end)
end

function T.what_cannot_be_stored_is_said_and_tried_again()
	local logged = {}
	with(5, function(all)
		local now = all.start()
		local own, thing = now.own, now.own.program.named("mine")
		local program, broken = own.program, true
		own.program = setmetatable({ change = function(says, f, ended)
			if broken then error("the disk is full", 0) end
			return program.change(says, f, ended)
		end }, { __index = program })
		own:put(thing, { a = "1" })
		eq(own:says(), "Where you are and what is half typed can't be stored right now.")
		own:put(thing, { a = "2" })
		now.tick(5000) assert(own:says())
		broken = false
		now.tick(5000) eq(own:says(), nil) eq(thing.text("a"), "2")
		local why
		own:change({ change = function() error("the disk is full", 0) end }, {}, function() end, function(because) why = because end)
		eq(why, "This couldn't be stored: the disk is full")
	end, function(message) logged[#logged + 1] = message end)
	assert(#logged > 0)
end

-- What is the same isn't written, so nothing grows while somebody does nothing.
function T.what_is_the_same_is_not_written_again()
	with(5, function(all)
		local now = all.start()
		local empty = { choices = {}, places = {}, fields = {}, focus = {} }
		local function put() now.opened.put("d", "1", { form = "list", saved = empty, used = 1 }) now.keep({ ui = empty, windows = { { name = "1", form = "tiles" } } }) end
		put()
		local before = now.own.person.log(nil, 1)[1].change
		put() eq(now.own.person.log(nil, 1)[1].change, before)
		now.close()
		now = all.start()
		eq(now.saved.windows[1].form, "tiles") eq(now.opened.all().d["1"].form, "list")
		now.opened.forget("d", "1") eq(next(now.opened.all()), nil)
		now.opened.put("d", "1", { form = "tiles", saved = empty, used = 1 }) eq(now.opened.all().d["1"].form, "tiles")
	end)
end

function T.devices_come_and_go()
	with(5, function(all)
		local now, keep = all.start(), require("example.line_records")
		local a, b = { id = "a", since = 2, says = "A", hash = "x" }, { id = "b", since = 1, says = "", hash = "y" }
		keep.keep(now.own, { a, b }) keep.keep(now.own, { a, b })
		now.close()
		now = all.start()
		local list = keep.devices(now.own)
		eq(#list, 2) eq(list[1].id, "a") eq(list[2].hash, "y")
		keep.keep(now.own, { a })
		all.cut()
		now = all.start() eq(#keep.devices(now.own), 1)
	end)
end

-- A program is handed nothing that leads to the file or to what closes it.
function T.what_a_program_has_leads_to_no_file()
	with(5, function(all)
		local now, seen = all.start(), {}
		local function look(value, way)
			if value == now.keeper then error("the keeper is at " .. way, 0) end
			if value == all.path then error("the path is at " .. way, 0) end
			if type(value) ~= "table" or seen[value] then return end
			seen[value] = true
			for key, one in pairs(value) do look(one, way .. "." .. tostring(key)) end
		end
		look(now.own, "own") look(now.source, "songs") look(now.opened, "opened") look(now.records, "records")
	end)
end

-- With another of those amounts that a module has for tests
local function with_amount(amounts, name, amount, f)
	local before = amounts[name]
	amounts[name] = amount
	local ok, why = xpcall(f, support.traceback)
	amounts[name] = before
	if not ok then error(why, 0) end
end

-- Everything is chosen by one name instead of all ids. It's what was in the list then: nothing that came or went into it since.
function T.a_set_is_what_was_in_the_list()
	with_amount(require("example.song_handed").AMOUNTS, "many", 3, function()
		with(20, function(all)
			local now = all.start()
			local s, id, slept = now.source, all.id, 0
			local function again()
				all.cut()
				now, slept = all.start(), slept + 1
				s = now.source
			end
			eq(#s.all("nothing at all").keys, 0) eq(s.all("nothing at all").many, nil)
			for _, is_new in ipairs({ false, true }) do
				for i = 1, 5 do s.rename("b", id(i), "Aa " .. i, eq) end
				local some = s.all("aa")
				eq(#some.keys, 0) eq(some.many.count, 5)
				-- One comes, one goes, one is gone, one is excepted, one is chosen beside it.
				s.rename("b", id(6), "Aa 6", eq) s.rename("b", id(1), "Bb", eq) s.delete("b", "", these({ id(2) }), eq)
				if is_new then again() end
				local is_in = s.which(some.many.name)
				eq(is_in(id(1)), true) eq(is_in(id(2)), true) eq(is_in(id(3)), true) eq(is_in(id(6)), false) eq(is_in("nothing"), false)
				some.but, some.keys = { id(3) }, { id(7) }
				s.delete("a", "", some, eq)
				local gone = {}
				for i = 1, 20 do gone[#gone + 1] = not s.get(id(i)) and i or nil end
				eq(table.concat(gone, " "), "1 2 4 5 7")
				local undone
				s.undo("a", false, function(_, one) undone = one end)
				eq(undone.some.many.count, 4) eq(undone.left, nil)
				if is_new then again() end
				is_in = s.which(undone.some.many.name)
				eq(is_in(id(1)), true) eq(is_in(id(3)), false) eq(is_in(id(7)), true)
				-- A list of something else shows some of it.
				s.rename("b", id(8), "Bb too", eq)
				s.delete("a", "bb", undone.some, eq) eq(s.get(id(1)), nil) assert(s.get(id(8)) and s.get(id(4)))
				s.undo("a", false, function() end)
				s.undo("b", false, function() end) s.undo("b", false, function() end)
				for i = 1, 8 do s.rename("b", id(i), "Cc " .. i, function() end) end
			end
			eq(slept, 2)
			for _, name in ipairs({ "", "change", "change 0 0", "change 1 7", "list x y", "list 0 0 ", "list 1 7 ", "list 99999 1 ", "list 1e999 1 ", "list 9999999999999999999 nan " }) do eq(s.which(name)(id(1)), false, name) end
		end)
	end)
end

-- It goes on while the program does something else. Until it's done, nothing of it is seen, and the person is told how far it is.
function T.a_large_change_says_how_far_it_is()
	with_amount(require("things.store").AMOUNTS, "change_ms", 1, function() with(3000, function(all)
		local now, ends, seen, mine = all.start(), {}, {}, false
		local s, own = now.source, now.own
		s.rename("a", all.id(1), "Mine", eq)
		local says = s.says("a")
		local before = own.person.log(nil, 1)[1].change
		s.delete("a", "", s.all(""), function(why) ends[#ends + 1] = why or "deleted" end)
		s.rename("b", all.id(1), "Theirs", function(why) ends[#ends + 1] = why or "renamed" end)
		eq(#ends, 0) eq(own:says(), nil, "not at once")
		now.tick(299) eq(own:says(), nil) now.tick(1)
		while #ends == 0 do
			local why, done, who = own:says()
			if done then
				eq(why, "Something large is being stored. What is done now comes after it.") eq(who, "a") assert(done >= (seen[#seen] or 0) and done <= 1)
				seen[#seen + 1] = done
				eq(s.list("").count(), 3000) eq(s.get(all.id(1)).title, "Mine") eq((s.says("a")), says)
			end
			now.keeper.work(1)
		end
		assert(seen[1] < 0.5 and seen[#seen] > 0.5, table.concat(seen, " "))
		now.work() eq(table.concat(ends, "; "), "deleted; This song has been deleted.") eq(own:says(), nil) eq(s.list("").count(), 0)
		-- Killed in the middle of taking it back: nothing of that was, and it can be done again.
		s.undo("a", false, function() end)
		now.tick(300)
		local _, done, who
		for _ = 1, 1000 do
			now.keeper.work(1)
			_, done, who = own:says()
			if done and done > 0.3 then break end
		end
		assert(done and done < 1, "it doesn't say") eq(who, "a")
		all.cut()
		now = all.start() eq(now.source.list("").count(), 0)
		local undone
		now.source.undo("a", false, function(_, one) undone = one end)
		now.work() eq(undone.some.many.count, 3000) eq(now.source.list("").count(), 3000) assert(before < now.own.person.log(nil, 1)[1].change)
	end) end)
end

-- All that the two do, at random, for three places. What differs by design: a rename of a song that is gone is taken back unseen, and a step of
-- which nothing was taken back can be done again.
function T.at_random_handed_out_it_shows_what_is_there()
	local seed = support.setting("SEED", 1)
	local function random(n)
		seed = (seed * 48271 + 11) % 2147483647
		return seed % n + 1
	end
	with(60, function(all)
		local now = all.start()
		local handing = handings.new({ songs = now.source, opened = now.opened })
		local titles, gone = {}, {}
		for i = 1, 60 do titles[all.id(i)] = now.source.get(all.id(i)).title end
		local parts = {}
		for i = 1, support.setting("COUNT", 400) do
			local place, id = ("abc"):sub(random(3)):sub(1, 1), all.id(random(8))
			local songs, what = handing:of(place).songs, random(10)
			if what <= 5 then
				local title = "Aa " .. i
				songs.rename(id, title, function(how) eq(how.is, gone[id] and "refused" or "done") if how.is == "done" then titles[id] = title end end)
			elseif what <= 7 then
				songs.delete("", these({ id }), function(how) eq(how.is, gone[id] and "refused" or "done") gone[id] = true end)
			elseif what <= 9 then
				songs.undo(what == 9, function() end)
				for k = 1, 8 do
					local song = now.source.get(all.id(k))
					gone[all.id(k)] = not song or nil
					if song then titles[song.id] = song.title end
				end
			else
				if random(2) == 1 then all.cut() else now.close() end
				now = all.start()
				handing = handings.new({ songs = now.source, opened = now.opened })
				songs = handing:of(place).songs
				-- What was taken back while it was gone is seen only when it's back.
			end
			now.work()
			for _, text in ipairs({ "", "aa" }) do
				local part, wanted = songs.part(text, 1), {}
				for k = 1, 60 do
					local song = now.source.get(all.id(k))
					eq(song == nil, gone[all.id(k)] == true)
					if song then eq(song.title, titles[song.id]) end
					if song and song.title:lower():find(text, 1, true) then wanted[#wanted + 1] = song.title end
				end
				table.sort(wanted, function(a, b) return a:lower() < b:lower() end)
				eq(part.is, "here") eq(songs.count(text), #wanted) eq(#part.songs, #wanted)
				for k, song in ipairs(part.songs) do eq(song.title, wanted[k]) end
				parts[text] = part
			end
		end
	end)
end

return T
