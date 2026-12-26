-- The store (things.store): what it keeps, who can do what with what they were handed, history, undo, several processes, and power
-- cuts. SEED chooses the random steps, COUNT how many.
local support = ...
local simple = require("store.simple")
local stores = require("things.store")
local packed = require("things.packed")

local eq, memory = support.eq, support.memory
-- A change is done at once here, unless a test is about those that take longer: the clock is no real one.
local change_ms = math.huge

local T = {}

local function hex(bytes) return (bytes:gsub(".", function(c) return ("%02x"):format(c:byte()) end)) end

local made = 0
-- As good as random here: no two are the same.
local function bytes(count)
	made = made + 1
	return ("%016d"):format(made):sub(1, count)
end

local time = 1000
local function clock()
	time = time + 10
	return time
end

-- In no time, so that nothing depends on how fast this machine is.
local passed, tick = 0, 0.1
local function now_ms()
	passed = passed + tick
	return passed
end

local logged, unfinished = {}, 0
local function options(path)
	return { library = support.rows, memory = memory, path = path, random = bytes, clock = clock, now_ms = now_ms, log = function(message) logged[#logged + 1] = message end }
end
local function open(path) return assert(stores.open(options(path))) end

-- Until nothing is left to do.
local function finish(keeper)
	local times = 0
	while keeper.work(5) do
		times = times + 1
		assert(times < 1e5, "it never ends")
	end
end

local function with_file(f)
	local directory, usual = support.directory(), stores.AMOUNTS.change_ms
	stores.AMOUNTS.change_ms = change_ms
	local ok, why = xpcall(function() f(directory.path .. "/things", directory) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
	stores.AMOUNTS.change_ms = usual
	directory.remove()
	if not ok then error(why, 0) end
end

local function with_store(f)
	with_file(function(path)
		local keeper = open(path)
		f(keeper.person, keeper, path)
		keeper.close()
	end)
end

local function refused(what, f, ...)
	local ok, why = pcall(f, ...)
	if ok or not tostring(why):find(what, 1, true) then error("expected to be refused with “" .. what .. "”, got " .. tostring(ok) .. " " .. tostring(why), 2) end
end

local function list_of(source)
	local ids = {}
	for i = 1, source.count() do ids[i] = source.key_at(i) end
	return ids
end

local function words(ids) return table.concat(ids, " ") end

local OCR = { program = "ocr", version = "1.2 model 4f" }

-- A page with a mark by the person, and what this links to; and something that nobody else should see.
local function manga(keeper)
	local store = keeper.person
	local page, sword, mark, diary = store.new(), store.new(), store.new(), store.new()
	store.change({ "begin" }, function()
		page.set("kind", "page") page.set("title", "Chapter 3") page.set("number", 7)
		sword.set("kind", "entry") sword.set("title", "Sword") sword.set("text", "about the sword")
		mark.set("kind", "part") mark.set_link("of", page) mark.add("shows", sword, "a")
		diary.set("title", "Diary") diary.set("text", "secret")
	end)
	return page, sword, mark, diary
end

-- What is kept --------------------------------------------------------------------------------------------------------------

function T.what_is_said_is_there_after_opening_again()
	with_file(function(path)
		local keeper = open(path)
		local store = keeper.person
		local one, other = store.new(), store.new()
		local long = ("Ünï 時間 "):rep(5000)
		store.change({ "begin" }, function()
			one.set("title", "One") one.set("size", 0.1) one.set("is_new", false) one.set("text", long) one.set("empty", "") one.set("none", nil)
			one.set_link("next", other)
			one.add("tags", other, "b")
		end)
		keeper.settle(function() end)
		keeper.close()
		keeper = open(path)
		one = assert(keeper.person.thing(one.id))
		eq(one.text("title"), "One") eq(one.number("size"), 0.1) eq(one.flag("is_new"), false) eq(one.text("text"), long) eq(one.text("empty"), "")
		eq(one.text("none"), nil) eq(#one.said("none"), 1) eq(#one.said("nothing"), 0)
		eq(one.link("next").id, other.id) eq(one.links("tags")[1].id, other.id)
		-- Another type than expected is nothing, not an error.
		eq(one.number("title"), nil) eq(one.text("size"), nil) eq(one.link("title"), nil) eq(one.flag("next"), nil)
		eq(keeper.person.thing(other.id), nil, "nothing was said about it")
		eq(keeper.person.named("song/1").id, keeper.person.named("song/1").id)
		assert(keeper.person.named("song/1").id ~= keeper.person.named("song/2").id)
		keeper.close()
	end)
end

function T.after_an_error_nothing_of_a_change_is_there()
	with_store(function(store)
		local one = store.new()
		store.change({ "begin" }, function() one.set("title", "Before") end)
		local songs = store.find({ kind = "song" })
		eq(songs.count(), 0)
		refused("no more", store.change, { "x" }, function()
			one.set("title", "After") one.set("kind", "song") one.set("new field", 1)
			store.new().set("title", "Another")
			eq(songs.count(), 1, "in the middle of it")
			error("no more", 0)
		end)
		eq(one.text("title"), "Before") eq(songs.count(), 0) eq(#store.log(), 1) eq(#one.was("new field"), 0)
		refused("outside of a change", one.set, "title", "x")
		refused("a change inside of a change", store.change, { "x" }, function() store.change({ "y" }, function() end) end)
		refused("isn't UTF-8", store.change, { "x" }, function() one.set("title", "\255") end)
		refused("not a number", store.change, { "x" }, function() one.set("title", 0 / 0) end)
		-- Nothing was written, so there is nothing to look up or to take back.
		store.change({ "x" }, function() one.set("title", "Before") end)
		eq(#store.log(), 1)
	end)
end

function T.a_program_never_writes_over_a_person()
	with_store(function(store, keeper)
		local page = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local bubble = ocr.new()
		ocr.change({ "read" }, function() bubble.set("text", "the m00n is red") end)
		local mine = store.thing(bubble.id)
		eq(mine.text("text"), "the m00n is red") eq(mine.link("of").id, page.id)
		store.change({ "correct" }, function() mine.set("text", "The moon is red") end)
		local newer = keeper.for_program({ program = "ocr", version = "1.3" }, page)
		newer.change({ "again" }, function() newer.thing(bubble.id).set("text", "the moon is re0") end)
		eq(mine.text("text"), "The moon is red")
		local said = mine.said("text")
		eq(#said, 2) eq(said[1].author.program, "") eq(said[2].value, "the moon is re0") eq(said[2].author.version, "1.3")
		store.change({ "never mind" }, function() mine.unsay("text") end)
		eq(mine.text("text"), "the moon is re0")
		store.change({ "there's no bubble" }, function() mine.set("text", nil) end)
		eq(mine.text("text"), nil)
	end)
end

-- Who can do what -------------------------------------------------------------------------------------------------------------

-- Everything that can be reached from what is handed out, by fields and by calling what only reads.
function T.what_is_handed_out_leads_no_further()
	with_store(function(store, keeper)
		local page, sword, mark, diary = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local function only_functions(record, what)
			for key, value in pairs(record) do
				if type(value) ~= "function" and not (key == "id" and type(value) == "string") then error(what .. " has " .. key, 0) end
			end
			eq(getmetatable(record), nil)
		end
		only_functions(ocr, "a store") only_functions(ocr.thing(page.id), "a thing") only_functions(ocr.thing(page.id).look(), "a look")
		only_functions(ocr.doing("x"), "undo") only_functions(ocr.at(1), "the past") only_functions(store, "the person's store")
		eq(ocr.by, nil) eq(ocr.for_program, nil) eq(ocr.settle, nil) eq(ocr.thing(page.id).look().set, nil) eq(ocr.thing(page.id).look().was, nil)
		-- Knowing an id or a name is not enough.
		eq(ocr.thing(diary.id), nil) eq(ocr.thing(sword.id), nil) eq(ocr.at(1).thing(diary.id), nil)
		local song = store.named("song/1")
		store.change({ "x" }, function() song.set("title", "Song") end)
		assert(ocr.named("song/1").id ~= song.id)
		eq(ocr.named("song/1").text("title"), nil)
		-- What is found, listed and looked up is only from in here.
		eq(ocr.find({}).count(), 2) eq(ocr.at(1).find({}).count(), 2) eq(ocr.find({ words = "secret" }).count(), 0)
		for _, entry in ipairs(ocr.log()) do
			eq(entry.says, nil, "words of others")
			for _, id in ipairs(entry.things()) do assert(id == page.id or id == mark.id) end
		end
		eq(#page.log(), 1) eq(page.log()[1].says, "begin")
	end)
end

function T.a_smaller_store_shows_only_the_titles_of_what_it_links_to()
	with_store(function(store, keeper)
		local page, sword, mark, diary = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local shown = ocr.thing(mark.id).links("shows")[1]
		eq(shown.id, sword.id) eq(shown.text("title"), "Sword")
		for _, read in ipairs({ function() return shown.text("text") end, function() return shown.said("text") end, function() return shown.was("text") end,
			function() return shown.look().text("text") end, function() return shown.at(1).text("text") end, function() return shown.parts() end,
			function() return shown.log() end, function() return shown.links("tags") end, function() return shown.before("text") end }) do
			refused("only the title of this can be read here", read)
		end
		refused("this isn't in here", ocr.within, shown)
		for _, change in ipairs({ function() shown.set("title", "mine") end, function() shown.delete() end, function() shown.unsay("title") end,
			function() shown.put_back(0) end, function() shown.set_link("of", ocr.thing(page.id)) end, function() shown.add("tags", shown, "a") end }) do
			pcall(ocr.change, { "x" }, change)
		end
		refused("this can't be changed here", ocr.change, { "x" }, function() shown.put_back(0) end)
		eq(#sword.log(), 1, "nobody changed it")
		-- The page itself leads to its entries.
		eq(page.parts()[1].links("shows")[1].text("text"), "about the sword")
		eq(diary.text("text"), "secret")
	end)
end

function T.nobody_speaks_as_somebody_else()
	with_store(function(store, keeper)
		local page, _, mark = manga(keeper)
		refused("a program needs a name", keeper.for_program, { program = "", version = "" }, page)
		local author = { program = "ocr", version = "1" }
		local ocr = keeper.for_program(author, page)
		-- Neither afterwards, nor in what is made from it.
		author.program = ""
		local inner = ocr.within(ocr.thing(mark.id))
		inner.change({ "x" }, function() inner.thing(mark.id).set("title", "mine") end)
		eq(mark.said("title")[1].author.program, "ocr")
		refused("this change belongs to a different author", store.change, { "x" }, function() ocr.thing(page.id).set("title", "forged") end)
		refused("this change belongs to a different author", ocr.change, { "x" }, function() page.set("title", "forged") end)
		eq(page.text("title"), "Chapter 3")
		-- Its undo is its own, whatever it calls it.
		store.doing("page").change({ "rename" }, function() page.set("title", "Chapter 4") end)
		eq(ocr.doing("page").says(), nil) eq(#ocr.doing("page").step(false).changed, 0) eq(#ocr.thing(page.id).doing("page").step(false).changed, 0)
		eq(page.text("title"), "Chapter 4")
	end)
end

-- Anybody can make a table that looks like a thing or a word, or change one.
function T.what_was_not_handed_out_opens_nothing()
	with_store(function(store, keeper)
		local page, sword, _, diary = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local here = ocr.thing(page.id)
		local copy = {}
		for key, value in pairs(here) do copy[key] = value end
		copy.id = diary.id
		local everything = keeper.for_program({ program = "reader", version = "1" })
		-- A program that is handed one thing, not the store.
		local only = everything.thing(page.id)
		local forged = {}
		for key, value in pairs(only) do forged[key] = value end
		forged.id = diary.id
		refused("this is no thing of this store", ocr.change, { "x" }, function() here.set_link("next", copy) end)
		refused("this is no thing of this store", ocr.within, copy)
		refused("this is no thing of this store", keeper.for_program, OCR, copy)
		refused("this is no thing of this store", only.change, { "x" }, function() only.set_link("next", forged) end)
		refused("this is no thing of this store", only.change, { "x" }, function() only.add("next", { id = diary.id }, "a") end)
		-- Changing the id of a real one doesn't make it another.
		only.id = diary.id
		only.change({ "x" }, function() only.set_link("next", only) end)
		eq(only.link("next").id, page.id)
		-- One that shows only its title doesn't become more by linking to it from a thing that shows all.
		local title_only = keeper.for_program({ program = "reader", version = "1" }, page).parts and nil or ocr.thing(page.id).parts()[1].links("shows")[1]
		eq(title_only.id, sword.id)
		refused("of another store", only.change, { "x" }, function() only.set_link("next", title_only) end)
		-- Words.
		refused("words come from", only.change, { { thing = diary.id, field = "text", after = true } }, function() only.set("a", 1) end)
		local word = only.after("a")
		word.thing, word.field = diary.id, "text"
		only.change({ "this: ", word }, function() only.set("a", 2) end)
		eq(only.log()[1].says, "this: 2")
	end)
end

function T.lists_and_words_say_nothing_about_what_is_outside()
	with_store(function(store, keeper)
		local page, sword, mark = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		-- What a link leads to is known by its id.
		local by_text = ocr.find({ order = "text" })
		eq(by_text.name(sword.id), "") eq(select(2, by_text.index_of(sword.id)), false)
		-- Where it would be in the list would tell what it says.
		ocr.change({ "x" }, function() for _, text in ipairs({ "a", "b" }) do ocr.new().set("text", text) end end)
		local place = by_text.index_of(sword.id)
		store.change({ "x" }, function() sword.set("text", "zzz") end)
		eq(by_text.index_of(sword.id), place)
		eq(ocr.find({ links = { shows = sword.id } }).count(), 1, "its own mark")
		-- A word from before there was anything to hide.
		local later = store.new()
		store.change({ "x" }, function() mark.set_link("next", later) end)
		local word = ocr.thing(mark.id).link("next").after("text")
		store.change({ "x" }, function() later.set("text", "hidden") end)
		pcall(ocr.change, { "it says ", word }, function() ocr.thing(page.id).set("a", 1) end)
		for _, entry in ipairs(ocr.log()) do assert(not (entry.says or ""):find("hidden", 1, true), entry.says) end
	end)
end

function T.nothing_leaves_or_enters_a_smaller_store()
	with_store(function(store, keeper)
		local page, sword, mark, diary = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local mine, here = ocr.new(), ocr.thing(mark.id)
		ocr.change({ "x" }, function() mine.set("text", "x") end)
		local shown = here.links("shows")[1]
		for _, change in ipairs({ function() mine.set_link("of", shown) end, function() mine.set_link("of", nil) end, function() mine.unsay("of") end,
			function() here.set_link("of", shown) end, function() ocr.thing(page.id).set_link("of", mine) end, function() mine.set("of", "x") end,
			function() mine.add("of", here, "a") end }) do
			refused("can't be moved out of here", ocr.change, { "x" }, change)
		end
		ocr.change({ "from one part to another" }, function() mine.set_link("of", here) end)
		eq(store.thing(mine.id).link("of").id, mark.id)
		-- Something that is only linked to until now isn't free for whoever comes first.
		local later = store.new()
		store.change({ "x" }, function() mark.set_link("next", later) end)
		refused("this can't be changed here", ocr.change, { "x" }, function() here.link("next").set("text", "mine") end)
		-- Moved away by the person, it can't be reached any more, not by undo either.
		local doing = ocr.doing("x")
		doing.change({ "y" }, function() mine.set("text", "y") end)
		store.change({ "move" }, function() store.thing(mine.id).set_link("of", diary) end)
		eq(ocr.thing(mine.id), nil)
		refused("only the title", mine.text, "text")
		local back = doing.step(false)
		eq(#back.changed, 0) eq(back.left[1].id, mine.id) eq(back.left[1].why, "elsewhere") eq(store.thing(mine.id).text("text"), "y")
		eq(sword.text("text"), "about the sword")
	end)
end

function T.things_on_each_other_in_a_circle_end_nowhere()
	with_store(function(store, keeper)
		local page = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		local one, other = ocr.new(), ocr.new()
		ocr.change({ "x" }, function() one.set("text", "one") other.set("text", "other") other.set_link("of", one) end)
		ocr.change({ "x" }, function() one.set_link("of", other) end)
		-- They are on no page any more, and nothing waits for an end.
		eq(ocr.thing(one.id), nil) eq(ocr.find({}).count(), 2) eq(#page.parts(), 1) eq(#ocr.log(), 1)
		eq(store.thing(one.id).parts()[1].id, other.id) eq(store.find({}).count(), 6)
		store.change({ "x" }, function() store.thing(one.id).set_link("of", page) end)
		eq(ocr.thing(other.id).text("text"), "other") eq(ocr.find({}).count(), 4)
		-- The page itself in a circle with its part.
		store.change({ "x" }, function() page.set_link("of", store.thing(other.id)) end)
		eq(ocr.find({}).count(), 4) eq(ocr.thing(page.id).text("title"), "Chapter 3")
	end)
end

-- Undo and history --------------------------------------------------------------------------------------------------------------

function T.undo_leaves_what_others_wrote_since()
	with_store(function(store, keeper)
		local page = manga(keeper)
		local doing = store.doing("page")
		doing.change({ "rename “", page.before("title"), "” to “", page.after("title"), "”" }, function() page.set("title", "Mine") page.set("number", 8) end)
		eq(doing.says(), "rename “Chapter 3” to “Mine”")
		local ocr = keeper.for_program(OCR, page)
		ocr.change({ "x" }, function() ocr.thing(page.id).set("title", "Its own") end)
		store.change({ "elsewhere" }, function() page.set("title", "Theirs") end)
		local back = doing.step(false)
		eq(words(back.changed), page.id) eq(#back.left, 1) eq(back.left[1].id, page.id) eq(back.left[1].field, "title") eq(back.left[1].why, "changed")
		eq(page.text("title"), "Theirs") eq(page.number("number"), 7) eq(#page.said("title"), 2)
		eq(doing.says(), nil) eq(select(2, doing.says()), "rename “Chapter 3” to “Mine”")
		eq(page.log()[1].says, "take back: rename “Chapter 3” to “Mine”")
		doing.step(true)
		eq(page.number("number"), 8) eq(page.text("title"), "Theirs")
		doing.step(false)
		-- Something else done after going back: there's no way forth any more.
		doing.change({ "number" }, function() page.set("number", 9) end)
		eq(doing.says(), "number") eq(select(2, doing.says()), nil)
		eq(#doing.step(true).changed, 0) eq(page.number("number"), 9)
	end)
end

-- Two windows delete the same song: whoever takes theirs back doesn't speak for the other.
function T.undo_takes_back_only_ones_own_word()
	with_store(function(store)
		local song, part = store.new(), store.new()
		store.change({ "x" }, function() song.set("title", "One") part.set("title", "Line") part.set_link("of", song) end)
		local one, other = store.doing("one"), store.doing("other")
		local function delete() song.delete() end
		one.change({ "delete" }, delete) other.change({ "delete" }, delete)
		local back = one.step(false)
		eq(#back.changed, 0) eq(#back.left, 2) eq(back.left[1].why, "deleted") eq(back.left[1].field, "gone") eq(back.change, nil)
		eq(song.is_gone(), true)
		-- Nobody else stands behind it now.
		back = other.step(false)
		eq(#store.log(), 4) eq(back.change, 4)
		eq(#back.changed, 0) eq(back.left[1].why, "said") eq(song.is_gone(), true)

		-- The other way round: whoever comes back to what somebody else said leaves it to them.
		song.change({ "x" }, function() song.restore() end)
		eq(song.is_gone(), false) eq(part.is_gone(), false)
		one.change({ "delete" }, delete) other.change({ "delete" }, delete)
		eq(other.step(false).left[1].why, "said") eq(#one.step(false).changed, 2) eq(song.is_gone(), false) eq(part.is_gone(), false)
		-- And again, in the order in which it was done.
		eq(#one.step(true).changed, 2) eq(song.is_gone(), true)
		eq(#other.step(true).changed, 0) eq(#one.step(false).changed, 0) eq(song.is_gone(), true)
		-- What went at once comes back at once, however often it was said.
		song.change({ "x" }, function() song.restore() end)
		eq(song.is_gone(), false) eq(part.is_gone(), false)
	end)
end

function T.undo_that_takes_back_nothing_is_no_change()
	with_store(function(store)
		local song, doing = store.new(), store.doing("a window")
		doing.change({ "bring in" }, function() song.set("title", "One") song.set("kind", "song") end)
		doing.change({ "rename" }, function() song.set("title", "Two") end)
		store.change({ "delete" }, function() song.delete() end)
		local before = #store.log()
		local back = doing.step(false)
		eq(#back.changed, 0) eq(#back.left, 1) eq(back.left[1].id, song.id) eq(back.left[1].field, "title") eq(back.left[1].why, "deleted") eq(back.change, nil)
		eq(#store.log(), before) eq(song.text("title"), "Two")
		-- There's nothing to do again, and the next step is about what was done before that.
		local says, again = doing.says()
		eq(says, "bring in") eq(again, nil)
		eq(#doing.step(true).changed, 0) eq(#store.log(), before)
		store.change({ "x" }, function() song.restore() end)
		eq(song.text("title"), "Two") eq(song.is_gone(), false)

		-- Somebody else did the same already.
		doing.change({ "rename" }, function() song.set("title", "Three") end)
		store.change({ "x" }, function() song.set("title", "Two") end)
		back = doing.step(false)
		eq(back.left[1].why, "already") eq(back.change, nil)
		-- Nothing at all was done.
		back = store.doing("nobody").step(false)
		eq(#back.changed + #back.left, 0) eq(back.change, nil)
	end)
end

-- Undoing what made a page: nothing may be left on something that isn't there.
function T.undo_of_a_page_takes_what_programs_put_on_it_along()
	with_store(function(store, keeper)
		local page, mark, doing = store.new(), store.new(), store.doing("a window")
		doing.change({ "new page" }, function() page.set("kind", "page") page.set("title", "One") mark.set("kind", "part") mark.set_link("of", page) end)
		local ocr = keeper.for_program(OCR, page)
		local line, note = ocr.new(), ocr.new()
		ocr.change({ "read" }, function() line.set("text", "a line") note.set("text", "on the mark") note.set_link("of", ocr.thing(mark.id)) end)
		local all = store.find({})
		eq(all.count(), 4)
		local back = doing.step(false)
		eq(#back.changed, 4) eq(#back.left, 0) eq(all.count(), 0) eq(page.is_gone(), true) eq(store.thing(note.id).is_gone(), true)
		refused("is deleted", ocr.change, { "x" }, function() ocr.new().set("text", "late") end)
		eq(#doing.step(true).changed, 4) eq(all.count(), 4) eq(#page.parts(), 2) eq(page.text("title"), "One")

		-- A person has written on it since: then it's no longer only this change that it's there for.
		store.change({ "correct" }, function() store.thing(line.id).set("text", "a better line") end)
		back = doing.step(false)
		eq(#back.changed, 0) eq(back.left[1].why, "changed") eq(back.change, nil) eq(all.count(), 4)

		-- With nothing else on it, nothing of it stays, and nothing can be put there from then on.
		local other = store.new()
		doing.change({ "new page" }, function() other.set("title", "Two") end)
		local late = keeper.for_program(OCR, other)
		eq(#doing.step(false).changed, 1) eq(other.is_gone(), false) eq(all.count(), 4)
		refused("is deleted", late.change, { "x" }, function() late.new().set("text", "late") end)
		refused("is deleted", store.change, { "x" }, function() mark.set_link("of", other) end)
		eq(#doing.step(true).changed, 1) eq(other.text("title"), "Two")
	end)
end

-- What was on something comes back only with it.
function T.undo_puts_nothing_on_what_is_deleted()
	with_store(function(store)
		local page, line, doing = store.new(), store.new(), store.doing("a window")
		store.change({ "x" }, function() page.set("title", "One") line.set("text", "a line") line.set_link("of", page) end)
		doing.change({ "delete" }, function() line.delete() end)
		store.change({ "x" }, function() page.delete() end)
		eq(doing.step(false).left[1].why, "deleted") eq(line.is_gone(), true)
		store.change({ "x" }, function() page.restore() line.restore() end)
		eq(line.is_gone(), false)
		local other = store.new()
		doing.change({ "move" }, function() other.set("title", "Two") line.set_link("of", other) end)
		store.change({ "x" }, function() page.delete() end)
		local back = doing.step(false)
		eq(line.link("of").id, other.id) eq(#back.changed, 0) eq(other.is_gone(), false)
		-- The line can't go back, so what it's on can't go either.
		eq(back.left[1].field .. " " .. back.left[1].why, "title changed") eq(back.left[2].field .. " " .. back.left[2].why, "of deleted")
	end)
end

function T.words_quote_only_the_beginning_of_a_long_value()
	with_store(function(store)
		local song = store.new()
		local function said(title)
			store.change({ "rename to “", song.after("title"), "”" }, function() song.set("title", title) end)
			return store.log(nil, 1)[1].says
		end
		eq(said(("a"):rep(60)), "rename to “" .. ("a"):rep(60) .. "”")
		eq(said(("a"):rep(61)), "rename to “" .. ("a"):rep(60) .. "…”")
		eq(said(("剣"):rep(60)), "rename to “" .. ("剣"):rep(60) .. "”")
		eq(said(("剣"):rep(100000)), "rename to “" .. ("剣"):rep(60) .. "…”")
		eq(said("one\n\n  two\tthree"), "rename to “one two three”")
		eq(said((" "):rep(5000) .. "x"), "rename to “ …”")
		eq(song.was("title")[1].value(), (" "):rep(5000) .. "x")
	end)
end

function T.a_list_gives_all_its_ids_at_once()
	with_store(function(store, keeper)
		store.change({ "x" }, function()
			for i = 1, 200 do
				local new = store.new()
				new.set("kind", i % 50 == 0 and "rare" or "song") new.set("title", "Song " .. i * 7919 % 211)
			end
		end)
		finish(keeper)
		for _, query in ipairs({ { kind = "song" }, { kind = "rare" }, { words = "song 1" }, { words = "nothing" }, {} }) do
			local list = store.find(query)
			local ids = list.ids()
			eq(#ids, list.count())
			for i, id in ipairs(ids) do eq(id, list.key_at(i)) end
		end
	end)
end

-- Changes that take long ------------------------------------------------------------------------------------------------------------------

-- Inside of f, each change stands still at every value that it writes.
local function standing_still(f)
	local usual = stores.AMOUNTS.change_ms
	change_ms, stores.AMOUNTS.change_ms = 0, 0
	local ok, why = pcall(f)
	change_ms, stores.AMOUNTS.change_ms = math.huge, usual
	if not ok then error(why, 0) end
end

function T.a_change_that_takes_long_is_seen_as_a_whole()
	with_store(function(store, keeper, path)
		local second = open(path)
		local songs = {}
		store.change({ "x" }, function() for i = 1, 40 do songs[i] = store.new() songs[i].set("kind", "song") songs[i].set("title", "Song") end end)
		finish(keeper)
		local list, theirs, doing = store.find({ kind = "song" }), second.person.find({ kind = "song" }), store.doing("a window")
		second.notice()
		eq(list.count(), 40) eq(theirs.count(), 40)
		standing_still(function()
			local order, count = {}, nil
			local function ended(name) return function(why) order[#order + 1] = why or name end end
			eq(doing.change({ "delete all" }, function()
				-- Whoever writes sees what they wrote, in a list that others look at as well.
				for i, song in ipairs(songs) do
					song.delete()
					if i == 2 then eq(list.count(), 38) end
				end
				count = list.count()
			end, ended("all")), false)
			-- What is done meanwhile comes after it, and finds what it left.
			eq(store.change({ "rename" }, function() songs[1].set("title", songs[1].is_gone() and "deleted" or "there") end, ended("rename")), false)
			eq(doing.step(false, function(why, back) order[#order + 1] = why or "back " .. #back.changed end), nil)
			local last = 0
			for _ = 1, 20 do
				keeper.work(0)
				local waiting, wrote = keeper.waiting()
				eq(waiting, 3) assert(wrote and wrote >= last, "it doesn't say how far it is")
				last = wrote
				eq(list.count(), 40) eq(songs[1].is_gone(), false) eq(#store.log(), 1) eq(doing.says(), nil)
				second.notice() eq(theirs.count(), 40)
				eq(keeper.settle(function() end), false)
			end
			assert(last > 5)
			-- Others have to wait with what they write.
			eq(second.person.change({ "x" }, function() second.person.thing(songs[2].id).set("title", "Theirs") end, ended("theirs")), false)
			local is_seen, of = false, nil
			while keeper.waiting() > 0 do
				keeper.work(0)
				if order[1] and not order[2] then is_seen = is_seen or list.count() == 0 end
				if order[2] then of = select(3, keeper.waiting()) or of end
			end
			eq(count, 0) eq(is_seen, true) eq(of, 40)
			while second.waiting() > 0 do second.work(0) end
			eq(words(order), "all rename back 40 theirs")
		end)
		keeper.notice()
		eq(list.count(), 40) eq(songs[1].text("title"), "deleted") eq(songs[2].text("title"), "Theirs")
		eq(#store.log(), 5) eq(store.log()[4].says, "delete all") eq(select(2, doing.says()), "delete all")
		second.close()
	end)
end

function T.a_change_finds_the_parts_that_it_has_just_put_on_something()
	with_store(function(store)
		local page, part, other = store.new(), store.new(), store.new()
		store.change({ "x" }, function()
			page.set("kind", "page") part.set("title", "Part") other.set("title", "Other")
			part.set_link("of", page)
			eq(#page.parts(), 1)
			other.set_link("of", page)
			page.delete()
		end)
		eq(part.is_gone(), true) eq(other.is_gone(), true)
	end)
end

function T.nothing_of_a_long_change_stays_if_it_fails_or_the_program_ends()
	with_store(function(store, keeper, path)
		local song = store.new()
		store.change({ "x" }, function() song.set("title", "One") end)
		standing_still(function()
			local why
			eq(store.change({ "wrong" }, function()
				for i = 1, 20 do store.new().set("title", "New " .. i) end
				song.set("title", "Two")
				error("no more", 0)
			end, function(reason) why = reason end), false)
			while keeper.waiting() > 0 do
				eq(store.find({}).count(), 1)
				keeper.work(0)
			end
			eq(why, "no more") eq(song.text("title"), "One") eq(store.find({}).count(), 1) eq(#store.log(), 1)
			-- Somebody opens it while it's under way, as if this program had ended there.
			store.change({ "later" }, function() for i = 1, 20 do store.new().set("title", "New " .. i) end end)
			for _ = 1, 10 do keeper.work(0) end
			assert(select(2, keeper.waiting()) > 5)
			local other = open(path)
			eq(other.person.find({}).count(), 1) eq(#other.person.log(), 1)
			other.close()
			eq(keeper.close(), 0)
		end)
		local again = open(path)
		eq(again.person.find({}).count(), 21) eq(#again.person.log(), 2)
		again.close()
		keeper.close = function() end
	end)
end

-- What a change calls may be something that can't stand still, or something that stands still itself.
function T.a_long_change_can_do_what_any_change_can()
	with_store(function(store, keeper)
		standing_still(function()
			local count, trouble = 0, nil
			local words_of_it = {}
			store.change({ "x" }, function()
				local text = ("a b c d "):gsub("%a", function(letter)
					local new = store.new()
					new.set("title", letter)
					words_of_it[#words_of_it + 1] = new
				end)
				eq(text, "a b c d ")
				table.sort(words_of_it, function(a, b)
					a.set("asked", true)
					return a.text("title") > b.text("title")
				end)
				local list = coroutine.wrap(function() for i = 1, 5 do store.new().set("title", "n" .. i) coroutine.yield(i) end end)
				for _ = 1, 5 do count = count + list() end
				refused("a change inside of a change", store.change, { "y" }, function() end)
			end, function(why) trouble = why end)
			while keeper.waiting() > 0 do keeper.work(0) end
			eq(trouble, nil) eq(count, 15) eq(words_of_it[1].text("title"), "d") eq(store.find({}).count(), 9)
		end)
	end)
end

function T.undo_is_there_after_opening_again()
	with_file(function(path)
		local keeper = open(path)
		local page = manga(keeper)
		for n = 1, 3 do keeper.person.doing("page").change({ "change " .. n }, function() page.set("number", n) end) end
		keeper.person.doing("page").step(false)
		keeper.close()
		keeper = open(path)
		local doing = keeper.person.doing("page")
		eq(doing.says(), "change 2") eq(select(2, doing.says()), "change 3")
		page = assert(keeper.person.thing(page.id))
		doing.step(false) eq(page.number("number"), 1) doing.step(false) eq(page.number("number"), 7)
		for _ = 1, 3 do doing.step(true) end
		eq(page.number("number"), 3)
		keeper.close()
	end)
end

function T.any_earlier_state_can_be_seen_and_brought_back()
	with_store(function(store, keeper)
		local page, sword, mark = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		ocr.change({ "read" }, function() ocr.thing(page.id).set("language", "ja") end)
		store.change({ "change all" }, function() page.set("title", "Other") mark.take("shows", sword) sword.delete() end)
		ocr.change({ "read again" }, function() ocr.thing(page.id).set("language", "en") end)
		local later = store.new()
		store.change({ "something new" }, function() later.set("kind", "page") later.set("title", "Later") end)
		-- A field: what it was, who said so and when.
		local was = page.was("title")
		eq(#was, 2) eq(was[1].value(), "Other") eq(was[2].value(), "Chapter 3") eq(was[2].ended, was[1].change) eq(was[1].ended, nil)
		eq(was[1].says, "change all") eq(was[2].author.program, "") assert(was[1].time > was[2].time)
		eq(#page.was("title", 3), 1) eq(#page.was("title", nil, 1), 1) eq(page.was("language")[2].author.program, "ocr")
		-- A thing.
		eq(page.at(2).text("title"), "Chapter 3") eq(page.at(2).text("language"), "ja") eq(page.at(1).text("language"), nil) eq(page.at(0).text("title"), nil)
		eq(#mark.at(2).links("shows"), 1) eq(#mark.at(3).links("shows"), 0) eq(sword.at(2).is_gone(), false) eq(sword.at(3).is_gone(), true)
		-- Everything.
		eq(store.at(2).find({ kind = "page" }).count(), 1) eq(store.at(2).thing(store.at(2).find({ kind = "page" }).key_at(1)).text("title"), "Chapter 3")
		eq(store.at(2).find({ kind = "entry" }).count(), 1) eq(store.at(3).find({ kind = "entry" }).count(), 0) eq(store.at(0).find({}).count(), 0)
		eq(store.moment(was[2].time), 1) eq(store.moment(0), 0) eq(store.moment(math.huge), 5)
		eq(#store.log(), 5) eq(store.log(4, 2)[1].change, 3) eq(#store.log(4, 2), 2) eq(words(store.log()[1].things()), later.id)
		-- Back: one field, all of it, and that taken back again.
		local doing = store.doing("back")
		doing.change({ "the title as it was" }, function() page.put_back(2, "title") end)
		eq(page.text("title"), "Chapter 3") eq(page.text("language"), "en")
		doing.change({ "as it was" }, function() store.put_back(2) end)
		eq(page.text("language"), "ja", "what a program said is said by the person now") eq(page.said("language")[1].author.program, "")
		eq(page.said("language")[2].value, "en") eq(sword.is_gone(), false) eq(#mark.links("shows"), 1) eq(later.is_gone(), true)
		eq(store.find({ kind = "page" }).count(), 1)
		doing.step(false)
		eq(later.is_gone(), false) eq(sword.is_gone(), true) eq(page.text("language"), "en")
	end)
end

-- The first of its kind, looked for in the same change, which then comes to nothing: what it had begun to sort is gone, too.
function T.a_kind_that_a_failed_change_was_the_first_to_use_is_sorted_later()
	with_file(function(path)
		local keeper = open(path)
		local store = keeper.person
		refused("no more", store.change, { "x" }, function()
			store.new().set("kind", "song")
			eq(store.find({ kind = "song" }).count(), 1)
			error("no more", 0)
		end)
		eq(store.find({ kind = "song", order = "size" }).count(), 0)
		finish(keeper)
		local thing = store.new()
		store.change({ "x" }, function() thing.set("kind", "song") thing.set("title", "One") end)
		finish(keeper)
		-- Another one has only what is in the file.
		local other = open(path)
		for _, one in ipairs({ keeper, other }) do
			eq(words(list_of(one.person.find({ kind = "song" }))), thing.id)
			eq(words(list_of(one.person.find({ words = "one" }))), thing.id)
		end
		other.close()
		keeper.close()
	end)
end

-- Only what was replaced is kept, with a whole one now and then.
function T.a_long_text_costs_little_and_every_state_of_it_is_there()
	with_store(function(store, _, path)
		local lines = {}
		for i = 1, 4000 do lines[i] = "Line " .. i .. " of a long text." end
		local text, all = table.concat(lines, "\n"), {}
		local book = store.new()
		store.change({ "begin" }, function() book.set("title", "Book") book.set("text", text) end)
		all[1] = text
		local seed = 1
		for n = 2, 2300 do
			seed = seed * 16807 % 2147483647
			local at = seed % #text
			text = text:sub(1, at) .. " typed " .. n .. text:sub(at + (n % 3 == 0 and 9 or 1))
			if n % 500 == 0 then text = text:gsub("Line", "Row " .. n) end
			store.change({ "write" }, function()
				-- What is written twice in one change counts once.
				if n % 7 == 0 then book.set("text", "in between") end
				book.set("text", text)
			end)
			all[n] = text
		end
		for n = 1, 2300, 77 do assert(book.at(n).text("text") == all[n], n) end
		local was = book.was("text", nil, 5000)
		eq(#was, 2300)
		for _, one in ipairs({ 1, 2, 1000, 2300 }) do assert(was[one].value() == all[2301 - one], one) end
		local size = support.files.stat(path).size + support.files.stat(path .. "-wal").size
		-- Whole, it would be 250 MB. The log alone may have 4 MB.
		assert(size < 12e6, "it takes " .. size)
	end)
end

function T.differences_give_back_what_they_were_made_from()
	local seed = 7
	local function random(most)
		seed = seed * 16807 % 2147483647
		return seed % most + 1
	end
	for _ = 1, 3000 do
		local parts = {}
		for i = 1, random(400) do parts[i] = string.char(96 + random(3)) end
		local old = "s" .. table.concat(parts):rep(random(40))
		local from, to = random(#old), random(#old)
		local new = "s" .. (old:sub(2, from) .. ("b"):rep(random(9) - 1) .. old:sub(to + 1)):sub(1, random(20000))
		local difference = packed.difference(old, new)
		if difference then
			eq(packed.undiffer(difference, new), old)
			assert(#difference < #old)
		end
	end
	eq(packed.difference("s" .. ("x"):rep(100), "s"), nil)
	for _, n in ipairs({ 0, 1, 127, 128, 300, 2 ^ 31, 2 ^ 53 }) do eq(packed.read(packed.number(n), 1), n) end
end

-- Finding -----------------------------------------------------------------------------------------------------------------------

function T.a_list_stays_right_while_things_change()
	with_store(function(store, keeper)
		local songs = {}
		store.change({ "begin" }, function()
			for i = 1, 200 do
				songs[i] = store.named("song/" .. i)
				songs[i].set("kind", "song") songs[i].set("title", ("Song %03d"):format(i)) songs[i].set("seconds", 1000 - i)
			end
		end)
		local by_title, by_length = store.find({ kind = "song" }), store.find({ kind = "song", order = "seconds" })
		-- Never sorted by that, so by title until it is.
		eq(by_length.count(), 200) eq(by_length.key_at(1), songs[1].id) eq(by_length.is_done(), false)
		finish(keeper)
		eq(by_length.is_done(), true)
		eq(by_title.count(), 200) eq(by_title.key_at(1), songs[1].id) eq(by_length.key_at(1), songs[200].id) eq(by_title.key_at(201), nil) eq(by_title.key_at(0), nil)
		eq(by_title.index_of(songs[7].id), 7)
		store.change({ "x" }, function() songs[7].set("title", "a first one") songs[8].delete() songs[9].set("seconds", 1) end)
		eq(by_title.key_at(1), songs[7].id) eq(by_title.count(), 199) eq(by_length.key_at(1), songs[9].id)
		-- Where something was that is gone now, with the one that took its place.
		local at, there = by_title.index_of(songs[8].id)
		eq(there, false) eq(by_title.key_at(at), songs[9].id)
		store.change({ "x" }, function() for i = 1, 100 do songs[i].set("title", "z" .. i) end end)
		eq(by_title.key_at(1), songs[101].id) eq(by_title.count(), 199)
		eq(store.find({ kind = "song", words = "Z10" }).count(), 2) eq(store.find({ kind = "none" }).count(), 0)
		eq(by_title.name(songs[101].id), "song 101")
	end)
end

function T.a_kind_first_sorted_by_another_field_is_in_every_list()
	with_store(function(store, keeper)
		-- The kind has a name, but nothing is of it.
		local one = store.new()
		store.change({ "x" }, function() one.set("kind", "page") one.set("size", 1) end)
		store.change({ "x" }, function() one.set("kind", "other") one.set("a", "song") end)
		store.change({ "x" }, function() one.set("kind", "song") one.set("kind", "other") end)
		eq(store.find({ kind = "song", order = "size" }).count(), 0)
		finish(keeper)
		store.change({ "x" }, function() one.set("kind", "song") end)
		eq(store.find({ kind = "song", order = "size" }).count(), 1) eq(store.find({ kind = "song" }).count(), 1) eq(store.find({}).count(), 1)
	end)
end

-- What isn't done at once -----------------------------------------------------------------------------------------------------------

-- Runs f with everything in pieces as small as these.
local function in_small_pieces(f)
	local before = {}
	for amounts, small in pairs({ [require("things.found").AMOUNTS] = { few = 2, rows = 4, walked = 3, read = 2, first = 1 },
		[require("things.kept").AMOUNTS] = { things = 2, pieces = 1 } }) do
		local usual = {}
		for name, value in pairs(small) do usual[name], amounts[name] = amounts[name], value end
		before[amounts] = usual
	end
	tick = 10
	local ok, why = pcall(f)
	tick = 0.1
	for amounts, usual in pairs(before) do for name, value in pairs(usual) do amounts[name] = value end end
	if not ok then error(why, 0) end
end

-- 60 songs, "Song 01" to "Song 60", in a store that does everything in small pieces.
local function with_songs(f)
	in_small_pieces(function()
		with_store(function(store, keeper)
			local songs = {}
			store.change({ "begin" }, function()
				for i = 1, 60 do
					songs[i] = store.new()
					songs[i].set("kind", "song") songs[i].set("title", ("Song %02d"):format(i)) songs[i].set("size", 100 - i)
				end
			end)
			f(store, keeper, songs)
		end)
	end)
end

local function titles(store, list)
	local all, seen = {}, {}
	for i = 1, list.count() do
		local id = list.key_at(i)
		assert(not seen[id], "twice")
		seen[id] = true
		all[i] = store.thing(id).text("title")
	end
	return table.concat(all, ","), #all
end

function T.a_list_grows_only_at_its_end()
	with_songs(function(store, keeper, songs)
		local list, before, growing = store.find({ kind = "song" }), "", 0
		while not list.is_done() do
			local now = titles(store, list)
			eq(now:sub(1, #before), before)
			if now ~= before then growing = growing + 1 end
			before = now
			-- The last one isn't in it yet, and whether it will be isn't known.
			if list.count() < 60 then
				local index, is_there = list.index_of(songs[60].id)
				eq(index, nil) eq(is_there, false) eq(list.index_of("nothing"), nil)
			end
			keeper.work(0)
		end
		eq(list.index_of(songs[60].id), 60) eq(list.index_of("nothing"), 1)
		assert(growing > 5)
		eq(select(2, titles(store, list)), 60)
	end)
end

-- Things of each kind are read ahead, so one that changes its kind can have been read as both.
function T.what_changes_its_kind_while_a_list_of_all_is_made_is_in_it_once()
	for ahead = 1, 6 do
		with_songs(function(store, keeper, songs)
			store.change({ "kinds" }, function() for i = 2, 60, 2 do songs[i].set("kind", "other") end end)
			local list, moved = store.find({}), 0
			while not list.is_done() do
				keeper.work(0)
				local song = songs[list.count() + ahead]
				if song and not list.is_done() then
					moved = moved + 1
					store.change({ "move" }, function() song.set("kind", song.text("kind") == "song" and "other" or "song") end)
				end
				titles(store, list)
			end
			assert(moved > 5)
			eq(select(2, titles(store, list)), 60)
		end)
	end
end

-- What a change asks a list isn't for the window that shows it, which has no reason to begin anew.
function T.a_list_that_a_long_change_asks_stays_as_it_is_for_others()
	with_songs(function(store, keeper)
		local list = store.find({ kind = "song" })
		while not list.is_done() do keeper.work(0) end
		local before = titles(store, list)
		standing_still(function()
			local first = store.thing(list.key_at(1))
			eq(store.change({ "delete" }, function()
				first.delete()
				eq(list.count(), 59)
				for i = 1, 10 do store.new().set("title", "Other " .. i) end
			end), false)
			for _ = 1, 8 do
				keeper.work(0)
				eq(list.is_done(), true) eq(titles(store, list), before)
			end
			while keeper.waiting() > 0 do keeper.work(0) end
			while not list.is_done() do keeper.work(0) end
			eq(list.count(), 59)
		end)
	end)
end

-- What was found already moves behind the place that was reached, and the other way around.
function T.what_changes_while_a_list_is_made_is_in_it_once()
	for reached = 1, 20 do
		with_songs(function(store, keeper, songs)
			local list = store.find({ kind = "song" })
			for _ = 1, reached do keeper.work(0) end
			list.count()
			store.change({ "x" }, function() songs[1].set("title", "Song 99") songs[59].set("title", "Song 00") end)
			while not list.is_done() do
				titles(store, list)
				keeper.work(0)
			end
			local all, count = titles(store, list)
			eq(count, 60) eq(all:sub(1, 15), "Song 00,Song 02") eq(all:sub(-15), "Song 60,Song 99")
		end)
	end
end

function T.very_many_changes_while_a_list_is_made_leave_nothing_twice()
	for reached = 1, 20 do
		with_songs(function(store, keeper, songs)
			local list = store.find({ kind = "song" })
			list.count()
			finish(keeper)
			eq(list.count(), 60)
			-- So many that it's made anew, and the old one stays until then.
			store.change({ "x" }, function() for i = 1, 10 do songs[i].set("size", 1) end end)
			for _ = 1, reached do titles(store, list) keeper.work(0) end
			store.change({ "x" }, function() for i = 1, 10 do songs[i].set("title", "Song 9" .. i % 10) songs[60 - i].set("title", "Song 0" .. i % 10) end end)
			while not list.is_done() do titles(store, list) keeper.work(0) end
			local all, count = titles(store, list)
			eq(count, 60) eq(all:sub(1, 15), "Song 00,Song 01") eq(all:sub(-15), "Song 98,Song 99")
		end)
	end
end

function T.the_past_is_right_whatever_changes_while_it_is_looked_up()
	for reached = 1, 60, 3 do
		with_songs(function(store, keeper, songs)
			store.change({ "x" }, function() for i = 1, 60, 5 do songs[i].set("title", "Other " .. i) end end)
			local list = store.at(1).find({ kind = "song" })
			for _ = 1, reached do list.count() keeper.work(0) end
			store.change({ "x" }, function() for i = 2, 60, 3 do songs[i].set("title", "A " .. i) end end)
			finish(keeper)
			eq(list.is_done(), true) eq(list.count(), 60)
			for i = 1, 60 do eq(list.key_at(i), songs[i].id) end
		end)
	end
end

function T.what_changes_while_things_are_sorted_is_sorted_as_well()
	for reached = 1, 40, 2 do
		with_songs(function(store, keeper, songs)
			local list = store.find({ kind = "song", order = "size" })
			eq(list.key_at(1), songs[1].id, "by title until then") eq(list.is_done(), false)
			for _ = 1, reached do keeper.work(0) end
			-- From behind the place that sorting has reached to before it, by its title.
			store.change({ "x" }, function() songs[60].set("title", "A") songs[1].set("title", "Z") songs[30].set("size", 0) end)
			finish(keeper)
			eq(list.is_done(), true) eq(list.count(), 60) eq(list.key_at(1), songs[30].id) eq(list.key_at(2), songs[60].id) eq(list.key_at(60), songs[1].id)
		end)
	end
end

-- The first thing of a kind that was never sorted by this comes while a list is there, or is being made.
function T.a_new_kind_leaves_lists_sorted()
	for reached = 0, 30 do
		with_songs(function(store, keeper, songs)
			finish(keeper)
			local all = store.find({ order = "size" })
			all.count()
			finish(keeper)
			eq(all.is_done(), true) eq(all.key_at(1), songs[60].id)
			local some = store.find({ order = "size", words = "song" })
			some.count()
			for _ = 1, reached do keeper.work(0) end
			local new = store.new()
			store.change({ "x" }, function() new.set("kind", "other") new.set("title", "A song") new.set("size", 70) end)
			-- 40 is the size of the last one, 99 that of the first.
			eq(all.is_done(), true) eq(all.key_at(1), songs[60].id) eq(all.index_of(new.id), 32)
			while not some.is_done() do keeper.work(0) end
			eq(some.count(), 61) eq(some.key_at(1), songs[60].id) eq(some.index_of(new.id), 32) eq(some.key_at(61), songs[1].id)
		end)
	end
end

-- So many of them that the lists are made anew, which are by title until the new ones are sorted.
function T.a_list_by_a_field_that_nothing_has_yet_is_sorted_once_something_has()
	with_store(function(store, keeper)
		local first, second = store.new(), store.new()
		store.change({ "make" }, function()
			first.set("title", "a") second.set("title", "b")
		end)
		local list, told = store.find({ order = "size" }), 0
		finish(keeper)
		eq(words(list_of(list)), words({ first.id, second.id })) eq(list.is_done(), true)
		local changes = require("things.changes")
		local reader = changes.reader(function() told = told + 1 end)
		changes.reading(reader, function() list_of(list) return true end)
		store.change({ "sizes" }, function()
			first.set("size", 2) second.set("size", 1)
		end)
		changes.reading(reader, function() list_of(list) return true end)
		told = 0
		finish(keeper)
		eq(list.is_done(), true) eq(words(list_of(list)), words({ second.id, first.id }))
		assert(told > 0, "nobody was told that it's sorted now")
	end)
end

-- Both at once: it's sorted now, and something else was changed.
function T.a_list_of_the_past_is_sorted_though_things_changed_meanwhile()
	with_file(function(path)
		local keeper, other = open(path), open(path)
		local store = keeper.person
		local first, second = store.new(), store.new()
		store.change({ "make" }, function()
			first.set("title", "a") first.set("size", 2) second.set("title", "b") second.set("size", 1)
		end)
		local list = store.at(store.moment(math.huge)).find({ order = "size" })
		eq(list.count(), 2) eq(list.is_done(), false)
		other.notice()
		finish(other)
		other.person.change({ "more" }, function() other.person.new().set("title", "c") end)
		keeper.notice()
		list.count()
		finish(keeper)
		eq(list.is_done(), true) eq(words(list_of(list)), words({ second.id, first.id }))
		other.close()
		keeper.close()
	end)
end

function T.many_of_a_new_kind_are_sorted_before_a_list_is_done()
	for reached = 0, 40 do
		with_songs(function(store, keeper, songs)
			local all, some = store.find({ order = "size" }), store.find({ order = "size", words = "song" })
			all.count()
			finish(keeper)
			all.count() some.count()
			for _ = 1, reached do keeper.work(0) end
			store.change({ "x" }, function()
				for i = 1, 6 do
					local new = store.new()
					new.set("kind", "other") new.set("title", "Song " .. i) new.set("size", i)
				end
			end)
			for _, list in ipairs({ some, all, some }) do
				while not list.is_done() do keeper.work(0) end
				eq(list.count(), 66)
				for i = 1, 6 do eq(store.thing(list.key_at(i)).number("size"), i) end
				eq(list.key_at(7), songs[60].id) eq(list.key_at(66), songs[1].id)
			end
		end)
	end
end

-- A search begins with the list of all, which is made anew by title in between, as much has changed since anybody looked at it.
function T.a_search_is_sorted_though_the_list_it_begins_with_is_not()
	for reached = 0, 40 do
		with_songs(function(store, keeper, songs)
			local all = store.find({ order = "size" })
			all.count()
			finish(keeper)
			all.count()
			store.change({ "x" }, function() for i = 1, 6 do songs[i].set("size", i) end end)
			local some = store.find({ order = "size", words = "song" })
			some.count()
			for _ = 1, reached do keeper.work(0) end
			store.change({ "x" }, function()
				local new = store.new()
				new.set("kind", "other") new.set("title", "Song") new.set("size", 0)
			end)
			while not some.is_done() do keeper.work(0) end
			local last = -1
			eq(some.count(), 61)
			for i = 1, 61 do
				local size = store.thing(some.key_at(i)).number("size")
				assert(size >= last, "not sorted")
				last = size
			end
		end)
	end
end

-- Words ------------------------------------------------------------------------------------------------------------------------------

function T.words_are_found_in_any_language_and_in_the_middle()
	with_store(function(store, keeper)
		local things = {}
		local texts = { garden = "The Garden of Words", ecole = "L'École", sword = "剣の道", ringo = "リンゴ", street = "Hauptstraße", moscow = "Йошкар-Ола", one = "x" }
		store.change({ "begin" }, function() for name, text in pairs(texts) do things[name] = store.new() things[name].set("text", text) things[name].set("kind", "note") end end)
		local function found(words)
			local names = {}
			local list = store.find({ words = words })
			for i = 1, list.count() do for name, thing in pairs(things) do if thing.id == list.key_at(i) then names[#names + 1] = name end end end
			table.sort(names)
			return table.concat(names, " ")
		end
		-- At once, and as well after they are in the index.
		for _ = 1, 2 do
			for words, names in pairs({ arden = "garden", ["GARDEN of"] = "garden", ecole = "ecole", ["ÉCOLE"] = "ecole", ["剣"] = "sword", ["の道"] = "sword", ["剣道"] = "",
				["りんご"] = "ringo", ["ﾘﾝｺﾞ"] = "ringo", ["リンコ"] = "", strasse = "street", ["ошк"] = "moscow", ["ИОШ"] = "", o = "ecole garden", x = "one", ['"'] = "", [" garden "] = "garden", note = "",
				["*"] = "", ["\0"] = "ecole garden moscow one ringo street sword", ["a\0rden"] = "garden" }) do eq(found(words), names, words) end
			finish(keeper)
		end
		store.change({ "x" }, function() things.garden.set("text", "The Sea") things.sword.delete() end)
		for _ = 1, 2 do
			eq(found("garden"), "") eq(found("sea"), "garden") eq(found("剣"), "")
			finish(keeper)
		end
	end)
end

-- Over the ends of the pieces that a long text is cut into, and for more than two pieces share.
function T.words_are_found_anywhere_in_a_long_text()
	with_store(function(store, keeper)
		local parts = {}
		for i = 1, 9000 do parts[i] = (i % 3 == 0 and "時間" or "w") .. i end
		local text = table.concat(parts, " ")
		local book, other = store.new(), store.new()
		store.change({ "begin" }, function() book.set("text", text) other.set("text", table.concat(parts, " ", 1, 3000)) end)
		finish(keeper)
		local function count(words) return store.find({ words = words }).count() end
		for i = 1, 9000, 37 do eq(count(parts[i] .. " " .. (parts[i + 1] or "")) >= 1, true, i) end
		for at = 30000, 34000, 91 do
			local from = at
			while (text:byte(from) or 0) >= 128 and (text:byte(from) or 0) < 192 do from = from + 1 end
			local long = text:sub(from, from + 600):gsub("[\194-\244][\128-\191]*$", "")
			eq(count(long), 1, at) eq(count(long .. "?"), 0)
		end
		-- Shorter now: nothing of the old pieces is left.
		store.change({ "x" }, function() book.set("text", "short") end)
		finish(keeper)
		eq(count("w8000"), 0) eq(count("w1000"), 1) eq(count("short"), 1)
	end)
end

-- Not even the index of words is asked, so neither the answer nor the time it takes says anything about the rest.
function T.a_smaller_store_looks_for_words_only_in_itself()
	with_store(function(store, keeper)
		local page, _, mark, diary = manga(keeper)
		local ocr = keeper.for_program(OCR, page)
		finish(keeper)
		local Kept = require("things.kept").Kept
		local asked, was = 0, { Kept.matching, Kept.in_order, Kept.unread }
		Kept.matching = function(...) asked = asked + 1 return was[1](...) end
		Kept.in_order = function(...) asked = asked + 1 return was[2](...) end
		Kept.unread = function(...) asked = asked + 1 return was[3](...) end
		local ok, why = pcall(function()
			eq(ocr.find({ words = "chapter" }).count(), 1) eq(ocr.find({ words = "secret" }).count(), 0) eq(ocr.find({ words = "sword" }).count(), 0)
			eq(ocr.find({ kind = "part", order = "size" }).key_at(1), mark.id)
			eq(asked, 0)
			eq(store.find({ words = "secret" }).key_at(1), diary.id) assert(asked > 0)
		end)
		Kept.matching, Kept.in_order, Kept.unread = was[1], was[2], was[3]
		if not ok then error(why, 0) end
	end)
end

-- While another process writes -----------------------------------------------------------------------------------------------------------

function T.a_change_waits_its_turn_while_another_process_writes()
	with_store(function(store, keeper, path)
		local page = store.new()
		store.change({ "begin" }, function() page.set("title", "One") page.set("size", 1) end)
		local other = assert(require("things.rows").open(support.rows, memory, path))
		local ended, back = {}, nil
		other:change(function()
			eq(store.change({ "two" }, function() page.set("title", "Two") end, function(why) ended[#ended + 1] = why or "two" end), false)
			eq(page.text("title"), "One") eq(keeper.waiting(), 1)
			-- Later ones come after it, and each reads what the one before wrote.
			eq(store.doing("d").change({ "size" }, function() page.set("size", #page.text("title") + 10) end, function(why) ended[#ended + 1] = why or "size" end), false)
			eq(store.change({ "wrong" }, function() page.set("title", "Never") error("no", 0) end, function(why) ended[#ended + 1] = why or "wrong" end), false)
			eq(store.change({ "wrong" }, function() error("nobody waits for this", 0) end), false)
			eq(keeper.work(1), 20) eq(keeper.waiting(), 4)
			eq(keeper.settle(function() end), false)
		end)
		logged = {}
		while keeper.waiting() > 0 do keeper.work(1) end
		eq(table.concat(ended, " "), "two size no") eq(page.text("title"), "Two") eq(page.number("size"), 13)
		eq(#logged, 1) assert(logged[1]:find("nobody waits for this", 1, true))
		eq(store.log()[1].says, "size") eq(#store.log(), 3)
		other:change(function() eq(store.doing("d").step(false, function(why, what) back = why or what end), nil) end)
		-- What is done next goes after it, though nobody is in the way any more.
		eq(store.change({ "three" }, function() page.set("title", "Three") end), true)
		eq(back.changed[1], page.id) eq(page.number("size"), 1) eq(page.text("title"), "Three")
		other:change(function() store.change({ "last" }, function() page.set("title", "Last") end) end)
		eq(keeper.close(), 0)
		other:close()
		local again = open(path)
		eq(again.person.thing(page.id).text("title"), "Last")
		again.close()
		-- with_store closes it once more otherwise.
		keeper.close = function() end
	end)
end

-- The wish for an order is written as well, and nobody is told of it by a change.
function T.a_list_is_sorted_though_another_process_wrote_when_it_was_asked_for()
	-- With a helper that never says anything, too: then another one has to sort, or this process once it's gone.
	for _, is_helped in ipairs({ false, true }) do
		with_file(function(path)
			local given, is_there = options(path), true
			if is_helped then
				given.helper = { tidy = function() end, settle = function() end, is_there = function() return is_there end, close = function() end }
			end
			local keeper, second = assert(stores.open(given)), open(path)
			local other = assert(require("things.rows").open(support.rows, memory, path))
			local store, last = keeper.person, nil
			store.change({ "x" }, function()
				for i = 1, 5 do last = store.new() last.set("kind", "song") last.set("title", "Song " .. i) last.set("size", -i) end
			end)
			finish(second)
			local list = store.find({ kind = "song", order = "size" })
			other:change(function()
				eq(list.count(), 5)
				for _ = 1, 3 do eq(keeper.work(1), 20) end
				eq(list.is_done(), false)
			end)
			for _ = 1, 20 do
				keeper.work(1)
				finish(second)
			end
			eq(list.is_done(), true) eq(list.key_at(1), last.id) eq(keeper.work(1), nil)
			-- And if who should sort is gone before it did.
			local again = store.find({ kind = "song", order = "title 2" })
			store.change({ "x" }, function() last.set("title 2", "a") end)
			eq(again.is_done(), false)
			is_there = false
			finish(keeper)
			eq(again.is_done(), true) eq(again.key_at(1), last.id)
			other:close() second.close() keeper.close()
		end)
	end
end

function T.settling_goes_on_after_another_process_wrote()
	with_store(function(store, keeper, path)
		local other = assert(require("things.rows").open(support.rows, memory, path))
		store.change({ "x" }, function() store.new().set("a", 1) end)
		finish(keeper)
		local settled = 0
		other:change(function()
			eq(keeper.settle(function() settled = settled + 1 end), false)
			eq(keeper.work(1), 20) eq(settled, 0)
		end)
		finish(keeper)
		eq(settled, 1)
		other:close()
	end)
end

function T.closing_says_what_it_could_not_store()
	with_store(function(store, keeper, path)
		local other = assert(require("things.rows").open(support.rows, memory, path))
		store.change({ "x" }, function() store.new().set("a", 1) end)
		logged, tick = {}, 1000
		local ok, why = pcall(other.change, other, function()
			for _ = 1, 2 do store.change({ "x" }, function() store.new().set("a", 2) end) end
			eq(keeper.close(), 2)
		end)
		tick = 0.1
		other:close()
		keeper.close = function() end
		if not ok then error(why, 0) end
		eq(#logged, 1) assert(logged[1]:find("2 changes are lost", 1, true))
	end)
end

function T.what_is_no_text_is_refused_wherever_it_comes_in()
	with_store(function(store, keeper)
		local one, bad = store.new(), "a\255"
		for _, f in ipairs({ function() one.set(bad, "e") end, function() one.set("a", bad) end, function() one.set_link(bad, one) end, function() one.add(bad, one, "a") end,
			function() one.add("a", one, bad) end, function() one.set("kind", bad) end }) do refused("UTF-8", store.change, { "x" }, f) end
		refused("UTF-8", store.change, { bad }, function() one.set("a", 1) end)
		refused("UTF-8", store.change, { one.before(bad) }, function() one.set("a", 1) end)
		refused("UTF-8", store.doing, bad)
		refused("UTF-8", one.doing, bad)
		refused("UTF-8", keeper.for_program, { program = bad, version = "1" })
		refused("UTF-8", keeper.for_program, { program = "a", version = bad })
		eq(#store.log(), 0) eq(store.thing(one.id), nil)
		-- Looking for it finds nothing.
		eq(one.text(bad), nil) eq(store.find({ kind = bad }).count(), 0) eq(store.find({ words = bad }).count(), 0)
	end)
end

-- Several processes, and power cuts -------------------------------------------------------------------------------------------------

local LUAJIT, RUN = support.root .. "/bin/luajit", support.root .. "/tests/store/run.lua"

-- Three processes count one number up at the same time, this one among them.
function T.processes_with_the_same_store_see_what_the_others_did()
	with_file(function(path, directory)
		local keeper = open(path)
		local store = keeper.person
		local counter, all = store.named("counter"), store.find({})
		eq(all.count(), 0)
		-- Started in the background; each leaves how it ended in a file.
		assert(support.run(10, "sh", "-c", [[for name in one other; do
			("$1" "$2" other "$3" $name 300 >"$3/$name.txt" 2>&1; echo $? >"$3/$name.part"; mv "$3/$name.part" "$3/$name.done") >/dev/null 2>&1 &
		done]], "sh", LUAJIT, RUN, directory.path))
		local mine, seen, done, is_done = 0, 0, 0, false
		while not is_done do
			for _ = 1, 20 do
				local before = counter.number("count") or 0
				local was_done = store.change({ "count" }, function()
					local now = counter.number("count") or 0
					-- Theirs is there as soon as this one's turn has come.
					if now > before then seen = seen + 1 end
					counter.set("count", now + 1)
				end, function(why)
					assert(not why, why)
					done = done + 1
				end)
				mine, done = mine + 1, done + (was_done and 1 or 0)
			end
			is_done = support.run(5, "sh", "-c", [[sleep 0.01; test -e "$1/one.done" && test -e "$1/other.done"]], "sh", directory.path)
			assert(mine < 100000, "they don't end")
		end
		for _, name in ipairs({ "one", "other" }) do eq(directory.read(name .. ".done"), "0\n", directory.read(name .. ".txt")) end
		finish(keeper)
		keeper.notice()
		eq(done, mine) eq(keeper.waiting(), 0)
		eq(counter.number("count"), mine + 600) assert(mine > 0 and seen > 0, "never at the same time")
		-- A list from before they began, and the numbers of their changes.
		eq(all.count(), 3) eq(store.named("one").text("title"), "one")
		eq(#store.log(nil, 1e6), mine + 600)
		keeper.close()
	end)
end

function T.a_newer_store_is_left_alone()
	with_file(function(path)
		open(path).close()
		local database = assert(require("things.rows").open(support.rows, memory, path))
		database:run("pragma user_version = 99")
		database:close()
		local keeper, why = stores.open(options(path))
		eq(keeper, nil) assert(why:find("newer", 1, true), why)
	end)
end

-- Runs 600 changes while all that's written is noted, and cuts the power at `count` moments of it -> what it printed.
local function power_cuts(count, mistake)
	local compiler = support.program("CC", "cc", "gcc", "clang") or support.skip("no C compiler")
	local directory = support.directory()
	local printed
	local ok, why = pcall(function()
		local recorder = directory.path .. "/recorder.so"
		local built, trouble = support.run(60, compiler, "-O2", "-fPIC", "-ffreestanding", "-fno-stack-protector", "-shared", "-nostdlib", "-o", recorder,
			support.root .. "/tests/store/recorder.c")
		assert(built, trouble)
		local wrote, text = support.run(60, "env", "TRACE=" .. directory.path .. "/trace", "RECORDED=" .. directory.path, "LD_PRELOAD=" .. recorder, LUAJIT, RUN, "write", directory.path, mistake or "none")
		assert(wrote, text)
		local ended
		ended, printed = support.run(110, LUAJIT, RUN, "cuts", directory.path, tostring(count), tostring(support.setting("SEED", 1)))
		assert(ended, printed)
	end)
	directory.remove()
	if not ok then error(why, 0) end
	return printed, tonumber(printed:match("(%d+) wrong"))
end

function T.after_a_power_cut_the_changes_until_some_moment_are_there()
	local printed, wrong = power_cuts(support.setting("CUTS", 60))
	assert(wrong == 0, printed)
end

-- If these aren't found, the test above says nothing.
function T.power_cuts_find_a_store_that_never_waits_for_the_disk()
	local printed, wrong = power_cuts(20, "off")
	assert(wrong > 0, printed)
end

function T.power_cuts_find_a_settle_that_does_not_wait()
	local printed, wrong = power_cuts(20, "unsettled")
	assert(wrong > 0 and printed:find("a settled change is missing", 1, true), printed)
end

-- What is kept as a file: each tenth change names one.
function T.power_cuts_find_a_picture_that_was_named_too_early()
	for _, mistake in ipairs({ "file", "directory" }) do
		local printed, wrong = power_cuts(20, mistake)
		assert(wrong > 0 and printed:find("a picture is damaged or missing", 1, true), printed)
	end
end

-- Random steps, here and with plain tables ----------------------------------------------------------------------------------------

-- What a value is in store/simple.lua.
local function told(value, id)
	if id then return "l" .. id end
	if value == nil then return "-" end
	if type(value) == "number" then return "n" .. value end
	return (type(value) == "string" and "s" or "b") .. tostring(value)
end

local FIELDS = { "title", "text", "a", "tags", "next" }
local QUERIES = { {}, { kind = "song" }, { kind = "page", order = "a" }, { kind = "song", words = "OTHER" }, { words = "x", order = "text" } }

-- is_slow: it's called with standing_still
local function random_steps(seed, count, is_slow)
	local stood_still = 0
	with_file(function(path)
		local function random(most)
			seed = seed * 16807 % 2147483647
			return seed % most + 1
		end
		local function one_of(list) return list[random(#list)] end
		local model = simple.new()
		-- Two that have it open, as two processes would.
		local keepers = { open(path), open(path) }
		-- carried: lists that go on being made while things change, each with what it's of
		local things, roots, sources, carried = {}, {}, { {}, {} }, { {}, {} }
		local long = ("a longer text to be changed at one place; "):rep(30)
		local function scopes(k)
			local all = { { store = keepers[k].person, program = "" }, { store = keepers[k].for_program({ program = "all", version = "1" }), program = "all" } }
			for i, id in ipairs(roots) do
				local thing = keepers[k].person.thing(id)
				if thing then
					all[#all + 1] = { store = keepers[k].for_program({ program = "p" .. i, version = "1" }, thing), program = "p" .. i, root = id }
				end
			end
			return all
		end
		local function handle(scope, id)
			if scope.root and not model:inside(scope.root, id) then return nil end
			return scope.store.thing(id)
		end
		local function value()
			local kind = random(8)
			if kind == 1 then return nil end
			if kind == 2 then return random(50) end
			if kind == 3 then return random(2) == 1 end
			if kind < 6 then
				local at = random(#long)
				long = long:sub(1, at) .. "X" .. long:sub(at + random(3))
				return long
			end
			return one_of({ "one", "Other", "", "x", "Zebra" }) .. random(4)
		end
		-- One thing that is written, in the store and in the model.
		local function write(scope, thing)
			local id, program, field, what = thing.id, scope.program, one_of(FIELDS), random(12)
			-- What a program makes belongs to its page, and on a deleted one nothing new can be.
			local is_new = scope.root ~= nil and not model:inside(scope.root, id)
			if is_new then
				if model:is_lost(scope.root) then return end
				model:put(id, "of", program, "", "l" .. scope.root)
			end
			if what <= 5 then
				local v = value()
				thing.set(field, v)
				model:put(id, field, program, "", told(v))
			elseif what == 6 then
				thing.unsay(field)
				model:put(id, field, program, "", nil)
			elseif what == 7 then
				local kind = one_of({ "song", "page" })
				thing.set("kind", kind)
				model:put(id, "kind", program, "", "s" .. kind)
			elseif what == 8 and random(3) == 1 then
				thing.delete()
				model:delete(id, program)
			elseif what == 8 and not is_new then
				local on = model:link(id, "of")
				if not (on and model:is_lost(on)) then
					thing.restore()
					model:restore(id, program)
				end
			else
				local other = #things > 0 and handle(scope, one_of(things)) or thing
				if what == 9 then
					thing.set_link(field, other)
					model:put(id, field, program, "", "l" .. other.id)
				elseif what == 10 then
					thing.take(field, other)
					model:put(id, field, program, other.id, "-")
				elseif what == 11 and not model:is_lost(other.id) and not model:inside(id, other.id) and id ~= scope.root then
					thing.set_link("of", other)
					model:put(id, "of", program, "", "l" .. other.id)
				else
					local at = "p" .. random(9)
					thing.add(field, other, at)
					model:put(id, field, program, other.id, "s" .. at)
				end
			end
		end
		local function key(ids) local set = {} for id in pairs(ids) do set[#set + 1] = id end table.sort(set) return words(set) end
		local function same_look(look, id, at, readable, not_its_parts)
			for _, field in ipairs(FIELDS) do
				if readable or field == "title" then
					local v, l = look.text(field), look.link(field)
					if v == nil then v = look.number(field) end
					if v == nil then v = look.flag(field) end
					local expected = model:heard(id, field, "", at) or "-"
					if told(v, l and l.id) ~= expected then error(("%s of %s at %s: %s, not %s"):format(field, id, tostring(at), told(v, l and l.id), expected), 0) end
				end
			end
			if not readable then return end
			for _, field in ipairs({ "tags", "next" }) do
				local ids = {}
				for i, other in ipairs(look.links(field)) do ids[i] = other.id end
				eq(words(ids), words(model:set(id, field, at)), field)
			end
			if not not_its_parts then
			local ids = {}
			for i, other in ipairs(look.parts()) do ids[i] = other.id end
			eq(words(ids), words(model:parts(id, at)), "parts")
			end
			eq(look.is_gone(), model:is_gone(id, at))
		end
		-- The same things, and in an order that is right; which of two that are sorted by the same comes first is left open.
		local function same_list(ids, query, root, at)
			local sorted, last = {}, ""
			for i, id in ipairs(ids) do
				sorted[i] = id
				local by = model:sorted_by(id, query.order or "title", at)
				assert(last <= by, "not in order")
				last = by
			end
			table.sort(sorted)
			eq(words(sorted), words(model:find(query, root, at)))
		end
		local function same_past(ids, numbers) for i, entry in ipairs(ids) do ids[i] = entry.change end eq(words(ids), words(numbers)) end

		local function compare(k)
			local all, last = scopes(k), #model.changes
			local scope, at = one_of(all), random(last + 1) - 1
			for _ = 1, 3 do
				if #things == 0 then return end
				local id = one_of(things)
				local thing = scope.store.thing(id)
				local is_there = model.said and model:inside(scope.root, id)
				if thing then
					assert(is_there, "out of reach")
					same_look(thing, id, nil, true) same_look(thing.look(), id, nil, true) same_look(thing.at(at), id, at, true)
					local numbers = model:log(id, scope.root)
					same_past(thing.log(nil, 1000), numbers)
					local some, before = {}, random(last + 1)
					for _, n in ipairs(numbers) do if n < before and #some < 3 then some[#some + 1] = n end end
					same_past(thing.log(before, 3), some)
					local all_said, theirs = {}, {}
					for i, one in ipairs(thing.was("text", nil, 1000)) do all_said[i] = one.change .. " " .. (one.ended or "") .. one.author.program end
					for _, list in pairs(model.said) do
						if list.id == id and list.field == "text" and list.item == "" then
							for _, one in ipairs(list) do theirs[#theirs + 1] = one.made .. " " .. (one.ended or "") .. list.program end
						end
					end
					table.sort(all_said) table.sort(theirs)
					eq(words(all_said), words(theirs), "who said what when")
					for _, one in ipairs(thing.was("text", nil, 5)) do
						local found = false
						for _, list in pairs(model.said) do
							if list.id == id and list.field == "text" and list.item == "" and list.program == one.author.program then
								for _, other in ipairs(list) do
									if other.made == one.change then found = other.value == told(one.value(), one.link()) and other.ended == one.ended end
								end
							end
						end
						assert(found, "a value that never was")
					end
				elseif is_there then
					eq(model:was_there(id), false, "it should be there")
				end
			end
			local query = one_of(QUERIES)
			if random(3) == 1 then query = { links = { [one_of(FIELDS)] = one_of(things) } } end
			if random(2) == 1 then query = { kind = one_of({ "song", "page", false }) or nil, order = one_of(FIELDS), words = query.words, links = query.links } end
			for i = #carried[k], 1, -1 do
				local one = carried[k][i]
				local ids = list_of(one.list)
				if one.list.is_done() then
					same_list(list_of(one.list), one.query, one.root, one.at)
					if one.at or random(4) == 1 then table.remove(carried[k], i) end
				else
					unfinished = unfinished + 1
					local seen = {}
					for _, id in ipairs(ids) do
						if seen[id] then error("twice in a list that isn't done", 0) end
						seen[id] = true
					end
				end
			end
			if #carried[k] < 4 and not scope.root then
				local then_ = random(2) == 1 and at or nil
				carried[k][#carried[k] + 1] = { list = then_ and scope.store.at(then_).find(query) or scope.store.find(query), query = query, at = then_ }
				return
			end
			local now, then_ = scope.store.find(query), scope.store.at(at).find(query)
			while not (now.is_done() and then_.is_done()) do keepers[k].work(0.3) end
			same_list(list_of(now), query, scope.root)
			same_list(list_of(then_), query, scope.root, at)
			-- Lists that are kept from step to step, and only look at what changed.
			for i, one in ipairs(QUERIES) do
				sources[k][i] = sources[k][i] or keepers[k].person.find(one)
				local list = list_of(sources[k][i])
				if sources[k][i].is_done() then
					if random(2) == 1 then same_list(list, one) end
				else
					unfinished = unfinished + 1
					local seen = {}
					for _, id in ipairs(list) do
						if seen[id] then error("twice in a list that isn't done", 0) end
						seen[id] = true
					end
				end
			end
			if scope.root then same_past(scope.store.log(nil, 1000), model:log(nil, scope.root)) else eq(#scope.store.log(nil, 1000), last) end
		end

		-- What everybody sees while a change is under way: what there was before it.
		local function look_meanwhile(before)
			local now = model
			model = before
			local ok, why = xpcall(function()
				for k = 1, 2 do
					keepers[k].notice()
					for _ = 1, #things > 0 and 2 or 0 do
						local id = one_of(things)
						local thing = keepers[k].person.thing(id)
						if thing then same_look(thing, id, nil, true) else eq(model:was_there(id), false) end
					end
					eq(#keepers[k].person.log(nil, 1000), #model.changes)
					local i = random(#QUERIES)
					sources[k][i] = sources[k][i] or keepers[k].person.find(QUERIES[i])
					local list = list_of(sources[k][i])
					if sources[k][i].is_done() then same_list(list, QUERIES[i]) end
				end
			end, support.traceback)
			model = now
			if not ok then error("meanwhile: " .. why, 0) end
		end
		-- begin(ended): begins a change by the k-th -> as pcall, but once it's over
		local function until_over(k, begin)
			local before = is_slow and model:copy()
			local is_ended, trouble, later = false, nil, nil
			local ok, result = pcall(begin, function(why, back) is_ended, trouble, later = true, why, back end)
			if not is_slow or not ok or result then return ok, result end
			while not is_ended do
				eq(keepers[k].waiting(), 1)
				stood_still = stood_still + 1
				if random(4) == 1 then look_meanwhile(before) end
				keepers[k].work(0)
			end
			return not trouble, trouble or later or true
		end

		local writer = assert(require("things.rows").open(support.rows, memory, path))
		for step = 1, count do
			local ok, why = xpcall(function()
				local k = random(2)
				-- Some of what isn't done at once, or none, or all of it.
				if random(3) == 1 then keepers[k].work(random(20) / 10) elseif random(9) == 1 then finish(keepers[k]) end
				-- As a program does it before it shows anything.
				keepers[k].notice()
				if random(5) == 1 and #carried[k] < 6 then
					-- Asked for while somebody else is writing.
					local query = { kind = one_of({ "song", "page", false }) or nil, order = one_of(FIELDS) }
					eq(writer:change(function()
						local list = keepers[k].person.find(query)
						list.count()
						for _ = 1, random(3) do keepers[k].work(1) end
						carried[k][#carried[k] + 1] = { list = list, query = query }
					end), true)
				end
				local all = scopes(k)
				local scope, what = one_of(all), random(20)
				local doing = random(2) == 1 and "d" .. random(2) or nil
				local key_of_doing = doing and scope.program .. (scope.root or "") .. doing
				if what <= 13 then
					local is_failing, now = random(9) == 1, time + 10
					local new = scope.store.new()
					local ids = {}
					local function f(write_one)
						for i = 1, random(5) do
							local thing = #things > 0 and random(4) > 1 and handle(scope, ids[i] or one_of(things)) or new
							write_one(thing)
						end
						if is_failing then error("no more", 0) end
					end
					-- Both at once: a change of the model inside of one of the store.
					local wrote
					local done, trouble = until_over(k, function(ended)
						return (doing and scope.store.doing(doing) or scope.store).change({ "x" }, function()
							wrote = model:change(scope.program, "x", key_of_doing, now, function() f(function(thing) write(scope, thing) end) end)
							if is_failing then error("no more", 0) end
						end, ended)
					end)
					eq(done, not is_failing, trouble)
					if wrote and scope.store.thing(new.id) then
						things[#things + 1] = new.id
						if scope.program == "" and #roots < 2 then roots[#roots + 1] = new.id end
					end
				elseif what <= 17 and doing then
					local forth = random(3) == 1
					local ok, back = until_over(k, function(ended) return scope.store.doing(doing).step(forth, ended) end)
					eq(ok, true, back)
					local changed, left, change = model:step(scope.program, key_of_doing, forth, time, scope.root)
					table.sort(back.changed)
					local reasons = {}
					for _, one in ipairs(back.left) do reasons[one.id .. " " .. one.field .. " " .. one.why] = true end
					eq(words(back.changed), key(changed), "taken back") eq(key(reasons), key(left), "left") eq(back.change, change)
				elseif #things > 0 and #model.changes > 0 then
					local at, id, only = random(#model.changes) - 1, one_of(things), random(3) == 1 and one_of(FIELDS) or nil
					local thing = scope.store.thing(id)
					if thing then
						local ok, why = until_over(k, function(ended)
							return scope.store.change({ "x" }, function()
								model:change(scope.program, "x", nil, time, function()
									thing.put_back(at, only)
									model:put_back(id, at, scope.program, scope.root, only)
								end)
							end, ended)
						end)
						eq(ok, true, why)
						if scope.program == "" and not only then same_look(thing, id, model:was_there(id, at) and at or nil, true, true) end
					end
				end
				for other = 1, 2 do
					keepers[other].notice()
					compare(other)
				end
				if random(tick > 1 and 12 or 60) == 1 then
					keepers[k].close()
					keepers[k], sources[k], carried[k] = open(path), {}, {}
				end
			end, support.traceback)
			if not ok then error(("step %d: %s"):format(step, why), 0) end
		end
		for k = 1, 2 do
			finish(keepers[k])
			for _, one in ipairs(carried[k]) do
				-- What it had is made anew after a change, and then sorted.
				one.list.count()
				finish(keepers[k])
				eq(one.list.is_done(), true, "never done")
				same_list(list_of(one.list), one.query, one.root, one.at)
			end
		end
		writer:close()
		for k = 1, 2 do keepers[k].close() end
	end)
	return stood_still
end

function T.random_steps_do_what_plain_tables_do()
	local first = support.setting("SEED", 1)
	random_steps(first, support.setting("COUNT", 150))
end

function T.random_steps_in_small_pieces_do_what_plain_tables_do()
	local first = support.setting("SEED", 1)
	in_small_pieces(function() for seed = first, first + 2 do random_steps(seed, support.setting("COUNT", 150)) end end)
	assert(unfinished > 20, "all was done at once")
end

-- Every change stands still at each value that it writes, and nobody sees any of it until all is there.
function T.random_steps_that_stand_still_do_what_plain_tables_do()
	local first, stood_still = support.setting("SEED", 1), 0
	standing_still(function() stood_still = random_steps(first, support.setting("COUNT", 150), true) end)
	assert(stood_still > 200, "nothing stood still")
end

return T
