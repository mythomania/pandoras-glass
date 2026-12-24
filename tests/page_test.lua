-- Whether a page looks as the window does: descriptions and looks, each shown in a window (ui.shown, ui.trial) and by
-- browsers (ui.page, tests/browser.js), and then every box and line of text compared.
--
-- CHROMIUM and FIREFOX say where the browsers are, if not in PATH, and are skipped if they are nowhere. PAGES: how many
-- random descriptions each part gets (30); SEED: the first of them (1); KEEP=1 keeps the pages of a test that
-- failed, and what was seen in the window as N.want beside N.out. A failure says the seed.
local choices = require("ui.choice")
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local lays = require("ui.lays")
local layouts = require("text.layout")
local lists = require("ui.list")
local looks = require("ui.looks")
local memory = require("bind.memory")
local pages = require("ui.page")
local persons = require("ui.person")
local shown = require("ui.shown")
local song_looks = require("example.song_looks")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local things = require("ui.things")
local tree = require("ui.tree")
local trials = require("ui.trial")
local types = require("ui.lays.types")

--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
--: Support = { root = String, BUNDLED = String, style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, directory = Function({}, { Directory }), run = Function({ Number, String, String, String, String, String, String }, { Boolean, String }), program = Function({ String, String, String, String }, { Optional(String) }), skip = Function({ String }, {}), setting = Function({ String, Number }, { Number }), example = Function({ String }, { Function({ SongOptions }, {}) }) }
--: SongOptions = { person = elements.Person, count = Number, now_ms = Function({}, { Number }), open = Function({ SongWindow }, {}) }
--: SongWindow = { view = song_view.View }
local support = ... or error("tests/run.lua runs this", 0)
--: is(support, Support)

local M = {}
--: is(M, Map(String, Function({}, {})))

local floor = math.floor

-- Always the same after the same seed (Park and Miller's).
local drawn = 1
local function seeded(seed) drawn = (seed * 7919 + 1) % 2147483647 end
-- A whole number from a to b, or from 1 to a.
local function random(a, b)
	--: is(a, Number)
	--: is(b, Optional(Number))
	drawn = drawn * 48271 % 2147483647
	local from, to = b and a or 1, b or a
	return from + floor(drawn / 2147483647 * (to - from + 1))
end
--: is_function(random, { Number, Optional(Number) }, { Number })

-- What a person does, and to which thing: hover, press or focus. path: its name in the window; id: in the page. so: what
-- else they want.
--: Act = { does = String, path = String, id = String }
--: Case = { name = String, page = Function({ keeping.Kept }, { things.Page }), act = Optional(Act), so = Optional(String), sizes = List(Number), high = Optional(Number), also = Optional(Function({ List(Seen), Boolean }, {})) }
-- A box or a line of text. rgb: of its fill, border and ring, or of the text.
-- tight: a line that hardly fits.
--: Seen = { kind = String, name = String, numbers = List(Number), colors = List(String), tight = Optional(Boolean) }

-- What is lower isn't seen in a window, so a page that is higher isn't compared.
local HIGH = 3000
-- Logical pixels. Browsers lay out in 64ths, and that adds up. What they say of a line of text is where its letters are, which
-- they put on whole pixels; where the line is, the boxes around it say.
-- A line that fits by less may not fit there. In the window, pieces of a word that is too wide are measured in the word, and
-- can be a little wider without the letter that comes after them: KERNED, of the size of the text.
local KERNED = 0.05
local NEAR, NEAR_LINE = 0.35, 1.5
local glyphs, fonts = support.glyphs(), support.style(16).fonts

local function hex(color)
	--: is(color, Optional(Number))
	return ("%08x"):format(color or 0)
end

-- In the window ----------------------------------------------------------------------------------

local function box_in(node, seen)
	--: is(node, tree.Node)
	--: is(seen, List(Seen))
	local box = { kind = "box", name = node.path, numbers = { node.sx, node.sy, node.w, node.h, 0 }, colors = { hex(nil), hex(nil), hex(nil) } }
	--: is(box, Seen)
	for _, op in ipairs(node.list and node.list.ops or {}) do
		if op.kind ~= "round_rect" then error("only rectangles are behind things", 0) end
		if op.bw == 2 then box.colors[3], box.numbers[5] = hex(op.border), op.r else
			box.colors[1], box.numbers[5] = hex(op.fill), op.r
			if op.bw == 1 then box.colors[2] = hex(op.border) end
		end
	end
	if table.concat(box.colors) ~= ("0"):rep(24) then seen[#seen + 1] = box end
end

local function lines_in(node, words, color, seen)
	--: is(node, tree.Node)
	--: is(words, String)
	--: is(color, Number)
	--: is(seen, List(Seen))
	local layout = node.layout
	for _, line in ipairs(layout and layout.lines or {}) do
		local text = words:sub(line.start + 1, line.finish):gsub("^%s+", ""):gsub("%s+$", "")
		if text ~= "" and layout then
			local over = line.width - layout.max_width
			-- A mark of direction can stand alone here where there is no room for a single letter, but not in browsers.
			local one = { kind = "text", name = text, tight = over > -NEAR and over < KERNED * layout.size or text == "\226\128\143", colors = { hex(color) },
				numbers = { node.sx + line.x, node.sy + line.top + line.height / 2, line.width, layout and layout.size or 0 } }
			--: is(one, Seen)
			seen[#seen + 1] = one
		end
	end
end

local function walk(node, seen)
	--: is(node, tree.Node)
	--: is(seen, List(Seen))
	local el = node.el
	if node.y == -math.huge or el.is and el.is.role == "scrollbar" then return end
	if el.kind == "drawing" then box_in(node, seen) elseif el.kind == "text" then
		if not el.editor then lines_in(node, el.text, el.color, seen) end
	else
		for _, child in ipairs(node.nodes) do walk(child, seen) end
	end
end
--: is_function(walk, { tree.Node, List(Seen) }, {})

-- What is seen of it in a window, where the pointer has to be for what is done, and whether that can be reached: rows that
-- begin below the window aren't made, and something wider than the window can begin beside it.
local function window(case, page, kept, w, rtl)
	--: is(case, Case)
	--: is(page, things.Page)
	--: is(kept, keeping.Kept)
	--: is(w, Number)
	--: is(rtl, Boolean)
	local person, clock, so = persons.new(fonts, 1, rtl), { now = 0 }, case.so or ""
	person.dark, person.still, person.no_hover = so == "dark", so == "still", so == "no_hover"
	--: is(clock, trials.Clock)
	local t = trials.new({ person = person, glyphs = glyphs, memory = support.memory, kept = kept, w = w, h = case.high or HIGH, clock = clock,
		root = shown.new({ person = person, kept = kept, now_ms = function() return clock.now end, page = function() return page end }) })
	local act, x, y = case.act, 0, 0
	local node = act and t.ui.hub.by_path[act.path]
	if act and node then
		x, y = floor(node.sx + math.min(node.w / 2, 30)), floor(node.sy + node.h / 2)
		if act.does == "focus" then t.ui:set_focus(act.path, true) else
			t.input:move(x, y)
			if act.does == "press" then t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false }) end
		end
		t:settle()
	end
	local seen = {}
	--: is(seen, List(Seen))
	walk(t.ui.root, seen)
	return seen, x, y, not act or node ~= nil and x >= 0 and x < w and y >= 0 and y < (case.high or HIGH)
end
--: is_function(window, { Case, things.Page, keeping.Kept, Number, Boolean }, { List(Seen), Number, Number, Boolean })

-- In browsers ------------------------------------------------------------------------------------

-- The page gets the font of the window, the height of its lines, and the room that it keeps for its scroll bar.
local SAME = [[
@font-face { font-family: same; src: url(/font); }
html { font-family: same; line-height: 1.485; }
main { padding-inline-end: 14px; }
]]

local function parsed(text)
	--: is(text, String)
	local seen = {}
	--: is(seen, List(Seen))
	for line in text:gmatch("[^\n]+") do
		local parts = {}
		--: is(parts, List(String))
		for part in (line .. "\t"):gmatch("([^\t]*)\t") do parts[#parts + 1] = part end
		local numbers, colors = {}, {}
		--: is(numbers, List(Number))
		--: is(colors, List(String))
		for i = 3, #parts do
			local part = parts[i] or ""
			-- Colors have no point, and lengths always do.
			if part:find(".", 1, true) then numbers[#numbers + 1] = tonumber(part) or 0 else colors[#colors + 1] = part end
		end
		seen[#seen + 1] = { kind = parts[1] or "", name = parts[2] or "", numbers = numbers, colors = colors }
	end
	return seen
end
--: is_function(parsed, { String }, { List(Seen) })

local function told(one)
	--: is(one, Optional(Seen))
	if not one then return "nothing" end
	local numbers = {}
	--: is(numbers, List(String))
	for i, n in ipairs(one.numbers) do numbers[i] = ("%.2f"):format(n) end
	return one.kind .. " " .. one.name .. " at " .. table.concat(numbers, " ") .. " in " .. table.concat(one.colors, " ")
end

-- Firefox makes each field a whole number of pixels high, which moves what is below it.
local FIELD_OFF = 0.5
-- Parts of the size of a text. CUT: where a word is broken, Firefox keeps the room between the letters as it was. SPACE: of
-- some lines that end with a space it leaves room for that, on either side.
local CUT, SPACE = 0.025, 0.3

-- What is different; nil if nothing is.
local function compare(want, got, near, cut)
	--: is(want, List(Seen))
	--: is(got, List(Seen))
	--: is(near, Number)
	--: is(cut, Number)
	for i = 1, math.max(#want, #got) do
		local a, b = want[i], got[i]
		local same = a ~= nil and b ~= nil and a.kind == b.kind and (a.kind == "box" or a.name == b.name) and #a.numbers == #b.numbers
			and table.concat(a.colors) == table.concat(b.colors)
		if a and b and same then
			-- The page of a window is as high as that, and so is a table in it.
			local open = b.kind == "box" and (b.name:find("^body") or b.name:find("^table")) ~= nil
			for n, value in ipairs(a.numbers) do
				-- What browsers round adds up from one thing to the next below it.
				local can = ((n == 2 or n == 4) and near or NEAR) + ((n == 2 or n == 4) and value / 2000 or 0)
				if a.kind == "text" then can = can + (n == 2 and NEAR_LINE or cut * (a.numbers[4] or 0)) end
				if n == 1 and cut > 0 then can = can + SPACE * (a.numbers[4] or 0) end
				if math.abs(value - (b.numbers[n] or 0)) > can and not (open and n == 4) then same = false end
			end
		end
		if not same then return "window: " .. told(a) .. "\n  page: " .. told(b) end
	end
	return nil
end
--: is_function(compare, { List(Seen), List(Seen), Number, Number }, { Optional(String) })

local function browser(kind)
	--: is(kind, String)
	local bun = support.program("BUN", "bun", "", "")
	if not bun then support.skip("there is no bun, which drives the browsers (BUN says where it is)") end
	local path = kind == "firefox" and support.program("FIREFOX", "firefox", "firefox-esr", "")
		or kind == "chromium" and support.program("CHROMIUM", "chromium", "chromium-browser", "google-chrome") or nil
	if not path then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, kind:upper())) end
	return bun or "", path or ""
end

-- All cases, in both directions and at each of their sizes.
local function check(kind, cases)
	--: is(kind, String)
	--: is(cases, List(Case))
	local bun, path = browser(kind)
	local directory, jobs, wants, n = support.directory(), {}, {}, 0
	--: is(jobs, List(String))
	--: is(wants, Map(String, List(Seen)))
	local done, why = attempt(function()
		directory.write("base.css", pages.BASE)
		directory.write("same.css", SAME)
		for _, case in ipairs(cases) do
			for _, rtl in ipairs({ false, true }) do
				n = n + 1
				local file = "p" .. n
				for _, w in ipairs(case.sizes) do
					local kept = keeping.new()
					local page = case.page(kept)
					-- Before the window, which takes the focus to what asks for it.
					if w == case.sizes[1] then
						directory.write(file .. ".css", pages.css(page))
						directory.write(file .. ".html", pages.html(page, { language = "en", rtl = rtl, rows = 100,
							styles = { "base.css", file .. ".css", "same.css" } }))
					end
					local seen, x, y, whole = window(case, page, kept, w, rtl)
					local also = case.also
					if also then also(seen, rtl) end
					for _, one in ipairs(seen) do
						local y, h = one.numbers[2] or 0, one.kind == "box" and one.name ~= "/#1/#1" and not one.name:find("^/[%w-]+/#1$") and one.numbers[4] or 0
						whole = whole and y + h < (case.high or HIGH)
					end
					local name = ("%s, %d wide, from the %s"):format(case.name, w, rtl and "right" or "left")
					wants[name] = seen
					local act = case.act
					if whole then jobs[#jobs + 1] = table.concat({ #jobs + 1, file .. ".html", w, case.high or HIGH, act and act.does or "none", x, y,
						act and act.id or "", case.so or "", name }, "\t") end
				end
			end
		end
		directory.write("jobs", table.concat(jobs, "\n"))
		local ok, printed = support.run(170, bun, support.root .. "/tests/browser.js", kind, path, directory.path, support.BUNDLED)
		if not ok then error(kind .. " didn't work: " .. printed, 0) end
		local wrong, doubtful = {}, 0
		--: is(wrong, List(String))
		for i, job in ipairs(jobs) do
			local name = job:match("[^\t]*$") or ""
			local want, near = wants[name] or {}, NEAR
			for _, one in ipairs(kind == "firefox" and want or {}) do
				if one.kind == "box" and one.name:find("field") or one.name:find("/search/") then near = near + FIELD_OFF end
			end
			local tight = false
			for _, one in ipairs(want) do tight = tight or one.tight == true end
			if tight then doubtful = doubtful + 1 end
			local got = parsed(directory.read(i .. ".out"))
			local different = compare(want, got, near, kind == "firefox" and CUT or 0)
			local body = got[1]
			-- Sometimes only the page says that it is higher.
			local high = body and (body.numbers[4] or 0) > (tonumber(job:match("^[^\t]*\t[^\t]*\t[^\t]*\t(%d+)") or "") or 0)
			if different and not high and not tight then
				wrong[#wrong + 1] = name .. "\n" .. different
				if support.setting("KEEP", 0) ~= 0 then
					local all = {}
					--: is(all, List(String))
					for n, one in ipairs(want) do all[n] = told(one) end
					directory.write(i .. ".want", table.concat(all, "\n"))
				end
			end
		end
		-- They are only left out where they differ, but there mustn't be many.
		if doubtful > #jobs / 3 then error(("%d of %d have lines that hardly fit"):format(doubtful, #jobs), 0) end
		if #wrong > 0 then
			local first = {}
			--: is(first, List(String))
			for i = 1, math.min(#wrong, 12) do first[i] = wrong[i] end
			error(("%d of %d aren't the same in %s:\n%s"):format(#wrong, #jobs, kind, table.concat(first, "\n")), 0)
		end
		return true
	end)
	local keep = support.setting("KEEP", 0) ~= 0
	if not keep then directory.remove() end
	if not done then error((why or "") .. (keep and "\nThe pages are in " .. directory.path or ""), 0) end
end

-- Each word ----------------------------------------------------------------------------------------

local function color(value)
	--: is(value, Number)
	return looks.color(("c%06x"):format(value), 0xff000000 + value)
end
--: is_function(color, { Number }, { looks.Color })

local function count_source(names)
	--: is(names, List(String))
	local source = { count = function() return #names end, key_at = function(i) return names[i] end,
		index_of = function(key)
			for i, name in ipairs(names) do
				if name == key then return i, true end
			end
			return 1, false
		end, name = function(key) return key end }
	--: is(source, elements.Source)
	return source
end
--: is_function(count_source, { List(String) }, { elements.Source })

local function nothing() end

-- Everything there is, once or twice. row_look, cells: the rules of the table.
local function sample(sheet, kept)
	--: is(sheet, looks.Sheet)
	--: is(kept, keeping.Kept)
	local source, choice = count_source({ "one", "two", "three" }), kept:choice("rows")
	choice:only({ "two" })
	local list = lists.new({ name = "Rows", source = source, choice = choice, now_ms = function() return 0 end, open = nothing })
	local first, second = looks.over(sheet.first, nil), looks.over(sheet.second, nil)
	first.name, second.name = "first", "second"
	local field = kept:field("name", { style = support.style(16), text = "Some words", now_ms = function() return 0 end })
	return { title = "Sample", look = sheet, top = {
		{ kind = "heading", key = "heading", text = "What there is" },
		{ kind = "text", key = "text", look = sheet.words, text = "A text of several words, which needs more than one line on a small screen, and a mountain" },
		{ kind = "group", key = "group", look = sheet.box, states = { "warm" }, children = {
			{ kind = "button", key = "button", look = sheet.push, text = "Do it", press = nothing },
			{ kind = "button", key = "off", text = "Not now", off = true, press = nothing },
			{ kind = "field", key = "field", label = "Name", field = field },
			{ kind = "text", key = "inner", look = sheet.inner, text = "Inside" },
		} },
	}, main = { kind = "table", key = "table", name = "Rows", look = sheet.rows, row_look = sheet.line, columns = { { name = "First" }, { name = "Second" } },
		source = source, list = list, row_states = function(id) return id == "three" and { "warm" } or {} end,
		row = function(id) return { { look = first, text = "Number " .. id }, { look = second, text = "and what belongs to it" } } end } }
end
--: is_function(sample, { looks.Sheet, keeping.Kept }, { things.Page })

-- Every kind has a fill, so that all boxes are seen.
local function plain()
	return looks.sheet({
		page = { fill = color(0xf0f0f0), color = color(0x101010) }, top = { fill = color(0xe0e0e0) }, heading = { fill = color(0xd0d0d0) },
		text = { fill = color(0xc0c0c0) }, button = { fill = color(0xb0b0b0) }, field = { fill = color(0xa0a0a0) }, group = { fill = color(0xd0e0f0) },
		table = { fill = color(0xe0d0c0) }, row = { fill = color(0xf0e0d0) }, cell = { fill = color(0xd0f0e0) },
		words = {}, box = {}, push = {}, inner = {}, rows = {}, line = {}, first = {}, second = {},
	})
end
--: is_function(plain, {}, { looks.Sheet })

local ARRANGED = {
	down = { kind = "down", gap = 0.5 }, across = { kind = "across", gap = 0.75 }, tiles = { kind = "tiles", gap = 0.25, least = 9 },
	places = { kind = "places", gap = 0.5, columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "fixed", size = 6 } },
		lines = { { "push", "push", "inner" }, { "field", "button", "inner" } } },
	line = { kind = "places", gap = 1, columns = { { kind = "fit" }, { kind = "share", of = 2 } }, lines = { { "first", "second" } } },
}
--: is(ARRANGED, Map(String, lays.Lay))

-- words: what is said, by the name of the word; on: the rules that say it.
--: Said = { word = String, says = looks.Rule, on = List(String) }
local ALL = { "page", "top", "heading", "words", "box", "push", "inner", "field", "rows", "line", "first" }
--: is(ALL, List(String))
local WORDS = {
	{ word = "lay: down", says = { lay = ARRANGED.down }, on = { "top", "box", "rows", "line" } },
	{ word = "lay: across", says = { lay = ARRANGED.across }, on = { "top", "box", "line" } },
	{ word = "lay: tiles", says = { lay = ARRANGED.tiles }, on = { "top", "box", "rows", "line" } },
	{ word = "lay: places", says = { lay = ARRANGED.places }, on = { "box" } },
	{ word = "lay: places in rows", says = { lay = ARRANGED.line }, on = { "line" } },
	{ word = "across", says = { across = 1.25 }, on = ALL }, { word = "down", says = { down = 0.75 }, on = ALL },
	{ word = "before", says = { before = 1.5 }, on = ALL }, { word = "after", says = { after = 1.5 }, on = ALL },
	{ word = "top", says = { top = 0.5 }, on = ALL }, { word = "bottom", says = { bottom = 0.5 }, on = ALL },
	{ word = "least_w", says = { least_w = 50 }, on = { "top", "heading", "words", "box", "push", "inner", "field", "line", "first" } },
	{ word = "most_w", says = { most_w = 5 }, on = { "heading", "words", "box", "push", "inner", "field", "line", "first" } },
	{ word = "least_h", says = { least_h = 5 }, on = { "top", "heading", "words", "box", "push", "inner", "field", "line", "first" } },
	{ word = "size", says = { size = 1.5 }, on = ALL }, { word = "color", says = { color = color(0x902010) }, on = ALL },
	{ word = "align: center", says = { align = "center" }, on = ALL }, { word = "align: end", says = { align = "end" }, on = ALL },
	{ word = "fill", says = { fill = color(0x80c0a0) }, on = ALL }, { word = "line", says = { line = color(0x2060a0) }, on = ALL },
	{ word = "round", says = { round = 0.5 }, on = ALL }, { word = "ring", says = { ring = color(0xa06020) }, on = ALL },
}
--: is(WORDS, List(Said))

-- moved: gets the words that make a difference.
local function word_cases(kind, moved)
	--: is(kind, String)
	--: is(moved, Map(String, Boolean))
	local cases = {}
	--: is(cases, List(Case))
	for _, said in ipairs(WORDS) do
		for _, name in ipairs(said.on) do
			-- See ui.page's BASE: a group is as wide as the field in it here.
			if kind == "firefox" and said.word == "lay: across" and name == "top" then name = "box" end
			local sheet = plain()
			sheet[name] = looks.over(sheet[name], said.says)
			looks.sheet(sheet)
			cases[#cases + 1] = { name = said.word .. " of " .. name, sizes = { 700 }, high = 900, page = function(kept) return sample(sheet, kept) end,
				also = function(seen, rtl)
					local before, kept = { name = "", sizes = { 700 }, high = 900, page = function(kept) return sample(plain(), kept) end }, keeping.new()
					--: is(before, Case)
					local other = window(before, before.page(kept), kept, 700, rtl)
					if compare(other, seen, NEAR, 0) then moved[said.word] = true end
				end }
		end
	end
	return cases
end
--: is_function(word_cases, { String, Map(String, Boolean) }, { List(Case) })

-- Each condition -------------------------------------------------------------------------------------

-- on: the rule that has the condition; met: how many of what is seen then has the color that it gives.
--: Asked = { name = String, on = String, when = looks.When, act = Optional(Act), so = Optional(String), w = Optional(Number), met = Number, only = Optional(String) }
local MET = 0x33cc33
local BUTTON, FIELD = { does = "", path = "/group/button", id = "button" }, { does = "", path = "/group/field/field", id = "field" }
--: is(BUTTON, Act)
--: is(FIELD, Act)
local function does(what, where)
	--: is(what, String)
	--: is(where, Act)
	return { does = what, path = where.path, id = where.id }
end
--: is_function(does, { String, Act }, { Act })

local CONDITIONS = {
	{ name = "hovered button", on = "push", when = { hovered = true }, act = does("hover", BUTTON), met = 1 },
	{ name = "button that isn't hovered", on = "push", when = { hovered = true }, met = 0 },
	{ name = "hovered field", on = "field", when = { hovered = true }, act = does("hover", FIELD), met = 1 },
	{ name = "group with something hovered in it", on = "box", when = { hovered = true }, act = does("hover", BUTTON), met = 1 },
	{ name = "hovered row", on = "line", when = { hovered = true }, act = { does = "hover", path = "/table/rows/one/first", id = "" }, met = 1 },
	{ name = "hovered cell", on = "first", when = { hovered = true }, act = { does = "hover", path = "/table/rows/one/first", id = "" }, met = 1 },
	{ name = "hovered text", on = "words", when = { hovered = true }, act = { does = "hover", path = "/text", id = "" }, met = 1 },
	{ name = "pressed button", on = "push", when = { pressed = true }, act = does("press", BUTTON), met = 1 },
	{ name = "button that is only hovered", on = "push", when = { pressed = true }, act = does("hover", BUTTON), met = 0 },
	{ name = "group with something pressed in it", on = "box", when = { pressed = true }, act = does("press", BUTTON), met = 1 },
	{ name = "chosen row", on = "line", when = { chosen = true }, met = 1 },
	{ name = "active button", on = "push", when = { active = true }, act = does("focus", BUTTON), met = 1 },
	{ name = "active button, after a press", on = "push", when = { active = true }, act = does("press", BUTTON), met = 0 },
	{ name = "active field", on = "field", when = { active = true }, act = does("focus", FIELD), met = 1 },
	{ name = "active field, after a press", on = "field", when = { active = true }, act = does("press", FIELD), met = 1 },
	{ name = "active row", on = "line", when = { active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "active table", on = "rows", when = { active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "active group", on = "box", when = { active = true }, act = does("focus", BUTTON), met = 1 },
	{ name = "within an active table", on = "first", when = { within = "rows", active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 3 },
	{ name = "off", on = "button", when = { off = true }, met = 1 },
	{ name = "state of a group", on = "box", when = { state = "warm" }, met = 1 },
	{ name = "state that it isn't in", on = "box", when = { state = "cold" }, met = 0 },
	{ name = "state of a row", on = "line", when = { state = "warm" }, met = 1 },
	{ name = "within a hovered group", on = "inner", when = { within = "box", hovered = true }, act = does("hover", BUTTON), met = 1 },
	{ name = "within a group that isn't hovered", on = "inner", when = { within = "box", hovered = true }, met = 0 },
	{ name = "within a kind", on = "push", when = { within = "top" }, met = 1 },
	{ name = "within a chosen row", on = "first", when = { within = "line", chosen = true }, met = 1 },
	{ name = "within an active row", on = "first", when = { within = "line", active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "within a row in a state", on = "second", when = { within = "row", state = "warm" }, met = 1 },
	{ name = "below", on = "box", when = { below = 32 }, w = 511, met = 1 }, { name = "not below", on = "box", when = { below = 32 }, w = 512, met = 0 },
	{ name = "above", on = "box", when = { above = 32 }, w = 512, met = 1 }, { name = "not above", on = "box", when = { above = 32 }, w = 511, met = 0 },
	{ name = "between two widths", on = "box", when = { above = 20, below = 40 }, w = 480, met = 1 },
	{ name = "two at once", on = "push", when = { hovered = true, below = 40 }, act = does("hover", BUTTON), w = 600, met = 1 },
	{ name = "dark", on = "words", when = { dark = true }, so = "dark", met = 1, only = "chromium" }, { name = "not dark", on = "words", when = { dark = true }, met = 0, only = "chromium" },
	{ name = "still", on = "words", when = { still = true }, so = "still", met = 1, only = "chromium" }, { name = "not still", on = "words", when = { still = true }, met = 0, only = "chromium" },
	{ name = "no_hover", on = "words", when = { no_hover = true }, so = "no_hover", met = 1, only = "chromium" },
}
--: is(CONDITIONS, List(Asked))

local function condition_cases(kind)
	--: is(kind, String)
	local cases = {}
	--: is(cases, List(Case))
	for _, asked in ipairs(CONDITIONS) do
		-- A paint that needs nothing arranged anew, and one that does.
		for _, large in ipairs({ false, true }) do
			if not asked.only or asked.only == kind then
				local when = looks.words({ fill = color(MET), down = large and 0.5 or nil, size = large and 1.25 or nil })
				local w = asked.when
				when.hovered, when.pressed, when.chosen, when.active, when.off, when.state = w.hovered, w.pressed, w.chosen, w.active, w.off, w.state
				when.within, when.below, when.above, when.dark, when.still, when.no_hover = w.within, w.below, w.above, w.dark, w.still, w.no_hover
				local sheet = plain()
				sheet[asked.on] = looks.over(sheet[asked.on], { when = { when } })
				looks.sheet(sheet)
				local name = asked.name .. (large and ", larger" or "")
				cases[#cases + 1] = { name = name, sizes = { asked.w or 700 }, high = 900, act = asked.act, so = asked.so,
					page = function(kept) return sample(sheet, kept) end, also = function(seen)
						local met = 0
						for _, one in ipairs(seen) do
							if one.colors[1] == hex(0xff000000 + MET) then met = met + 1 end
						end
						if met ~= asked.met then error(("%s: met %d times, not %d"):format(name, met, asked.met), 0) end
					end }
			end
		end
	end
	return cases
end
--: is_function(condition_cases, { String }, { List(Case) })

-- Random ones ----------------------------------------------------------------------------------------

local TEXTS = { "a", "of", "song", "winter", "Lanterns", "mountain", "sunrise", "extraordinary", "1,204", "it’s", "日本", "歌の名前", "(live)", "re-recorded",
	-- Letters of this font, but in a paragraph from right to left.
	"\226\128\143right" }
--: is(TEXTS, List(String))

local function some(most)
	--: is(most, Number)
	local words = {}
	--: is(words, List(String))
	for i = 1, random(1, most) do words[i] = TEXTS[random(#TEXTS)] or "" end
	return table.concat(words, " ")
end

local function maybe(chance) return random(1000) <= chance * 1000 end
--: is_function(maybe, { Number }, { Boolean })
local function quarter(most) return random(0, most * 4) / 4 end
--: is_function(quarter, { Number }, { Number })
local function any_color() return color(random(0, 0xffffff)) end
--: is_function(any_color, {}, { looks.Color })

-- names: what is in it, each with a rule of its own, for places.
local function any_lay(names)
	--: is(names, List(String))
	local gap = maybe(0.6) and quarter(1) or nil
	local which = random(names[1] and 4 or 3)
	if which == 1 then return { kind = "down", gap = gap } elseif which == 2 then return { kind = "across", gap = gap }
	elseif which == 3 then return { kind = "tiles", gap = gap, least = random(4, 14) } end
	local columns, lines, count = {}, {}, random(1, 3)
	--: is(columns, List(types.Size))
	--: is(lines, List(List(String)))
	for c = 1, count do
		local size = random(3)
		columns[c] = size == 1 and { kind = "fixed", size = random(2, 8) } or size == 2 and { kind = "fit" } or { kind = "share", of = random(3) }
	end
	-- Each name in some of the next places of its line, sometimes over two lines.
	local i = 1
	while names[i] do
		local line, c = {}, 1
		--: is(line, List(String))
		while c <= count do
			local name, wide = names[i], random(1, count - c + 1)
			for at = c, c + wide - 1 do line[at] = name or "." end
			i, c = i + 1, c + wide
		end
		lines[#lines + 1] = line
		if maybe(0.25) then lines[#lines + 1] = line end
	end
	return { kind = "places", gap = gap, columns = columns, lines = lines }
end
--: is_function(any_lay, { List(String) }, { lays.Lay })

-- A few words of a look. holds: whether it can be arranged, and what is in it.
local function any_words(chance, holds)
	--: is(chance, Number)
	--: is(holds, Optional(List(String)))
	local w = {}
	--: is(w, looks.When)
	if holds and maybe(chance * 2) then w.lay = any_lay(holds) end
	if maybe(chance) then w.across = quarter(2) end
	if maybe(chance) then w.down = quarter(1) end
	if maybe(chance / 2) then w.before = quarter(2) end
	if maybe(chance / 2) then w.after = quarter(2) end
	if maybe(chance / 2) then w.top = quarter(2) end
	if maybe(chance / 2) then w.bottom = quarter(2) end
	if maybe(chance / 3) then w.least_w = random(2, 12) end
	if maybe(chance / 3) then w.most_w = random(8, 30) end
	if maybe(chance / 3) then w.least_h = random(1, 6) end
	if maybe(chance) then w.size = random(3, 8) / 4 end
	if maybe(chance) then w.color = any_color() end
	if maybe(chance / 2) then w.align = ({ "start", "center", "end" })[random(3)] end
	if maybe(chance) then w.fill = any_color() end
	if maybe(chance / 2) then w.line = any_color() end
	if maybe(chance / 2) then w.round = random(0, 4) / 4 end
	if maybe(chance / 3) then w.ring = any_color() end
	return w
end
--: is_function(any_words, { Number, Optional(List(String)) }, { looks.When })

local function any_condition(w, around)
	--: is(w, looks.When)
	--: is(around, List(String))
	local which = random(8)
	if which == 1 then w.hovered = true elseif which == 2 then w.pressed = true elseif which == 3 then w.chosen = true
	elseif which == 4 then w.active = true elseif which == 5 then w.off = true elseif which == 6 then w.state = "warm"
	elseif which == 7 then w.below = random(24, 56) else w.above = random(24, 56) end
	if #around > 0 and which ~= 5 and maybe(0.25) then w.within = around[random(#around)] end
	if maybe(0.15) then w.below = random(30, 60) end
end

local function any_rule(kind, around, holds)
	--: is(kind, String)
	--: is(around, List(String))
	--: is(holds, Optional(List(String)))
	local rule = looks.now({}, function() return false end)
	local words = any_words(0.3, holds)
	rule = looks.now({ when = { words } }, function() return true end)
	-- So that it can be seen where it is.
	if maybe(0.7) or kind == "field" then rule.fill = any_color() end
	if maybe(0.5) then
		local when = {}
		--: is(when, List(looks.When))
		for i = 1, random(3) do
			local w = any_words(0.25, holds)
			any_condition(w, around)
			if w.hovered or w.pressed or w.active then
				-- What moves away from under the pointer would only flicker.
				local only = looks.words({ fill = w.fill, color = w.color, round = w.round, ring = w.ring })
				only.hovered, only.pressed, only.active, only.within, only.below = w.hovered, w.pressed, w.active, w.within, w.below
				w = only
			end
			when[i] = w
		end
		rule.when = when
	end
	return rule
end
--: is_function(any_rule, { String, List(String), Optional(List(String)) }, { looks.Rule })

-- What there is to do something to.
-- fields: whether there are fields and tiles in groups. How wide those would like to be is another matter in Firefox than in
-- Chromium, whom the window follows (ui.page's BASE; ui.lays.tiles).
--: Made = { fields = Boolean, sheet = looks.Sheet, targets = List(Act), count = Number, kept = keeping.Kept }

local function name_for(made, kind)
	--: is(made, Made)
	--: is(kind, String)
	made.count = made.count + 1
	return kind .. "-" .. made.count
end

local function is_tiles(lay)
	--: is(lay, Optional(lays.Lay))
	return lay ~= nil and lay.kind == "tiles"
end

-- Firefox gets no tiles in groups. Elsewhere they have no widest width there: how many columns that makes in something that
-- is as wide as what is in it depends in browsers on what that is.
local function only_tiles_that_agree(rule, tiles)
	--: is(rule, looks.Rule)
	--: is(tiles, Boolean)
	local any = is_tiles(rule.lay)
	if any and not tiles then rule.lay = nil end
	for _, w in ipairs(rule.when or {}) do
		if is_tiles(w.lay) then
			any = true
			if not tiles then w.lay = nil end
		end
	end
	if not any or not tiles then return end
	rule.most_w = nil
	for _, w in ipairs(rule.when or {}) do w.most_w = nil end
end
--: is_function(only_tiles_that_agree, { looks.Rule, Boolean }, {})

local function any_thing(made, path, around, deep)
	--: is(made, Made)
	--: is(path, String)
	--: is(around, List(String))
	--: is(deep, Number)
	local which = random(deep > 0 and 6 or 4)
	if which == 4 and deep < 3 and not made.fields then which = 3 end
	local kind = which == 1 and "heading" or which == 2 and "text" or which == 3 and "button" or which == 4 and "field" or "group"
	local key = name_for(made, kind)
	local states = maybe(0.3) and { "warm" } or nil
	if kind == "group" then
		local inner, children, names = { key, "group" }, {}, {}
		--: is(inner, List(String))
		--: is(children, List(things.Thing))
		--: is(names, List(String))
		for _, one in ipairs(around) do inner[#inner + 1] = one end
		for i = 1, random(1, 4) do
			local child = any_thing(made, path .. "/" .. key, inner, deep - 1)
			children[i], names[i] = child, child.key
		end
		local rule = any_rule(kind, around, names)
		only_tiles_that_agree(rule, made.fields)
		made.sheet[key] = rule
		made.targets[#made.targets + 1] = { does = "hover", path = path .. "/" .. key, id = key }
		return { kind = "group", key = key, look = rule, states = states, children = children }
	end
	local rule = any_rule(kind, around, nil)
	made.sheet[key] = rule
	if kind == "field" and deep < 3 then
		-- See ui.page's BASE.
		rule.across, rule.before, rule.after, rule.line = 0, nil, nil, nil
		for _, w in ipairs(rule.when or {}) do w.across, w.before, w.after, w.line = nil, nil, nil, nil end
	end
	if kind == "heading" then return { kind = "heading", key = key, look = rule, states = states, text = some(5) }
	elseif kind == "text" then return { kind = "text", key = key, look = rule, states = states, text = some(14) }
	elseif kind == "button" then
		local off = maybe(0.2)
		if not off then
			for _, what in ipairs({ "hover", "press", "focus" }) do made.targets[#made.targets + 1] = { does = what, path = path .. "/" .. key, id = key } end
		end
		return { kind = "button", key = key, look = rule, states = states, text = some(4), off = off, press = nothing }
	end
	for _, what in ipairs({ "hover", "press", "focus" }) do
		made.targets[#made.targets + 1] = { does = what, path = path .. "/" .. key .. "/field", id = key }
	end
	return { kind = "field", key = key, look = rule, states = states, label = key,
		field = made.kept:field(key, { style = support.style(16), text = "abc", now_ms = function() return 0 end }) }
end
--: is_function(any_thing, { Made, String, List(String), Number }, { things.Thing })

local function any_table(made)
	--: is(made, Made)
	local names, cells, keys, texts = {}, {}, {}, {}
	--: is(names, List(String))
	--: is(cells, List(looks.Rule))
	--: is(keys, List(String))
	--: is(texts, Map(String, String))
	for i = 1, random(1, 4) do
		names[i] = name_for(made, "cell")
		local rule = any_rule("cell", { "row", "table" }, nil)
		cells[i], made.sheet[names[i] or ""] = rule, rule
	end
	for i = 1, random(1, 7) do
		keys[i] = "row-" .. i
		for c = 1, #names do texts[i .. " " .. c] = some(6) end
	end
	local row, whole = any_rule("row", { "table" }, names), any_rule("table", {}, nil)
	if maybe(0.4) then
		if maybe(0.5) then whole.lay = { kind = "tiles", gap = maybe(0.5) and quarter(1) or nil, least = random(8, 20) } else whole.lay = { kind = "down", gap = quarter(1) } end
	end
	made.sheet["line"], made.sheet["rows"] = row, whole
	local source, list = count_source(keys), nil
	--: is(list, Optional(lists.ListBox))
	if maybe(0.7) then
		local choice = made.kept:choice("rows")
		choice:only({ keys[random(#keys)] })
		list = lists.new({ name = "Rows", source = source, choice = choice, now_ms = function() return 0 end, open = nothing })
		made.targets[#made.targets + 1] = { does = "focus", path = "/main-table/rows", id = choice.active or "" }
	end
	made.targets[#made.targets + 1] = { does = "hover", path = "/main-table/rows/" .. (keys[1] or ""), id = "" }
	local columns = {}
	--: is(columns, List(things.Column))
	for i, name in ipairs(names) do columns[i] = { name = name } end
	return { kind = "table", key = "main-table", name = "Rows", look = whole, row_look = row, columns = columns, source = source, list = list,
		row_states = function(id) return id == "row-2" and { "warm" } or {} end,
		row = function(id)
			local out, i = {}, id:match("%d+") or ""
			--: is(out, List(things.Cell))
			for c, rule in ipairs(cells) do out[c] = { look = rule, text = texts[i .. " " .. c] or "" } end
			return out
		end }
end
--: is_function(any_table, { Made }, { things.Thing })

local function random_case(kind, seed)
	--: is(kind, String)
	--: is(seed, Number)
	-- The same for each window, which has a `kept` of its own.
	local function make(kept)
		--: is(kept, keeping.Kept)
		seeded(seed)
		local made = { fields = kind == "chromium", sheet = {}, targets = {}, count = 0, kept = kept }
		--: is(made, Made)
		local top, sheet = {}, made.sheet
		--: is(top, List(things.Thing))
		for i = 1, random(1, 4) do top[i] = any_thing(made, "", {}, 3) end
		local main = maybe(0.7) and any_table(made) or any_thing(made, "/main/all/all", {}, 3)
		for _, one in ipairs({ "heading", "text", "button", "field", "group", "row", "cell" }) do
			if maybe(0.4) then
				local rule = any_rule(one, {}, nil)
				-- What holds for each of a kind has no lengths of its own that would stand in the way of all others.
				rule.least_w, rule.most_w = nil, nil
				if one == "group" then
					for _, w in ipairs(rule.when or {}) do w.most_w = nil end
				end
				if one == "field" then
					rule.across, rule.before, rule.after, rule.line = nil, nil, nil, nil
					for _, w in ipairs(rule.when or {}) do w.across, w.before, w.after, w.line = nil, nil, nil, nil end
				end
				sheet[one] = rule
			end
		end
		sheet.page = { fill = any_color(), color = any_color(), size = maybe(0.3) and 1.25 or nil }
		if maybe(0.7) then sheet.top = any_rule("top", {}, {})
			for _, w in ipairs(sheet.top.when or {}) do w.hovered, w.pressed, w.active = nil, nil, nil end end
		looks.sheet(sheet)
		return { title = "Random", look = sheet, top = top, main = main }, made.targets
	end
	--: is_function(make, { keeping.Kept }, { things.Page, List(Act) })
	local _, targets = make(keeping.new())
	local act = maybe(0.7) and targets[random(math.max(1, #targets))] or nil
	return { name = "seed " .. seed, act = act, sizes = { 390, 640, 1000 }, page = function(kept) return (make(kept)) end }
end
--: is_function(random_case, { String, Number }, { Case })

-- The program ------------------------------------------------------------------------------------------

local function song_cases()
	local cases = {}
	--: is(cases, List(Case))
	for _, form in ipairs({ "list", "tiles" }) do
		for _, state in ipairs({ "as it begins", "with something chosen and renamed" }) do
			cases[#cases + 1] = { name = "songs as " .. form .. ", " .. state, sizes = { 390, 500, 640, 900, 1280 }, page = function()
				local view = nil
				--: is(view, Optional(song_view.View))
				support.example("songs")({ person = persons.new(fonts, 1, false), count = 14, now_ms = function() return 0 end,
					open = function(one) view = one.view end })
				local on = view or error("no window", 0)
				on:show_as(form)
				if state ~= "as it begins" then
					on.songs:rename("s7", "A rather long title that somebody gave to this song")
					on.choice:only({ "s2" })
					on:open({ "s2" })
				end
				return song_page(on)(form == "tiles" and song_looks.tiles or song_looks.list)
			end }
		end
	end
	return cases
end
--: is_function(song_cases, {}, { List(Case) })

local PARTS = 4
local count, first = support.setting("PAGES", 30), support.setting("SEED", 1)
for _, kind in ipairs({ "chromium", "firefox" }) do
	M["the_songs_in_" .. kind] = function() check(kind, song_cases()) end
	M["each_word_in_" .. kind] = function()
		local moved = {}
		--: is(moved, Map(String, Boolean))
		check(kind, word_cases(kind, moved))
		for _, said in ipairs(WORDS) do
			-- One that does nothing would be the same everywhere.
			if not moved[said.word] then error(said.word .. " does nothing", 0) end
		end
	end
	M["each_condition_in_" .. kind] = function() check(kind, condition_cases(kind)) end
	for part = 1, PARTS do
		M[("random_%d_in_%s"):format(part, kind)] = function()
			local cases = {}
			--: is(cases, List(Case))
			for i = 1, count do cases[i] = random_case(kind, first + (part - 1) * count + i - 1) end
			check(kind, cases)
		end
	end
end

return M
