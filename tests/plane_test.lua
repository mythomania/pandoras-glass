-- Whether a plane (ui.things) does the same in a page as in a window: the same steps in both, with real keys and presses in browsers
-- (tests/page/plane.mjs), and where all of it is after each. The bars take up as much room in both.
--
-- STEPS (60) random ones from SEED (1), too. CHROMIUM and FIREFOX say where the browsers are, if not in PATH, and are skipped if they are nowhere.
-- KEEP=1 keeps the page of a test that failed. x, y: in what is seen of the plane. A step is a line:
--   wheel X Y DX DY [ctrl], drag X Y TO_X TO_Y, click X Y, key KEYS, press NAME: the button, size W H: of the window
--   row NAME: a press on it in the table of the marks
--   pinch X Y FROM TO: two fingers, that far apart; a window isn't told of them yet, so there the plane is
--   again: as after the next start
-- "== NAME" begins anew; "== rtl NAME" from right to left.
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local layouts = require("text.layout")
local memory = require("bind.memory")
local pages = require("ui.page")
local paints = require("draw.paint")
local persons = require("ui.person")
local plane_page = require("page.plane")
local planes = require("ui.plane")
local shown = require("ui.shown")
local trials = require("ui.trial")
local changes = require("things.changes")

--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
--: Support = { root = String, BUNDLED = String, read = Function({ String }, { String }), style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, directory = Function({}, { Directory }), LONGEST = Number, run = Function({ Number, String, String, Optional(String), Optional(String), Optional(String) }, { Boolean, String }), program = Function({ String, String, String, String }, { Optional(String) }), skip = Function({ String }, {}), setting = Function({ String, Number }, { Number }), through_text = Function({ keeping.Saved }, { keeping.Saved }) }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local W, H, BAR = 760, 520, 14
-- Logical pixels. Browsers scroll to whole ones, and lay out in 64ths. What it was off by already grows with the scale.
local NEAR = 1.6
local M = {}
--: is(M, Map(String, Function({}, {})))

local STEPS = [[
== the size
press Larger
press Larger
press Smaller
press Wide
press Whole
key tab
size 500 700
size 760 520
== the wheel
wheel 100 100 0 -100 ctrl
wheel 100 100 0 -100 ctrl
wheel 300 200 0 -100 ctrl
wheel 300 200 0 150
wheel 300 200 90 0
wheel 300 200 0 100 ctrl
wheel 300 200 -40 -40
wheel 300 200 0 100 ctrl
wheel 300 200 0 100 ctrl
== smaller at the end
press Wide
size 890 580
wheel 100 100 0 900
size 600 610
== two fingers
pinch 300 150 80 200
pinch 200 200 80 200
pinch 300 100 200 100
== drag
press Wide
drag 300 300 280 100
press Larger
press Larger
drag 300 300 100 250
drag 100 100 300 300
click 200 200
key 0
== keys
key tab
key tab
key tab
key tab
key tab
key tab
key tab
key +
key +
key +
key +
key -
key 0
key left
key right
key right
key a
== a new window
press Wide
press Larger
press Larger
drag 300 300 210 150
size 600 600
drag 200 200 200 170
== the next start
press Wide
press Larger
press Larger
drag 300 300 210 150
again
press Larger
again
press Whole
again
== what stands on it
press Wide
press Larger
press Larger
row c
row d
row a
wheel 300 200 0 300
row b
click 200 60
row c
key up
key up
press Whole
row a
key +
click 60 30
drag 60 30 40 40
== rtl what stands on it
press Wide
press Larger
press Larger
row d
row b
row c
wheel 300 200 0 -900
again
row a
== rtl from the right
press Larger
press Wide
press Larger
press Larger
drag 300 300 250 250
wheel 100 100 0 -100 ctrl
drag 300 100 420 90
again
size 500 500
press Whole
== arrows, not in Firefox
press Wide
press Larger
press Larger
click 100 100
key right
key down
key down
key left
key left
key left
key up
]]

local MAP = { px = support.memory.UInt32s(12 * 18), w = 12, h = 18 }
--: is(MAP, paints.Image)
for i = 0, 12 * 18 - 1 do MAP.px:set(i, 0xff000000 + i * 0x010307) end

--: Used = { trial = trials.Trial, plane = planes.Plane, kept = keeping.Kept, last = Function({}, { String }), percent = Function({}, { Number }), rtl = Boolean }
local function start(rtl, saved)
	--: is(rtl, Boolean)
	--: is(saved, Optional(keeping.Saved))
	local person, kept, clock, noted, turned = persons.new(support.style(16).fonts, 1, rtl), keeping.new(saved), { now = 0 }, changes.new(), 0
	--: is(clock, trials.Clock)
	local plane = kept:plane("map")
	local list = plane_page.list(kept)
	local model = { list = list, plane = plane, w = 1200, h = 1800, turned = function()
		noted:read("turned")
		return turned
	end, turn = function(by)
		turned = turned + by
		noted:wrote("turned")
	end }
	--: is(model, plane_page.Model)
	local root = shown.new({ person = person, kept = kept, page = function() return plane_page.page(model) end, pictures = function() return MAP end })
	local used = { plane = plane, kept = kept, rtl = rtl, last = function()
		local chosen = table.concat(list:chosen(), " ")
		return ("turned %d, %s"):format(turned, chosen == "" and "none" or chosen)
	end, percent = function() return model.plane:shows() * 100 end,
		trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, root = root, w = W, h = H, clock = clock }) }
	--: is(used, Used)
	return used
end

local NAMES = { "Back", "Next", "Smaller", "Larger", "Whole", "Wide" }

-- What one sees, as text and numbers. tests/page/plane.mjs says the same of a page.
--: State = { text = String, percent = Number, numbers = List(Number), focus = String }
local function state(used)
	--: is(used, Used)
	local t = used.trial
	local view = t:need("group", "Map")
	local all, focus = view.nodes[1] or error("there is nothing on it", 0), "nobody"
	for _, name in ipairs(NAMES) do
		if t:need("button", name).path == t.ui.hub.focus then focus = name end
	end
	if t:need("grid", "Marks").path == t.ui.hub.focus then focus = "Marks" end
	if view.path == t.ui.hub.focus or (t.ui.hub.focus or ""):find("map", 1, true) then focus = "Map" end
	local out = { text = used.last(), percent = used.percent(), numbers = { view.w, view.h, all.x, all.y, all.w, all.h }, focus = focus }
	--: is(out, State)
	return out
end

local function step(used, line)
	--: is(used, Used)
	--: is(line, String)
	local t, does, rest, n = used.trial, line:match("^%S+") or "", line:match(" (.*)") or "", {}
	--: is(n, List(Number))
	for one in rest:gmatch("%-?%d+") do n[#n + 1] = tonumber(one) or 0 end
	local view = t:need("group", "Map")
	local x, y = view.sx + (n[1] or 0), view.sy + (n[2] or 0)
	if does == "again" then return start(used.rtl, support.through_text(used.kept:out()))
	elseif does == "size" then
		t.ui:resize(n[1] or W, n[2] or H, 1)
		t:settle()
	elseif does == "key" then
		if #rest == 1 then t:type(rest) else t:key(rest) end
	elseif does == "wheel" then
		t.clock.now = t.clock.now + 1000
		t:wheel(x, y, n[4] or 0, n[3], rest:find("ctrl", 1, true) and "ctrl" or nil)
	elseif does == "pinch" then
		-- In four moves, each of which goes to the edge at most.
		local from, to = n[3] or 1, n[4] or 1
		for i = 1, 4 do
			used.plane:by((from + (to - from) * i / 4) / (from + (to - from) * (i - 1) / 4), n[1], n[2])
			t:settle()
		end
	elseif does == "row" then
		t.clock.now = t.clock.now + 1000
		t:press("row", rest)
	elseif does == "press" then t:press("button", rest)
	elseif does == "click" then
		t.clock.now = t.clock.now + 1000
		t:press_at(x, y)
	elseif does == "drag" then t:drag(x, y, view.sx + (n[3] or 0), view.sy + (n[4] or 0))
	else error("nobody knows " .. does, 0) end
	return used
end
--: is_function(step, { Used, String }, { Used })

-- A click so near to the edge of a mark that a browser may round it to the other side, a little further.
local function off_edges(used, line)
	--: is(used, Used)
	--: is(line, String)
	local x, y = line:match("^click (%d+) (%d+)$")
	local at_x, at_y = tonumber(x or ""), tonumber(y or "")
	if not at_x or not at_y then return line end
	local all = used.trial:need("group", "Map").nodes[1] or error("there is nothing on it", 0)
	local scale = all.w / 1200
	local function is_near(at, from, start, long)
		--: is(at, Number)
		--: is(from, Number)
		--: is(start, Number)
		--: is(long, Number)
		return math.min(math.abs(at - from - start * scale), math.abs(at - from - (start + long) * scale)) < 2
	end
	for _ = 1, 20 do
		local near_x, near_y = false, false
		for _, mark in ipairs(plane_page.MARKS) do
			near_x, near_y = near_x or is_near(at_x, all.x, mark.x, mark.w), near_y or is_near(at_y, all.y, mark.y, mark.h)
		end
		if not near_x and not near_y then break end
		at_x, at_y = at_x + (near_x and 3 or 0), at_y + (near_y and 3 or 0)
	end
	return ("click %d %d"):format(at_x, at_y)
end
--: is_function(off_edges, { Used, String }, { String })

-- Also the steps as they were done.
local function in_window(steps)
	--: is(steps, String)
	local used, all, done = start(false), {}, {}
	--: is(all, List(State))
	--: is(done, List(String))
	for line in steps:gmatch("[^\n]+") do
		line = off_edges(used, line)
		done[#done + 1] = line
		if line:find("^== ") then used = start(line:find("^== rtl") ~= nil) else used = step(used, line) end
		all[#all + 1] = state(used)
	end
	return all, table.concat(done, "\n")
end
--: is_function(in_window, { String }, { List(State), String })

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

-- Any BMP file does, as it fills the plane whatever its size is: one pixel of 24 bits.
local DOT = "BM" .. "\58\0\0\0" .. "\0\0\0\0" .. "\54\0\0\0" .. "\40\0\0\0" .. "\1\0\0\0" .. "\1\0\0\0" .. "\1\0" .. "\24\0" .. ("\0"):rep(24) .. "\80\120\200\0"

local function write_page(directory)
	--: is(directory, Directory)
	directory.write("base.css", pages.BASE)
	directory.write("font", support.read(support.BUNDLED))
	directory.write("map.bmp", DOT)
	directory.write("same.css", ('@font-face { font-family: Same; src: url(font); } html { font-family: Same; line-height: 1.485; } figure::-webkit-scrollbar { width: %dpx; height: %dpx; }'):format(BAR, BAR))
	for name, rtl in pairs({ plane = false, plane_rtl = true }) do
		local kept = keeping.new(nil)
		local page = plane_page.page({ plane = kept:plane("map"), w = 1200, h = 1800, turned = function() return 0 end, turn = function() end, list = plane_page.list(kept) })
		directory.write("plane.css", pages.css(page))
		directory.write(name .. ".html", pages.html(page, { language = "en", rtl = rtl, rows = 1, styles = { "base.css", "plane.css", "same.css" }, scripts = { "plane_program.js" },
			pictures = function() return { address = "map.bmp", w = 12, h = 18 } end }))
	end
	directory.write("plane_program.js", support.read(support.root .. "/tests/page/plane_program.js"))
	local built, problem = support.run(support.LONGEST, support.root .. "/page/build", directory.path, "tests/page/plane.lua")
	if not built then error("page/build: " .. problem, 0) end
end

local function check(kind, steps)
	--: is(kind, String)
	--: is(steps, String)
	-- An arrow scrolls as far as the system of the person says there.
	if kind == "firefox" then steps = steps:gsub("== [^\n]*, not in Firefox\n.*", "") end
	local want
	want, steps = in_window(steps)
	local bun, browser = programs(kind)
	local directory = support.directory()
	local done, why = attempt(function()
		write_page(directory)
		directory.write("steps", steps)
		local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/page/plane.mjs", kind, browser, directory.path, ("%d"):format(W), ("%d"):format(H), ("%d"):format(BAR))
		if not ok then error(kind .. " didn't work: " .. printed, 0) end
		local n, wrong, is_wrong, off, before = 0, {}, false, 0, 1
		--: is(wrong, List(String))
		for line, said in (directory.read("said") .. "\n"):gmatch("([^\n]*)\n  ([^\n]*)\n") do
			n = n + 1
			if line:find("^== ") then is_wrong, off, before = false, 0, 1 end
			local one = want[n]
			if not one then break end
			local parts = {}
			--: is(parts, List(String))
			for part in (said .. " | "):gmatch("(.-) | ") do parts[#parts + 1] = part end
			local grows = math.max(1, (one.numbers[5] or 1) / before)
			-- Four moves, and fingers on whole pixels.
			local allowed, now = (line:find("^pinch") and 4 * grows or 1) * NEAR + off * grows + grows - 1, 0
			before = one.numbers[5] or 1
			local is_same, i = #parts == 4 and (parts[1] or ""):match("turned.*") == one.text and math.abs((tonumber((parts[1] or ""):match("^%d+")) or 1e9) - one.percent) < 1.1
				and parts[4] == one.focus, 0
			for number in ((parts[2] or "") .. " " .. (parts[3] or "")):gmatch("%S+") do
				i = i + 1
				local by, is_place = math.abs((tonumber(number) or 1e9) - (one.numbers[i] or 0)), i == 3 or i == 4
				if is_place then now = math.max(now, by) end
				-- Fingers are on whole pixels, which also makes a difference in how much larger it gets.
				is_same = is_same and by <= (is_place and allowed or NEAR + (one.numbers[i] or 0) / 2000)
			end
			off = now
			if not (is_same and i == 6) and not is_wrong then
				is_wrong = true
				local numbers = {}
				--: is(numbers, List(String))
				for at, number in ipairs(one.numbers) do numbers[at] = ("%.1f"):format(number) end
				wrong[#wrong + 1] = ("step %d, %s, is different in %s:\n  %s\nin the window:\n  %.1f%%, %s | %s | %s"):format(n, line, kind, said, one.percent, one.text, table.concat(numbers, " "), one.focus)
			end
		end
		if n ~= #want then wrong[#wrong + 1] = ("%s did %d of %d steps"):format(kind, n, #want) end
		if #wrong > 0 then error(table.concat(wrong, "\n\n"), 0) end
		return true
	end)
	local keep = not done and support.setting("KEEP", 0) ~= 0
	if not keep then directory.remove() end
	if not done then error((why or "") .. (keep and "\nThe page is in " .. directory.path or ""), 0) end
end

local drawn = 1
local function random(from, to)
	--: is(from, Number)
	--: is(to, Number)
	drawn = drawn * 16807 % 2147483647
	return from + drawn % (to - from + 1)
end

local function random_steps()
	drawn = support.setting("SEED", 1) * 7919 + 1
	local steps = { random(1, 2) == 1 and "== rtl random" or "== random" }
	--: is(steps, List(String))
	for _ = 1, support.setting("STEPS", 60) do
		-- In sight in the smallest window.
		local kind, x, y = random(1, 17), random(5, 400), random(5, 250)
		steps[#steps + 1] = kind <= 3 and ("wheel %d %d 0 %d ctrl"):format(x, y, random(-120, 110))
			or kind <= 5 and ("wheel %d %d %d %d"):format(x, y, random(0, 1) * random(-200, 200), random(-300, 300))
			or kind <= 8 and ("drag %d %d %d %d"):format(x, y, random(5, 400), random(5, 250))
			or kind == 9 and ("size %d %d"):format(random(560, 900), random(440, 700))
			or kind == 10 and "again"
			or kind == 12 and ("click %d %d"):format(x, y)
			or kind <= 15 and kind > 13 and "row " .. (({ "a", "b", "c", "d" })[random(1, 4)] or "")
			or kind == 11 and ("pinch %d %d %d %d"):format(random(120, 300), y, random(30, 220), random(30, 220)) or "press " .. (NAMES[random(1, #NAMES)] or "")
	end
	return table.concat(steps, "\n")
end

function M.the_steps_in_a_window()
	local at = 0
	local all = in_window(STEPS)
	for line in STEPS:gmatch("[^\n]+") do
		at = at + 1
		local one = all[at] or error("a step is missing")
		local w, h, x, y = one.numbers[1] or 0, one.numbers[2] or 0, one.numbers[3] or 0, one.numbers[4] or 0
		local wide, high = one.numbers[5] or 0, one.numbers[6] or 0
		-- There is no room beside it as long as there is more of it, and else it is in the middle.
		local function fits(where, long, room) return long <= room and math.abs(where - (room - long) / 2) < 0.01 or long > room and where <= 0 and where + long >= room - 0.01 end
		--: is_function(fits, { Number, Number, Number }, { Boolean })
		if not fits(x, wide, w) or not fits(y, high, h) then error(("step %d, %s: it is at %g %g, %g by %g, in %g by %g"):format(at, line, x, y, wide, high, w, h), 0) end
	end
end

for _, kind in ipairs({ "chromium", "firefox" }) do
	M["the_same_steps_in_" .. kind] = function() check(kind, STEPS) end
	M["random_steps_in_" .. kind] = function() check(kind, random_steps()) end
end

return M
