-- Things that are simply there (loose.*): what comes from other programs, how it's kept, what each view shows, in a window and as a page, and what
-- other programs get. No program is needed for that: each part is handed what it uses.
local cropped = require("picture.cropped")
local handing = require("loose.handing")
local holdings = require("loose.holding")
local keeping = require("ui.kept")
local pages = require("ui.page")
local passing = require("files.passing")
local persons = require("ui.person")
local picture_view = require("loose.picture_view")
local shown = require("ui.shown")
local sound_view = require("loose.sound_view")
local stores = require("things.store")
local taking = require("loose.taking")
local telling = require("loose.telling")
local text_view = require("loose.text_view")
local trials = require("ui.trial")
local support = ...

local eq, memory = support.eq, support.memory

local T = {}

local function set(list)
	local out = {}
	for _, one in ipairs(list) do out[one] = true end
	return out
end

-- Something that another program offers: bytes by type.
local function given(all)
	local types, over = {}, { count = 0 }
	for mime in pairs(all) do types[mime] = true end
	return { types = types, read = function(mime, fn) fn(all[mime]) end, take = function() end, done = function() over.count = over.count + 1 end }, over
end

local function taken(all)
	local from, over = given(all)
	local out, why
	taking.take(from, function(path) return path:find("^/there/") ~= nil end, function(came, problem) out, why = came, problem end)
	eq(over.count, 1)
	return out, why
end

function T.a_file_goes_before_its_bytes_and_these_before_words()
	eq(taken({ ["text/uri-list"] = "#x\r\nfile:///there/a%20b.png\r\nfile://localhost/there/c\r\n", ["image/png"] = "P", ["text/plain"] = "a" })[2].path, "/there/c")
	eq(taken({ ["text/uri-list"] = "file:///there/a%20b.png" })[1].path, "/there/a b.png")
	-- A browser: the address of a picture beside the picture.
	local one = taken({ ["text/uri-list"] = "https://example.org/a.png", ["image/png"] = "P", ["image/jpeg"] = "J", ["text/plain"] = "https://example.org/a.png" })[1]
	eq(one.bytes, "P") eq(one.type, "image/png")
	eq(taken({ ["application/octet-stream"] = "?", ["text/plain"] = "https://example.org/a.png" })[1].bytes, "?")
	local two = taken({ ['application/octet-stream;name="a b.png"'] = "?", ["text/plain"] = "https://example.org/a.png" })[1]
	eq(two.bytes, "?") eq(two.name, "a b.png") eq(two.type, nil)
	-- An office program: words, and a picture of them.
	eq(taken({ ["text/rtf"] = "{", ["text/plain"] = "words", ["image/png"] = "P" })[1].text, "words")
	eq(taken({ ["text/uri-list"] = "https://example.org/" })[1].text, "https://example.org/")
	eq(taken({ STRING = "caf\233" })[1].text, "café")
	-- What is announced isn't always there.
	eq(taken({ ["image/png"] = "", ["text/plain"] = "words" })[1].text, "words")
	local none, why = taken({ ["text/uri-list"] = "file:///elsewhere/folder" })
	eq(#none, 0) assert(why:find("/elsewhere/folder", 1, true))
	eq(taking.type_of(set({ "application/x-something" })), nil)
end

function T.what_bytes_are_is_seen_from_themselves()
	local closed = 0
	local function told(bytes, picture, film)
		local out
		telling({ read = function(_, count) return bytes:sub(1, count) end, open_picture = function(_, done) done(picture, "no") end, open_film = function(_, done) done(film, "no") end })({ path = "x" }, function(what) out = what end)
		return out
	end
	local function close() closed = closed + 1 end
	eq(told("Ünï\r\nzwei").text, "Ünï\nzwei")
	eq(told("\137PNG\r\n\26\n", { width = 3, height = 2, close = close }).type, "image/png")
	eq(told("ID3\4\0", nil, { sounds = { {} }, about = { title = "Rain", artist = "Someone" }, length = 4, close = close }).title, "Someone – Rain")
	eq(told("\0\0\0\24ftypmp42", nil, { sounds = { {} }, pictures = {}, about = {}, close = close }).shows, "file")
	eq(told("\0\1\2").shows, "file")
	eq(closed, 3)
end

function T.names_of_files_for_others()
	eq(passing.name_for("../../etc/passwd"), "etc passwd")
	eq(passing.name_for(" .hidden\n"), "hidden")
	eq(passing.name_for("..."), "Untitled")
	local long = passing.name_for(("é"):rep(200) .. ".png")
	assert(#long <= 200 and long:find("é%.png$"))
end

function T.a_place_for_others_is_used_again_and_tidied()
	local directory, now = support.directory(), support.files.stat(support.root).mtime
	local passed = passing.new({ files = support.files, unix_time = function() return now end, directory = directory.path .. "/handed" })
	local first = assert(passed.put("a.png", "1"))
	local second = assert(passed.put("a.png", "2"))
	assert(first ~= second and first:find("/a%.png$") and second:find("/a%.png$"))
	eq(support.files.read_file(first), "1")
	now = support.files.stat(first).mtime + 86401
	passed.tidy()
	local left = support.files.read_file(first)
	directory.remove()
	eq(left, nil)
end

function T.what_others_ask_for_is_made_once_and_only_then()
	local made, got = 0, {}
	local offered = handing.file({ type = "image/gif", log = error, read = function(path) return "bytes of " .. path end, more = { { type = "image/png", bytes = function(done) done("P") end } },
		path = function(done)
			made = made + 1
			done("/x/a b.gif")
		end })
	eq(made, 0)
	for _, mime in ipairs(offered.types) do offered.write(mime, function(bytes) got[mime] = bytes end) end
	eq(made, 1)
	eq(got["text/uri-list"], "file:///x/a%20b.gif\r\n") eq(got["x-special/gnome-copied-files"], "copy\nfile:///x/a%20b.gif")
	eq(got["image/gif"], "bytes of /x/a b.gif") eq(got["image/png"], "P")
end

-- How it's kept --------------------------------------------------------------------------------------------------------------

local number, time = 0, 1000
local function with_things(f)
	local directory = support.directory()
	local function random(count)
		number = number + 1
		return ("%016d"):format(number):sub(1, count)
	end
	local keeper = assert(stores.open({ library = support.rows, memory = memory, path = directory.path .. "/things", random = random, clock = function()
		time = time + 10
		return time
	end, now_ms = support.now_ms, log = function(why) error(why, 0) end }))
	local held = holdings.new({ keeper = keeper, tell = function() error("nothing with bytes here") end, unix_time = function()
		time = time + 10
		return time
	end, log = function(why) error(why, 0) end })
	local ok, why = xpcall(function() f(held, keeper) end, support.traceback)
	keeper.close()
	directory.remove()
	if not ok then error(why, 0) end
end

local function words_of(held, words)
	local all, out = held:find(words or ""), {}
	for i = 1, all.count() do out[i] = held:item(all.key_at(i)).text or held:item(all.key_at(i)).title end
	return table.concat(out, ",")
end

function T.putting_away_only_stops_showing_and_deleting_can_be_taken_back()
	with_things(function(held)
		local ids
		held:bring({ { text = "one\r\n" }, { text = "two" } }, function(made) ids = made end)
		held:bring({ { text = "three" } }, function() end)
		eq(#held:views(), 3) eq(words_of(held), "three,two,one\n") eq(words_of(held, "TW"), "two")
		for _, view in ipairs(held:views()) do if view.item == ids[1] then held:put_away(view.id) end end
		eq(#held:views(), 2) eq(#words_of(held), 14)
		held:show(ids[1])
		eq(#held:views(), 3)
		held:delete({ ids[1] })
		eq(#held:views(), 2) eq(held:item(ids[1]), nil)
		eq(held:undoing(nil).says(), "deleting a text")
		held:undoing(nil).step(false)
		eq(#held:views(), 3) eq(held:item(ids[1]).text, "one\n")
	end)
end

function T.undo_of_all_is_about_what_was_done_last()
	with_things(function(held)
		local one, two
		held:bring({ { text = "one" } }, function(ids) one = ids[1] end)
		held:bring({ { text = "two" } }, function(ids) two = ids[1] end)
		held:set(one, "when_done", "delete", "a")
		held:set(two, "when_done", "delete", "b")
		local all = held:undoing(nil)
		eq(all.says(), "b")
		all.step(false)
		eq((all.says()), "a") eq(select(2, all.says()), "b")
		eq(held:item(two).when_done, nil) eq(held:item(one).when_done, "delete")
		all.step(false)
		eq(select(2, all.says()), "a")
		all.step(true) all.step(true)
		eq(held:item(two).when_done, "delete")
		-- The thing's own is only about itself.
		eq(held:undoing(one).says(), "a")
		held:undoing(one).step(false)
		held:set(two, "when_done", nil, "c")
		-- Something new was done since.
		eq(select(2, all.says()), nil)
	end)
end

function T.a_tool_that_was_deleted_does_not_come_back()
	with_things(function(held)
		held:tool("when_done", "delete", "Delete when done")
		held:tool("when_done", "delete", "Delete when done")
		eq(words_of(held), "Delete when done")
		held:delete({ held:find("").key_at(1) })
		held:tool("when_done", "delete", "Delete when done")
		eq(words_of(held), "")
	end)
end

-- What is shown --------------------------------------------------------------------------------------------------------------

local function around(log)
	local clock = { now = 0 }
	return { person = persons.new(support.style(16).fonts, 1, false), kept = keeping.new(nil), now_ms = function() return clock.now end, log = log or error }, clock
end

local function trial_of(view, about, clock, w, h)
	return trials.new({ person = about.person, glyphs = support.glyphs(), memory = memory, kept = about.kept, w = w, h = h, clock = clock, opens = true,
		root = shown.new({ person = about.person, kept = about.kept, page = view.page, large = view.large, pictures = view.pictures }) })
end

-- A picture of 80 x 60 whose pixels say where they are.
local function picture()
	local asked = {}
	return { width = 80, height = 60, count = 1, has_alpha = false, asked = asked, read = function(_, wanted, done)
		local part, size = wanted.part or { x = 0, y = 0, width = 80, height = 60 }, wanted.size
		asked[#asked + 1] = ("%d,%d,%d,%d"):format(part.x, part.y, part.width, part.height)
		done({ px = memory.UInt32s(size.width * size.height), w = size.width, h = size.height, number = 0, width = 80, height = 60 })
		return { cancel = function() end }
	end, close = function() asked.closed = true end }
end

function T.a_part_of_a_part_of_a_picture()
	local one = picture()
	cropped.new(cropped.new(one, { x = 10, y = 20, width = 30, height = 30 }), { x = 1, y = 2, width = 5, height = 6 }):read({ part = { x = 1, y = 1, width = 2, height = 2 }, size = { width = 2, height = 2 } }, function() end)
	eq(one.asked[1], "12,23,2,2")
end

function T.cropping_and_all_of_it_again()
	local about, clock = around()
	local one, part = picture(), nil
	local view
	view = picture_view({ around = about, open = function(done)
		done(one)
		return { cancel = function() end }
	end, width = 80, height = 60, label = "Hills", part = function() return part end, crop = function(new) part = new end })
	eq(view.size(), 80)
	local trial = trial_of(view, about, clock, 80, 60)
	view.items()[1].press()
	trial:settle()
	trial:drag(10, 10, 50, 40)
	eq(("%d %d %d %d"):format(part.x, part.y, part.width, part.height), "10 10 40 30")
	eq(view.size(), 40)
	-- What is cropped again is a part of what is seen.
	local other = around()
	view = picture_view({ around = other, open = function(done)
		done(one)
		return { cancel = function() end }
	end, width = 80, height = 60, label = "Hills", part = function() return part end, crop = function(new) part = new end })
	trial = trial_of(view, other, clock, 40, 30)
	eq(one.asked[#one.asked], "10,10,40,30")
	view.items()[1].press()
	trial:settle()
	trial:drag(5, 5, 25, 20)
	eq(("%d %d %d %d"):format(part.x, part.y, part.width, part.height), "15 15 20 15")
	view.items()[2].press()
	eq(part, nil)
	view.close()
	eq(one.asked.closed, true)
	-- Nothing of it is only for a window.
	assert(pages.html(view.page(), { language = "en", rtl = false, rows = 1, scripts = {}, styles = {}, pictures = function() return { address = "hills.png", w = 80, h = 60 } end }):find("hills.png", 1, true))
end

function T.a_text_is_kept_after_a_pause()
	local about, clock = around()
	local text, times = "Milk", 0
	local view = text_view({ around = about, text = function() return text end, label = "Text", write = function(now) text, times = now, times + 1 end })
	local trial = trial_of(view, about, clock, 300, 100)
	trial:key("end", "ctrl")
	trial:type(", eggs")
	eq(times, 0)
	trial:wait(500)
	eq(text, "Milk, eggs") eq(times, 1)
	trial:type("!")
	view.close()
	eq(text, "Milk, eggs!")
	assert(pages.html(view.page(), { language = "en", rtl = false, rows = 1, scripts = {}, styles = {} }):find("Milk, eggs!", 1, true))
end

function T.a_sound_says_when_it_is_done()
	local about, clock = around()
	local finished, player, after = 0, { is_playing = false, is_over = false, at = 0 }, "Deleted when done"
	function player:play() self.is_playing, self.is_over, self.problem = true, false, nil end
	function player:pause() self.is_playing = false end
	function player:now() return nil, self.at end
	function player:close() self.closed = true end
	local view = sound_view({ around = about, open = function(done)
		done({ length = 10, close = function() end })
		return { cancel = function() end }
	end, play = function() return player end, length = 10, label = "Rain", after = function() return after end, finished = function() finished = finished + 1 end })
	local trial = trial_of(view, about, clock, 340, 104)
	trial:press("button", "Play")
	player.at = 5
	trial:wait(300)
	trial:need("progressbar", "Played") trial:need("status", "Deleted when done")
	trial:press("button", "Pause")
	-- Whoever stops it hasn't heard all of it.
	trial:wait(1000)
	eq(finished, 0)
	trial:press("button", "Play")
	player.is_playing, player.is_over, player.problem = false, true, "no sound"
	trial:wait(300)
	eq(finished, 0)
	trial:press("button", "Play")
	player.is_playing, player.is_over = false, true
	trial:wait(300) trial:wait(1000)
	eq(finished, 1)
	view.close()
	eq(player.closed, true)
end

function T.pictures_that_are_written_are_the_same_when_read()
	local write = require("draw.png_file")(memory)
	for _, alpha in ipairs({ true, false }) do
		local w, h = 37, 11
		local px = memory.UInt32s(w * h)
		for i = 0, w * h - 1 do
			local a = alpha and i % 5 * 51 + 51 or 255
			a = math.min(a, 255)
			px:set(i, a * 0x1000000 + math.floor(a * (i % 7) / 7) * 65536 + math.floor(a * (i % 3) / 3) * 256 + a)
		end
		local read = assert(support.png.decode(write({ px = px, w = w, h = h })))
		eq(read.w, w) eq(read.h, h)
		for i = 0, w * h - 1 do
			for shift = 0, 24, 8 do
				local one, other = math.floor(px:get(i) / 2 ^ shift) % 256, math.floor(read.px:get(i) / 2 ^ shift) % 256
				if math.abs(one - other) > 1 then error(("pixel %d: %x, %x"):format(i, px:get(i), read.px:get(i))) end
			end
		end
	end
end

return T
