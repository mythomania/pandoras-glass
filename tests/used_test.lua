-- Whether the controls do in a page what they do in a window (tests/page/controls.mjs), and whether the song program takes over
-- the HTML as it is, also when the person was faster (tests/page/late.mjs), and does the same in a page as in a window: the steps of tests/page/used.txt, in a window
-- (ui.trial) and in browsers, with real keys and presses (tests/page/used.mjs), and what one sees after each of them.
-- And whether examples/run.lua hands them out so that a browser can use them (tests/page/command.mjs).
--
-- And random steps: STEPS of them (150) from SEED (1).
-- CHROMIUM and FIREFOX say where the browsers are, if not in PATH, and are skipped if they are nowhere. KEEP=1 keeps the
-- page of a test that failed. A step is a line:
--   press N [ctrl] [shift], double N, menu N (the right button), hold N (a finger, in a browser that sends no contextmenu, as Safari on
--   an iPhone; in the window it is the right button as well): the N-th song of the list, which has to be in sight
--   press search, undo, redo, form: what has that key; press item NAME: in the open menu; press beside: next to it
--   key KEYS, type TEXT, wait: until the letters of a name count as a new one; wheel PIXELS: down
--   says TEXT: above the list, without anybody having done something; says: no longer. No line may move for that
-- "== NAME" begins anew.
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local memory = require("bind.memory")
local pages = require("ui.page")
local persons = require("ui.person")
local song_looks = require("example.song_looks")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local things = require("ui.things")
local tree = require("ui.tree")
local trials = require("ui.trial")

--: Window = { root = Function({ String }, { elements.Element }), kept = keeping.Kept, view = song_view.View }
-- count, open: only of the songs. page: only the controls have it.
--: Options = { person = elements.Person, count = Optional(Number), now_ms = Function({}, { Number }), open = Optional(Function({ Window }, {})) }
--: Program = { page = Optional(Function({}, { things.Page })) }
--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
--: Support = { root = String, BUNDLED = String, read = Function({ String }, { String }), style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, directory = Function({}, { Directory }), LONGEST = Number, run = Function({ Number, String, String, Optional(String), Optional(String), Optional(String) }, { Boolean, String }), program = Function({ String, String, String, String }, { Optional(String) }), skip = Function({ String }, {}), setting = Function({ String, Number }, { Number }), example = Function({ String }, { Function({ Options }, { Program }) }) }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

-- So wide that the names on the buttons never wrap, which they would do elsewhere in a browser.
local COUNT, W, H = 300, 1040, 480
local M = {}
--: is(M, Map(String, Function({}, {})))

--: Used = { trial = trials.Trial, view = song_view.View }
local function start()
	local clock = { now = 0 }
	--: is(clock, trials.Clock)
	local person = persons.new(support.style(16).fonts, 1, false)
	local used = nil
	--: is(used, Optional(Used))
	support.example("songs")({ person = person, count = COUNT, now_ms = function() return clock.now end, open = function(one)
		used = { view = one.view, trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = one.kept,
			root = one.root, w = W, h = H, clock = clock }) }
	end })
	return used or error("no window was opened", 0)
end

local function texts_in(node)
	--: is(node, tree.Node)
	local el = node.el
	if el.kind == "text" then return el.text end
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(node.nodes) do
		local text = texts_in(one)
		if text ~= "" then all[#all + 1] = text end
	end
	return table.concat(all, " ")
end
--: is_function(texts_in, { tree.Node }, { String })

-- Pixels. A browser puts what is scrolled on whole ones each time that a message comes or goes, which can add up a little.
local OFF = 2

-- What one sees, as one line. tests/page/used.mjs says the same of a page.
local function state(used)
	--: is(used, Used)
	local t, view = used.trial, used.view
	local list = t:need("grid", "Songs")
	local function button(name)
		--: is(name, String)
		local node = t:need("button", name)
		return texts_in(node) .. (node.el.is and node.el.is.disabled and " (off)" or "")
	end
	--: is_function(button, { String }, { String })
	local source = view.source
	local chosen = {}
	--: is(chosen, List(String))
	for i = 1, source.count() do
		local id = source.key_at(i)
		if id and view.choice:has(id) and #chosen < 4 then chosen[#chosen + 1] = source.name(id) end
	end
	local active = view.list:grid().active
	local seen = list.seen
	local node = active and seen and seen.items[active]
	-- Whether its middle is in sight, by so many pixels.
	local function is_seen(by) return node ~= nil and node.y + node.h / 2 > by and node.y + node.h / 2 < list.h - by end
	--: is_function(is_seen, { Number }, { Boolean })
	-- The first of which more than half is in sight. A browser puts what is scrolled on whole pixels, so where it's close,
	-- there are two that it can be: "top 18/19", and " perhaps in sight".
	local function first_beyond(more)
		--: is(more, Number)
		for i = seen and seen.first or 1, seen and seen.last or 0 do
			local key = source.key_at(i)
			local one = key and seen and seen.items[key]
			if one and one.y > more - one.h / 2 then return ("%d"):format(i) end
		end
		return "none"
	end
	--: is_function(first_beyond, { Number }, { String })
	local top, other = first_beyond(-OFF), first_beyond(OFF)
	if top ~= other then top = top .. "/" .. other end
	local focus, role = t.ui.hub.focus or "none", "none"
	local at = t.ui.hub.by_path[focus]
	local is = at and at.el.is
	if is and is.role == "grid" then role = "list"
	elseif is and is.role:find("^menuitem") then role = "menu item " .. (is.name or "")
	elseif focus:find("rename", 1, true) then role = "title"
	else role = focus:match("^/search") or focus:match("^/actions/(%w+)") or focus end
	local title, menu = t:find("textbox", "Title"), t:find("menu", "Songs")
	local id = title and next(view.renames:all())
	return table.concat({ ("%d songs"):format((source.count())), button("Undo"), button("Redo"), "form " .. view:form(),
		"search '" .. view:search().on:text() .. "'", ("%d chosen: %s"):format(view.choice.count, table.concat(chosen, "; ")),
		"active " .. (active and source.name(active) or "none") .. (is_seen(OFF) and " in sight" or is_seen(-OFF) and " perhaps in sight" or ""), "focus " .. role:gsub("^/", ""),
		"top " .. top, "title " .. (id and "'" .. view:title(id).on:text() .. "'" or "none"), "menu " .. (menu and texts_in(menu) or "none") }, " | ")
end

local function song(used, n)
	--: is(used, Used)
	--: is(n, Optional(Number))
	local id = used.view.source.key_at(n or 0)
	local seen = used.trial:need("grid", "Songs").seen
	local node = id and seen and seen.items[id]
	return node or error("song " .. (n or 0) .. " isn't there", 0)
end

-- Without having done anything, which nobody expects to move what is under the pointer.
local function says(used, text)
	--: is(used, Used)
	--: is(text, String)
	local t, view = used.trial, used.view
	local function places()
		local all, list = {}, t:need("grid", "Songs")
		--: is(all, Map(String, Number))
		for _, node in ipairs(list.nodes) do all[node.key] = node.sy end
		return all
	end
	--: is_function(places, {}, { Map(String, Number) })
	local before = places()
	view.wrong = text ~= "" and { text = "", why = text, offline = false } or nil
	view.changes:wrote("problem")
	t:settle()
	for key, y in pairs(places()) do
		local was = before[key]
		if was and math.abs(was - y) > 1.5 then error(("%s moves by %.2f"):format(key, y - was), 0) end
	end
end

local function step(used, line)
	--: is(used, Used)
	--: is(line, String)
	local t = used.trial
	local does, what = line:match("^(%S+) ?(.*)$")
	what = what or ""
	local n = tonumber(what:match("^%-?%d+"))
	local how = { ctrl = what:find("ctrl", 1, true) ~= nil, shift = what:find("shift", 1, true) ~= nil }
	--: is(how, trials.How)
	if does == "type" then t:type(what)
	elseif does == "says" then says(used, what)
	elseif does == "wheel" then t:wheel(300, 300, n or 0)
	elseif does == "wait" then t.clock.now = t.clock.now + 2000
	elseif does == "key" then
		local held, key = what:match("^(.*)%+(.-)$")
		t:key(key or what, held or "")
	else
		t.clock.now = t.clock.now + 1000
		local node = n and song(used, n)
		if (does == "menu" or does == "hold") and node then
			t.input:down(node.sx + 40, node.sy + 8, "right", { device = "mouse", shift = false, ctrl = false, time = t.clock.now })
			t:settle()
			t.input:up(node.sx + 40, node.sy + 8)
			t:settle()
		elseif node then
			t:press_at(node.sx + 40, node.sy + 8, how)
			if does == "double" then t:press_at(node.sx + 40, node.sy + 8, how) end
		elseif what == "beside" then t:press_at(W - 40, H - 10)
		elseif what == "search" then t:press("textbox", "Search")
		elseif what:find("^item ") then t:press("menuitem", what:sub(6))
		elseif what == "form" then t:press("button", used.view:form() == "list" and "Tiles" or "List")
		else t:press("button", what == "undo" and "Undo" or "Redo") end
	end
end

-- Always the same after the same seed (Park and Miller's).
local drawn = 1
local function random(a, b)
	--: is(a, Number)
	--: is(b, Number)
	drawn = drawn * 48271 % 2147483647
	return a + math.floor(drawn / 2147483647 * (b - a + 1))
end
--: is_function(random, { Number, Number }, { Number })
local function one_of(list)
	--: is(list, List(String))
	return list[random(1, #list)] or ""
end

local MOVES = { "up", "down", "shift+down", "shift+up", "home", "end", "page_up", "page_down", "ctrl+down", "ctrl+up", "space", "ctrl+a", "delete",
	"f2", "enter", "left", "right", "shift+end", "delete", "f2" }
-- A step that can be done now. What a browser does in its own way isn't among them: undo while typing, and Tab past the end.
local function next_step(used)
	--: is(used, Used)
	local t, view = used.trial, used.view
	if t:find("menu", "Songs") then
		return one_of({ "key down", "key up", "key enter", "key escape", "press beside", "press item Delete", "press item Rename", "key end" })
	end
	local focus = t.ui.hub.focus or ""
	if focus:find("/rename", 1, true) then
		return one_of({ "type a", "type Winter ", "key enter", "key escape", "key home", "key end", "key backspace", "press form", "press search", "key ctrl+a" })
	elseif focus:find("^/search") and random(1, 3) > 1 then
		return one_of({ "type b", "type winter", "type an", "key backspace", "key ctrl+a", "key delete", "key tab" })
	end
	local list = t:need("grid", "Songs")
	local seen, inside, is_close = list.seen, {}, false
	--: is(inside, List(Number))
	for i = seen and seen.first or 1, seen and seen.last or 0 do
		local id = view.source.key_at(i)
		local node = id and seen and seen.items[id]
		local from, to = node and node.y + node.h or 9, node and list.h - node.y or 9
		is_close = is_close or from < 4 or to < 4
		if node and node.y >= 0 and node.y + node.h < list.h then inside[#inside + 1] = i end
	end
	local kind = random(1, 20)
	if #inside > 0 and kind <= 9 then
		local does, how = one_of({ "press", "press", "press", "press", "menu", "hold", "double" }), one_of({ "", "", " ctrl", " shift", " ctrl shift" })
		-- The right button gives the focus to the line in a browser, and to nothing in a window, so it is there already.
		if (does == "menu" or does == "hold") and not focus:find("^/list") then does = "press" end
		return ("%s %d%s"):format(does, inside[random(1, #inside)] or 1, does == "press" and how or "")
	elseif kind == 10 then return "press form"
	elseif kind == 11 and focus:find("^/list") then return ("wheel %d"):format(random(-900, 900))
	elseif kind == 12 then return "press search"
	elseif kind <= 14 and view:search().on:text() == "" and focus:find("^/list") then return one_of({ "key ctrl+z", "key ctrl+y", "key ctrl+shift+z" })
	elseif focus:find("^/list") then
		local key = one_of(MOVES)
		-- Whether one of which less than four pixels are in sight counts, browsers may see otherwise.
		if not (is_close and key:find("^page")) then return "key " .. key end
	end
	-- What a message covers can't be pressed.
	return inside[1] and ("press %d"):format(inside[1]) or "wheel -300"
end
--: is_function(next_step, { Used }, { String })

-- Pixels between what a line needs to be one that the list can hold on to (fill_items in lua/ui/tree.lua), and what it has: at the top, where it
-- has to begin in sight, and at the bottom, where the active one has to end. A browser's lines are up to 1/60 lower or higher, each of them, so
-- where little is missing it can hold on to the next one, and both are right. That shows once one of the two is deleted.
local function to_spare(used)
	--: is(used, Used)
	local list = used.trial:need("grid", "Songs")
	local least = math.huge
	for _, node in ipairs(list.nodes) do least = math.min(least, math.abs(node.y + 1), math.abs(node.y + node.h - list.h - 1)) end
	return least
end

-- has_messages: some come and go.
local function random_steps(has_messages)
	--: is(has_messages, Boolean)
	drawn = support.setting("SEED", 1) * 7919 + 1
	local used, steps = start(), { "== random" }
	--: is(steps, List(String))
	for _ = 1, support.setting("STEPS", 150) do
		local line = has_messages and random(1, 5) == 1 and one_of({ "says Something else happened.", "says", "says It is another one." }) or next_step(used)
		local ok = attempt(function()
			step(used, line)
			return true
		end)
		if ok then steps[#steps + 1] = line end
		if ok and line:find("^wheel") and to_spare(used) < 1 then
			step(used, "wheel -3")
			steps[#steps + 1] = "wheel -3"
		end
	end
	return table.concat(steps, "\n")
end

-- What is so in the window after each step.
local function in_window(steps)
	--: is(steps, String)
	local said, used = {}, nil
	--: is(said, List(String))
	--: is(used, Optional(Used))
	for line in steps:gmatch("[^\n]+") do
		if line:find("^== ") then used = start()
		elseif used then
			local one = used
			local ok, why = attempt(function()
				step(one, line)
				return true
			end)
			if not ok then error(("step %d, %s: %s"):format(#said + 1, line, why or ""), 0) end
		end
		said[#said + 1] = line .. "\n  " .. (used and state(used) or "")
	end
	return said
end

local function programs(kind)
	--: is(kind, String)
	local bun = support.program("BUN", "bun", "", "") or ""
	if bun == "" then support.skip("there is no bun, which drives the browsers (BUN says where it is)") end
	local browser = kind == "firefox" and support.program("FIREFOX", "firefox", "firefox-esr", "")
		or kind == "chromium" and support.program("CHROMIUM", "chromium", "chromium-browser", "google-chrome") or ""
	if browser == "" then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, kind:upper())) end
	return bun, browser
end
--: is_function(programs, { String }, { String, String })

-- Writes the page into a directory of its own and hands over that, and what runs a script of tests/page with the browser.
--: InPage = Function({ Directory, Function({ String }, { String }) }, {})
local function with_page(kind, use)
	--: is(kind, String)
	--: is(use, InPage)
	local bun, browser = programs(kind)
	local directory = support.directory()
	local done, why = attempt(function()
		directory.write("base.css", pages.BASE)
		directory.write("font", support.read(support.BUNDLED))
		-- The font of the window, so that as many songs are in sight, and the room that its scroll bar takes: without a screen, browsers have
		-- none that takes any.
		directory.write("same.css", '@font-face { font-family: Same; src: url(font); } html { font-family: Same; line-height: 1.485; } main { padding-inline-end: 14px; }')
		local view = start().view
		-- As in a new window, which has got that already.
		view:search():ask()
		local page = song_page(view)
		for name, look in pairs({ list = song_looks.list, tiles = song_looks.tiles }) do directory.write(name .. ".css", pages.css(page(look))) end
		directory.write("list.html", pages.html(page(song_looks.list), { language = "en", rtl = false, rows = 100, styles = { "base.css", "list.css", "same.css" },
			scripts = { "example/song_program.js" } }))
		local controls = support.example("controls")({ person = persons.new(support.style(16).fonts, 1, false), now_ms = function() return 0 end }).page
		if not controls then error("the controls have no page", 0) end
		directory.write("controls.css", pages.css(controls()))
		directory.write("controls.html", pages.html(controls(), { language = "en", rtl = false, rows = 200, styles = { "base.css", "controls.css", "same.css" },
			scripts = { "example/controls_program.js" } }))
		local built, problem = support.run(support.LONGEST, support.root .. "/page/build", directory.path)
		if not built then error("page/build: " .. problem, 0) end
		use(directory, function(script)
			local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/page/" .. script, kind, browser, directory.path, ("%d"):format(COUNT), ("%d"):format(W), ("%d"):format(H))
			if not ok then error(kind .. " didn't work: " .. printed, 0) end
			return printed
		end)
		return true
	end)
	local keep = support.setting("KEEP", 0) ~= 0
	if not keep then directory.remove() end
	if not done then error((why or "") .. (keep and "\nThe page is in " .. directory.path or ""), 0) end
end

local function check(kind, steps)
	--: is(kind, String)
	--: is(steps, String)
	-- Without a window it doesn't ask for a menu when Shift+F10 is pressed; that belongs to its GTK part.
	if kind == "firefox" then steps = steps:gsub("== [^\n]*, not in Firefox\n.*", "") end
	local want = in_window(steps)
	with_page(kind, function(directory, run)
		directory.write("steps", steps)
		run("used.mjs")
		local got, n, wrong, is_wrong = directory.read("said"), 0, {}, false
		--: is(wrong, List(String))
		directory.write("want", table.concat(want, "\n"))
		for entry in (got .. "\n"):gmatch("([^\n]*\n  [^\n]*)\n") do
			n = n + 1
			-- What comes after the first difference is different, too.
			if entry:find("^== ") then is_wrong = false end
			local line = want[n] or ""
			local one, two = line:match("| top (%d+)/(%w+) |")
			local said = entry
			if one and two and (said:find("| top " .. one .. " |", 1, true) or said:find("| top " .. two .. " |", 1, true)) then
				said = said:gsub("| top %S+ |", "| top " .. one .. "/" .. two .. " |")
			end
			if line:find(" perhaps in sight |", 1, true) then said = said:gsub(" in sight |", " |"):gsub(" | focus ", " perhaps in sight | focus ", 1) end
			local is_same = said == line
			if not is_same and not is_wrong then
				is_wrong = true
				wrong[#wrong + 1] = ("step %d is different in %s:\n%s\nin the window:\n%s"):format(n, kind, entry, want[n] or "nothing")
			end
		end
		if n ~= #want then wrong[#wrong + 1] = ("%s did %d of %d steps"):format(kind, n, #want) end
		if #wrong > 0 then error(table.concat(wrong, "\n\n"), 0) end
	end)
end

-- What the window has to do in any case: no message moves a line.
function M.the_steps_in_a_window() in_window(support.read(support.root .. "/tests/page/used.txt")) end

for _, kind in ipairs({ "chromium", "firefox" }) do
	M["the_same_steps_in_" .. kind] = function() check(kind, support.read(support.root .. "/tests/page/used.txt")) end
	M["random_steps_in_" .. kind] = function() check(kind, random_steps(false)) end
	M["random_messages_in_" .. kind] = function() check(kind, random_steps(true)) end
	M["through_the_command_in_" .. kind] = function()
		local bun, browser = programs(kind)
		local directory = support.directory()
		local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/page/command.mjs", kind, browser, directory.path)
		directory.remove()
		if not ok or printed:find("%S") then error(printed, 0) end
	end
	for name, script in pairs({ a_late_script_takes_over_in_ = "late.mjs", controls_in_ = "controls.mjs" }) do
		M[name .. kind] = function()
			with_page(kind, function(_, run)
				local wrong = run(script)
				if wrong:find("%S") then error(wrong, 0) end
			end)
		end
	end
end

return M
