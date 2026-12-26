-- The song program (examples/songs.lua), without a window. Each step also asks whether the UI shows what it should
-- (ui.trial). The songs are in a store of their own, as in examples/run.lua. Every test runs twice: with answers and ends of changes that come before the call returns, as in this program, and
-- with ones that come later, as in a page ("..._later").
local c_rows = require("c.rows")
local choices = require("ui.choice")
local controls = require("ui.control")
local elements = require("ui.elements")
local fields = require("ui.field")
local handed_out = require("example.song_handed")
local handings = require("example.song_handing")
local late = require("late")
local stored = require("stored")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local owns = require("example.own")
local layouts = require("text.layout")
local memory = require("bind.memory")
local persons = require("ui.person")
local bars = require("ui.bar")
local song_opened = require("example.song_opened")
local song_view = require("example.song_view")
local tree = require("ui.tree")
local trials = require("ui.trial")
local things = require("things.store")

--: Window = { name = String, root = Function({ String }, { elements.Element }), kept = keeping.Kept, view = song_view.View, closed = Function({}, {}) }
--: Program = { windows = List(Window), out = Function({}, { song_opened.Windows }) }
--: Options = { person = elements.Person, songs = handings.Source, opened = handings.Opened, storing = handings.Storing, saved = Optional(song_opened.Windows), now_ms = Function({}, { Number }), open = Function({ Window }, {}), handed = Optional(Function({ handed_out.Songs }, { handed_out.Songs })) }
-- What a test uses of the songs, in the name of the windows.
--: Songs = { get = Function({ String }, { Optional(handed_out.Song) }), ids = Function({}, { List(String) }), id = Function({ Number }, { String }), rename = Function({ String, String }, {}), delete = Function({ List(String) }, {}) }
-- And the program, what is in its first window, and all that were opened. store: for start, which ends the program and starts it again
--: Used = { songs = Songs, store = stored.Stored, out = Function({}, { song_opened.Windows }), kept = keeping.Kept, bar = bars.Bar, source = controls.Source, search = fields.Field, choice = choices.Choice, trials = List(trials.Trial), windows = List(Window) }
--: extends(Support, stored.Support)
--: Loaded = { load = Function({ String }, { Function({}, { String }) }) }
--: Support = { rows = c_rows.Library, now_ms = Function({}, { Number }), directory = Function({}, { stored.Directory }), ui_texts = owns.Texts, run = Function({ Number, String, String, String, String, String }, { Boolean, String }), style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, read = Function({ String }, { String }), root = String, setting = Function({ String, Number }, { Number }), sandbox = Function({ Map(String, String) }, { Loaded }), library_files = List(String), example = Function({ String }, { Function({ Options }, { Program }) }) }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local new_program = support.example("songs")
local glyphs, fonts = support.glyphs(), support.style(16).fonts

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- late: whether answers and ends come late. between(): how many are to come after each step, or nil for all.
-- is_slow: a large change stands still in the middle, until store.now().work() is called.
local is_late, is_slow, between = false, false, nil
--: is(between, Optional(Function({}, { Number })))

local stores = {}
--: is(stores, List(stored.Stored))

-- Windows are of 640 x 480. before: a program that ends and is started again.
local function start(count, before, scale, rtl)
	--: is(count, Number)
	--: is(before, Optional(Used))
	--: is(scale, Optional(Number))
	--: is(rtl, Optional(Boolean))
	local clock, person = { now = 0 }, persons.new(fonts, scale or 1, rtl or false)
	--: is(clock, trials.Clock)
	local opened, windows = {}, {}
	--: is(opened, List(trials.Trial))
	--: is(windows, List(Window))
	local far, left = nil, nil
	--: is(far, Optional(late.Late))
	--: is(left, Optional(Number))
	local function handed(songs)
		--: is(songs, handed_out.Songs)
		local one = late(songs)
		far = one
		return one.songs
	end
	local store = before and before.store or stored.new(support, count, nil)
	if before then
		store.now().keep(before.out())
		eq(store.now().close(), 0, "lost")
	else
		stores[#stores + 1] = store
	end
	local now = store.start()
	local function came()
		-- What another process helps with, or is done while the program waits.
		if is_slow then now.keeper.work(1) else now.work() end
		if between and not left then left = between() end
		local is_more = far ~= nil and (not left or left > 0) and far.turn()
		if left then left = is_more and left - 1 or nil end
		return is_more
	end
	local p = new_program({ person = person, songs = now.source, opened = now.opened, storing = function() return now.own:says() end, saved = now.saved, now_ms = function() return clock.now end, handed = is_late and handed or nil,
		open = function(one)
			windows[#windows + 1] = one
			opened[#opened + 1] = trials.new({ person = person, glyphs = glyphs, memory = support.memory, kept = one.kept,
				root = one.root, w = 640, h = 480, clock = clock, came = came })
		end })
	local t, one = opened[1] or error("no window was opened", 0), windows[1] or error("no window", 0)
	local view, bar = one.view, t:need("scrollbar", "Songs").el.is
	local source, done = now.source, function(why) if why then error(why, 0) end end
	--: is(done, handings.Ended)
	local songs = { get = source.get, ids = function()
		local ids, all = {}, source.list("")
		--: is(ids, List(String))
		for i = 1, all.count() do ids[i] = all.key_at(i) or "" end
		return ids
	end, id = store.id, rename = function(id, title)
		if source.get(id) then source.rename("window", id, title, done) end
	end, delete = function(ids)
		if source.get(ids[1] or "") then source.delete("window", "", { keys = ids, many = nil, but = nil }, done) end
	end }
	--: is(songs, Songs)
	local used = { songs = songs, store = store, out = p.out, kept = one.kept, bar = bar and bar.bar or error("no bar", 0), source = view.source,
		search = view:search(person.style(16)), choice = view.choice, trials = opened, windows = windows }
	--: is(used, Used)
	return t, used
end
--: is_function(start, { Number, Optional(Used), Optional(Number), Optional(Boolean) }, { trials.Trial, Used })

local function list(t)
	--: is(t, trials.Trial)
	return t:need("grid", "Songs")
end

local function shown(t, i)
	--: is(t, trials.Trial)
	--: is(i, Number)
	return list(t).nodes[i] or error("no song is shown at " .. i, 0)
end
--: is_function(shown, { trials.Trial, Number }, { tree.Node })

local function item(t, id)
	--: is(t, trials.Trial)
	--: is(id, String)
	local seen = list(t).seen
	return seen and seen.items[id]
end

local function title(p, id)
	--: is(p, Used)
	--: is(id, String)
	local song = p.songs.get(id)
	return song and song.title or "none"
end

local function hit(t, node, how)
	--: is(t, trials.Trial)
	--: is(node, tree.Node)
	--: is(how, Optional(trials.How))
	t.clock.now = t.clock.now + 1000
	t:press_at(node.sx + 20, node.sy + 8, how)
end

local function button(t, name)
	--: is(t, trials.Trial)
	--: is(name, String)
	local node = t:need("button", name)
	local group = node.nodes[2]
	local el = group and group.el
	return el and el.kind == "text" and el.text or ""
end

local T = {}

-- What there is without a window, and so perhaps without fonts and HarfBuzz.
local function without_a_window()
	local files = {}
	--: is(files, Map(String, String))
	for _, file in ipairs(support.library_files) do
		local name = file:sub(3)
		local folder = name:match("^(%a+)/")
		if folder ~= "text" and folder ~= "draw" and folder ~= "window" and folder ~= "input" and folder ~= "linux" and folder ~= "c" and folder ~= "bind" or name == "text/edit.lua" or name == "text/pieces.lua" or name == "text/comparison.lua" or name == "text/difference.lua" then
			files[name] = support.read(support.root .. "/lua/" .. name)
		end
	end
	return files
end

function T.a_page_needs_nothing_of_a_window()
	local files = without_a_window()
	files["main.lua"] = [[
		local songs = require("example.songs")
		local handing = require("example.song_handing").new({ songs = songs.new(songs.invented(3)):source(1000) })
		local page = require("example.song_page")(require("example.song_view").new({ songs = handing:of("a").songs,
			kept = require("ui.kept").new(nil), now_ms = function() return 0 end, form = "list", again = function() end }))
		return require("ui.page").html(page(require("example.song_looks").list), { language = "en", rows = 200, styles = {} })]]
	local html = support.sandbox(files).load("main.lua")()
	assert(html:find("<table", 1, true)) assert(html:find('type="search"', 1, true))
	-- As the keys are called in KeyboardEvent.key, and letters as on keys.
	assert(html:find('aria-keyshortcuts="Control+Z"', 1, true)) assert(html:find('aria-keyshortcuts="Control+Shift+Z', 1, true))
	assert(not html:find('aria%-keyshortcuts="[^"]*%f[%w]%l[%w]?%f[%W]'), "a small letter")
end

function T.each_id_is_there_once_whatever_the_keys_are()
	local files = without_a_window()
	files["marked.lua"] = support.read(support.root .. "/tests/page/marked.lua")
	files["main.lua"] = ('require("marked").run(%d, %d, function() end)'):format(support.setting("SEED", 1), support.setting("COUNT", 3000))
	support.sandbox(files).load("main.lua")()
end

function T.rename_and_undo_say_what_they_do()
	local t, p = start(300)
	local id = shown(t, 3).key
	local before = title(p, id)
	hit(t, shown(t, 3)) t:key("f2")
	eq(button(t, "Undo"), "Undo", "nothing was typed yet")
	t:type("New title")
	t:key("z", "ctrl") t:key("z", "ctrl")
	eq(t:need("textbox", "Title").el.kind, "text")
	t:key("a", "ctrl") t:type("New title") t:key("enter")
	eq(title(p, id), "New title") eq(t.ui.hub.focus, list(t).path, "the list has the focus again")
	eq(button(t, "Undo"), "Undo rename “" .. before .. "” to “New title”")
	-- Far away from there
	t:key("home") t:wheel(300, 300, 3000)
	t:press("button", "Undo")
	eq(title(p, id), before) eq(p.choice.active, id)
	local node = item(t, id)
	assert(node and node.y >= 0 and node.y + node.h <= list(t).h, "it is seen")
	eq(button(t, "Undo"), "Undo") eq(button(t, "Redo"), "Redo rename “" .. before .. "” to “New title”")
	t:key("z", "ctrl shift") eq(title(p, id), "New title", "the keys do the same")
end

function T.undo_shows_what_a_search_had_left_out()
	local t, p = start(300)
	local id = shown(t, 2).key
	hit(t, shown(t, 2)) t:key("delete")
	t:press("textbox", "Search") t:type("winter")
	-- From the list, undo is about the songs.
	hit(t, shown(t, 1)) t:key("z", "ctrl")
	eq(p.search.on:text(), "") eq(p.choice.active, id) assert(item(t, id), "it is seen")
end

function T.escape_and_going_elsewhere()
	local t, p = start(300)
	local id = shown(t, 1).key
	local before = title(p, id)
	t:double("row", before .. ", " .. (p.songs.get(id) or { artist = "" }).artist)
	t:type("Not this") t:key("escape") eq(title(p, id), before)
	eq(p.choice.count, 1) t:key("enter") t:type("But this") t:press("textbox", "Search")
	eq(title(p, id), "But this") eq(t.ui.hub.focus, "/search/field")
end

function T.a_half_typed_title_outlives_being_scrolled_away()
	local t, p = start(300)
	local id = shown(t, 2).key
	hit(t, shown(t, 2)) t:key("f2") t:type("Half")
	local path = t.ui.hub.focus
	t.clock.now = t.clock.now + 1000
	t:wheel(200, 300, 4000)
	eq(t.ui.hub.focus, path, "focus")
	t:type(" way")
	assert(t.ui.hub.made < 200, "elements: " .. t.ui.hub.made)
	t.clock.now = t.clock.now + 1000
	t:wheel(200, 300, -9000) t:key("enter")
	eq(title(p, id), "Half way")
end

function T.everything_is_as_it_was_after_a_restart()
	local t, p = start(1000)
	hit(t, shown(t, 2)) t:key("delete")
	t:press("textbox", "Search") t:type("winter")
	t:wheel(300, 300, 700)
	hit(t, shown(t, 6)) t:key("f2") t:type("Half a tit") t:key("left") t:key("left", "shift")
	local id = p.choice.active or ""
	local w, h = t.surface.w, t.surface.h
	local picture = t.surface.px:bytes():text(0, w * h * 4)
	local place = item(t, id)

	local t2, p2 = start(1000, p)
	eq(t2.ui.hub.focus, t.ui.hub.focus, "focus") eq(p2.choice.count, 1, "chosen")
	local same = item(t2, id)
	eq(same and same.y, place and place.y, "place")
	assert(t2.surface.px:bytes():text(0, w * h * 4) == picture, "it looks the same, to the pixel")
	-- And goes on.
	t2:type("X") t2:key("z", "ctrl") t2:key("z", "ctrl")
	local on = p2.kept:field("rename/" .. id, { now_ms = function() return 0 end }).on
	eq(on:text(), "Half a ", "typing from before the restart is taken back")
	t2:key("escape") eq(button(t2, "Undo"), button(t2, "Undo"))
	local count = p2.source.count()
	t2:key("z", "ctrl") eq(p2.search.on:text(), "", "the deleted song has no winter in it") assert(p2.source.count() > count)
end

function T.the_focus_came_by_keyboard_also_after_a_restart()
	local t, p = start(300)
	hit(t, shown(t, 1)) t:key("delete") t:press("textbox", "Search") t:key("tab")
	eq(t.ui.hub.focus, "/actions/undo") eq(t.ui.hub.by_key, true)
	local w, h = t.surface.w, t.surface.h
	local t2 = start(300, p)
	assert(t2.surface.px:bytes():text(0, w * h * 4) == t.surface.px:bytes():text(0, w * h * 4), "with its frame")
end

function T.where_the_keys_act_after_a_restart()
	local t, p = start(300)
	hit(t, shown(t, 5))
	local sixth = shown(t, 6).key
	t:key("delete")
	local t2, p2 = start(300, p)
	local is = list(t2).el.is
	eq(is and is.active, sixth) eq(p2.source.count(), 299)
end

-- The start of a program without a past.
function T.a_restart_after_nothing_was_done()
	local _, p = start(50)
	local t = start(50, p)
	eq(t.ui.hub.focus, "/search/field")
end

function T.after_deleting_the_next_one_is_where_the_keys_act()
	local t, p = start(300)
	local first, second, third, fourth = shown(t, 1).key, shown(t, 2).key, shown(t, 3).key, shown(t, 4).key
	hit(t, shown(t, 2)) t:key("delete")
	eq(p.songs.get(second), nil)
	local is = list(t).el.is
	eq(is and is.active, third, "the next one")
	t:key("delete")
	assert(p.songs.get(third), "it is not chosen, so nothing is deleted")
	t:key("down") eq(p.choice.active, fourth) t:key("up") t:key("delete") eq(p.songs.get(third), nil)
	t:key("z", "ctrl") t:key("z", "ctrl")
	is = list(t).el.is
	eq(is and is.active, second, "it is back, and the keys act on it") eq(p.choice:has(second), true)
	t:key("up") eq(p.choice.active, first)
end

function T.renamed_away_from_a_search_the_next_one_is_where_the_keys_act()
	local t = start(300)
	t:type("winter")
	hit(t, shown(t, 3))
	local fourth, y = shown(t, 4).key, shown(t, 3).sy
	t:key("f2") t:type("Zebra") t:key("enter")
	local is = list(t).el.is
	eq(is and is.active, fourth) eq(shown(t, 3).key, fourth) eq(shown(t, 3).sy, y)
end

function T.deleting_the_last_ones_and_all()
	local t, p = start(300)
	hit(t, shown(t, 1)) t:key("end") t:key("up", "shift") t:key("delete")
	eq(p.source.count(), 298)
	local is = list(t).el.is
	eq(is and is.active, p.source.key_at(298))
	t:key("a", "ctrl") t:key("delete")
	eq(p.source.count(), 0) eq(button(t, "Undo"), "Undo delete 298 songs")
	t:key("down") t:key("delete") t:key("z", "ctrl") eq(p.source.count(), 298)
end

-- With 300 songs, as if they were many. What is pressed meanwhile does nothing that somebody would wonder about.
local function while_it_is_slow(f)
	--: is(f, Function({}, {}))
	local most, ms = handed_out.AMOUNTS.many, things.AMOUNTS.change_ms
	handed_out.AMOUNTS.many = 100
	local ok, why = attempt(function()
		f()
		return true
	end)
	handed_out.AMOUNTS.many, things.AMOUNTS.change_ms, is_slow = most, ms, false
	if not ok then error(why or "", 0) end
end
--: is_function(while_it_is_slow, { Function({}, {}) }, {})

function T.a_large_change_is_seen_and_pressing_again_does_nothing()
	while_it_is_slow(function()
		local t, p = start(300)
		local function begin()
			things.AMOUNTS.change_ms, is_slow = 1, true
		end
		local function until_it_says()
			t:settle() eq(t:find("progressbar", "Being stored"), nil, "not at once")
			p.store.now().tick(300) t:settle()
			local is = t:need("progressbar", "Being stored").el.is
			local done = tonumber(is and is.value or "")
			assert(done and done < 1, "it is under way")
		end
		--: is_function(until_it_says, {}, {})
		local function status()
			for _, one in ipairs({ "Deleting what is chosen. Until that's done, everything stays as it was.", "What was chosen is deleted", "Taken back: delete 299 songs", "Done again: delete 299 songs",
				"Taking back: delete 299 songs. Until that's done, everything stays as it was.", "Doing again: delete 299 songs. Until that's done, everything stays as it was." }) do
				if t:find("status", one) then return one end
			end
			return ""
		end
		--: is_function(status, {}, { String })
		local function finish()
			is_slow = false
			p.store.now().work() t:settle()
			eq(t:find("progressbar", "Being stored"), nil, "it is done")
		end
		hit(t, shown(t, 1)) t:key("a", "ctrl")
		eq(p.choice.count, 300) assert(p.choice.many, "as a set") eq(p.choice:has(p.source.key_at(300) or ""), true)
		local spared = shown(t, 2).key
		hit(t, shown(t, 2), { ctrl = true }) eq(p.choice.count, 299) eq(p.choice:has(spared), false)
		begin()
		t:key("delete") until_it_says()
		eq(status(), "Deleting what is chosen. Until that's done, everything stays as it was.") eq(p.source.count(), 300)
		t:key("delete") t:key("z", "ctrl") t:key("delete")
		-- One can go on in the list as it is.
		t:key("home") t:key("down") t:key("down") eq(p.choice.active, p.source.key_at(3)) eq(p.choice.count, 1)
		finish()
		eq(p.source.count(), 1) eq(p.source.key_at(1), spared) eq(status(), "What was chosen is deleted") eq(button(t, "Undo"), "Undo delete 299 songs")
		eq(p.windows[1] and p.windows[1].view:problem(nil), nil)
		begin()
		t:key("z", "ctrl") until_it_says()
		eq(status(), "Taking back: delete 299 songs. Until that's done, everything stays as it was.")
		t:key("z", "ctrl") t:key("z", "ctrl") t:key("z", "ctrl shift") t:key("home")
		finish()
		eq(p.source.count(), 300) eq(status(), "Taken back: delete 299 songs") eq(p.choice.count, 1, "somebody has gone on meanwhile") eq(p.choice.active, spared)
		eq(button(t, "Undo"), "Undo")
		begin()
		t:key("z", "ctrl shift") until_it_says() finish()
		eq(p.source.count(), 1) eq(status(), "Done again: delete 299 songs")
		begin()
		t:key("z", "ctrl") until_it_says() finish()
		eq(p.source.count(), 300) eq(p.choice.count, 299, "what is back is chosen") eq(p.choice:has(spared), false) eq(p.choice:has(p.source.key_at(300) or ""), true)
		-- What is open is the same after a start.
		local _, p2 = start(300, p)
		eq(p2.choice.count, 299) eq(p2.choice:has(spared), false) eq(p2.choice:has(p2.source.key_at(299) or ""), true)
	end)
end

-- Pressed again before it says that it takes a while: neither deletes nor takes back more.
function T.pressed_again_before_it_is_known_to_be_large()
	while_it_is_slow(function()
		local t, p = start(300)
		local id = shown(t, 3).key
		p.songs.rename(id, "Mine") t:settle()
		hit(t, shown(t, 1)) t:key("a", "ctrl")
		things.AMOUNTS.change_ms, is_slow = 1, true
		t:key("delete") t:key("delete") p.store.now().tick(300) t:settle()
		is_slow = false
		p.store.now().work() t:settle()
		eq(p.source.count(), 0) eq(p.windows[1] and p.windows[1].view:problem(nil), nil)
		is_slow = true
		t:key("z", "ctrl") t:key("z", "ctrl") t:settle() p.store.now().tick(300) t:settle()
		is_slow = false
		p.store.now().work() t:settle()
		eq(p.source.count(), 300) eq(title(p, id), "Mine", "that step was not taken back")
	end)
end

-- The songs are gone, and it's only not told yet that this is done: what is pressed now isn't impatience.
function T.pressed_once_a_large_change_is_seen_to_be_done()
	while_it_is_slow(function()
		local t, p = start(300)
		local view = p.windows[1] and p.windows[1].view or error("no window", 0)
		hit(t, shown(t, 1)) t:key("a", "ctrl")
		local told, delete = nil, view.songs.delete
		--: is(told, Optional(Function({}, {})))
		view.songs.delete = function(text, some, ended)
			delete(text, some, function(how) told = function() ended(how) end end)
		end
		things.AMOUNTS.change_ms, is_slow = 1, true
		t:key("delete") p.store.now().tick(300) t:settle()
		assert(t:find("progressbar", "Being stored"), "it is under way")
		is_slow = false
		p.store.now().work() t:settle()
		eq(p.source.count(), 0) assert(told, "it has ended")
		t:key("z", "ctrl") t:settle()
		if told then told() end
		t:settle() p.store.now().work() t:settle()
		eq(p.source.count(), 300)
	end)
end

-- When the line breaks, what waits for its turn is dropped (examples/songs_page.js). What is pressed after that counts again.
function T.what_was_dropped_is_in_the_way_of_nothing()
	while_it_is_slow(function()
		local t, p = start(300)
		hit(t, shown(t, 1)) t:key("a", "ctrl")
		things.AMOUNTS.change_ms, is_slow = 1, true
		t:key("delete") t:key("delete") p.store.now().tick(300) t:settle()
		p.kept:asking():let_go()
		is_slow = false
		p.store.now().work() t:settle()
		eq(p.source.count(), 0)
		t:key("z", "ctrl") p.store.now().work() t:settle()
		eq(p.source.count(), 300)
	end)
end

function T.a_deleted_song_above_moves_nothing()
	local t, p = start(300)
	t:wheel(300, 300, 1010)
	local id, above = shown(t, 2).key, p.source.key_at(3) or ""
	local y = shown(t, 2).sy
	p.songs.delete({ above }) t:settle()
	eq((item(t, id) or { sy = -1 }).sy, y)
	-- The one that stands first is deleted: the next takes its place.
	local next_one = shown(t, 3).key
	p.songs.delete({ id }) t:settle()
	eq((item(t, next_one) or { sy = -1 }).sy, y)
end

function T.a_press_belongs_to_a_song_and_not_to_a_place()
	local t, p = start(300)
	local row = shown(t, 3)
	local x, y, id = row.sx + 20, row.sy + 8, row.key
	t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
	p.songs.rename(id, title(p, shown(t, 6).key) .. " a") t:settle()
	assert(item(t, id), "it is still seen")
	t.input:up(x, y) t:settle()
	eq(p.choice.count, 0, "nothing was chosen")
end

function T.a_finger_scrolls_and_presses_nothing_and_a_tap_presses()
	local t, p = start(300)
	local first, y = shown(t, 1).key, shown(t, 4).sy + 5
	t.input:down(200, y, "left", { device = "touch", shift = false, ctrl = false, time = t.clock.now })
	for i = 1, 12 do
		t.input:move(200, y - i * 10) t:settle()
	end
	t.input:up(200, y - 120) t:settle()
	assert(shown(t, 1).key ~= first, "scrolled") eq(p.choice.count, 0)
	hit(t, shown(t, 4), { touch = true }) eq(p.choice.count, 1)
end

-- What a person did: three chosen, one of them taken out again, Delete.
function T.delete_is_about_what_is_chosen()
	local t, p = start(300)
	local first, second, third = shown(t, 1).key, shown(t, 2).key, shown(t, 3).key
	hit(t, shown(t, 1)) hit(t, shown(t, 3), { shift = true }) hit(t, shown(t, 2), { ctrl = true })
	eq(p.choice.count, 2) eq(p.choice.active, second)
	t:key("delete")
	eq(p.songs.get(first), nil) eq(p.songs.get(third), nil) assert(p.songs.get(second), "it was taken out")
end

function T.the_menu_of_a_song()
	local t, p = start(300)
	local first, second, fifth = shown(t, 1).key, shown(t, 2).key, shown(t, 5).key
	local function ask(node)
		--: is(node, tree.Node)
		t.input:down(node.sx + 30, node.sy + 5, "right", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
		t:settle()
	end
	hit(t, shown(t, 1)) hit(t, shown(t, 2), { shift = true })
	-- On one of the chosen it is about all of them, elsewhere about the one under the pointer.
	ask(shown(t, 2))
	eq(t:need("menuitem", "Rename").el.is ~= nil, true) eq(p.choice.count, 2)
	t:key("escape")
	ask(shown(t, 5))
	eq(p.choice.count, 1) eq(p.choice:has(fifth), true)
	t:press("menuitem", "Delete")
	eq(p.songs.get(fifth), nil) assert(p.songs.get(first) and p.songs.get(second), "they weren't chosen any more")
	-- By keyboard, for the active song. The keys of the list don't work while it is open.
	hit(t, shown(t, 2))
	t:key("f10", "shift")
	local menu, song = t:need("menu", "Songs"), shown(t, 2)
	eq(menu.sy, song.sy + song.h)
	t:key("delete") eq(p.source.count(), 299)
	t:key("enter")
	eq(p.choice.active, second) assert(t:find("textbox", "Title"), "it is being renamed")
end

function T.with_nothing_chosen_nothing_is_done()
	local t, p = start(300)
	local id = shown(t, 2).key
	hit(t, shown(t, 2)) hit(t, shown(t, 2), { ctrl = true })
	eq(p.choice.count, 0) eq(p.choice.active, id)
	for _, key in ipairs({ "delete", "enter", "f2" }) do
		t:key(key) eq(p.source.count(), 300, key) eq(t:find("textbox", "Title"), nil, key)
	end
end

-- With several chosen there is no single one to rename, and the active one that isn't chosen isn't it.
function T.f2_is_about_what_is_chosen()
	local t, p = start(300)
	local second = shown(t, 2).key
	hit(t, shown(t, 1)) hit(t, shown(t, 2), { ctrl = true })
	t:key("f2") eq(t:find("textbox", "Title"), nil)
	hit(t, shown(t, 1), { ctrl = true }) eq(p.choice.active, shown(t, 1).key)
	t:key("f2") t:type("Second") t:key("enter") eq(title(p, second), "Second")
end

-- What is drawn behind a song: whether it is chosen, and whether the keys go on from there.
local function looks(t, i)
	--: is(t, trials.Trial)
	--: is(i, Number)
	local node, px, w = shown(t, i), t.surface.px, t.surface.w
	local y = math.floor(node.sy + node.h / 2)
	local edge, inside = px:get(y * w + math.floor(node.sx)) % 0x1000000, px:get(y * w + math.floor(node.sx) + 5) % 0x1000000
	return (inside == 0xdbe7ff and "chosen" or "") .. (edge == 0x2f6fde and " active" or "")
end

function T.one_sees_what_is_chosen_and_what_is_active()
	local t = start(300)
	hit(t, shown(t, 1)) hit(t, shown(t, 3), { shift = true }) hit(t, shown(t, 2), { ctrl = true })
	eq(looks(t, 1), "chosen") eq(looks(t, 2), " active") eq(looks(t, 3), "chosen") eq(looks(t, 4), "")
	t:key("down", "ctrl") eq(looks(t, 2), "") eq(looks(t, 3), "chosen active")
	t:press("textbox", "Search") eq(looks(t, 3), "chosen", "the keys go elsewhere")
end

function T.typing_goes_to_a_name()
	local t, p = start(300)
	t:key("tab") t:key("tab") t:key("tab")
	local function at() return title(p, p.choice.active or ""):match("^%a+ %a+") or "" end
	--: is_function(at, {}, { String })
	t:type("wi") eq(at():match("^%a+"), "Winter")
	local first = p.choice.active
	t:type("nter r") eq(at(), "Winter River", "with the space in it")
	t.clock.now = t.clock.now + 2000
	t:type("s") eq(at():sub(1, 1), "S") eq(p.choice.count, 1)
	local s = p.choice.active
	t:type("s") assert(p.choice.active ~= s, "the same letter goes on to the next")
	t.clock.now = t.clock.now + 2000
	t:key("home") t:type("w") eq(p.choice.active, first, "around the end")
end

function T.the_scroll_bar()
	local t, p = start(1000)
	local bar = t:need("scrollbar", "Songs")
	eq(p.bar.from, 0)
	local x, y = bar.sx + bar.w / 2, bar.sy
	t:drag(x, y + 5, x, y + 5 + (bar.h - 28) / 2)
	assert(math.abs(p.bar.from + p.bar.to - 1) < 0.002, "the middle: " .. p.bar.from)
	assert(math.abs((list(t).seen or { first = 0 }).first - 500) < 8)
	t:drag(x, y + bar.h / 2, x + 300, y + 3000)
	eq(p.bar.to, 1) eq(shown(t, #list(t).nodes).key, p.source.key_at(1000))
	local from = p.bar.from
	t:wheel(x, y + 40, -200) assert(p.bar.from < from, "a wheel over the bar")
	t:press_at(x, y + 2) assert(p.bar.from < 0.01, "a press beside the thumb")
	t:drag(x, y + bar.h / 2, x, y + bar.h) eq(p.bar.to, 1, "which holds it from then on")
	eq(t.ui.hub.focus, "/search/field", "the focus stays")
	t:type("winter salt") eq(p.bar.to - p.bar.from, 1, "all is seen")
end

function T.the_bar_and_the_list_say_the_same()
	local t, p = start(300, nil, 1.5)
	for i = 0, 40 do
		p.bar:go(i / 50) t:settle()
		assert(math.abs(p.bar.from - i / 50) < 1e-6, "asked for " .. i / 50 .. ", got " .. p.bar.from)
	end
end

function T.keys_in_the_list()
	local t, p = start(300)
	t:key("tab") t:key("tab") t:key("tab") eq(t.ui.hub.focus, list(t).path) eq(p.choice.active, p.source.key_at(1))
	t:key("down") t:key("down", "shift") eq(p.choice.count, 1 + 1)
	t:key("end") eq(p.choice.active, p.source.key_at(300))
	local last = item(t, p.source.key_at(300) or "")
	assert(last and last.y + last.h <= list(t).h + 0.01, "the end is seen")
	t:key("page_up") t:key("down", "ctrl") t:key("space", "ctrl") eq(p.choice.count, 2)
	t:key("down", "ctrl") t:key("space") eq(p.choice.count, 1)
	eq(p.choice:has(p.choice.active or ""), true)
	t:key("down", "ctrl") t:key("down", "ctrl") t:key("space", "shift") eq(p.choice.count, 3)
	t:key("a", "ctrl") eq(p.choice.count, 300)
end

function T.a_search_starts_at_its_start_and_back_one_is_where_one_was()
	local t, p = start(300)
	t:wheel(200, 300, 2000)
	local key = shown(t, 1).key
	t:type("mirrors")
	local count = p.source.count()
	assert(count > 0 and count < 60)
	eq(shown(t, 1).key, p.source.key_at(1))
	t:key("a", "ctrl") t:key("backspace")
	eq(p.source.count(), 300) eq(shown(t, 1).key, key)
end

-- The same view in another form: everything goes along but the looks.
function T.as_tiles_it_is_the_same_view()
	local t, p = start(1000)
	t:type("r") t:wheel(300, 300, 900)
	hit(t, shown(t, 3)) hit(t, shown(t, 5), { shift = true })
	local first, active, count = shown(t, 3).key, p.choice.active, p.source.count()
	local at = active and item(t, active)
	local y = at and at.y
	t:press("button", "Tiles")
	eq(p.search.on:text(), "r") eq(p.source.count(), count) eq(p.choice.count, 3) eq(p.choice.active, active)
	at = active and item(t, active)
	eq(at and at.y, y, "the active one stands where it was")
	assert(item(t, first), "which is seen") t:need("button", "List")
	-- The keys go by its arrangement.
	hit(t, shown(t, 4)) t:key("right") eq(p.choice.active, shown(t, 5).key)
	t:key("down") eq(item(t, p.choice.active or "") and p.source.index_of(p.choice.active or ""), (p.source.index_of(shown(t, 5).key) or 0) + 3)
	t:key("delete") eq(p.source.count(), count - 1) t:key("z", "ctrl") eq(p.source.count(), count)
	t:key("f10", "shift") t:need("menuitem", "Delete") t:key("escape") eq(t:find("menuitem", "Delete"), nil)
	t:press("button", "List") eq(p.choice.count, 1) assert(item(t, p.choice.active or ""))
end

function T.a_half_typed_title_goes_along_to_the_other_look()
	local t, p = start(300)
	local id = shown(t, 4).key
	hit(t, shown(t, 4)) t:key("f2") t:type("Half")
	-- As with a key that switches, so that the field keeps the focus.
	local view = (p.windows[1] or error("no window", 0)).view
	view:show_as("tiles") t:settle()
	t:type(" way") t:key("z", "ctrl") t:key("z", "ctrl shift") view:show_as("list") t:settle()
	t:type("!") t:key("enter")
	eq(title(p, id), "Half way!") eq(t.ui.hub.focus, list(t).path)
end

-- How many tiles are side by side goes by how many fit, as in a page (CSS Grid 1, 7.2.3.2): n of 11rem and n - 1 gaps of 0.25rem,
-- beside 0.5rem and a line of 1 pixel on each side, and the scroll bar of 12 pixels, which is always there.
function T.as_many_tiles_side_by_side_as_fit()
	local t = start(100)
	t:press("button", "Tiles")
	for n = 1, 3 do
		for _, one in ipairs({ { n * 176 + (n - 1) * 4 + 30, n }, { (n + 1) * 176 + n * 4 + 29, n } }) do
			t.ui:resize(one[1] or 0, 480, 1) t:settle()
			local first, count = shown(t, 1).sy, 0
			for _, node in ipairs(list(t).nodes) do count = count + (node.sy == first and 1 or 0) end
			eq(count, one[2], one[1] .. " wide")
		end
	end
end

-- Going elsewhere renames the song, and what that says moves what was pressed.
function T.what_moves_away_when_pressed_is_pressed()
	for _, name in ipairs({ "Tiles", "List" }) do
		local t, p = start(100)
		if name == "List" then t:press("button", "Tiles") end
		local id = shown(t, 2).key
		hit(t, shown(t, 2)) t:key("f2") t:type("A new and much longer title")
		local before = t:need("button", name).sx
		t:press("button", name)
		eq(t:find("button", name), nil) t:need("button", name == "Tiles" and "List" or "Tiles")
		eq(title(p, id), "A new and much longer title") assert(t:need("button", name == "Tiles" and "List" or "Tiles").sx > before, "it moves")
	end
end

function T.what_undo_brings_back_is_in_sight()
	for _, form in ipairs({ "List", "Tiles" }) do
		local t, p = start(3000)
		if form == "Tiles" then t:press("button", "Tiles") end
		-- One far down, so that nothing else brings it into sight.
		local id = p.source.key_at(2000) or error("too few", 0)
		p.choice:only({ id }) t:settle()
		hit(t, item(t, id) or error("not seen", 0)) t:key("delete")
		t:key("home") t:press("textbox", "Search") t:type("winter")
		t:press("button", "Undo")
		eq(p.search.on:text(), "") eq(p.choice.active, id)
		local node = item(t, id) or error("not in sight", 0)
		assert(node.y >= 0 and node.y + node.h <= list(t).h, "all of it is seen")
		-- Who only ends a search is where they were.
		t:key("home") local first = shown(t, 1).key
		t:press("textbox", "Search") t:type("winter") hit(t, shown(t, 3)) t:key("down") t:press("textbox", "Search") t:key("a", "ctrl") t:key("backspace")
		eq(shown(t, 1).key, first)
	end
end

-- A second window begins anew, shows the same songs, and is there again after a restart.
function T.a_second_window()
	local t, p = start(300)
	t:type("winter") hit(t, shown(t, 2)) t:press("button", "Tiles") t:press("button", "New window")
	local second = p.trials[2] or error("there is no second one", 0)
	eq(second:need("textbox", "Search").el.kind == "text", true)
	eq((p.windows[2] or p.windows[1] or error("", 0)).view.choice.count, 0, "nothing is chosen there")
	eq(#list(second).nodes > 0 and list(second).el.is ~= nil, true)
	local id = shown(second, 1).key
	hit(second, shown(second, 1)) second:key("f2") second:type("Winter in both") second:key("enter")
	t:settle() assert(item(t, id), "the first one shows it too") eq(p.choice.count, 1, "and keeps what is chosen")
	second:key("z", "ctrl") t:settle() eq(item(t, id), nil)

	local t2, p2 = start(300, p)
	eq(#p2.trials, 2) eq(p2.search.on:text(), "winter") assert(t2:find("button", "List"), "the first is tiles")
	local other = p2.trials[2]
	assert(other and other:find("button", "Tiles"))
	local closing = p2.windows[2]
	if closing then closing.closed() end
	eq(#p2.out().windows, 1) eq(p2.out().ui.choices["2/songs"], nil, "and nothing of it is kept")
end

local KEYS = { "down", "up", "page_down", "page_up", "home", "end", "f2", "enter", "escape", "backspace", "tab", "delete", "space" }

-- Whatever is done: what was drawn anew is all that is different, and no part has missed a change.
local function use_at_random(scale, rtl, seed)
	--: is(scale, Number)
	--: is(rtl, Boolean)
	--: is(seed, Number)
	local t, p = start(400, nil, scale, rtl)
	local function random(count)
		--: is(count, Number)
		seed = (seed * 16807) % 2147483647
		return seed % count + 1
	end
	local function id() return p.songs.id(random(400)) end
	local function picture() return t.surface.px:bytes():text(0, t.surface.w * t.surface.h * 4) end
	for step = 1, 300 do
		local what = random(11)
		t.clock.now = t.clock.now + random(600)
		if what <= 2 then t:wheel(200, 300, random(1800) - 900)
		elseif what == 3 then t:press_at(random(600), random(470), { shift = random(3) == 1, ctrl = random(3) == 1 })
		elseif what <= 5 then t:key(KEYS[random(#KEYS)] or "", random(5) == 1 and "shift" or nil)
		elseif what == 6 then t:type(("abcdefgh "):sub(random(9)):sub(1, 1))
		elseif what == 7 then t:key("z", random(3) == 1 and "ctrl shift" or "ctrl")
		elseif what == 8 then p.songs.rename(id(), id() .. " other")
		elseif what == 9 then p.songs.delete({ id() })
		elseif what == 10 then
			for _ = 1, 40 do p.songs.rename(id(), id() .. "x") end
		else
			p.search.on:set_text("") p.search:touched()
		end
		t:settle()
		local before = picture()
		t.ui:resize(640, 480, 1) t:settle()
		if picture() ~= before then error("step " .. step .. ", " .. what .. ": it looks different when all is drawn", 0) end
		assert(t.ui.hub.made < 700, "elements: " .. t.ui.hub.made)
	end
end

function T.used_at_random() use_at_random(1, false, 7) end
function T.used_at_random_with_large_text() use_at_random(2, false, 8) end
function T.used_at_random_from_right_to_left() use_at_random(1, true, 9) end

-- Not among them: a page further, as how far that is depends on what is in sight when the key is pressed; and Enter, as what is typed
-- goes to the list until there is a field.
local ACTS = { "down", "up", "home", "end", "delete", "space", "down", "down", "up" }

function T.delete_counts_after_an_undo_that_had_nothing_to_take_back()
	-- No answer comes before the last key is pressed.
	local was_late = is_late
	is_late, between = true, function() return 0 end
	local t, p = start(300)
	hit(t, shown(t, 5))
	for _, key in ipairs({ "b", "down" }) do t:key(key) end
	t:key("z", "ctrl")
	t:key("delete")
	between = nil
	t:settle()
	is_late = was_late
	eq(#p.songs.ids(), 299)
end

-- However long the answers take, the same keys do the same in the end.
function T.quick_keys_do_the_same_with_late_answers()
	local seed = support.setting("SEED", 1) * 7919 + 1
	local function random(count)
		--: is(count, Number)
		seed = (seed * 16807) % 2147483647
		return seed % count + 1
	end
	for _ = 1, 8 do
		local acts = {}
		--: is(acts, List(List(String)))
		for i = 1, 40 do
			local what, held = random(20), ({ "", "", "shift", "ctrl" })[random(4)] or ""
			acts[i] = what == 1 and { "a", "ctrl" } or what <= 3 and { "z", "ctrl" } or what == 4 and { "z", "ctrl shift" } or what == 5 and { "b", "" }
				or { ACTS[random(#ACTS)] or "", held }
		end
		local function run(some, when)
			--: is(some, List(List(String)))
			--: is(when, Optional(Function({}, { Number })))
			is_late, between = when ~= nil, when
			local t, p = start(300)
			hit(t, shown(t, 5))
			for _, act in ipairs(some) do t:key(act[1] or "", act[2]) end
			between = nil
			t:settle()
			is_late = false
			local out = p.choice:out()
			return ("%d songs, active %s, from %s, chosen %s"):format(#p.songs.ids(), out.active or "none", out.from or "none", table.concat(out.keys, " "))
		end
		--: is_function(run, { List(List(String)), Optional(Function({}, { Number })) }, { String })
		-- What is different, or nil.
		local function wrong(some)
			--: is(some, List(List(String)))
			local want = run(some, nil)
			for _, most in ipairs({ 0, 1, 3 }) do
				local got = run(some, function() return most == 1 and random(3) - 1 or most end)
				if got ~= want then return "expected " .. want .. ", got " .. got end
			end
			return nil
		end
		--: is_function(wrong, { List(List(String)) }, { Optional(String) })
		local ok, why = attempt(function()
			local difference = wrong(acts)
			if not difference then return true end
			-- The fewest that still show it.
			for i = #acts, 1, -1 do
				local fewer = {}
				--: is(fewer, List(List(String)))
				for k, act in ipairs(acts) do
					if k ~= i then fewer[#fewer + 1] = act end
				end
				local other = wrong(fewer)
				if other then acts, difference = fewer, other end
			end
			local said = {}
			--: is(said, List(String))
			for i, act in ipairs(acts) do said[i] = (act[2] or "") .. " " .. (act[1] or "") end
			error(difference .. "\nafter: " .. table.concat(said, ", "), 0)
		end)
		is_late, between = false, nil
		if not ok then error(why or "", 0) end
	end
end

-- What takes away the stores that a test made
local function tidy(test)
	--: is(test, Function({}, {}))
	return function()
		local ok, why = attempt(function()
			test()
			return true
		end)
		for _, store in ipairs(stores) do store.remove() end
		local none = {}
		--: is(none, List(stored.Stored))
		stores = none
		if not ok then error(why or "", 0) end
	end
end
--: is_function(tidy, { Function({}, {}) }, { Function({}, {}) })

-- Each of them, and again with answers that come late.
local all = {}
--: is(all, Map(String, Function({}, {})))
for name, test in pairs(T) do
	all[name] = tidy(test)
	if name ~= "a_page_needs_nothing_of_a_window" and name ~= "quick_keys_do_the_same_with_late_answers" then
		all[name .. "_later"] = tidy(function()
			is_late = true
			local ok, why = attempt(function()
				test()
				return true
			end)
			is_late = false
			if not ok then error(why or "", 0) end
		end)
	end
end

return all
