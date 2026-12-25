-- Whether a plane (ui.things) does the same in a page as in a window: the same steps in both, with real keys and presses in browsers
-- (tests/page/plane.mjs), and where all of it is after each. The bars take up as much room in both.
--
-- STEPS (60) random ones from SEED (1), too. CHROMIUM and FIREFOX say where the browsers are, if not in PATH, and are skipped if they are nowhere.
-- KEEP=1 keeps the page of a test that failed. x, y: in what is seen of the plane. A step is a line:
--   wheel X Y DX DY [ctrl], drag X Y TO_X TO_Y, click X Y, key KEYS, press NAME: the button, size W H: of the window
--   finger X Y TO_X TO_Y: a drag with one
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
-- Logical pixels. Browsers scroll to whole ones, before a step and after it, and lay out in 64ths. What it was off by already grows with the scale.
local NEAR = 2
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
press New
pinch 200 100 80 160
key escape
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
== an area by dragging
press Wide
press New
drag 200 40 320 160
press Larger
press New
drag 420 200 300 120
press Change
click 100 100
drag 200 200 210 210
drag 210 210 200 200
key escape
press Change
drag 419 198 440 230
drag 300 140 280 140
press Keep
press Change
drag 360 160 380 170
press Leave
press Change
press Whole
press Keep
== an area with a finger
press Wide
press New
finger 200 40 320 160
== an area by two presses
press Wide
row a
press New
click 200 40
wheel 300 100 0 60
click 320 160
press New
click 100 100
key escape
== an area by keyboard
press Larger
press New
key right
key down
key down
key left
key shift+right
key shift+down
key +
key shift+up
key right
key enter
press Change
key shift+left
key up
key enter
press New
key enter
key escape
== an area to the edge
press Wide
press New
key left
drag 40 40 600 200
key left
key left
key enter
press Change
wheel 100 100 0 2000
drag 100 100 100 160
press Keep
== rtl an area from the right
press Wide
press Larger
press New
drag 200 40 320 160
press Change
key left
key shift+right
key enter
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

-- What has been given at the end of each.
local GIVEN = { ["== an area by dragging"] = "480 836 207 144", ["== an area with a finger"] = "322 695 193 193", ["== an area by two presses"] = "322 214 193 289",
	["== an area by keyboard"] = "393 701 407 487", ["== an area to the edge"] = "64 695 901 257", ["== rtl an area from the right"] = "368 734 164 154" }
--: is(GIVEN, Map(String, String))

local MAP = { px = support.memory.UInt32s(12 * 18), w = 12, h = 18 }
--: is(MAP, paints.Image)
for i = 0, 12 * 18 - 1 do MAP.px:set(i, 0xff000000 + i * 0x010307) end

--: Used = { area = Function({}, { String }), trial = trials.Trial, plane = planes.Plane, kept = keeping.Kept, last = Function({}, { String }), percent = Function({}, { Number }), rtl = Boolean }
local function start(rtl, saved)
	--: is(rtl, Boolean)
	--: is(saved, Optional(keeping.Saved))
	local person, kept, clock, noted, turned = persons.new(support.style(16).fonts, 1, rtl), keeping.new(saved), { now = 0 }, changes.new(), 0
	--: is(clock, trials.Clock)
	local plane = kept:plane("map")
	local list = plane_page.list(kept)
	local area, give = plane_page.areas(plane, noted)
	local model = { area = area, give = give, list = list, plane = plane, w = 1200, h = 1800, turned = function()
		noted:read("turned")
		return turned
	end, turn = function(by)
		turned = turned + by
		noted:wrote("turned")
	end }
	--: is(model, plane_page.Model)
	local root = shown.new({ person = person, kept = kept, page = function() return plane_page.page(model) end, pictures = function() return MAP end })
	local used = { area = area, plane = plane, kept = kept, rtl = rtl, last = function()
		local chosen = table.concat(list:chosen(), " ")
		return ("turned %d, %s"):format(turned, chosen == "" and "none" or chosen)
	end, percent = function() return model.plane:shows() * 100 end,
		trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, root = root, w = W, h = H, clock = clock }) }
	--: is(used, Used)
	return used
end

local NAMES = { "Back", "Next", "Smaller", "Larger", "Whole", "Wide", "New", "Change", "Keep", "Leave" }

-- What one sees, as text and numbers. tests/page/plane.mjs says the same of a page.
-- area: whether one is asked for, and in the units of the plane.
--: State = { area = String, text = String, percent = Number, numbers = List(Number), focus = String }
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
	local out = { area = used.area(), text = used.last(), percent = used.percent(), numbers = { view.w, view.h, all.x, all.y, all.w, all.h }, focus = focus }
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
		if #rest == 1 then t:type(rest) else t:key(rest:match("[^+]+$") or "", rest:match("^(.*)%+")) end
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
	elseif does == "drag" or does == "finger" then t:drag(x, y, view.sx + (n[3] or 0), view.sy + (n[4] or 0))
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
		local page = plane_page.page({ plane = kept:plane("map"), w = 1200, h = 1800, turned = function() return 0 end, turn = function() end, list = plane_page.list(kept), area = function() return "" end, give = function() end })
		directory.write("plane.css", pages.css(page))
		directory.write(name .. ".html", pages.html(page, { language = "en", rtl = rtl, rows = 1, styles = { "base.css", "plane.css", "same.css" }, scripts = { "plane_program.js" },
			pictures = function() return { address = "map.bmp", w = 12, h = 18 } end }))
	end
	directory.write("plane_program.js", support.read(support.root .. "/tests/page/plane_program.js"))
	local built, problem = support.run(support.LONGEST, support.root .. "/page/build", directory.path, "tests/page/plane.lua")
	if not built then error("page/build: " .. problem, 0) end
end

-- In ui/plane.lua: how far from an edge it's still taken hold of; how far apart two corners have to be.
local GRIP, TINY = 6, 4
-- Whether what a press does is up to so little that it may be different in the page, which may show the area `off` pixels elsewhere.
local function is_unsure(before, line, off)
	--: is(before, State)
	--: is(line, String)
	--: is(off, Number)
	local is_click = line:find("^click") ~= nil
	local press_x, press_y = line:match("^%a+ (%d+) (%d+)")
	if not is_click and not line:find("^drag") then return false end
	local x, y, w, h = before.area:match("^gives (%S+) (%S+) (%S+) (%S+)")
	local at_x, at_y, left, top, wide, high = tonumber(press_x or ""), tonumber(press_y or ""), tonumber(x or ""), tonumber(y or ""), tonumber(w or ""), tonumber(h or "")
	if not at_x or not at_y or not left or not top or not wide or not high then return false end
	local scale = before.percent / 100
	-- The first corner is in the middle of what is shown for it, if that's all there is. Presses beside the plane count as at its edge.
	if is_click then
		local function apart(at, from, long, start, whole)
			--: is(at, Number)
			--: is(from, Number)
			--: is(long, Number)
			--: is(start, Number)
			--: is(whole, Number)
			return math.abs(math.max(start, math.min(start + whole, at)) - (start + (from + long / 2) * scale))
		end
		--: is_function(apart, { Number, Number, Number, Number, Number }, { Number })
		local by = math.max(apart(at_x, left, wide, before.numbers[3] or 0, before.numbers[5] or 0), apart(at_y, top, high, before.numbers[4] or 0, before.numbers[6] or 0))
		return math.abs(by - TINY) <= off + scale
	end
	local function near(at, from, long, start)
		--: is(at, Number)
		--: is(from, Number)
		--: is(long, Number)
		--: is(start, Number)
		for _, edge in ipairs({ from, from + long }) do
			if math.abs(math.abs(at - (start + edge * scale)) - GRIP) <= off then return true end
		end
		return false
	end
	--: is_function(near, { Number, Number, Number, Number }, { Boolean })
	return near(at_x, left, wide, before.numbers[3] or 0) or near(at_y, top, high, before.numbers[4] or 0)
end
--: is_function(is_unsure, { State, String, Number }, { Boolean })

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
		local n, wrong, is_wrong, off, before, given_at = 0, {}, false, 0, 1, 0
		--: is(wrong, List(String))
		for line, said in (directory.read("said") .. "\n"):gmatch("([^\n]*)\n  ([^\n]*)\n") do
			n = n + 1
			if line:find("^== ") then is_wrong, off, before = false, 0, 1 end
			local one, was = want[n], want[n - 1]
			if not one then break end
			-- It may go either way, and so may all that comes after it.
			if was and is_unsure(was, line, off + NEAR) then is_wrong = true end
			-- So does what is less than a pixel larger or smaller than its room, for which a browser may have a bar or none.
			local over, below = math.abs((one.numbers[5] or 0) - (one.numbers[1] or 0)), math.abs((one.numbers[6] or 0) - (one.numbers[2] or 0))
			if over > 0.01 and over < 1 or below > 0.01 and below < 1 then is_wrong = true end
			local parts = {}
			--: is(parts, List(String))
			for part in (said .. " | "):gmatch("(.-) | ") do parts[#parts + 1] = part end
			local grows = math.max(1, (one.numbers[5] or 1) / before)
			-- Four moves, and fingers on whole pixels.
			local allowed, now = (line:find("^pinch") and 4 * grows or 1) * NEAR + off * grows + grows - 1, 0
			local unit = one.percent / 100
			-- Two corners, and what an arrow moves is a whole number of units.
			local units = 2 * (allowed + 1) / unit + 2
			-- What is changed is brought into sight.
			if one.area:find("^gives %d") then allowed = allowed + units * unit end
			-- One that was given when a pixel was more units stays as it was given then.
			if was and was.area:match("%d.*") == one.area:match("%d.*") then units = math.max(units, given_at) end
			given_at = units
			before = one.numbers[5] or 1
			local words, at_area = {}, {}
			--: is(words, List(String))
			--: is(at_area, List(String))
			for word in one.area:gmatch("%S+") do words[#words + 1] = word end
			for word in (parts[5] or ""):gmatch("%S+") do at_area[#at_area + 1] = word end
			local same_area = #words == #at_area
			for at, word in ipairs(words) do
				local number, other = tonumber(word), tonumber(at_area[at] or "")
				same_area = same_area and (number and other and math.abs(number - other) <= units or word == at_area[at]) or false
			end
			local is_same, i = #parts == 5 and same_area and (parts[1] or ""):match("turned.*") == one.text and math.abs((tonumber((parts[1] or ""):match("^%d+")) or 1e9) - one.percent) < 1.1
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
				wrong[#wrong + 1] = ("step %d, %s, is different in %s:\n  %s\nin the window:\n  %.1f%%, %s | %s | %s | %s"):format(n, line, kind, said, one.percent, one.text, table.concat(numbers, " "), one.focus, one.area)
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
	local function near()
		return random(20, 380), random(20, 200)
	end
	for _ = 1, support.setting("STEPS", 60) do
		-- Keys only then, as an arrow scrolls as far as the system says otherwise.
		if random(1, 8) == 1 then
			local how, x, y = random(1, 4), near()
			local to_x, to_y = near()
			steps[#steps + 1] = random(1, 2) == 1 and "press Change" or "press New"
			if how == 1 then steps[#steps + 1] = ("drag %d %d %d %d"):format(x, y, to_x, to_y)
			elseif how == 2 then steps[#steps + 1], steps[#steps + 2] = ("click %d %d"):format(x, y), ("click %d %d"):format(to_x, to_y)
			else
				for _ = 1, random(1, 6) do steps[#steps + 1] = "key " .. (({ "left", "right", "up", "down", "shift+left", "shift+right", "shift+up", "shift+down", "+", "-" })[random(1, 10)] or "") end
				steps[#steps + 1] = "key " .. (random(1, 4) == 1 and "escape" or "enter")
			end
		end
		-- In sight in the smallest window.
		local kind, x, y = random(1, 17), random(5, 400), random(5, 200)
		steps[#steps + 1] = kind <= 3 and ("wheel %d %d 0 %d ctrl"):format(x, y, random(-120, 110))
			or kind <= 5 and ("wheel %d %d %d %d"):format(x, y, random(0, 1) * random(-200, 200), random(-300, 300))
			or kind <= 8 and ("drag %d %d %d %d"):format(x, y, random(5, 400), random(5, 200))
			or kind == 9 and ("size %d %d"):format(random(560, 900), random(440, 700))
			or kind == 10 and "again"
			or kind == 12 and ("click %d %d"):format(x, y)
			or kind <= 15 and kind > 13 and "row " .. (({ "a", "b", "c", "d" })[random(1, 4)] or "")
			or kind == 11 and ("pinch %d %d %d %d"):format(random(120, 300), y, random(30, 220), random(30, 220)) or "press " .. (NAMES[random(1, #NAMES)] or "")
	end
	return table.concat(steps, "\n")
end

-- As a picture's is only known when it was opened.
function M.a_plane_that_gets_another_size()
	local person, kept, noted, w, h = persons.new(support.style(16).fonts, 1, false), keeping.new(nil), changes.new(), 210, 297
	local plane = kept:plane("map")
	local list, area, give = plane_page.list(kept), plane_page.areas(plane, noted)
	local root = shown.new({ person = person, kept = kept, page = function()
		noted:read("size")
		return plane_page.page({ area = area, give = give, list = list, plane = plane, w = w, h = h, turned = function() return 0 end, turn = function() end })
	end, pictures = function() return MAP end })
	local t = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, root = root, w = W, h = H, clock = { now = 0 } })
	-- Which bars there are, and that they are only there if they are needed.
	local function bars()
		local view = t:need("group", "Map")
		local around, all = view.parent or error("nothing is around it", 0), view.nodes[1] or error("there is nothing on it", 0)
		local down, across = around.w - view.w, around.h - view.h
		if (all.h > view.h + 0.01) ~= (down > 0) or (all.w > view.w + 0.01) ~= (across > 0) then
			error(("%g by %g, seen in %g by %g of %g by %g"):format(all.w, all.h, view.w, view.h, around.w, around.h), 0)
		end
		return (down > 0 and "down" or "") .. (across > 0 and " across" or "")
	end
	local said = {}
	--: is(said, List(String))
	for _, name in ipairs({ "Whole", "Wide", "Larger", "Whole" }) do
		t:press("button", name)
		if name == "Whole" then
			w, h = 900, 300
			noted:wrote("size")
			t:settle()
		end
		said[#said + 1] = name .. ": " .. bars()
	end
	local got = table.concat(said, "; ")
	if got ~= "Whole: ; Wide: ; Larger:  across; Whole: " then error(got, 0) end
end

function M.the_steps_in_a_window()
	local at, given, before = 0, "", nil
	--: is(before, Optional(String))
	local all = in_window(STEPS)
	for line in (STEPS .. "== \n"):gmatch("[^\n]+") do
		if line:find("^== ") then
			local want = GIVEN[given]
			if want and before ~= "has " .. want then error(("%s: %s, not %s"):format(given, before or "nothing", want), 0) end
			given = line
			if line == "== " then break end
		end
		at = at + 1
		before = all[at] and all[at].area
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
