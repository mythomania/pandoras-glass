-- The song program (examples/songs.lua), without a window. Each step also asks whether the UI shows what it should
-- (ui.trial).
local choices = require("ui.choice")
local elements = require("ui.elements")
local fields = require("ui.field")
local heres = require("ui.here")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local memory = require("bind.memory")
local persons = require("ui.person")
local sorted = require("things.sorted")
local tree = require("ui.tree")
local trials = require("ui.trial")

--: Song = { title = String, artist = String }
--: Songs = { get = Method({ String }, { Optional(Song) }), rename = Method({ String, String }, {}), delete = Method({ List(String) }, {}) }
--: Done = { says = String }
--: Saved = { songs = { done = List(Done), undone = List(Done) }, ui = keeping.Saved }
--: Program = { root = Function({ String }, { elements.Element }), kept = keeping.Kept, here = heres.Here, songs = Songs, shown = sorted.Sorted, search = fields.Field, choice = choices.Choice, out = Function({}, { Saved }) }
--: Options = { person = elements.Person, count = Number, saved = Optional(Saved), now_ms = Function({}, { Number }) }
--: Support = { style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, example = Function({ String }, { Function({ Options }, { Program }) }), through_text = Function({ Saved }, { Saved }) }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local new_program = support.example("songs")
local glyphs, fonts = support.glyphs(), support.style(16).fonts

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

-- One at a time, with a window of 640 x 480.
local function start(count, saved, scale, rtl)
	--: is(count, Number)
	--: is(saved, Optional(Saved))
	--: is(scale, Optional(Number))
	--: is(rtl, Optional(Boolean))
	local clock, person = { now = 0 }, persons.new(fonts, scale or 1, rtl or false)
	--: is(clock, trials.Clock)
	local p = new_program({ person = person, count = count, saved = saved, now_ms = function() return clock.now end })
	local t = trials.new({ person = person, glyphs = glyphs, memory = support.memory, kept = p.kept, here = p.here, root = p.root,
		w = 640, h = 480, clock = clock })
	return t, p
end
--: is_function(start, { Number, Optional(Saved), Optional(Number), Optional(Boolean) }, { trials.Trial, Program })

local function list(t)
	--: is(t, trials.Trial)
	return t:need("listbox", "Songs")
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
	--: is(p, Program)
	--: is(id, String)
	local song = p.songs:get(id)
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

function T.rename_and_undo_say_what_they_do()
	local t, p = start(300)
	local id = shown(t, 3).key
	local before = title(p, id)
	hit(t, shown(t, 3)) t:key("f2")
	eq(button(t, "Undo"), "Undo", "nothing was typed yet")
	t:type("New title")
	eq(button(t, "Undo"), "Undo typing “title”", "in the field it is about the typing")
	t:key("enter")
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
	eq(button(t, "Undo"), "Undo typing “winter”")
	-- From the list, undo is about the songs.
	hit(t, shown(t, 1)) t:key("z", "ctrl")
	eq(p.search.editor.text, "") eq(p.choice.active, id) assert(item(t, id), "it is seen")
end

function T.escape_and_going_elsewhere()
	local t, p = start(300)
	local id = shown(t, 1).key
	local before = title(p, id)
	t:double("option", before .. ", " .. (p.songs:get(id) or { artist = "" }).artist)
	t:type("Not this") t:key("escape") eq(title(p, id), before)
	t:key("enter") t:type("But this") t:press("textbox", "Search")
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
	hit(t, shown(t, 4)) hit(t, shown(t, 6), { shift = true })
	t:key("f2") t:type("Half a tit") t:key("left") t:key("left", "shift")
	local id = p.choice.active or ""
	local w, h = t.surface.w, t.surface.h
	local picture = t.surface.px:bytes():text(0, w * h * 4)
	local place = item(t, id)

	local t2, p2 = start(1000, support.through_text(p.out()))
	eq(t2.ui.hub.focus, t.ui.hub.focus, "focus") eq(p2.choice.count, 3, "chosen")
	local same = item(t2, id)
	eq(same and same.y, place and place.y, "place")
	assert(t2.surface.px:bytes():text(0, w * h * 4) == picture, "it looks the same, to the pixel")
	-- And goes on.
	t2:type("X") t2:key("z", "ctrl") t2:key("z", "ctrl")
	local on = p2.kept:field("rename/" .. id, { style = support.style(16), now_ms = function() return 0 end }).editor
	eq(on.text, "Half a ", "typing from before the restart is taken back")
	t2:key("escape") eq(button(t2, "Undo"), button(t2, "Undo"))
	local count = p2.shown:count()
	t2:key("z", "ctrl") eq(p2.search.editor.text, "", "the deleted song has no winter in it") assert(p2.shown:count() > count)
end

function T.where_the_keys_act_after_a_restart()
	local t, p = start(300)
	hit(t, shown(t, 5))
	local sixth = shown(t, 6).key
	t:key("delete")
	local t2, p2 = start(300, support.through_text(p.out()))
	local is = list(t2).el.is
	eq(is and is.active, sixth) eq(p2.shown:count(), 299)
end

-- The start of a program without a past.
function T.a_restart_after_nothing_was_done()
	local _, p = start(50)
	local t = start(50, support.through_text(p.out()))
	eq(t.ui.hub.focus, "/search/field")
end

function T.after_deleting_the_next_one_is_where_the_keys_act()
	local t, p = start(300)
	local first, second, third, fourth = shown(t, 1).key, shown(t, 2).key, shown(t, 3).key, shown(t, 4).key
	hit(t, shown(t, 2)) t:key("delete")
	eq(p.songs:get(second), nil)
	local is = list(t).el.is
	eq(is and is.active, third, "the next one")
	t:key("delete")
	is = list(t).el.is
	eq(is and is.active, fourth, "and again, without choosing anything")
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
	eq(p.shown:count(), 298)
	local is = list(t).el.is
	eq(is and is.active, p.shown:key_at(298))
	t:key("a", "ctrl") t:key("delete")
	eq(p.shown:count(), 0) eq(button(t, "Undo"), "Undo delete 298 songs")
	t:key("down") t:key("delete") t:key("z", "ctrl") eq(p.shown:count(), 298)
end

function T.a_deleted_song_above_moves_nothing()
	local t, p = start(300)
	t:wheel(300, 300, 1010)
	local id, above = shown(t, 2).key, p.shown:key_at(3) or ""
	local y = shown(t, 2).sy
	p.songs:delete({ above }) t:settle()
	eq((item(t, id) or { sy = -1 }).sy, y)
	-- The one that stands first is deleted: the next takes its place.
	local next_one = shown(t, 3).key
	p.songs:delete({ id }) t:settle()
	eq((item(t, next_one) or { sy = -1 }).sy, y)
end

function T.a_press_belongs_to_a_song_and_not_to_a_place()
	local t, p = start(300)
	local row = shown(t, 3)
	local x, y, id = row.sx + 20, row.sy + 8, row.key
	t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false })
	p.songs:rename(id, title(p, shown(t, 6).key) .. " a") t:settle()
	assert(item(t, id), "it is still seen")
	t.input:up(x, y) t:settle()
	eq(p.choice.count, 0, "nothing was chosen")
end

function T.a_finger_scrolls_and_presses_nothing_and_a_tap_presses()
	local t, p = start(300)
	local first, y = shown(t, 1).key, shown(t, 4).sy + 5
	t.input:down(200, y, "left", { device = "touch", shift = false, ctrl = false })
	for i = 1, 12 do
		t.input:move(200, y - i * 10) t:settle()
	end
	t.input:up(200, y - 120) t:settle()
	assert(shown(t, 1).key ~= first, "scrolled") eq(p.choice.count, 0)
	hit(t, shown(t, 4), { touch = true }) eq(p.choice.count, 1)
end

function T.keys_in_the_list()
	local t, p = start(300)
	t:key("tab") eq(t.ui.hub.focus, list(t).path) eq(p.choice.active, p.shown:key_at(1))
	t:key("down") t:key("down", "shift") eq(p.choice.count, 1 + 1)
	t:key("end") eq(p.choice.active, p.shown:key_at(300))
	local last = item(t, p.shown:key_at(300) or "")
	assert(last and last.y + last.h <= list(t).h + 0.01, "the end is seen")
	t:key("page_up") t:key("down", "ctrl") t:key("space") eq(p.choice.count, 2)
	t:key("a", "ctrl") eq(p.choice.count, 300)
end

function T.a_search_starts_at_its_start_and_back_one_is_where_one_was()
	local t, p = start(300)
	t:wheel(200, 300, 2000)
	local key = shown(t, 1).key
	t:type("mirrors")
	local count = p.shown:count()
	assert(count > 0 and count < 60)
	eq(shown(t, 1).key, p.shown:key_at(1))
	t:key("a", "ctrl") t:key("backspace")
	eq(p.shown:count(), 300) eq(shown(t, 1).key, key)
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
	local function id() return "s" .. random(400) end
	local function picture() return t.surface.px:bytes():text(0, t.surface.w * t.surface.h * 4) end
	for step = 1, 300 do
		local what = random(11)
		t.clock.now = t.clock.now + random(600)
		if what <= 2 then t:wheel(200, 300, random(1800) - 900)
		elseif what == 3 then t:press_at(random(600), random(470), { shift = random(3) == 1, ctrl = random(3) == 1 })
		elseif what <= 5 then t:key(KEYS[random(#KEYS)] or "", random(5) == 1 and "shift" or nil)
		elseif what == 6 then t:type(("abcdefgh "):sub(random(9)):sub(1, 1))
		elseif what == 7 then t:key("z", random(3) == 1 and "ctrl shift" or "ctrl")
		elseif what == 8 then p.songs:rename(id(), id() .. " other")
		elseif what == 9 then p.songs:delete({ "s" .. random(400) })
		elseif what == 10 then
			for _ = 1, 40 do p.songs:rename(id(), id() .. "x") end
		else
			local saved = support.through_text(p.out())
			eq(#saved.songs.done, #p.out().songs.done)
			p.search.editor:set_text("") p.search:touched()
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

return T
