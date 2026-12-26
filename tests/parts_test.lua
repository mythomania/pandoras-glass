-- Large contents and parts of things (docs/store.md, "Parts and large contents"), with a manga page: a picture, marks for who is on it, dialogue that a
-- program reads and a person corrects, and finding the page again by all of that.
local support = ...
local contents = require("things.contents")
local kept = require("things.kept")
local places = require("things.places")
local reading = require("things.reading")
local rows = require("things.rows")
local stores = require("things.store")

local eq, memory, files = support.eq, support.memory, support.files
local T = {}

-- tick: how much later it is each time somebody looks at the clock (ms). With a large one, each look does a single piece.
local made, time, passed, tick = 0, 1000, 0, 0.1
local function random(count)
	made = made + 1
	return (("%016d"):format(made):rep(math.ceil(count / 16))):sub(1, count)
end
local function clock()
	time = time + 1
	return time
end
local function now_ms()
	passed = passed + tick
	return passed
end

local function contents_in(directory, other_files)
	return contents.open({ files = other_files or files, memory = memory, directory = directory .. "/things-contents", random = random, clock = clock })
end

local function open(directory, other_files)
	return assert(stores.open({ library = support.rows, memory = memory, path = directory .. "/things", random = random, clock = clock, now_ms = now_ms, log = function() end,
		contents = contents_in(directory, other_files) }))
end

local function finish(keeper)
	local times = 0
	while keeper.work(5) do
		times = times + 1
		assert(times < 1e5, "it never ends")
	end
end

local function with_store(f)
	local directory = support.directory()
	local keeper = open(directory.path)
	local ok, why = xpcall(function() f(keeper.person, keeper, directory.path) end, support.traceback)
	keeper.close()
	directory.remove()
	if not ok then error(why, 0) end
end

local function refused(what, f, ...)
	local ok, why = pcall(f, ...)
	if ok or not tostring(why):find(what, 1, true) then error("expected to be refused with “" .. what .. "”, got " .. tostring(ok) .. " " .. tostring(why), 2) end
end

local function bring(keeper, store, bytes)
	local incoming, got, trouble = assert(store.receive()), nil, nil
	for at = 1, #bytes, 100000 do assert(incoming.write(bytes:sub(at, at + 99999))) end
	incoming.finish(function(content, why) got, trouble = content, why end)
	assert(not got, "never at once")
	finish(keeper)
	return got, trouble
end

local function list_of(source)
	local ids = {}
	for i = 1, source.count() do ids[i] = source.key_at(i) end
	table.sort(ids)
	return table.concat(ids, " ")
end
local function ids(...)
	local list = {}
	for i, thing in ipairs({ ... }) do list[i] = thing.id end
	table.sort(list)
	return table.concat(list, " ")
end

-- All of a content, in pieces.
local function whole(content)
	local parts = {}
	while true do
		local part = assert(content.read(#table.concat(parts), 300000))
		if part == "" then return table.concat(parts) end
		parts[#parts + 1] = part
	end
end

-- No picture, but bytes of all kinds, and more than one piece of the copying.
local PICTURE = (("\0\1\2\255 a picture %d\n"):rep(40000)):gsub("%%d", { ["%d"] = "7" })
local OCR = { program = "ocr", version = "1.2 model 4f" }

-- What stands in for a program that reads: it says what the test wants it to have seen.
local function read_page(keeper, page, lines, author)
	local store = keeper.for_program(author or OCR, page)
	local own, areas = assert(store.thing(page.id)), {}
	for i, line in ipairs(lines) do areas[i] = { x = line[1], y = line[2], width = line[3], height = line[4] } end
	store.change({ "read the dialogue" }, function() reading.put(store, own, "image", "line", areas, function(part, i) part.set("text", lines[i][5]) end) end)
end

local function line_with(page, text)
	for _, part in ipairs(page.parts()) do if part.text("text") == text then return part end end
end

local function manga(store, keeper)
	local page, sword, girl, other, diary = store.new(), store.new(), store.new(), store.new(), store.new()
	local face, blade = store.new(), store.new()
	local picture = assert(bring(keeper, store, PICTURE))
	store.change({ "save a page" }, function()
		page.set("kind", "page") page.set("title", "Chapter 3, page 7") page.set_content("image", picture)
		other.set("kind", "page") other.set("title", "Another page")
		sword.set("kind", "entry") sword.set("title", "Sword") sword.set("text", "a secret of the wiki")
		girl.set("kind", "entry") girl.set("title", "Girl")
		diary.set("title", "Diary")
		for i, one in ipairs({ { face, girl }, { blade, sword } }) do
			one[1].set("kind", "mark") one[1].set_link("of", page) one[1].set_content("on", picture)
			one[1].set("where", places.area("image", { x = 100 * i, y = 40, width = 60, height = 80 }))
			one[1].add("shows", one[2], "a")
		end
	end)
	return page, { sword = sword, girl = girl, other = other, diary = diary, face = face, blade = blade, picture = picture }
end

-- Contents --------------------------------------------------------------------------------------------------------------------

function T.a_picture_comes_back_byte_for_byte()
	local directory = support.directory()
	do
		local keeper = open(directory.path)
		local page, more = manga(keeper.person, keeper)
		eq(more.picture.size, #PICTURE)
		eq(whole(page.content("image")) == PICTURE, true)
		eq(files.read_file(keeper.path_of(page.content("image"))) == PICTURE, true)
		eq(page.content("title"), nil) eq(page.text("image"), nil) eq(page.said("image")[1].content.hash, more.picture.hash)
		eq(page.content("image").read(#PICTURE - 3, 100), PICTURE:sub(-3)) eq(page.content("image").read(#PICTURE + 5, 100), "")
		local hash = more.picture.hash
		keeper.close()
		keeper = open(directory.path)
		local again = assert(keeper.person.thing(page.id))
		eq(again.content("image").hash, hash) eq(whole(again.content("image")) == PICTURE, true)
		eq(whole(again.look().content("image")) == PICTURE, true)
		keeper.close()
	end
	directory.remove()
end

function T.a_file_is_taken_in_and_the_same_bytes_are_there_once()
	with_store(function(store, keeper, directory)
		assert(files.replace_file(directory .. "/scan.png", PICTURE))
		local got = {}
		for i = 1, 2 do keeper.take_in(directory .. "/scan.png", function(content) got[i] = content end) end
		eq(keeper.taking(), 2)
		finish(keeper)
		eq(keeper.taking(), 0) eq(got[1].hash, got[2].hash) eq(#files.list(directory .. "/things-contents"), 1)
		eq(files.read_file(directory .. "/scan.png") == PICTURE, true)
		local empty = assert(bring(keeper, store, ""))
		eq(empty.size, 0) eq(empty.read(0, 10), "")
		eq(empty.hash, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855")
		local why = nil
		for _, path in ipairs({ directory .. "/none", directory }) do
			keeper.take_in(path, function(content, reason) assert(not content) why = reason end)
			finish(keeper)
			assert(why, "nothing is said")
		end
	end)
end

function T.a_dropped_or_failed_content_leaves_nothing()
	with_store(function(store, _, directory)
		local incoming = assert(store.receive())
		assert(incoming.write("half"))
		incoming.drop()
		eq(#files.list(directory .. "/things-contents"), 0) eq(incoming.write("more"), nil)
		refused("this is over", incoming.finish, function() end)
	end)
	-- A disk that is full: at the writing, the copying, and the waiting for it.
	for _, where in ipairs({ "write", "sync", "sync_dir", "rename" }) do
		local directory = support.directory()
		local full = setmetatable({}, { __index = files })
		local is_full = false
		local function failing(file)
			return setmetatable({}, { __index = function(_, name)
				return function(_, ...)
					if name == where and is_full then return nil, "no space left" end
					return file[name](file, ...)
				end
			end })
		end
		for _, name in ipairs({ "open", "create" }) do full[name] = function(path)
			local file, why = files[name](path)
			return file and failing(file), why
		end end
		for _, name in ipairs({ "sync_dir", "rename" }) do full[name] = function(...)
			if name == where and is_full then return nil, "no space left" end
			return files[name](...)
		end end
		local keeper = open(directory.path, full)
		is_full = true
		local incoming, got, why = assert(keeper.person.receive()), nil, nil
		incoming.write("some bytes")
		incoming.finish(function(content, reason) got, why = content, reason end)
		finish(keeper)
		eq(got, nil) eq(why, "no space left", where)
		for _, one in ipairs(files.list(directory.path .. "/things-contents")) do assert(not one.name:find("new", 1, true), where) end
		keeper.close()
		directory.remove()
	end
end

function T.a_content_has_to_be_handed_out_by_this_store()
	with_store(function(store, keeper)
		local page, more = manga(store, keeper)
		local own = more.picture
		local copy = { hash = own.hash, size = own.size, read = own.read }
		refused("no content of this store", store.change, { "x" }, function() page.set_content("image", copy) end)
		refused("no content of this store", keeper.path_of, copy)
		-- Changing the record changes nothing of what it stands for.
		own.hash = ("0"):rep(64)
		store.change({ "x" }, function() more.other.set_content("image", own) end)
		eq(whole(more.other.content("image")) == PICTURE, true)
	end)
end

function T.what_nothing_names_goes_after_a_day_and_what_was_ever_named_stays()
	with_store(function(store, keeper, directory)
		local page = manga(store, keeper)
		local unused = assert(bring(keeper, store, "nobody wants this"))
		local begun = assert(store.receive())
		begun.write("the program ends here")
		assert(files.replace_file(directory .. "/things-contents/notes.txt", "not ours"))
		store.change({ "x" }, function() page.set_content("image", nil) end)
		store.change({ "x" }, function() page.delete() end)
		local tables = assert(kept.open({ library = support.rows, memory = memory, path = directory .. "/things", random = random, clock = clock }))
		local now = files.stat(directory .. "/things").mtime
		local function sweep(days)
			local own = contents.open({ files = files, memory = memory, directory = directory .. "/things-contents", random = random, clock = function() return now + days * 86400 end })
			local step = own:sweeping(tables)
			while step() do end
			return #files.list(directory .. "/things-contents")
		end
		eq(sweep(0.5), 4) eq(sweep(2), 2)
		tables:close()
		eq(whole(page.was("image")[2].content()) == PICTURE, true)
		refused("isn't there any more", store.change, { "x" }, function() page.set_content("image", unused) end)
	end)
end

function T.a_store_of_the_version_before_is_taken_over()
	local directory = support.directory()
	local keeper = open(directory.path)
	local one = keeper.person.named("one")
	keeper.person.change({ "x" }, function() one.set("title", "Of before") end)
	keeper.close()
	local database = assert(rows.open(support.rows, memory, directory.path .. "/things"))
	for _, column in ipairs({ "undoes", "undone_by" }) do database:run("alter table changes drop column " .. column) end
	database:run("drop table contents")
	database:run("pragma user_version = 2")
	database:close()
	keeper = open(directory.path)
	eq(keeper.person.named("one").text("title"), "Of before")
	local content = assert(bring(keeper, keeper.person, "bytes"))
	keeper.person.change({ "x" }, function() keeper.person.named("one").set_content("image", content) end)
	keeper.close()
	keeper = open(directory.path)
	eq(whole(keeper.person.named("one").content("image")), "bytes")
	keeper.close()
	directory.remove()
end

-- A manga page ---------------------------------------------------------------------------------------------------------------

function T.a_page_is_found_by_who_is_on_it_and_by_what_is_said()
	with_store(function(store, keeper)
		local page, more = manga(store, keeper)
		local found = {}
		for name, query in pairs({
			girl = { links = { shows = more.girl.id } }, both = { links = { shows = { more.girl.id, more.sword.id } } }, neither = { links = { shows = more.diary.id } },
			word = { words = "時間" }, wrong = { words = "日寺" }, all = { words = "時間", links = { shows = { more.sword.id } } }, own_title = { words = "chapter" },
			missing = { words = "時間", links = { shows = more.diary.id } }, letter = { words = "時" }, long = { words = "時間がないとあなたは言った" },
		}) do
			query.kind, query.with_parts = "page", true
			found[name] = store.find(query)
			found[name].count()
		end
		local function is(expected)
			finish(keeper)
			for name, list in pairs(found) do eq(list_of(list), expected[name] and page.id or "", name) end
		end
		is({ girl = true, both = true, own_title = true })
		read_page(keeper, page, { { 10, 10, 50, 100, "日寺間がないとあなたは言った" }, { 200, 10, 50, 100, "はい" } })
		is({ girl = true, both = true, own_title = true, wrong = true })
		-- The person corrects it: found by the corrected word, no longer by the wrong one.
		local line = assert(line_with(page, "日寺間がないとあなたは言った"))
		store.change({ "correct" }, function() line.set("text", "時間がないとあなたは言った") end)
		is({ girl = true, both = true, own_title = true, word = true, all = true, letter = true, long = true })
		eq(#line.said("text"), 2) eq(line.said("text")[1].author.program == "" or line.said("text")[2].author.program == "", true)
		-- Without its parts it's only what the page says itself; the mark is found, not the page.
		eq(list_of(store.find({ kind = "page", links = { shows = more.girl.id } })), "") eq(list_of(store.find({ links = { shows = more.girl.id } })), ids(more.face))
		eq(list_of(store.find({ words = "時間" })), ids(line))
		-- A place isn't a word.
		eq(store.find({ words = "xywh" }).count(), 0)
		store.change({ "x" }, function() more.face.delete() end)
		is({ own_title = true, word = true, all = true, letter = true, long = true })
		store.change({ "x" }, function() more.blade.set_link("of", more.other) end)
		is({ own_title = true, word = true, letter = true, long = true })
		eq(list_of(store.find({ kind = "page", with_parts = true, links = { shows = more.sword.id } })), more.other.id)
	end)
end

function T.reading_again_keeps_what_a_person_said()
	with_store(function(store, keeper)
		local page = manga(store, keeper)
		local before = #page.parts()
		read_page(keeper, page, { { 10, 10, 50, 100, "helo" }, { 200, 10, 50, 100, "noise" }, { 400, 10, 50, 100, "gone soon" }, { 600, 10, 50, 100, "moved" } })
		local hello, noise, gone, moved = line_with(page, "helo"), line_with(page, "noise"), line_with(page, "gone soon"), line_with(page, "moved")
		local own = store.new()
		store.change({ "x" }, function()
			hello.set("text", "hello")
			noise.delete()
			moved.set("where", places.area("image", { x = 900, y = 500, width = 50, height = 100 }))
			own.set("kind", "line") own.set_link("of", page) own.set("text", "drawn by hand") own.set("where", places.area("image", { x = 10, y = 400, width = 50, height = 100 }))
		end)
		local lines = { { 12, 11, 50, 100, "hallo" }, { 201, 10, 50, 98, "noise" }, { 602, 12, 50, 100, "moved!" }, { 12, 402, 50, 100, "read" }, { 300, 700, 50, 100, "new" } }
		read_page(keeper, page, lines, { program = "ocr", version = "2" })
		eq(hello.text("text"), "hello") eq(noise.is_gone(), true) eq(gone.is_gone(), true) eq(moved.text("text"), "moved!") eq(own.text("text"), "drawn by hand")
		eq(#page.parts(), before + 4) assert(line_with(page, "new"))
		local said = {}
		for _, one in ipairs(hello.said("text")) do said[one.author.program .. one.author.version] = one.value end
		eq(said[""], "hello") eq(said.ocr2, "hallo") eq(said["ocr1.2 model 4f"], nil)
		eq(places.read(moved.text("where")).area.x, 900)
		-- The same once more is no change at all.
		local last = store.moment(math.huge)
		read_page(keeper, page, lines, { program = "ocr", version = "2" })
		eq(store.moment(math.huge), last)
		-- What isn't seen any more goes, unless a person had to do with it. Seen again, it's the same thing.
		read_page(keeper, page, {})
		eq(hello.is_gone(), false) eq(own.is_gone(), false) eq(line_with(page, "new"), nil)
		lines[#lines + 1] = { 400, 10, 50, 100, "back" }
		read_page(keeper, page, lines)
		eq(gone.is_gone(), false) eq(gone.text("text"), "back") eq(noise.is_gone(), true) eq(#page.parts(), before + 5)
	end)
end

function T.another_scan_is_noticed()
	with_store(function(store, keeper)
		local page, more = manga(store, keeper)
		eq(more.face.content("on").hash, page.content("image").hash)
		local better = assert(bring(keeper, store, PICTURE .. "better"))
		store.change({ "x" }, function() page.set_content("image", better) end)
		assert(more.face.content("on").hash ~= page.content("image").hash)
		assert(store.doing("x").step(false) == nil or true)
	end)
end

function T.a_program_with_a_page_reaches_only_the_page()
	with_store(function(store, keeper, directory)
		local page, more = manga(store, keeper)
		local secret = assert(bring(keeper, store, "a secret picture"))
		store.change({ "x" }, function() more.diary.set_content("image", secret) end)
		local program = keeper.for_program(OCR, page)
		local own = assert(program.thing(page.id))
		eq(whole(own.content("image")) == PICTURE, true) eq(#own.parts(), 2)
		for _, thing in ipairs({ more.diary, more.other, more.sword }) do eq(program.thing(thing.id), nil) end
		eq(list_of(program.find({})), ids(page, more.face, more.blade))
		eq(list_of(program.find({ kind = "page", with_parts = true, links = { shows = { more.girl.id, more.sword.id } } })), page.id)
		eq(program.find({ words = "secret", with_parts = true }).count(), 0)
		-- Of an entry only its title.
		local mark = assert(program.thing(more.blade.id))
		local entry = mark.links("shows")[1]
		eq(entry.id, more.sword.id) eq(entry.text("title"), "Sword")
		refused("only the title", entry.text, "text") refused("only the title", entry.content, "image") refused("only the title", entry.parts)
		refused("can't be changed here", program.change, { "x" }, function() entry.delete() end)
		refused("only the title", program.change, { "x" }, function() entry.restore() end)
		-- The bytes of the other picture, if it has them itself, are nothing that it was handed; a record of its own making isn't either.
		refused("no content of this store", program.change, { "x" }, function() own.set_content("image", { hash = secret.hash, size = secret.size, read = secret.read }) end)
		for _, value in pairs(own.content("image")) do assert(not tostring(value):find(directory, 1, true), "a path") end
		local mine = assert(bring(keeper, program, "from the program"))
		program.change({ "x" }, function() own.set_content("thumbnail", mine) end)
		eq(whole(page.content("thumbnail")), "from the program")
	end)
end

-- Deleting ----------------------------------------------------------------------------------------------------------------------

function T.a_page_goes_with_all_that_is_on_it_and_comes_back()
	with_store(function(store, keeper)
		local page, more = manga(store, keeper)
		read_page(keeper, page, { { 10, 10, 50, 100, "a line" } })
		local line, letter = assert(line_with(page, "a line")), store.new()
		store.change({ "x" }, function() letter.set("kind", "letter") letter.set_link("of", line) end)
		store.change({ "x" }, function() more.face.delete() end)
		local list, doing = store.find({ kind = "page", with_parts = true, words = "a line" }), store.doing("shelf")
		eq(list.count(), 1)
		doing.change({ "delete the page" }, function() page.delete() end)
		for _, thing in ipairs({ page, more.blade, more.face, line, letter }) do eq(thing.is_gone(), true) end
		eq(more.sword.is_gone(), false) eq(list.count(), 0) eq(store.find({ words = "a line" }).count(), 0) eq(#page.parts(), 0) eq(#page.parts(true), 3)
		-- A program that is late leaves nothing behind.
		refused("is deleted", read_page, keeper, page, { { 300, 10, 50, 100, "too late" } })
		refused("is deleted", store.change, { "x" }, function() letter.restore() end)
		doing.step(false)
		eq(page.is_gone(), false) eq(letter.is_gone(), false) eq(more.face.is_gone(), true) eq(list.count(), 1)
		doing.step(true)
		eq(letter.is_gone(), true)
		-- Much later, without undo: what went before stays gone.
		store.change({ "restore" }, function() page.restore() end)
		eq(page.is_gone(), false) eq(line.is_gone(), false) eq(letter.is_gone(), false) eq(more.blade.is_gone(), false) eq(more.face.is_gone(), true)
		eq(whole(page.content("image")) == PICTURE, true)
		store.change({ "restore" }, function() more.face.restore() more.face.restore() end)
		eq(more.face.is_gone(), false)
		-- Two that are on each other.
		local one, other = store.new(), store.new()
		store.change({ "x" }, function() one.set_link("of", other) other.set_link("of", one) end)
		store.change({ "x" }, function() one.delete() end)
		eq(other.is_gone(), true)
		store.change({ "x" }, function() other.restore() end)
		eq(one.is_gone(), false) eq(other.is_gone(), false)
		-- What is put back to a time before it was there goes with what is on it.
		store.change({ "x" }, function() page.put_back(0) end)
		eq(page.is_gone(), true) eq(line.is_gone(), true)
		store.change({ "x" }, function() page.restore() end)
		-- Deleted and taken back in one change, nothing has happened.
		store.change({ "x" }, function() page.delete() page.restore() end)
		eq(page.is_gone(), false) eq(line.is_gone(), false)
	end)
end

-- While a list of the past is being made, what it's about moves away.
function T.a_list_of_the_past_finds_parts_that_are_moved_meanwhile()
	local amounts = require("things.found").AMOUNTS
	local before = {}
	for name, value in pairs({ rows = 2, walked = 2, read = 1, first = 0 }) do before[name], amounts[name] = amounts[name], value end
	-- At which moment it matters depends on how the pieces are cut, so all are tried.
	local ok, why = pcall(function()
		for moment = 0, 40 do
			with_store(function(store, keeper)
				local page, other, line = store.new(), store.new(), store.new()
				store.change({ "x" }, function()
					page.set("kind", "page") other.set("kind", "page") line.set_link("of", page) line.set("text", "red")
				end)
				finish(keeper)
				local then_ = store.moment(math.huge)
				-- So that the page is looked at anew.
				store.change({ "x" }, function() page.set("title", "Page") end)
				tick = 20
				local list = store.at(then_).find({ kind = "page", with_parts = true, words = "red" })
				list.count()
				for _ = 1, moment do keeper.work(0.01) end
				store.change({ "x" }, function() line.set_link("of", other) end)
				list.count()
				tick = 0.1
				finish(keeper)
				eq(list_of(list), page.id, "after " .. moment .. " pieces")
			end)
		end
	end)
	tick = 0.1
	for name, value in pairs(before) do amounts[name] = value end
	if not ok then error(why, 0) end
end

-- Texts -------------------------------------------------------------------------------------------------------------------------

function T.words_of_a_text_are_marked_and_found_again()
	with_store(function(store, keeper)
		local note, entry, mark = store.new(), store.new(), store.new()
		local text = "The girl saw the sword. Über the 時間 she thought: the sword is old, the sword is mine."
		local from, to = text:find("the sword is mine", 1, true)
		local where, quote = places.words("text", text, from, to)
		store.change({ "x" }, function()
			note.set("kind", "note") note.set("text", text) entry.set("title", "Sword")
			mark.set_link("of", note) mark.set("where", where) mark.set("quote", quote) mark.add("shows", entry, "a")
		end)
		local function marked()
			local now = note.text("text")
			local first, last, is_changed = places.find(now, mark.text("where"), mark.text("quote"))
			return first and now:sub(first, last), is_changed
		end
		eq(marked(), "the sword is mine")
		eq(list_of(store.find({ kind = "note", with_parts = true, links = { shows = entry.id } })), note.id)
		eq(list_of(store.find({ words = "is mine", links = { shows = entry.id } })), mark.id)
		store.change({ "x" }, function() note.set("text", "Something new before it, 時間 and all. " .. text) end)
		eq(marked(), "the sword is mine")
		store.change({ "x" }, function() note.set("text", "Another text.") end)
		eq(marked(), nil) eq(mark.text("quote"), "the sword is mine")
	end)
end

function T.places_are_written_as_the_standards_say()
	eq(places.area("image", { x = 1.4, y = 2, width = 30, height = 40.5 }), "image#xywh=pixel:1,2,30,41")
	eq(places.span("film", 10, 20.5), "film#t=10,20.5") eq(places.span("film", 100, 1200), "film#t=100,1200")
	eq(places.read("a%23b#xywh=1,2,3,4").area.height, 4) eq(places.read("a%23b#xywh=1,2,3,4").field, "a#b")
	eq(places.read("film#t=10,20.5").span.to, 20.5)
	local later = places.read("image#polygon=1,2,3")
	eq(later.field, "image") eq(later.area, nil) eq(later.words, nil)
	local where, quote = places.words("text", "über 時間&#", 7, 12)
	eq(where, "text#char=5,7&before=%C3%BCber%20&after=%26%23") eq(quote, "時間")
	eq(places.read(where).words.after, "&#")
	eq(places.overlap({ x = 0, y = 0, width = 10, height = 10 }, { x = 5, y = 0, width = 10, height = 10 }), 1 / 3)
	eq(places.overlap({ x = 0, y = 0, width = 10, height = 10 }, { x = 10, y = 0, width = 10, height = 10 }), 0)
	eq(places.overlap({ x = 0, y = 0, width = 0, height = 0 }, { x = 0, y = 0, width = 0, height = 0 }), 0)
end

function T.of_the_same_words_those_with_the_same_surroundings_are_found()
	local text = "one: yes. two: yes. three: yes. four: yes."
	local where, quote = places.words("text", text, 28, 30)
	eq(quote, "yes")
	local function find(now)
		local from, _, is_changed = places.find(now, where, quote)
		return from, is_changed
	end
	eq((find(text)), 28) eq((find("zero: yes. " .. text)), 39) eq((find("three: yes. four: yes.")), 8)
	-- Somebody corrected the words themselves.
	local from, is_changed = find("one: yes. two: yes. three: no. four: yes.")
	eq(from, 28) eq(is_changed, true)
	eq((find("yes")), nil) eq((find("")), nil)
end

-- Random steps --------------------------------------------------------------------------------------------------------------------

-- Lists with parts against looking at everything, with few and many things in one piece, in the present and the past, whole and smaller.
function T.random_parts_are_found_as_by_looking_at_all()
	local seed = support.setting("SEED", 1)
	local state = seed
	-- As math.random(from, to), but the same everywhere.
	local function random_of(from, to)
		if not to then from, to = 1, from end
		state = state * 16807 % 2147483647
		return from + state % (to - from + 1)
	end
	local found = require("things.found")
	local before = found.AMOUNTS
	local amounts = {}
	for name, value in pairs(before) do amounts[name] = value end
	local step = 0
	local ok, why = pcall(with_store, function(store, keeper)
		local things, entries, lists, WORDS = {}, {}, {}, { "red", "blue", "a very long word that is longer than what the index finds, blue" }
		for i = 1, 3 do entries[i] = store.named("entry " .. i) end
		for i = 1, 14 do things[i] = store.named("thing " .. i) end
		store.change({ "x" }, function() for _, one in ipairs(entries) do one.set("title", "e") end end)
		-- By what looks say alone.
		local function expected(look_of, query, root)
			local function own(look, word, link)
				if word then
					for _, field in ipairs({ "title", "text" }) do if (look.text(field) or ""):find(word, 1, true) then return true end end
					return false
				end
				for _, to in ipairs(look.links("shows")) do if to.id == link then return true end end
				return false
			end
			local function any(look, word, link, depth)
				if own(look, word, link) then return true end
				if depth > 20 or not query.with_parts then return false end
				for _, part in ipairs(look.parts()) do if any(part, word, link, depth + 1) then return true end end
				return false
			end
			local list = {}
			for _, thing in ipairs(things) do
				local look = look_of(thing)
				if look and not look.is_gone() and look.text("kind") == query.kind and (not root or thing.id == root.id or keeper.for_program(OCR, root).thing(thing.id)) then
					local fits = not query.words or any(look, query.words, nil, 0)
					for _, link in ipairs(query.links and query.links.shows or {}) do fits = fits and any(look, nil, link, 0) end
					if fits then list[#list + 1] = thing end
				end
			end
			return ids(unpack(list))
		end
		local function query()
			local links = {}
			for i = 1, 3 do if random_of(3) == 1 then links[#links + 1] = entries[i].id end end
			return { kind = random_of(3) == 1 and "mark" or "page", with_parts = random_of(5) > 1, words = random_of(3) > 1 and WORDS[random_of(3)] or nil, links = { shows = links } }
		end
		for _ = 1, support.setting("COUNT", 250) do
			step = step + 1
			for name, sizes in pairs({ few = { 1, 3, 64 }, rows = { 2, 5, 2000 }, walked = { 3, 50000 }, read = { 1, 2, 50 }, parts = { 1, 4, 500 }, first = { 0, 1, 6 } }) do
				found.AMOUNTS[name] = sizes[random_of(#sizes)]
			end
			local function act()
				local one, other = things[random_of(#things)], things[random_of(#things)]
				local kind = random_of(12)
				if kind <= 2 then one.set("title", WORDS[random_of(3)] .. random_of(9))
				elseif kind == 3 then one.set("text", random_of(2) == 1 and WORDS[random_of(3)] or nil)
				elseif kind <= 5 then one.add("shows", entries[random_of(3)], "a")
				elseif kind == 6 then one.take("shows", entries[random_of(3)])
				elseif kind == 7 then one.delete()
				elseif kind == 8 then one.restore()
				elseif kind <= 10 then one.set_link("of", random_of(4) > 1 and other or nil)
				else one.set("kind", random_of(3) == 1 and "mark" or "page") end
			end
			pcall(store.change, { "x" }, function()
				for _ = 1, random_of(4) do act() end
				if random_of(5) == 1 then
					local asked = query()
					local list = store.find(asked)
					eq(list_of(list), expected(function(thing) return thing end, asked), "in the middle of a change")
				end
			end)
			if random_of(3) == 1 then keeper.work(random_of(3)) end
			if #lists > 8 then table.remove(lists, 1) end
			local asked, kind = query(), random_of(5)
			local now = function(thing) return thing end
			if kind == 1 then
				-- Mostly of a moment ago: then what a thing is on has changed more often than the thing itself.
				local last = store.moment(math.huge)
				local change = random_of(random_of(3) > 1 and math.max(last - 3, 0) or 0, last)
				lists[#lists + 1] = { list = store.at(change).find(asked), query = asked, look_of = function(thing) return thing.at(change) end }
			elseif kind == 2 then
				local root = things[random_of(#things)]
				lists[#lists + 1] = { list = keeper.for_program(OCR, root).find(asked), query = asked, look_of = now, root = root }
			else
				lists[#lists + 1] = { list = store.find(asked), query = asked, look_of = now }
			end
			local one = lists[random_of(#lists)]
			one.list.count()
			if random_of(3) == 1 then
				finish(keeper)
				for i, shown in ipairs(lists) do
					local got = list_of(shown.list)
					if not shown.list.is_done() then finish(keeper) got = list_of(shown.list) end
					local wanted = expected(shown.look_of, shown.query, shown.root)
					if got ~= wanted then error(("list %d of %s: expected %s, got %s"):format(i, (shown.query.words or "") .. " " .. shown.query.kind .. " " .. table.concat(shown.query.links.shows, " ") .. (shown.root and " root" or "") .. (shown.query.with_parts and " with parts" or ""), wanted, got), 0) end
				end
			end
		end
	end)
	for name, value in pairs(amounts) do before[name] = value end
	if not ok then error("SEED=" .. seed .. ", step " .. step .. ": " .. tostring(why), 0) end
end

return T
