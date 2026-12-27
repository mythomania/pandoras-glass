-- Whether a page looks as the window does: descriptions and looks, each shown in a window (ui.shown, ui.trial) and by
-- browsers (ui.page, tests/browser.js), and then every box and line of text compared.
--
-- CHROMIUM and FIREFOX say where the browsers are, if not in PATH, and are skipped if they are nowhere. PAGES: how many
-- random descriptions each part gets (30); SEED: the first of them (1); KEEP=1 keeps the pages of a test that
-- failed, and what was seen in the window as N.want beside N.out. A failure says the seed.
local changes = require("things.changes")
local choices = require("ui.choice")
local controls = require("ui.control")
local elements = require("ui.elements")
local images = require("text.glyphs")
local keeping = require("ui.kept")
local lays = require("ui.lays")
local layouts = require("text.layout")
local lists = require("ui.list")
local meanings = require("ui.meaning")
local looks = require("ui.looks")
local filling_css = require("ui.filling_css")
local markup = require("ui.markup")
local memory = require("bind.memory")
local pages = require("ui.page")
local paints = require("draw.paint")
local persons = require("ui.person")
local planes = require("ui.plane")
local png = require("draw.png")
local raster = require("draw.raster")
local shown = require("ui.shown")
local song_looks = require("example.song_looks")
local song_page = require("example.song_page")
local song_view = require("example.song_view")
local styles = require("ui.styles")
local things = require("ui.things")
local tree = require("ui.tree")
local trials = require("ui.trial")
local types = require("ui.lays.types")

--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
--: Png = { decode = Function({ String }, { Optional(paints.Image), Optional(String) }) }
--: Support = { root = String, BUNDLED = String, WEIGHTS = String, read = Function({ String }, { String }), weighing = Function({ Number }, { layouts.Fonts }), style = Function({ Number }, { layouts.Wanted }), glyphs = Function({}, { images.M }), memory = memory.Memory, png = Png, directory = Function({}, { Directory }), LONGEST = Number, run = Function({ Number, String, String, String, String, String, String }, { Boolean, String }), program = Function({ String, String, String, String }, { Optional(String) }), skip = Function({ String }, {}), setting = Function({ String, Number }, { Number }), example = Function({ String }, { Function({ SongOptions }, { Program }) }) }
--: Program = { place = String, page = Function({}, { things.Page }) }
--: SongOptions = { person = elements.Person, count = Optional(Number), now_ms = Function({}, { Number }), open = Optional(Function({ SongWindow }, {})) }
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

-- painted: what is drawn is compared, too, pixel by pixel; some: how many of them can be another, SOME if it doesn't say.
-- weighted: with a font of all weights that has nothing but the letter I.
-- What a person does, and to which thing: hover, press (and hold), click or focus. path: its name in the window; id: in the page. so: what
-- else they want.
--: Act = { does = String, path = String, id = String }
--: Case = { name = String, page = Function({ keeping.Kept }, { things.Page }), act = Optional(Act), so = Optional(String), sizes = List(Number), high = Optional(Number), painted = Optional(Boolean), some = Optional(Number), weighted = Optional(Boolean), said = Optional(Boolean), also = Optional(Function({ List(Seen), Boolean }, {})) }
-- A box, a picture or a line of text. rgb: of its fill, border and ring, or of the text.
-- tight: a line that hardly fits. room: how wide a line can be there.
--: Seen = { kind = String, name = String, numbers = List(Number), colors = List(String), tight = Optional(Boolean), room = Optional(Number) }

-- What is lower isn't seen in a window, so a page that is higher isn't compared.
local HIGH = 3000
-- Logical pixels. Browsers lay out in 64ths, and that adds up. What they say of a line of text is where its letters are, which
-- they put on whole pixels; where the line is, the boxes around it say.
-- A line that fits by less may not fit there.
local NEAR, NEAR_LINE = 0.35, 1.5
-- What browsers round the widths of the letters of a line by, together: 64ths, and 60ths in Firefox.
local HAIR = 0.1
local glyphs, fonts = support.glyphs(), support.style(16).fonts

local function hex(color)
	--: is(color, Optional(Number))
	return ("%08x"):format(color or 0)
end

-- Written when the dialog of a page opens.
local opened = changes.new()

-- What stands for any picture that a page names: only its size matters here.
local CAT = { px = support.memory.UInt32s(40 * 24), w = 40, h = 24 }
--: is(CAT, paints.Image)
for y = 0, CAT.h - 1 do
	for x = 0, CAT.w - 1 do
		local side = (x < 8 or x >= 32 or y < 6 or y >= 18) and 0x203080 or x + y < 32 and 0xe0b040 or 0x40a070
		CAT.px:set(y * CAT.w + x, 0xff000000 + side)
	end
end
-- A BMP file, 24 bits for a pixel, the lowest line first.
local function bmp_of(px, w, h, stride)
	--: is(px, memory.UInt32s)
	--: is(w, Number)
	--: is(h, Number)
	--: is(stride, Number)
	local function number(n, bytes)
		--: is(n, Number)
		--: is(bytes, Number)
		local out = {}
		--: is(out, List(String))
		for i = 1, bytes do out[i] = string.char(floor(n / 256 ^ (i - 1)) % 256) end
		return table.concat(out)
	end
	local size = (w * 3 + w % 4) * h
	local out = { "BM", number(54 + size, 4), number(0, 4), number(54, 4), number(40, 4), number(w, 4), number(h, 4), number(1, 2), number(24, 2),
		number(0, 4), number(size, 4), number(2835, 4), number(2835, 4), number(0, 8) }
	--: is(out, List(String))
	for y = h - 1, 0, -1 do
		for x = 0, w - 1 do out[#out + 1] = number(px:get(y * stride + x), 3) end
		out[#out + 1] = number(0, w % 4)
	end
	return table.concat(out)
end
local function cat() return { address = "cat.bmp", w = CAT.w, h = CAT.h } end
--: is(cat, filling_css.Pictures)

-- In the window ----------------------------------------------------------------------------------

-- at: where it goes among what is seen. What holds others draws its ring over them, as a drawing of its own; a browser says
-- it of the box.
local function box_in(node, seen, at)
	--: is(node, tree.Node)
	--: is(seen, List(Seen))
	--: is(at, Number)
	local box = { kind = "box", name = node.path, numbers = { node.sx, node.sy, node.w, node.h, 0 }, colors = { hex(nil), hex(nil), hex(nil) } }
	--: is(box, Seen)
	local ops = node.list and node.list.ops or {}
	local first = ops[1]
	-- One with round corners is cut to them.
	if first and first.kind == "group" and first.cut and #ops == 1 then ops = first.own.ops else end
	for _, op in ipairs(ops) do
		if op.kind == "round_rect" then
			if op.bw == 2 then box.colors[3], box.numbers[5] = hex(op.border), op.r else
				box.colors[1], box.numbers[5] = hex(op.fill), op.r
				if op.bw == 1 then box.colors[2] = hex(op.border) end
			end
		elseif op.kind == "shape" then
			local shape, paint = op.shape, op.paint
			if type(paint) == "table" and paint.kind == "picture" and (shape.w or 0) <= 0 then
				-- Nothing is seen of it.
			elseif type(paint) == "table" and paint.kind == "picture" then
				local numbers = { node.sx + (shape.x or 0), node.sy + (shape.y or 0), shape.w or 0, shape.h or 0 }
				--: is(numbers, List(Number))
				seen[#seen + 1] = { kind = "picture", name = "", numbers = numbers, colors = {} }
			else
				-- A mark, or something behind a thing.
			end
		else
			-- Marks don't say where anything is.
		end
	end
	if table.concat(box.colors) == ("0"):rep(24) then return end
	local under = seen[at]
	if at <= #seen and under and under.name == (node.path:match("^(.*)/") or "") .. "/#1" and under.kind == "box" then under.colors[3] = box.colors[3]
	else table.insert(seen, at, box) end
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
			local one = { kind = "text", name = text, tight = over > -NEAR and over < NEAR or text == "\226\128\143", room = layout.max_width, colors = { hex(color) },
				numbers = { node.sx + line.x, node.sy + line.top + line.height / 2, line.width, layout and layout.size or 0 } }
			--: is(one, Seen)
			seen[#seen + 1] = one
		end
	end
end

-- last: gets what stands at the end of a page, though it is shown from where it is opened.
local function walk(node, seen, last)
	--: is(node, tree.Node)
	--: is(seen, List(Seen))
	--: is(last, List(Seen))
	local el = node.el
	if node.y == -math.huge or el.is and el.is.role == "scrollbar" then return end
	if el.is and el.is.role == "dialog" and seen ~= last then return walk(node, last, last) end

	if el.kind == "drawing" then box_in(node, seen, #seen + 1) elseif el.kind == "text" then
		if not el.editor then lines_in(node, el.text, el.color, seen) end
	else
		local before = #seen + 1
		for _, child in ipairs(node.nodes) do
			if child.el.kind == "drawing" and not child.el.is then box_in(child, seen, before)
			-- Browsers don't say where they write what is chosen.
			elseif not (el.is and el.is.role == "combobox") then walk(child, seen, last) end
		end
	end
end
--: is_function(walk, { tree.Node, List(Seen), List(Seen) }, {})

-- What is seen of it in a window, where the pointer has to be for what is done, and whether that can be reached: rows that
-- begin below the window aren't made, and something wider than the window can begin beside it.
local function weighing(weight) return support.weighing(weight) end
--: is_function(weighing, { Number }, { layouts.Fonts })

-- Whether something in it that can be there begins or ends less than a pixel from there.
local function on_an_edge(node, x, y)
	--: is(x, Number)
	--: is(node, tree.Node)
	--: is(y, Number)
	if x >= node.sx and x <= node.sx + node.w and (math.abs(node.sy - y) < 1 or math.abs(node.sy + node.h - y) < 1) then return true end
	for _, child in ipairs(node.nodes) do
		if on_an_edge(child, x, y) then return true end
	end
	return false
end
--: is_function(on_an_edge, { tree.Node, Number, Number }, { Boolean })

local function window(case, page, kept, w, rtl, scale)
	--: is(scale, Number)
	--: is(case, Case)
	--: is(page, things.Page)
	--: is(kept, keeping.Kept)
	--: is(w, Number)
	--: is(rtl, Boolean)
	local person, clock, so = persons.new(case.weighted and weighing(400) or fonts, scale, rtl, case.weighted and weighing or nil), { now = 0 }, case.so or ""
	person.dark, person.still, person.no_hover = so == "dark", so == "still", so == "no_hover"
	--: is(clock, trials.Clock)
	local t = trials.new({ person = person, glyphs = case.weighted and support.glyphs() or glyphs, memory = support.memory, kept = kept, w = w, h = case.high or HIGH, clock = clock,
		root = shown.new({ person = person, kept = kept, page = function()
				opened:read("dialog")
				return page
			end, pictures = function() return CAT end }) })
	local act, x, y, clear = case.act, 0, 0, true
	local node = act and t.ui.hub.by_path[act.path]
	-- Where tests/browser.js leaves the pointer, too, if something fills the page and so is there. A table doesn't: in a window it reaches down to
	-- the edge, in a page to its last row.
	local main, fills = page.main, false
	if main.kind == "plane" then fills = true elseif main.kind == "field" then fills = main.field.on.multiline else fills = false end
	local function away()
		if fills then t.input:move(w - 1, (case.high or HIGH) - 1) else t.input:move(0, 0) end
	end
	if fills and (not act or act.does == "focus") then
		away()
		t:settle()
	end
	if act and node then
		local at_x, at_y = tree.box_around(node, node.sx + math.min(node.w / 2, 30), node.sy + node.h / 2, 0, 0)
		-- Between two boxes, browsers round to one or the other.
		x, y = floor(at_x), floor(at_y)
		for _ = 1, 5 do
			if on_an_edge(t.ui.root, x, y) then y = y + 2 end
		end
		if act.does == "focus" then t.ui:set_focus(act.path, true) else
			-- Where the edge of something turned is, a browser can find what is beside it.
			local over = nil
			--: is(over, Optional(String))
			for _, by in ipairs(case.painted and { { -2, 0 }, { 2, 0 }, { 0, -2 }, { 0, 2 } } or {}) do
				t.input:move(x + by[1], y + by[2])
				local there = t.input.over or ""
				clear, over = clear and (over or there) == there, there
			end
			t.input:move(x, y)
			if act.does == "press" or act.does == "click" then t.input:down(x, y, "left", { device = "mouse", shift = false, ctrl = false, time = t.clock.now }) end
			if act.does == "click" then
				t:settle()
				t.input:up(x, y)
				t:settle()
				away()
			end
		end
		t:settle()
	end
	local seen, last = {}, {}
	--: is(seen, List(Seen))
	--: is(last, List(Seen))
	walk(t.ui.root, seen, last)
	for _, one in ipairs(last) do seen[#seen + 1] = one end
	-- A browser opens its list as the button goes down on a select, which may be what lies over the thing that was meant.
	local held = t.ui.hub.pressed
	local under = held and t.ui.hub.by_path[held]
	if case.painted and under and under.el.is and under.el.is.role == "combobox" then return seen, t.surface, x, y, false, t.ui end
	return seen, t.surface, x, y, clear and (not act or node ~= nil and x >= 0 and x < w and y >= 0 and y < (case.high or HIGH)), t.ui
end
--: is_function(window, { Case, things.Page, keeping.Kept, Number, Boolean, Number }, { List(Seen), raster.Surface, Number, Number, Boolean, tree.UI })

-- In browsers ------------------------------------------------------------------------------------

-- The page gets the font of the window, the height of its lines, and the room that it keeps for its scroll bar.
local SAME = [[
@font-face { font-family: same; src: url(/font); }
html { font-family: same; line-height: 1.485; }
main:not(:has(> :is(textarea, figure))), aside { padding-inline-end: 14px; }
]]

local WEIGHTS = [[
@font-face { font-family: weights; src: url(weights.ttf); font-weight: 100 900; }
html { font-family: weights; line-height: 1; }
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

-- By how much a color can be another, and how many pixels can be: what blurs, enlarges and smooths edges isn't the same in
-- any two programs. An edge can also be a pixel beside where it was.
local SHADE, SOME = 24, 40

-- Whether a color lies between those that are at x, y and around it in px, each of its parts for itself.
local function between(color, px, stride, w, h, x, y)
	--: is(color, Number)
	--: is(px, memory.UInt32s)
	--: is(stride, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: is(x, Number)
	--: is(y, Number)
	for shift = 0, 16, 8 do
		local least, most, value = 255, 0, floor(color / 2 ^ shift) % 256
		for v = math.max(0, y - 1), math.min(h - 1, y + 1) do
			for u = math.max(0, x - 1), math.min(w - 1, x + 1) do
				local other = floor(px:get(v * stride + u) / 2 ^ shift) % 256
				least, most = math.min(least, other), math.max(most, other)
			end
		end
		if value < least - SHADE or value > most + SHADE then return false end
	end
	return true
end
--: is_function(between, { Number, memory.UInt32s, Number, Number, Number, Number, Number }, { Boolean })

-- What is drawn differently; nil if nothing is.
local function compare_pixels(surface, file, some)
	--: is(surface, raster.Surface)
	--: is(file, String)
	--: is(some, Number)
	local image, why = support.png.decode(file)
	if not image then return "the picture can't be read: " .. (why or "") end
	if image.w ~= surface.w or image.h ~= surface.h then return ("the picture is %d by %d"):format(image.w, image.h) end
	local w, h, a, b, stride = image.w, image.h, surface.px, image.px, surface.stride
	local function near(p, q)
		--: is(p, Number)
		--: is(q, Number)
		for shift = 0, 16, 8 do
			local d = floor(p / 2 ^ shift) % 256 - floor(q / 2 ^ shift) % 256
			if d > SHADE or d < -SHADE then return false end
		end
		return true
	end
	--: is_function(near, { Number, Number }, { Boolean })
	local wrong, first = 0, ""
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local mine, its = a:get(y * stride + x), b:get(y * w + x)
			if mine ~= its and not near(mine, its) then
				-- An edge that covers a part of a pixel gives it a color between those beside it.
				if not between(mine, b, w, w, h, x, y) or not between(its, a, stride, w, h, x, y) then
					wrong = wrong + 1
					if wrong == 1 then first = ("first at %d, %d: %08x in the window, %08x in the page"):format(x, y, mine, its) end
				end
			end
		end
	end
	if wrong > some then return ("%d pixels are drawn in another color, %s"):format(wrong, first) end
	return nil
end
--: is_function(compare_pixels, { raster.Surface, String, Number }, { Optional(String) })

-- By how much a letter can stand closer to the next, of the size of the text.
local CLOSER = 0.05
-- RIGHT-TO-LEFT MARK
local MARK = "\226\128\143"

-- What there is without where it is and where lines end.
local function contents(seen, from)
	--: is(seen, List(Seen))
	--: is(from, Number)
	local out = {}
	--: is(out, List(String))
	for i = from, #seen do
		local one = seen[i]
		if one then out[#out + 1] = one.kind == "text" and one.name:gsub("%s", "") or one.kind .. table.concat(one.colors) end
	end
	return table.concat(out)
end
--: is_function(contents, { List(Seen), Number }, { String })

local function texts_of(seen)
	--: is(seen, List(Seen))
	local out = {}
	--: is(out, List(Seen))
	for _, one in ipairs(seen) do
		if one.kind == "text" then out[#out + 1] = one end
	end
	return out
end
--: is_function(texts_of, { List(Seen) }, { List(Seen) })

-- Whether all that differs is that Firefox keeps a piece of a broken word on a line that is too narrow for it: it measures the
-- piece within the word, where the letter after it can stand closer. The window measures it as it's drawn. What comes after it
-- is somewhere else then, but has to be the same. near: nil if nobody knows where things are. A mark for the direction, which nobody sees, it keeps with the next letter.
local function keeps_too_wide(want, got, near)
	--: is(want, List(Seen))
	--: is(got, List(Seen))
	--: is(near, Optional(Number))
	for i, one in ipairs(want) do
		local other = got[i]
		if other and one.kind == "text" and other.kind == "text" and other.name ~= one.name then
			local room, longer = one.room, #other.name > #one.name and other.name:sub(1, #one.name) == one.name
			if not room or not longer or not other.name:gsub("’", ""):gsub(MARK, ""):find("^[%w,()]+$") then return false end
			local alone = layouts.new(other.name, { fonts = fonts, size = other.numbers[4] or 0 }).width
			if alone <= room or one.name ~= MARK and alone > room + CLOSER * (other.numbers[4] or 0) then return false end
			-- Up to there, boxes around it are higher or lower by now, but nothing else is.
			for n = 1, near and i - 1 or 0 do
				local a, b = want[n], got[n]
				if a and b and a.kind == "text" and compare({ a }, { b }, near or 0, CUT) then return false end
			end
			return contents(want, 1) == contents(got, 1)
		end
	end
	return false
end
--: is_function(keeps_too_wide, { List(Seen), List(Seen), Optional(Number) }, { Boolean })

-- Whether all that differs is that Firefox doesn't break a word which the window breaks: something across several columns, in what
-- gives way, it makes as wide as its longest word, though the look says that it can be narrower. Chromium does as it says. What
-- stands beside it, and comes before it, can break elsewhere then, too.
local function keeps_whole(want, got)
	--: is(want, List(Seen))
	--: is(got, List(Seen))
	if contents(want, 1) ~= contents(got, 1) then return false end
	local there = {}
	--: is(there, Map(String, Boolean))
	for _, other in ipairs(got) do there[other.name] = true end
	for _, one in ipairs(want) do
		for _, other in ipairs(one.kind == "text" and not there[one.name] and got or {}) do
			if other.kind == "text" and other.name:sub(1, #one.name) == one.name and other.name:sub(#one.name, #one.name + 1):find("^%w%w$") then return true end
		end
	end
	return false
end
--: is_function(keeps_whole, { List(Seen), List(Seen) }, { Boolean })

-- What each says to a screen reader -------------------------------------------------------------------

-- Not compared: text and bars; what only one of them has a word for (parts of a page, what a browser makes of its own
-- controls).
local UNSAID = { window = true, text = true, scrollbar = true, RootWebArea = true, banner = true, main = true, search = true, paragraph = true, generic = true, none = true,
	StaticText = true, InlineTextBox = true, LabelText = true, LineBreak = true, MenuListPopup = true, rowgroup = true }
--: is(UNSAID, Map(String, Boolean))
-- The same by another name.
local SAME_ROLE = { image = "img", searchbox = "textbox", DisclosureTriangle = "button" }
--: is(SAME_ROLE, Map(String, String))

-- role, name and what is so, of all that there is in the order of the description.
local function said_in(ui)
	--: is(ui, tree.UI)
	local meaning, out = meanings.new(ui), {}
	--: is(out, List(String))
	local function go(id)
		--: is(id, String)
		local about = meaning:about(id)
		if not about then return true end
		local is = about.is
		-- Nothing else can be used then, and browsers say nothing of it.
		if is.modal then for i = #out, 1, -1 do out[i] = nil end end
		if not UNSAID[is.role] then
			out[#out + 1] = table.concat({ is.role, is.name or "", is.value or "", is.checked or "", is.expanded == nil and "" or tostring(is.expanded), is.selected and "selected" or "",
				is.disabled and "disabled" or "", about.focused and "focused" or "" }, "\t"):gsub("%s*\n%s*", " ")
			for i in ipairs(is.columns or {}) do
				local column = meaning:about(id .. "#" .. i)
				out[#out + 1] = column and column.is.role .. "\t" .. (column.is.name or "") or "nothing"
			end
		end
		for i = 1, about.count do
			local child = meaning:child(id, i)
			if child and not go(child) then return false end
		end
		return not is.modal
	end
	--: is_function(go, { String }, { Boolean })
	go("")
	-- The first is what holds all, with the title.
	if out[1] and out[1]:find("^group\t") then table.remove(out, 1) end
	return out
end
--: is_function(said_in, { tree.UI }, { List(String) })

-- What is left to compare of what one of them says. A cell and a
-- row are called by what is in them, which each puts together in its own way. Without a script a page can't say
-- that a check is neither on nor off.
local function comparable(lines)
	--: is(lines, List(String))
	local out, in_list = {}, false
	--: is(out, List(String))
	for i, line in ipairs(lines) do
		local role, name, rest = line:match("^([^\t]*)\t([^\t]*)(.*)$")
		role, name, rest = role or "", name or "", rest or ""
		if role == "MenuListPopup" then in_list = true elseif role ~= "option" then in_list = false end
		local of_columns = role == "row" and (lines[i + 1] or ""):find("^columnheader\t") ~= nil
		if not (UNSAID[role] or role == "option" and in_list or role == "group" and name == "" or of_columns) then
			if role == "row" or role == "cell" or role == "gridcell" then name = "" end
			out[#out + 1] = ((SAME_ROLE[role] or role) .. "\t" .. name .. rest:gsub("\tmixed\t", "\tfalse\t")):gsub("%s+$", "")
		end
	end
	return out
end
--: is_function(comparable, { List(String) }, { List(String) })

-- What one says and the other doesn't, or nil.
local function compare_said(kind, asked, said)
	--: is(kind, String)
	--: is(asked, String)
	--: is(said, String)
	local want, got = {}, {}
	--: is(want, List(String))
	--: is(got, List(String))
	for line in asked:gmatch("[^\n]+") do want[#want + 1] = line end
	for line in said:gmatch("[^\n]+") do got[#got + 1] = line end
	if kind == "chromium" then
		got = comparable(got)
		for i = 1, math.max(#want, #got) do
			if want[i] ~= got[i] then return ("window: %s\n  page: %s"):format(want[i] or "nothing", got[i] or "nothing") end
		end
		return nil
	end
	local many = {}
	--: is(many, Map(String, Number))
	for _, line in ipairs(want) do
		local one, role = line:match("^[^\t]*\t[^\t]*") or line .. "\t", (line:match("^[^\t]*") or "") .. "\t"
		many[one] = (many[one] or 0) + 1
		if one ~= role then many[role] = (many[role] or 0) + 1 end
	end
	for _, line in ipairs(got) do
		local one, there = line:match("^([^\t]*\t[^\t]*)\t(%d+)$")
		-- Firefox counts the row with the names of the columns, too.
		if one and one ~= "row\t" and many[one] ~= tonumber(there) then return ("%s: %d in the window, %s in the page"):format(one, many[one] or 0, there or "") end
	end
	return nil
end
--: is_function(compare_said, { String, String, String }, { Optional(String) })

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
-- scale: how much larger than usual the person wants text; 1 if it's nil.
local function check(kind, cases, scale)
	--: is(kind, String)
	--: is(cases, List(Case))
	--: is(scale, Optional(Number))
	local bun, path = browser(kind)
	local keep_all = support.setting("KEEP", 0) ~= 0
	local directory, jobs, wants, n = support.directory(), {}, {}, 0
	--: is(jobs, List(String))
	--: is(wants, Map(String, List(Seen)))
	-- The same in a window that is so much wider.
	local again = {}
	--: is(again, Map(String, Function({ Number }, { List(Seen), raster.Surface })))
	local drawn_by = {}
	--: is(drawn_by, Map(String, raster.Surface))
	local allowed = {}
	--: is(allowed, Map(String, Number))
	local done, why = attempt(function()
		directory.write("base.css", pages.BASE)
		directory.write("same.css", SAME)
		directory.write("text", tostring(16 * (scale or 1)))
		directory.write("weights.css", WEIGHTS)
		directory.write("weights.ttf", support.read(support.WEIGHTS))
		directory.write("cat.bmp", bmp_of(CAT.px, CAT.w, CAT.h, CAT.w))
		for _, case in ipairs(cases) do
			for _, rtl in ipairs({ false, true }) do
				n = n + 1
				local file = "p" .. n
				for _, w in ipairs(case.sizes) do
					local kept = keeping.new()
					local page = case.page(kept)
					-- Before the window, which takes the focus to what asks for it.
					if w == case.sizes[1] then
						directory.write(file .. ".css", pages.css(page, cat))
						directory.write(file .. ".html", pages.html(page, { language = "en", rtl = rtl, rows = 100, pictures = cat,
							styles = { "base.css", file .. ".css", "same.css", case.weighted and "weights.css" or nil } }))
					end
					local seen, surface, x, y, whole, ui = window(case, page, kept, w, rtl, scale or 1)
					local also = case.also
					if also then also(seen, rtl) end
					for _, one in ipairs(seen) do
						local y, h = one.numbers[2] or 0, one.kind == "box" and one.name ~= "/#1/#1/#1" and not one.name:find("^/[%w-]+/#1$") and one.numbers[4] or 0
						whole = whole and y + h < (case.high or HIGH)
					end
					local name = ("%s, %d wide, from the %s"):format(case.name, w, rtl and "right" or "left")
					wants[name] = seen
					again[name] = function(by)
						local its = keeping.new()
						local other, drawn = window(case, case.page(its), its, w + by, rtl, scale or 1)
						if also then also(other, rtl) end
						return other, drawn
					end
					if case.painted then drawn_by[name], allowed[name] = surface, case.some end
					local act = case.act
					if whole then
						jobs[#jobs + 1] = table.concat({ #jobs + 1, file .. ".html", w, case.high or HIGH, act and act.does or "none", x, y,
							act and act.id or "", case.so or "", name, case.painted and "painted" or case.said and "said" or nil }, "\t")
						if case.said then directory.write(#jobs .. ".ask", table.concat(comparable(said_in(ui)), "\n")) end
					end
				end
			end
		end
		if #jobs == 0 then error("none of these pages is seen as a whole, so none can be compared", 0) end
		directory.write("jobs", table.concat(jobs, "\n"))
		local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/browser.js", kind, path, directory.path, support.BUNDLED)
		if not ok then
			error(printed == "" and ("%s didn't get through its %d pages in %d s"):format(kind, #jobs, support.LONGEST) or kind .. " didn't work: " .. printed, 0)
		end
		local wrong = {}
		--: is(wrong, List(String))
		-- By page: a line that hardly fits in one width often does in the others, and in both directions.
		local pages_of, doubtful, all, unsure = {}, {}, 0, 0
		--: is(pages_of, Map(String, Boolean))
		--: is(doubtful, Map(String, Boolean))
		for i, job in ipairs(jobs) do
			local name = job:gsub("\tpainted$", ""):gsub("\tsaid$", ""):match("[^\t]*$") or ""
			local of = name:gsub(", %d+ wide.*", "")
			if not pages_of[of] then pages_of[of], all = true, all + 1 end
			local want, near = wants[name] or {}, NEAR
			for _, one in ipairs(kind == "firefox" and want or {}) do
				if one.kind == "box" and one.name:find("field") or one.name:find("/search/") then near = near + FIELD_OFF end
			end
			local tight = false
			for _, one in ipairs(want) do tight = tight or one.tight == true end
			local got = parsed(directory.read(i .. ".out"))
			local different = compare(want, got, near, kind == "firefox" and CUT or 0)
			local surface = drawn_by[name]
			if surface then tight = false end
			-- Of what is painted in a group of its own, nothing says where it is; so there only what is written counts.
			local wanted, there = surface and texts_of(want) or want, surface and texts_of(got) or got
			-- A word that just doesn't fit in the window can just fit there.
			for i, one in ipairs(wanted) do
				local other = there[i]
				if other and one.kind == "text" and other.name ~= one.name then
					local room = one.room
					tight = tight or one.tight == true or room ~= nil and other.name:sub(1, #one.name) == one.name and math.abs((other.numbers[3] or 0) - room) < NEAR
					-- Nor does a line always fit in Firefox in a box that is as wide as the line is.
					for _, box in ipairs(kind == "firefox" and one.name:sub(1, #other.name) == other.name and got or {}) do
						local x, y, w, h = box.numbers[1] or 0, box.numbers[2] or 0, box.numbers[3] or 0, box.numbers[4] or 0
						local at, down = other.numbers[1] or 0, other.numbers[2] or 0
						tight = tight or box.kind == "box" and math.abs(w - (one.numbers[3] or 0)) < NEAR and at > x - NEAR and at < x + w and down > y - NEAR and down < y + h
					end
					break
				end
			end
			if different and kind == "firefox" and keeps_too_wide(wanted, there, not surface and near or nil) then tight = true end
			if different and kind == "firefox" and keeps_whole(wanted, there) then tight = true end
			if job:find("\tsaid$") then different, tight = compare_said(kind, directory.read(i .. ".ask"), directory.read(i .. ".said")), false end
			-- A window doesn't say of a line that fits how much room there was. If the page is like a window that is wider or narrower by a
			-- hair, a line hardly fits.
			local anew = again[name]
			if different and anew and not tight and not surface and not job:find("\tsaid$") then
				for _, by in ipairs({ -HAIR, HAIR }) do tight = tight or not compare(anew(by), got, near, kind == "firefox" and CUT or 0) end
			end
			-- Nothing says where the boxes of what is painted are, but it can be seen.
			if surface then different = compare_pixels(surface, directory.read(i .. ".png"), allowed[name] or SOME) end
			if surface and different and anew then
				-- If a line hardly fits, a window that is narrower by a hair is as the page.
				local _, narrower = anew(-HAIR)
				tight = tight or narrower.w == surface.w and not compare_pixels(narrower, directory.read(i .. ".png"), allowed[name] or SOME)
			end
			local body = got[1]
			-- Sometimes only the page says that it is higher.
			local high = body and (body.numbers[4] or 0) > (tonumber(job:match("^[^\t]*\t[^\t]*\t[^\t]*\t(%d+)") or "") or 0)
			if different and not high and tight and not doubtful[of] then doubtful[of], unsure = true, unsure + 1 end
			if different and not high and not tight then
				wrong[#wrong + 1] = ("%s\n%s\nin the page, %s"):format(name, different, directory.read(i .. ".so"))
				if keep_all then
					local all = {}
					--: is(all, List(String))
					for n, one in ipairs(want) do all[n] = told(one) end
					directory.write(i .. ".want", table.concat(all, "\n"))
					if surface then directory.write(i .. ".bmp", bmp_of(surface.px, surface.w, surface.h, surface.stride)) end
				end
			end
		end
		-- They are only left out where they differ, but there mustn't be many.
		if keep_all then directory.write("doubtful", ("%d of %d"):format(unsure, all)) end
		if unsure > math.max(3, all / 10) then error(("%d of %d pages aren't the same, but have lines that hardly fit"):format(unsure, all), 0) end
		if #wrong > 0 then
			local first = {}
			--: is(first, List(String))
			for i = 1, math.min(#wrong, keep_all and #wrong or 12) do first[i] = wrong[i] end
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
	--: is(source, controls.Source)
	return source
end
--: is_function(count_source, { List(String) }, { controls.Source })

local function nothing() end

-- Everything there is, once or twice. row_look, cells: the rules of the table.
local function sample(sheet, kept)
	--: is(sheet, looks.Sheet)
	--: is(kept, keeping.Kept)
	local source, choice = count_source({ "one", "two", "three" }), kept:choice("rows")
	choice:only({ "two" })
	local list = lists.new({ name = "Rows", source = source, asked = kept:asking():of(source), choice = choice, open = nothing })
	local first, second = looks.over(sheet.first, nil), looks.over(sheet.second, nil)
	first.name, second.name = "first", "second"
	local field = kept:field("name", { text = "Some words", now_ms = function() return 0 end })
	return { title = "Sample", look = sheet, top = {
		{ kind = "heading", key = "heading", text = "What there is" },
		{ kind = "text", key = "text", look = sheet.words, text = "A text of several words, which needs more than one line on a small screen, and a mountain" },
		{ kind = "group", key = "group", look = sheet.frame, states = { "warm" }, children = {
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
		words = {}, frame = {}, push = {}, inner = {}, rows = {}, line = {}, first = {}, second = {},
	})
end
--: is_function(plain, {}, { looks.Sheet })

-- The other kinds, once or twice. With them, the page of a window is asked for again after a dialog was opened.
local function others(sheet, kept)
	--: is(sheet, looks.Sheet)
	--: is(kept, keeping.Kept)
	local few = count_source({ "Alpha", "Beta", "Gamma" })
	local cell, last = looks.over(sheet.first, nil), looks.over(sheet.second, nil)
	cell.name, last.name = "first", "second"
	local spread = looks.over(sheet.beside, nil)
	spread.name, spread.spread = "beside", true
	local long = kept:field("long", { text = "Some words\nand more", now_ms = function() return 0 end, multiline = true })
	local function items()
		return { { key = "new", text = "New", press = nothing }, { key = "off", text = "Not now", off = true, press = nothing },
			{ key = "on", text = "Wrap lines", checked = "true", press = nothing, line = true }, { key = "of", text = "Numbers", checked = "false", press = nothing },
			{ key = "more", text = "More of it", items = function() return { { key = "deep", text = "Deeper", press = nothing } } end } }
	end
	--: is_function(items, {}, { List(things.Item) })
	local dialog = { kind = "dialog", key = "ask", look = sheet.ask, name = "Really?", open = false, close = nothing, children = {
		{ kind = "text", key = "asked", text = "Something is asked here" }, { kind = "button", key = "yes", text = "Yes", press = nothing, closes = "ask" } } }
	--: is(dialog, things.Dialog)
	local choice = kept:choice("spots")
	choice:only({ "two" })
	local spots = lists.new({ name = "Spots", source = few, asked = kept:asking():of(few), choice = choice, open = nothing })
	return { title = "Others", look = sheet, top = {
		{ kind = "group", key = "bar", look = sheet.bar, children = {
			{ kind = "button", key = "menu", look = sheet.push, text = "Menu", menu = items },
			{ kind = "button", key = "ask-it", look = sheet.push, text = "Ask", picture = "cat", opens = "ask", press = function()
				dialog.open = true
				opened:wrote("dialog")
			end },
			{ kind = "link", key = "link", look = sheet.link_to, text = "A place", to = "/there" },
			{ kind = "link", key = "way", look = sheet.link_to, text = "Another place", picture = "cat", to = "#here" },
		} },
	}, main = { kind = "group", key = "all", look = sheet.frame, children = {
		{ kind = "picture", key = "cat", look = sheet.seen, picture = "cat", label = "A cat" },
		{ kind = "check", key = "yes-or-no", look = sheet.tick, text = "Yes or no", checked = "true", set = nothing },
		{ kind = "check", key = "partly", look = sheet.tick, text = "Only partly, with words enough for more than one line where there is little room", checked = "mixed", set = nothing },
		{ kind = "check", key = "never", text = "Never", checked = "false", off = true, set = nothing },
		{ kind = "one_of", key = "pick", look = sheet.pick, label = "Pick", source = few, value = "Beta", set = nothing },
		{ kind = "one_of", key = "all-of", look = spread, label = "All", source = few, value = "Gamma", set = nothing },
		{ kind = "unfold", key = "unfold", look = sheet.more, text = "Unfold it", open = true, set = nothing, inside = { kind = "text", key = "hidden", look = sheet.inner, text = "What is inside" } },
		{ kind = "unfold", key = "folded", text = "Folded", open = false, set = nothing, inside = { kind = "text", key = "unseen", text = "Not seen" } },
		{ kind = "field", key = "long", look = sheet.area, label = "Words", field = long },
		{ kind = "plane", key = "map", look = sheet.map, label = "Map", w = 400, h = 240, picture = "cat", plane = kept:plane("map"), list = spots,
			marks = { { key = "one", look = sheet.spot, x = 20, y = 30, w = 120, h = 90 }, { key = "two", x = 201, y = 101, w = 99, h = 77 } } },
		{ kind = "table", key = "small", name = "Small", look = sheet.rows, row_look = sheet.line, columns = { { name = "What" }, { name = "Which" } }, source = few,
			row = function(id) return { { look = cell, text = id }, { look = last, thing = { kind = "check", key = "each", text = "It is", checked = id == "Beta" and "true" or "false", set = nothing } } } end },
	} }, dialogs = { dialog } }
end
--: is_function(others, { looks.Sheet, keeping.Kept }, { things.Page })

-- As `plain`, for the other kinds.
local function plain_others()
	local sheet = plain()
	local all = { picture = 0xb0c0d0, link = 0xc0d0b0, check = 0xd0b0c0, box = 0xffffff, one_of = 0xc0b0d0, choices = 0xb0d0c0, unfold = 0xd0c0b0, summary = 0xe0c0e0,
		menu = 0xf8f8f0, item = 0xe8e8d0, dialog = 0xf0f8f8, plane = 0xc8d8f8, mark = 0xf0c8a8 }
	--: is(all, Map(String, Number))
	for kind, fill in pairs(all) do sheet[kind] = { fill = color(fill) } end
	for _, name in ipairs({ "seen", "link_to", "tick", "pick", "beside", "more", "area", "map", "spot", "ask", "bar" }) do sheet[name] = {} end
	return looks.sheet(sheet)
end
--: is_function(plain_others, {}, { looks.Sheet })

local ARRANGED = {
	down = { kind = "down", gap = 0.5 }, across = { kind = "across", gap = 0.75 }, tiles = { kind = "tiles", gap = 0.25, least = 9 },
	places = { kind = "places", gap = 0.5, columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "fixed", size = 6 } },
		lines = { { "push", "push", "inner" }, { "field", "button", "inner" } } },
	line = { kind = "places", gap = 1, columns = { { kind = "fit" }, { kind = "share", of = 2 } }, lines = { { "first", "second" } } },
}
--: is(ARRANGED, Map(String, lays.Lay))

-- words: what is said, by the name of the word; on: the rules that say it.
--: Said = { word = String, says = looks.Rule, on = List(String) }
local ALL = { "page", "top", "heading", "words", "frame", "push", "inner", "field", "rows", "line", "first" }
--: is(ALL, List(String))
-- Those with an edge.
local EDGED = { "top", "heading", "words", "frame", "push", "inner", "field", "rows", "line", "first" }
--: is(EDGED, List(String))
local WORDS = {
	{ word = "lay: down", says = { lay = ARRANGED.down }, on = { "top", "frame", "rows", "line" } },
	{ word = "lay: across", says = { lay = ARRANGED.across }, on = { "top", "frame", "line" } },
	{ word = "lay: tiles", says = { lay = ARRANGED.tiles }, on = { "top", "frame", "rows", "line" } },
	{ word = "lay: places", says = { lay = ARRANGED.places }, on = { "frame" } },
	{ word = "lay: places in rows", says = { lay = ARRANGED.line }, on = { "line" } },
	{ word = "across", says = { across = 1.25 }, on = ALL }, { word = "down", says = { down = 0.75 }, on = ALL },
	{ word = "before", says = { before = 1.5 }, on = ALL }, { word = "after", says = { after = 1.5 }, on = ALL },
	{ word = "top", says = { top = 0.5 }, on = ALL }, { word = "bottom", says = { bottom = 0.5 }, on = ALL },
	{ word = "least_w", says = { least_w = 50 }, on = { "top", "heading", "words", "frame", "push", "inner", "field", "line", "first" } },
	{ word = "most_w", says = { most_w = 5 }, on = { "heading", "words", "frame", "push", "inner", "field", "line", "first" } },
	{ word = "least_h", says = { least_h = 5 }, on = { "top", "heading", "words", "frame", "push", "inner", "field", "line", "first" } },
	{ word = "size", says = { size = 1.5 }, on = ALL }, { word = "color", says = { color = color(0x902010) }, on = ALL },
	{ word = "align: center", says = { align = "center" }, on = ALL }, { word = "align: end", says = { align = "end" }, on = ALL },
	{ word = "fill", says = { fill = color(0x80c0a0) }, on = ALL }, { word = "line", says = { line = color(0x2060a0) }, on = EDGED },
	{ word = "round", says = { round = 0.5 }, on = EDGED }, { word = "ring", says = { ring = color(0xa06020) }, on = EDGED },
}
--: is(WORDS, List(Said))

local PRESSED_MENU, PRESSED_ASK = { does = "click", path = "/bar/menu", id = "menu" }, { does = "click", path = "/bar/ask-it", id = "ask-it" }
--: is(PRESSED_MENU, Act)
--: is(PRESSED_ASK, Act)
-- on: rules of `others`. Those of a menu and of a dialog are only seen while it is open.
local NO_PLANE = { "seen", "link_to", "tick", "box", "pick", "beside", "more", "summary", "area", "ask", "menu", "item", "push" }
local OTHERS = { "map", "spot", unpack(NO_PLANE) }
--: is(NO_PLANE, List(String))
--: is(OTHERS, List(String))
local PARTLY = {
	-- A plane can't have any room inside, and neither can a mark.
	across = NO_PLANE, down = NO_PLANE, before = NO_PLANE, after = NO_PLANE, top = NO_PLANE, bottom = NO_PLANE,
	["lay: down"] = { "ask", "more", "tick", "beside" }, ["lay: across"] = { "beside", "tick" }, ["lay: tiles"] = {}, ["lay: places"] = {}, ["lay: places in rows"] = {},
	least_w = { "link_to", "tick", "pick", "beside", "more", "area", "map", "ask", "menu", "push" },
	most_w = { "link_to", "tick", "pick", "beside", "more", "area", "map", "push" },
	least_h = { "link_to", "tick", "pick", "beside", "more", "area", "map", "ask", "menu", "item", "push" },
	size = { "link_to", "tick", "pick", "beside", "more", "summary", "area", "map", "ask", "menu", "item", "push" },
}
--: is(PARTLY, Map(String, List(String)))

-- moved: gets the words that make a difference.
local function other_cases()
	local cases = {}
	--: is(cases, List(Case))
	for _, said in ipairs(WORDS) do
		for _, name in ipairs(PARTLY[said.word] or OTHERS) do
			local sheet = plain_others()
			sheet[name] = looks.over(sheet[name], said.says)
			looks.sheet(sheet)
			cases[#cases + 1] = { name = said.word .. " of " .. name, sizes = { 700 }, high = 1200, page = function(kept) return others(sheet, kept) end,
				act = (name == "menu" or name == "item") and PRESSED_MENU or name == "ask" and PRESSED_ASK or nil }
		end
	end
	return cases
end
--: is_function(other_cases, {}, { List(Case) })

local function word_cases(kind, moved)
	--: is(kind, String)
	--: is(moved, Map(String, Boolean))
	local cases = {}
	--: is(cases, List(Case))
	for _, said in ipairs(WORDS) do
		for _, name in ipairs(said.on) do
			-- See ui.page's BASE: a group is as wide as the field in it here.
			if kind == "firefox" and said.word == "lay: across" and name == "top" then name = "frame" end
			local sheet = plain()
			sheet[name] = looks.over(sheet[name], said.says)
			looks.sheet(sheet)
			cases[#cases + 1] = { name = said.word .. " of " .. name, sizes = { 700 }, high = 900, page = function(kept) return sample(sheet, kept) end,
				also = function(seen, rtl)
					local before, kept = { name = "", sizes = { 700 }, high = 900, page = function(kept) return sample(plain(), kept) end }, keeping.new()
					--: is(before, Case)
					local other = window(before, before.page(kept), kept, 700, rtl, 1)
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
	{ name = "group with something hovered in it", on = "frame", when = { hovered = true }, act = does("hover", BUTTON), met = 1 },
	{ name = "hovered row", on = "line", when = { hovered = true }, act = { does = "hover", path = "/table/rows/one/first", id = "" }, met = 1 },
	{ name = "hovered cell", on = "first", when = { hovered = true }, act = { does = "hover", path = "/table/rows/one/first", id = "" }, met = 1 },
	{ name = "hovered text", on = "words", when = { hovered = true }, act = { does = "hover", path = "/text", id = "" }, met = 1 },
	{ name = "pressed button", on = "push", when = { pressed = true }, act = does("press", BUTTON), met = 1 },
	{ name = "button that is only hovered", on = "push", when = { pressed = true }, act = does("hover", BUTTON), met = 0 },
	{ name = "group with something pressed in it", on = "frame", when = { pressed = true }, act = does("press", BUTTON), met = 1 },
	-- What does nothing is held down, too.
	{ name = "group with a text pressed in it", on = "frame", when = { pressed = true }, act = { does = "press", path = "/group/inner", id = "" }, met = 1 },
	{ name = "pressed text", on = "words", when = { pressed = true }, act = { does = "press", path = "/text", id = "" }, met = 1 },
	{ name = "chosen row", on = "line", when = { chosen = true }, met = 1 },
	{ name = "active button", on = "push", when = { active = true }, act = does("focus", BUTTON), met = 1 },
	{ name = "active button, after a press", on = "push", when = { active = true }, act = does("press", BUTTON), met = 0 },
	{ name = "active field", on = "field", when = { active = true }, act = does("focus", FIELD), met = 1 },
	{ name = "active field, after a press", on = "field", when = { active = true }, act = does("press", FIELD), met = 1 },
	{ name = "active row", on = "line", when = { active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "active table", on = "rows", when = { active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "active group", on = "frame", when = { active = true }, act = does("focus", BUTTON), met = 1 },
	{ name = "within an active table", on = "first", when = { within = "rows", active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 3 },
	{ name = "off", on = "button", when = { off = true }, met = 1 },
	{ name = "state of a group", on = "frame", when = { state = "warm" }, met = 1 },
	{ name = "state that it isn't in", on = "frame", when = { state = "cold" }, met = 0 },
	{ name = "state of a row", on = "line", when = { state = "warm" }, met = 1 },
	{ name = "within a hovered group", on = "inner", when = { within = "frame", hovered = true }, act = does("hover", BUTTON), met = 1 },
	{ name = "within a group that isn't hovered", on = "inner", when = { within = "frame", hovered = true }, met = 0 },
	{ name = "within a kind", on = "push", when = { within = "top" }, met = 1 },
	{ name = "within a chosen row", on = "first", when = { within = "line", chosen = true }, met = 1 },
	{ name = "within an active row", on = "first", when = { within = "line", active = true }, act = { does = "focus", path = "/table/rows", id = "two" }, met = 1 },
	{ name = "within a row in a state", on = "second", when = { within = "row", state = "warm" }, met = 1 },
	{ name = "below", on = "frame", when = { below = 32 }, w = 511, met = 1 }, { name = "not below", on = "frame", when = { below = 32 }, w = 512, met = 0 },
	{ name = "above", on = "frame", when = { above = 32 }, w = 512, met = 1 }, { name = "not above", on = "frame", when = { above = 32 }, w = 511, met = 0 },
	{ name = "between two widths", on = "frame", when = { above = 20, below = 40 }, w = 480, met = 1 },
	{ name = "two at once", on = "push", when = { hovered = true, below = 40 }, act = does("hover", BUTTON), w = 600, met = 1 },
	{ name = "dark", on = "words", when = { dark = true }, so = "dark", met = 1, only = "chromium" }, { name = "not dark", on = "words", when = { dark = true }, met = 0, only = "chromium" },
	{ name = "still", on = "words", when = { still = true }, so = "still", met = 1, only = "chromium" }, { name = "not still", on = "words", when = { still = true }, met = 0, only = "chromium" },
	{ name = "no_hover", on = "words", when = { no_hover = true }, so = "no_hover", met = 1, only = "chromium" },
}
--: is(CONDITIONS, List(Asked))

local TICK, PICK, AREA, LINK = { does = "", path = "/main/all/all/all/yes-or-no", id = "yes-or-no" }, { does = "", path = "/main/all/all/all/pick", id = "pick" },
	{ does = "", path = "/main/all/all/all/long/all/all/field", id = "long" }, { does = "", path = "/bar/link", id = "link" }
--: is(TICK, Act)
--: is(PICK, Act)
--: is(AREA, Act)
--: is(LINK, Act)
local MAP = { does = "", path = "/main/all/all/all/map/all", id = "map" }
local SPOT = { does = "", path = "/main/all/all/all/map/all/all/one", id = "map/one" }
--: is(SPOT, Act)
--: is(MAP, Act)
local RADIO, UNFOLD, EACH = { does = "", path = "/main/all/all/all/all-of/Gamma", id = "all-of" }, { does = "", path = "/main/all/all/all/unfold/summary", id = "unfold" },
	{ does = "", path = "/main/all/all/all/small/rows/Beta/second/each", id = "Beta/second/each" }
--: is(RADIO, Act)
--: is(UNFOLD, Act)
--: is(EACH, Act)
local OTHER_CONDITIONS = {
	{ name = "chosen check", on = "tick", when = { chosen = true }, met = 1 }, { name = "chosen checks", on = "check", when = { chosen = true }, met = 3 },
	{ name = "chosen box", on = "box", when = { chosen = true }, met = 3 }, { name = "mixed box", on = "box", when = { state = "mixed" }, met = 1 },
	{ name = "mixed check", on = "tick", when = { state = "mixed" }, met = 1 }, { name = "box of one", on = "box", when = { state = "one" }, met = 3 },
	{ name = "check of one", on = "check", when = { state = "one" }, met = 3 }, { name = "chosen box of one", on = "box", when = { state = "one", chosen = true }, met = 1 },
	{ name = "check that is off", on = "check", when = { off = true }, met = 1 }, { name = "box that is off", on = "box", when = { off = true }, met = 1 },
	{ name = "hovered check", on = "check", when = { hovered = true }, act = does("hover", TICK), met = 1 },
	{ name = "box within a hovered check", on = "box", when = { within = "check", hovered = true }, act = does("hover", TICK), met = 1 },
	{ name = "pressed check", on = "check", when = { pressed = true }, act = does("press", TICK), met = 1 },
	{ name = "active check", on = "check", when = { active = true }, act = does("focus", TICK), met = 1 },
	{ name = "active box", on = "box", when = { active = true }, act = does("focus", TICK), met = 1 },
	{ name = "active box of one", on = "box", when = { active = true }, act = does("focus", RADIO), met = 1 },
	{ name = "active choices", on = "beside", when = { active = true }, act = does("focus", RADIO), met = 1 },
	{ name = "hovered list that opens", on = "pick", when = { hovered = true }, act = does("hover", PICK), met = 1 },
	{ name = "active list that opens", on = "pick", when = { active = true }, act = does("focus", PICK), met = 1 },
	{ name = "hovered link", on = "link_to", when = { hovered = true }, act = does("hover", LINK), met = 1 },
	{ name = "active link", on = "link_to", when = { active = true }, act = does("focus", LINK), met = 1 },
	{ name = "active field of several lines", on = "area", when = { active = true }, act = does("focus", AREA), met = 1 },
	{ name = "hovered field of several lines", on = "area", when = { hovered = true }, act = does("hover", AREA), met = 1 },
	{ name = "active plane", on = "map", when = { active = true }, act = does("focus", MAP), met = 1 },
	{ name = "hovered plane", on = "map", when = { hovered = true }, act = does("hover", MAP), met = 1 },
	{ name = "hovered mark", on = "spot", when = { hovered = true }, act = does("hover", SPOT), met = 1 },
	{ name = "pressed mark", on = "spot", when = { pressed = true }, act = does("press", SPOT), met = 1 },
	{ name = "chosen mark", on = "mark", when = { chosen = true }, met = 1 },
	{ name = "mark within a hovered plane", on = "mark", when = { within = "plane", hovered = true }, act = does("hover", SPOT), met = 2 },
	{ name = "hovered summary", on = "summary", when = { hovered = true }, act = does("hover", UNFOLD), met = 1 },
	{ name = "active summary", on = "summary", when = { active = true }, act = does("focus", UNFOLD), met = 1 },
	{ name = "active unfold", on = "more", when = { active = true }, act = does("focus", UNFOLD), met = 1 },
	{ name = "row with something active in it", on = "first", when = { within = "rows", active = true }, act = does("focus", EACH), met = 3 },
	{ name = "cell with something active in it", on = "second", when = { active = true }, act = does("focus", EACH), met = 1 },
	{ name = "hovered picture", on = "seen", when = { hovered = true }, act = { does = "hover", path = "/main/all/all/all/cat", id = "" }, met = 1 },
	{ name = "active item", on = "item", when = { active = true }, act = PRESSED_MENU, met = 1 },
	{ name = "chosen item", on = "item", when = { chosen = true }, act = PRESSED_MENU, met = 1 },
	{ name = "item that is off", on = "item", when = { off = true }, act = PRESSED_MENU, met = 1 },
	{ name = "button whose menu is open", on = "button", when = { open = true }, act = PRESSED_MENU, met = 1 },
	{ name = "button whose menu isn't open", on = "button", when = { open = true }, met = 0 },
	{ name = "button whose dialog is open", on = "button", when = { open = true }, act = PRESSED_ASK, met = 0 },
	{ name = "items without a menu of their own", on = "item", when = { open = true }, act = PRESSED_MENU, met = 0 },
	{ name = "list that isn't open", on = "pick", when = { open = true }, met = 0 },
	{ name = "open unfold", on = "more", when = { open = true }, met = 1 }, { name = "open summary", on = "summary", when = { open = true }, met = 1 },
	{ name = "within an open unfold", on = "summary", when = { within = "more", open = true }, met = 1 },
	{ name = "active dialog", on = "ask", when = { active = true }, act = PRESSED_ASK, met = 1 },
}
--: is(OTHER_CONDITIONS, List(Asked))

-- What has the focus where the look says nothing about that; also where it has rings of its own for something else.
local function focus_cases()
	local cases = {}
	--: is(cases, List(Case))
	local function add(name, act, page)
		--: is(name, String)
		--: is(act, Act)
		--: is(page, Function({ looks.Sheet, keeping.Kept }, { things.Page }))
		for _, how in ipairs({ "nothing about it", "another ring", "its own" }) do
			local sheet = page == others and plain_others() or plain()
			for _, one in ipairs({ "button", "link", "field", "one_of", "box", "summary", "row", "item" }) do
				if how == "another ring" then sheet[one] = looks.over(sheet[one], { when = { { state = "cold", ring = color(0x2040c0) } } })
				elseif how == "its own" then sheet[one] = looks.over(sheet[one], { when = { { active = true, ring = color(0x20c040) } } }) end
			end
			looks.sheet(sheet)
			cases[#cases + 1] = { name = name .. ", where the look says " .. how, sizes = { 700 }, high = 1200, act = act, page = function(kept) return page(sheet, kept) end,
				also = function(seen)
					local rings = 0
					for _, one in ipairs(seen) do
						if one.kind == "box" and one.colors[3] ~= hex(nil) then rings = rings + 1 end
					end
					if rings ~= 1 then error(("%s: there are %d rings"):format(name, rings), 0) end
				end }
		end
	end
	--: is_function(add, { String, Act, Function({ looks.Sheet, keeping.Kept }, { things.Page }) }, {})
	add("button", does("focus", BUTTON), sample)
	add("field", does("focus", FIELD), sample)
	add("row", { does = "focus", path = "/table/rows", id = "two" }, sample)
	for name, act in pairs({ check = TICK, ["list that opens"] = PICK, ["field of several lines"] = AREA, link = LINK, ["one of several"] = RADIO, summary = UNFOLD,
		["check in a row"] = EACH, ["button with a menu"] = PRESSED_MENU }) do
		add(name, act.does == "" and does("focus", act) or act, others)
	end
	return cases
end
--: is_function(focus_cases, {}, { List(Case) })

local NO_ROOM = { map = true, spot = true, mark = true }
--: is(NO_ROOM, Map(String, Boolean))

local function condition_cases(kind, all)
	--: is(kind, String)
	--: is(all, List(Asked))
	local cases = {}
	--: is(cases, List(Case))
	for _, asked in ipairs(all) do
		-- A paint that needs nothing arranged anew, and one that does.
		for _, large in ipairs({ false, true }) do
			if not asked.only or asked.only == kind then
				local when = looks.words({ fill = color(MET), down = large and not NO_ROOM[asked.on] and 0.5 or nil, size = large and 1.25 or nil })
				local w = asked.when
				when.hovered, when.pressed, when.chosen, when.active, when.open, when.off, when.state = w.hovered, w.pressed, w.chosen, w.active, w.open, w.off, w.state
				when.within, when.below, when.above, when.dark, when.still, when.no_hover = w.within, w.below, w.above, w.dark, w.still, w.no_hover
				local sheet = all == CONDITIONS and plain() or plain_others()
				sheet[asked.on] = looks.over(sheet[asked.on], { when = { when } })
				looks.sheet(sheet)
				local name = asked.name .. (large and ", larger" or "")
				cases[#cases + 1] = { name = name, sizes = { asked.w or 700 }, high = all == CONDITIONS and 900 or 1200, act = asked.act, so = asked.so,
					page = function(kept) return (all == CONDITIONS and sample or others)(sheet, kept) end, also = function(seen)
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
--: is_function(condition_cases, { String, List(Asked) }, { List(Case) })

-- Where what a kind says on conditions and what a rule over it says have to be told apart by more than their order.
local function over_cases()
	local red, blue, green = color(0xc03020), color(0x2040c0), color(0x20c040)
	local twice, own = plain(), plain()
	-- The first gives way to how the focus is shown, but the second wins over it.
	twice.button = { when = { { hovered = true, ring = red, fill = red, size = 1.25 }, { hovered = true, fill = blue, size = 2 } } }
	twice.push = { fill = green, size = 1.75 }
	-- With a way of its own to show the focus, a row keeps the ring that all have.
	own.row, own.line = { ring = red }, { when = { { active = true, fill = blue } } }
	looks.sheet(twice)
	looks.sheet(own)
	local cases = {
		{ name = "two of the kind on the same condition", sizes = { 700 }, high = 1200, act = does("hover", BUTTON), page = function(kept) return sample(twice, kept) end },
		{ name = "the ring of the kind", sizes = { 700 }, high = 1200, act = { does = "focus", path = "/table/rows", id = "two" }, page = function(kept) return sample(own, kept) end },
	}
	--: is(cases, List(Case))
	return cases
end
--: is_function(over_cases, {}, { List(Case) })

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

-- Something that covers a share and another column, and has a width of its own or says how narrow it can be, makes the share
-- wider, but not in Firefox. So its random pages have nothing that covers both. Nor do they have something that covers two shares
-- if something else stands in only one of them: Firefox looks at that first, and the others at both at once. With two that are as wide as
-- what is in them, it makes what is around them narrower than both are then, and a line in there breaks.
local for_firefox = false
local function covers_a_share(columns, lines)
	--: is(columns, List(types.Size))
	--: is(lines, List(List(String)))
	for c = 2, #columns do
		local a, b, both, one = columns[c - 1], columns[c], false, false
		for _, line in ipairs(lines) do
			if line[c] ~= line[c - 1] then one = true elseif line[c] ~= "." then both = true end
		end
		if a and b and both and ((a.kind == "share") ~= (b.kind == "share") or a.kind == "share" and one) then return true end
	end
	return false
end
--: is_function(covers_a_share, { List(types.Size), List(List(String)) }, { Boolean })
local function covers_what_fits(columns, lines, c)
	--: is(columns, List(types.Size))
	--: is(lines, List(List(String)))
	--: is(c, Number)
	local a, b, both, one = columns[c - 1], columns[c], false, false
	for _, line in ipairs(lines) do
		if line[c] ~= line[c - 1] then one = true elseif line[c] ~= "." then both = true end
	end
	return a ~= nil and b ~= nil and a.kind == "fit" and b.kind == "fit" and both and one
end
--: is_function(covers_what_fits, { List(types.Size), List(List(String)), Number }, { Boolean })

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
	if for_firefox and covers_a_share(columns, lines) then
		for c, column in ipairs(columns) do
			columns[c] = column.kind == "share" and { kind = "fit" } or column
		end
	end
	for c = 2, for_firefox and #columns or 0 do
		if covers_what_fits(columns, lines, c) then columns[c] = { kind = "fixed", size = 4 } end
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
	local which = random(9)
	if which == 1 then w.hovered = true elseif which == 2 then w.pressed = true elseif which == 3 then w.chosen = true
	elseif which == 4 then w.active = true elseif which == 5 then w.off = true elseif which == 6 then w.state = "warm"
	elseif which == 7 then w.below = random(24, 56) elseif which == 8 then w.open = true else w.above = random(24, 56) end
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

local any_other

local function any_thing(made, path, around, deep)
	--: is(made, Made)
	--: is(path, String)
	--: is(around, List(String))
	--: is(deep, Number)
	local which = random(deep > 0 and 12 or 9)
	if which == 4 and deep < 3 and not made.fields then which = 3 end
	if which > 4 and which < 10 then return any_other(made, path, around, deep) end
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
		field = made.kept:field(key, { text = "abc", now_ms = function() return 0 end }) }
end
--: is_function(any_thing, { Made, String, List(String), Number }, { things.Thing })

-- What is as wide as a field.
local function like_a_field(rule)
	--: is(rule, looks.Rule)
	rule.across, rule.before, rule.after, rule.line = 0, nil, nil, nil
	for _, w in ipairs(rule.when or {}) do w.across, w.before, w.after, w.line = nil, nil, nil, nil end
end

-- What can't be said of a mark.
local function like_a_mark(rule)
	--: is(rule, looks.Rule)
	for _, w in ipairs({ rule, unpack(rule.when or {}) }) do
		w.across, w.down, w.before, w.after, w.top, w.bottom, w.least_w, w.most_w, w.least_h = nil, nil, nil, nil, nil, nil, nil, nil, nil
	end
	for _, w in ipairs(rule.when or {}) do
		if not w.within then w.active, w.open, w.off = nil, nil, nil end
	end
end

-- One of the kinds that came later. The same as in any_thing holds for what is as wide as a field.
function any_other(made, path, around, deep)
	--: is(made, Made)
	--: is(path, String)
	--: is(around, List(String))
	--: is(deep, Number)
	local which = random(9)
	if deep < 3 and (which == 9 or not made.fields and (which == 2 or which == 5)) then which = 1 end
	if deep < 1 and which == 6 then which = 7 end
	local kind = ({ "check", "one_of", "choices", "link", "field", "unfold", "picture", "button", "plane" })[which] or ""
	local key, states, picture, menu = name_for(made, kind), maybe(0.3) and { "warm" } or nil, maybe(0.5), maybe(0.5)
	path = path .. "/" .. key
	-- Only what has a picture is arranged by its rule.
	local names = kind == "check" and { "box", "text" } or picture and (kind == "button" and menu and { "picture", "text", "mark" } or (kind == "link" or kind == "button") and { "picture", "text" }) or nil
	local rule = any_rule(kind, around, names)
	only_tiles_that_agree(rule, false)
	made.sheet[key] = rule
	local function targets(at)
		--: is(at, String)
		for _, what in ipairs({ "hover", "press", "focus" }) do
			-- Browsers give a check the focus only when its label is let go.
			if what ~= "press" or kind ~= "check" then made.targets[#made.targets + 1] = { does = what, path = at, id = key } end
		end
	end
	--: is_function(targets, { String }, {})
	if kind == "check" then
		targets(path)
		return { kind = "check", key = key, look = rule, states = states, text = some(8), checked = ({ "true", "false", "mixed" })[random(3)] or "", set = nothing }
	elseif kind == "one_of" or kind == "choices" then
		local source, spread = count_source({ "one", "two of them", "three" }), kind == "choices"
		if spread then rule.spread = true else
			if deep < 3 then like_a_field(rule) end
			-- A press opens the list, and a browser has it in a window of its own.
			made.targets[#made.targets + 1] = { does = maybe(0.5) and "hover" or "focus", path = path, id = key }
		end
		return { kind = "one_of", key = key, look = rule, states = states, label = key, source = source, value = maybe(0.8) and "two of them" or nil, set = nothing }
	elseif kind == "link" then
		targets(path)
		return { kind = "link", key = key, look = rule, states = states, text = some(4), picture = picture and "cat" or nil, to = "#" .. key }
	elseif kind == "field" then
		if deep < 3 then like_a_field(rule) end
		targets(path .. "/all/all/field")
		return { kind = "field", key = key, look = rule, states = states, label = key,
			field = made.kept:field(key, { text = "abc\ndef", now_ms = function() return 0 end, multiline = true }) }
	elseif kind == "unfold" then
		local inner = { key, "unfold" }
		--: is(inner, List(String))
		for _, one in ipairs(around) do inner[#inner + 1] = one end
		targets(path .. "/summary")
		return { kind = "unfold", key = key, look = rule, states = states, text = some(3), open = maybe(0.7), set = nothing, inside = any_thing(made, path, inner, deep - 1) }
	elseif kind == "plane" then
		for _, one in ipairs({ rule, unpack(rule.when or {}) }) do one.across, one.down, one.before, one.after, one.top, one.bottom = nil, nil, nil, nil, nil, nil end
		targets(path .. "/all")
		-- As flat as the picture that stands for all.
		local w, marks = random(4, 200) * 5, {}
		--: is(marks, List(planes.Mark))
		for i = 1, maybe(0.5) and random(3) or 0 do
			local name, inner = name_for(made, "mark"), { key, "plane" }
			--: is(inner, List(String))
			for _, one in ipairs(around) do inner[#inner + 1] = one end
			local own = any_rule("mark", inner, nil)
			like_a_mark(own)
			made.sheet[name] = own
			marks[i] = { key = name, look = own, states = maybe(0.3) and { "warm" } or nil, x = random(0, w - 4), y = random(0, w / 5), w = random(1, w / 4), h = random(1, w / 4) }
			for _, what in ipairs({ "hover", "press" }) do made.targets[#made.targets + 1] = { does = what, path = path .. "/all/all/" .. name, id = key .. "/" .. name } end
		end
		return { kind = "plane", key = key, look = rule, states = states, label = key, w = w, h = w * 3 / 5, picture = maybe(0.7) and "cat" or nil, plane = made.kept:plane(key), marks = marks }
	elseif kind == "picture" then return { kind = "picture", key = key, look = rule, states = states, picture = "cat", label = key } end
	targets(path)
	return { kind = "button", key = key, look = rule, states = states, text = some(3), picture = picture and "cat" or nil,
		menu = menu and function() return { { key = "one", text = "One", press = nothing } } end or nil, press = nothing }
end
--: is_function(any_other, { Made, String, List(String), Number }, { things.Thing })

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
		list = lists.new({ name = "Rows", source = source, asked = made.kept:asking():of(source), choice = choice, open = nothing })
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
		for_firefox = kind == "firefox"
		local made = { fields = kind == "chromium", sheet = {}, targets = {}, count = 0, kept = kept }
		--: is(made, Made)
		local top, sheet = {}, made.sheet
		--: is(top, List(things.Thing))
		for i = 1, random(1, 4) do top[i] = any_thing(made, "", {}, 3) end
		local main = maybe(0.7) and any_table(made) or any_thing(made, "/main/all/all", {}, 3)
		local side = nil
		--: is(side, Optional(things.Group))
		local fills = false
		if main.kind == "plane" then fills = true elseif main.kind == "field" then fills = main.field.on.multiline else fills = false end
		if fills then
			local beside = {}
			--: is(beside, List(things.Thing))
			for i = 1, random(1, 5) do beside[i] = any_thing(made, "/side/all/all/beside", { "beside" }, 2) end
			side = { kind = "group", key = "beside", children = beside }
		end
		for _, one in ipairs({ "heading", "text", "button", "field", "group", "row", "cell", "check", "box", "one_of", "choices", "link", "unfold", "summary", "picture", "plane", "mark" }) do
			if maybe(0.4) then
				local rule = any_rule(one, {}, nil)
				if one == "mark" then like_a_mark(rule) end
				-- What holds for each of a kind has no lengths of its own that would stand in the way of all others.
				rule.least_w, rule.most_w = nil, nil
				if one == "plane" then
					for _, w in ipairs({ rule, unpack(rule.when or {}) }) do w.across, w.down, w.before, w.after, w.top, w.bottom = nil, nil, nil, nil, nil, nil end
				end
				if one == "group" then
					for _, w in ipairs(rule.when or {}) do w.most_w = nil end
				end
				if one == "field" or one == "one_of" then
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
		return { title = "Random", look = sheet, top = top, main = main, side = side }, made.targets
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
				local program = support.example("songs")({ person = persons.new(fonts, 1, false), count = 14, now_ms = function() return 0 end,
					open = function(one) view = one.view end })
				local on = view or error("no window", 0)
				on:show_as(form)
				if state ~= "as it begins" then
					on.songs.rename("s7", "A rather long title that somebody gave to this song", function() end)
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

local function control_cases()
	local cases = {}
	--: is(cases, List(Case))
	local menu, focus = { does = "click", path = "/actions/file", id = "file" }, { does = "focus", path = "/actions/wrap", id = "wrap" }
	--: is(menu, Act)
	--: is(focus, Act)
	for i, name in ipairs({ "as they begin", "with a menu", "with the focus on a check" }) do
		cases[#cases + 1] = { name = "controls " .. name, sizes = { 390, 640, 900 }, high = 600, act = i == 2 and menu or i == 3 and focus or nil, page = function()
			local program = support.example("controls")
			return program({ person = persons.new(fonts, 1, false), now_ms = function() return 0 end }).page()
		end }
	end
	return cases
end
--: is_function(control_cases, {}, { List(Case) })

-- The arrow of a button that is too narrow for it, over the field beside it: what is pressed there is the field.
local function arrow_cases()
	return { { name = "a field below an arrow", sizes = { 640 }, high = 600, act = { does = "press", path = "/beside/field/field", id = "field" }, page = function(kept)
		local sheet = plain()
		sheet.beside = { lay = { kind = "places", gap = 0, columns = { { kind = "fixed", size = 6 }, { kind = "fixed", size = 2 } }, lines = { { "push", "name" } } } }
		-- So that the arrow is in the middle of the field.
		sheet.push, sheet.name = { across = 2.75 }, { across = 0, when = { { active = true, fill = color(0x803020) } } }
		looks.sheet(sheet)
		return { title = "Arrow", look = sheet, top = { { kind = "group", key = "beside", look = sheet.beside, children = {
			{ kind = "button", key = "push", look = sheet.push, text = "sunrises", menu = function() return { { key = "one", text = "One", press = nothing } } end },
			{ kind = "field", key = "field", look = sheet.name, label = "Name", field = kept:field("name", { text = "", now_ms = function() return 0 end }) },
		} } }, main = { kind = "text", key = "main", text = "Main" } }
	end } }
end
--: is_function(arrow_cases, {}, { List(Case) })

-- What is drawn ---------------------------------------------------------------------------------------

local RED, BLUE, HALF, SHADE_OF = looks.color("red", 0xffd03020), looks.color("blue", 0xff3060c0), looks.color("half", 0x8020a050), looks.color("shade", 0x99000000)
local STOPS = { { at = 0, color = RED }, { at = 0.3, color = HALF }, { at = 1, color = BLUE } }
--: is(STOPS, List(looks.Stop))
local TWO = { { at = 0, color = RED }, { at = 0.1, color = BLUE } }
--: is(TWO, List(looks.Stop))
local DIAGONAL = { kind = "linear", angle = 45, stops = STOPS }
--: is(DIAGONAL, looks.Layer)
local FAINT = { kind = "linear", angle = 90, stops = { { at = 0, color = HALF }, { at = 1, color = looks.NONE } } }
--: is(FAINT, looks.Layer)

--: Drawn = { name = String, says = looks.Rule }
local PAINTS = {
	{ name = "a gradient", says = { behind = { DIAGONAL } } },
	{ name = "a gradient in round corners with a line", says = { behind = { DIAGONAL }, round = 0.75, line = BLUE } },
	{ name = "stripes", says = { behind = { { kind = "linear", angle = 120, stops = TWO, repeats = true } } } },
	{ name = "a gradient from the middle", says = { behind = { { kind = "radial", x = 0.3, y = 0.6, rx = 0.5, ry = 0.7, stops = STOPS } } } },
	{ name = "rings", says = { behind = { { kind = "radial", x = 0.5, y = 0.5, rx = 0.6, ry = 1.2, stops = { { at = 0, color = RED }, { at = 0.4, color = BLUE } }, repeats = true } } } },
	{ name = "a gradient around", says = { behind = { { kind = "conic", x = 0.4, y = 0.5, angle = 30, stops = STOPS } } } },
	{ name = "a whole picture", says = { behind = { { kind = "picture", picture = "cat", mode = "fit" } } } },
	{ name = "a picture that fills", says = { most_w = 6, behind = { { kind = "picture", picture = "cat", mode = "cover" } } } },
	{ name = "a picture as tiles", says = { behind = { { kind = "picture", picture = "cat", mode = "tile" } } } },
	{ name = "a picture as large tiles", says = { behind = { { kind = "picture", picture = "cat", mode = "tile", wide = 4 } }, round = 1 } },
	{ name = "two over a color", says = { fill = BLUE, behind = { { kind = "picture", picture = "cat", mode = "tile" }, FAINT } } },
	{ name = "a frame", says = { behind = { { kind = "picture", picture = "cat", mode = "nine_patch", insets = { 6, 8, 6, 8 }, sides = { 0.375, 0.5, 0.375, 0.5 } } } } },
	{ name = "a frame with repeated sides", says = { behind = { { kind = "picture", picture = "cat", mode = "tiled_nine_patch", insets = { 6, 8, 6, 8 }, sides = { 0.375, 0.5, 0.375, 0.5 } } } } },
	{ name = "a frame over a shadow inside", says = { behind = { { kind = "picture", picture = "cat", mode = "nine_patch", insets = { 6, 8, 6, 8 }, sides = { 0.375, 0.5, 0.375, 0.5 } } },
		shadows = { { x = 0, y = 0.5, blur = 1, color = SHADE_OF, inside = true } } } },
	{ name = "something in front", says = { front = { FAINT } } },
	{ name = "something in front within a line", says = { front = { DIAGONAL }, line = RED, round = 0.5 } },
	{ name = "a shadow", says = { shadows = { { x = 0.25, y = 0.25, blur = 0.75, color = SHADE_OF } } } },
	{ name = "a hard shadow", says = { shadows = { { x = 0.25, y = 0.25, blur = 0, spread = 0.125, color = SHADE_OF } }, round = 0.5 } },
	{ name = "a shadow inside", says = { shadows = { { x = 0, y = 0.125, blur = 0.75, color = SHADE_OF, inside = true } }, round = 0.5, line = RED } },
	{ name = "two shadows", says = { shadows = { { x = 0, y = 0, blur = 1, color = RED }, { x = 0.25, y = 0.25, blur = 0, color = BLUE } } } },
	{ name = "solid", says = { solid = 0.4 } }, { name = "turned", says = { turned = 12 } }, { name = "scaled down", says = { scaled = 0.75 } },
	{ name = "scaled up and turned", says = { scaled = 1.25, turned = -20 } }, { name = "multiplied", says = { blend = "multiply" } },
	{ name = "blended by difference", says = { blend = "difference" } }, { name = "blended as a color", says = { blend = "color" } },
	{ name = "cut round", says = { cut = { kind = "round", round = 1 } } }, { name = "cut to an ellipse", says = { cut = { kind = "ellipse" } } },
	{ name = "cut to points", says = { cut = { kind = "points", points = { { 0, 0 }, { 1, 0.25 }, { 0.75, 1 }, { 0.1, 0.8 } } }, shadows = { { x = 0, y = 0, blur = 0.5, color = SHADE_OF } } } },
}
--: is(PAINTS, List(Drawn))
-- For all kinds; what one of them can't have is left out.
local SEVERAL = {
	{ name = "a shadow", says = { round = 0.5, shadows = { { x = 0.125, y = 0.125, blur = 0.5, color = SHADE_OF } } } },
	{ name = "things behind", says = { behind = { { kind = "picture", picture = "cat", mode = "tile" }, FAINT }, round = 0.5, shadows = { { x = 0.125, y = 0.125, blur = 0.5, color = SHADE_OF } } } },
	{ name = "a frame", says = { behind = { { kind = "picture", picture = "cat", mode = "nine_patch", insets = { 6, 8, 6, 8 }, sides = { 0.25, 0.25, 0.25, 0.25 } } } } },
	{ name = "something in front", says = { front = { FAINT }, line = RED } },
	{ name = "a ring", says = { ring = RED, round = 0.5 } },
	{ name = "a ring below something in front", says = { ring = RED, front = { DIAGONAL } } },
	{ name = "turned and translucent", says = { turned = 5, solid = 0.6, scaled = 0.9 } },
	{ name = "cut and blended", says = { cut = { kind = "ellipse" }, blend = "multiply", most_w = 8 } },
}
--: is(SEVERAL, List(Drawn))

-- What a letter looks like is another matter in each program, so there are none to be seen.
local function unwritten(sheet)
	--: is(sheet, looks.Sheet)
	for _, rule in pairs(sheet) do
		rule.color = nil
		for _, w in ipairs(rule.when or {}) do w.color = nil end
	end
	local page = sheet.page
	if page then page.color = looks.NONE end
	return sheet
end
--: is_function(unwritten, { looks.Sheet }, { looks.Sheet })

local function paint_cases()
	local cases = {}
	--: is(cases, List(Case))
	local function add(drawn, name, kind, other)
		--: is(drawn, Drawn)
		--: is(name, String)
		--: is(kind, String)
		--: is(other, Boolean)
		local sheet = unwritten(other and plain_others() or plain())
		sheet[name] = looks.over(sheet[name], drawn.says)
		looks.sheet(sheet)
		if not attempt(function()
			looks.check(kind, sheet[name] or {})
			if kind == "table" and not other then looks.check("main", sheet[name] or {}) end
			return true
		end) then return end

		cases[#cases + 1] = { name = drawn.name .. " of " .. name .. (other and " among others" or ""), sizes = { 480 }, high = other and 1500 or 700, painted = true,
			act = (name == "menu" or name == "item") and PRESSED_MENU or name == "ask" and PRESSED_ASK or nil,
			page = function(kept) return (other and others or sample)(sheet, kept) end }
	end
	--: is_function(add, { Drawn, String, String, Boolean }, {})
	for _, drawn in ipairs(PAINTS) do
		add(drawn, "frame", "group", false)
		add(drawn, "push", "button", false)
	end
	-- What somebody draws on a plane, as a look says it and as it is if none does.
	local ITS = { line = RED, round = 0.5, fill = HALF }
	--: is(ITS, looks.Rule)
	for name, own in pairs({ ["a look of its own"] = ITS, ["no look"] = false }) do
		local sheet = looks.sheet({ page = { fill = color(0xe0e8f0) }, plane = { fill = color(0xc8d8f8) }, mark = { line = RED, fill = color(0xf0c8a8) }, draft = own or nil })
		cases[#cases + 1] = { name = "an area with " .. name, sizes = { 480 }, high = 500, painted = true, page = function(kept)
			local plane = kept:plane("map")
			plane:give(nothing, { x = 60, y = 50, w = 120, h = 77 })
			-- There is no focus here.
			plane.asks = false
			return { title = "Drawing", look = sheet, top = {}, main = { kind = "plane", key = "map", label = "Map", w = 400, h = 240, picture = "cat", plane = plane,
				marks = { { key = "one", x = 20, y = 30, w = 120, h = 90 } } } }
		end }
	end
	for _, drawn in ipairs(SEVERAL) do
		for name, kind in pairs({ page = "page", top = "top", words = "text", field = "field", rows = "table", line = "row", first = "cell" }) do add(drawn, name, kind, false) end
		for name, kind in pairs({ seen = "picture", link_to = "link", tick = "check", box = "box", pick = "one_of", beside = "choices", more = "unfold", summary = "summary",
			area = "field", map = "plane", spot = "mark", ask = "dialog", menu = "menu", item = "item", rows = "table", line = "row", first = "cell" }) do add(drawn, name, kind, true) end
	end
	return cases
end
--: is_function(paint_cases, {}, { List(Case) })

-- What the page and its top say about what is behind them, each not at all, always, or in a window that is wide enough.
local function top_cases()
	local cases, ways, ENOUGH = {}, { "never", "always", "if wide" }, 25
	--: is(cases, List(Case))
	local function say(rule, way, says)
		--: is(rule, looks.Rule)
		--: is(way, String)
		--: is(says, looks.Rule)
		if way == "always" then return looks.over(rule, says) end
		if way == "never" then return rule end
		local new, when, w = looks.over(rule, nil), {}, looks.words(says)
		--: is(when, List(looks.When))
		for i, old in ipairs(rule.when or {}) do when[i] = old end
		w.above = ENOUGH
		when[#when + 1], new.when = w, when
		return new
	end
	--: is_function(say, { looks.Rule, String, looks.Rule }, { looks.Rule })
	for _, page in ipairs({ "always", "if wide" }) do
		for _, fill in ipairs(ways) do
			for _, behind in ipairs(ways) do
				cases[#cases + 1] = { name = ("page %s, fill of the top %s, picture of the top %s"):format(page, fill, behind), sizes = { 340, 480 }, high = 700, painted = true,
					page = function(kept)
						local sheet = unwritten(plain())
						sheet.page = say(sheet.page or {}, page, { behind = { DIAGONAL } })
						-- With room around what is in it, or nothing of it would be seen.
						sheet.top = say(say({ across = 3, down = 2 }, fill, { fill = color(0xe0e0e0) }), behind, { behind = { { kind = "picture", picture = "cat", mode = "fit" } } })
						return sample(sheet, kept)
					end }
			end
		end
	end
	-- Beside it and at its corners the page is seen, and not what sticks out of main.
	local narrow = unwritten(plain())
	narrow.page, narrow.top = { fill = color(0xffffff), behind = { DIAGONAL } }, { most_w = 15, round = 1.5, fill = color(0xe0e0e0) }
	narrow.line = looks.over(narrow.line, { turned = 20, scaled = 1.25 })
	looks.sheet(narrow)
	cases[#cases + 1] = { name = "a narrow top with round corners", sizes = { 480 }, high = 700, painted = true, some = 1000, page = function(kept) return sample(narrow, kept) end }
	return cases
end
--: is_function(top_cases, {}, { List(Case) })

-- What stands beside a main that fills the page, and below it in a narrow one.
local function side_cases()
	local cases = {}
	--: is(cases, List(Case))
	for _, long in ipairs({ false, true }) do
		for _, main in ipairs({ "plane", "field" }) do
			cases[#cases + 1] = { name = ("%s beside a %s"):format(long and "much" or "little", main), sizes = { 390, 640, 767, 768, 1000 }, high = 600, painted = true, page = function(kept)
				local sheet = unwritten(plain())
				sheet.beside = { fill = color(0xdbe7ff), line = RED, across = 1, down = 0.5, lay = { kind = "down", gap = 0.5 } }
				-- With room beside it, so that the page is seen there.
				sheet.top = { most_w = 30, fill = HALF, down = 0.5 }
				looks.sheet(sheet)
				local all = sample(sheet, kept)
				local children = {}
				--: is(children, List(things.Thing))
				for i = 1, long and 40 or 2 do
					children[i] = { kind = "group", key = ("part %d"):format(i), children = { { kind = "text", key = "words", text = ("Some words. "):rep(i % 9 + 1) },
						{ kind = "button", key = "press", text = ("Press %d"):format(i), press = nothing } } }
				end
				all.side = { kind = "group", key = "beside", look = sheet.beside, children = children }
				if main == "plane" then all.main = { kind = "plane", key = "map", label = "Map", w = 400, h = 640, picture = "cat", plane = kept:plane("map") }
				else all.main = { kind = "field", key = "writing", label = "Writing", field = kept:field("writing", { text = ("Many more words. "):rep(4), multiline = true, now_ms = function() return 0 end }) } end
				return all
			end }
		end
	end
	return cases
end
--: is_function(side_cases, {}, { List(Case) })

-- Those that are compared by themselves only. Whether half a tile more is one more hangs by a hair, and so does where each of
-- many thin rings goes. Browsers smooth what they enlarge without what of the picture is cut off. Firefox doesn't smooth where one tile meets the next, and lets a turned shadow shine through where two
-- parts of a box over it meet.
local BY_A_HAIR = { ["a frame with repeated sides"] = true, rings = true, ["a picture as large tiles"] = true, ["two shadows"] = true,
	["a picture that fills"] = true }
--: is(BY_A_HAIR, Map(String, Boolean))

local function put_paint(rule, from)
	--: is(rule, looks.Rule)
	--: is(from, looks.Rule)
	rule.behind, rule.front, rule.shadows, rule.fill, rule.line, rule.round = from.behind, from.front, from.shadows, from.fill, from.line, from.round
	rule.solid, rule.turned, rule.scaled, rule.blend, rule.cut, rule.most_w = from.solid, from.turned, from.scaled, from.blend, from.cut, from.most_w
end
--: is_function(put_paint, { looks.Rule, looks.Rule }, {})

-- A random description whose rules say some of PAINTS as well, always or on a condition.
local function drawn_case(kind, seed)
	--: is(kind, String)
	--: is(seed, Number)
	local case = random_case(kind, seed)
	local function make(kept)
		--: is(kept, keeping.Kept)
		local page = case.page(kept)
		local sheet, names = page.look, {}
		--: is(names, List(String))
		for name in pairs(sheet) do names[#names + 1] = name end
		table.sort(names)
		seeded(seed)
		-- Pixels of thin lines are covered in part where they are scaled or stand on a slope, and each program does that in
		-- its own way.
		for _, rule in pairs(sheet) do
			rule.line = nil
			for _, w in ipairs(rule.when or {}) do w.line = nil end
		end
		for _, name in ipairs(names) do
			local rule, one = sheet[name], PAINTS[random(#PAINTS)]
			if one and BY_A_HAIR[one.name] then one = nil end
			if rule and one and maybe(0.4) then
				local before, whens = looks.over(rule, nil), rule.when
				if maybe(0.3) then
					local when, w = {}, looks.words(one.says)
					--: is(when, List(looks.When))
					for i, old in ipairs(whens or {}) do when[i] = old end
					if maybe(0.5) then w.state = "warm" else w.above = 30 end
					when[#when + 1], rule.when = w, when
				else put_paint(rule, looks.over(rule, one.says)) end
				rule.line = nil
				-- What this kind can't look like stays out.
				if not attempt(function() return pages.css(page, cat) end) then
					put_paint(rule, before)
					rule.when = whens
				end
			end
		end
		unwritten(sheet)
		return page
	end
	--: is_function(make, { keeping.Kept }, { things.Page })
	return { name = "drawn with seed " .. seed, act = case.act, sizes = { 640 }, painted = true, some = 6000, page = make }
end
--: is_function(drawn_case, { String, Number }, { Case })

-- Each heavier than the one before, and one that is only so on a condition.
local function weight_cases()
	local cases = {}
	--: is(cases, List(Case))
	local sheet = { page = { size = 3, fill = looks.color("white", 0xffffffff) }, thin = { weight = 100 }, usual = {}, bold = { weight = 700 }, black = { weight = 900 },
		sometimes = { weight = 200, when = { { below = 30, weight = 800 } } } }
	--: is(sheet, looks.Sheet)
	looks.sheet(sheet)
	cases[1] = { name = "weights", sizes = { 390, 640 }, high = 400, painted = true, weighted = true, page = function()
		local children = {}
		--: is(children, List(things.Thing))
		for i, name in ipairs({ "thin", "usual", "bold", "black", "sometimes" }) do
			local one = { kind = "text", key = name, look = sheet[name], text = "IIII" }
			--: is(one, things.Text)
			children[i] = one
		end
		return { title = "Weights", look = sheet, top = {}, main = { kind = "group", key = "all", children = children } }
	end }
	return cases
end
--: is_function(weight_cases, {}, { List(Case) })

-- What comes later has its look already, if its rule says for which kind it is.
function M.the_look_of_what_comes_later()
	local sheet = plain()
	sheet.later = { of = "text", fill = color(0x123456) }
	if not pages.css(sample(looks.sheet(sheet), keeping.new())):find(".later {", 1, true) then error("it isn't in the style sheet", 0) end
end

local PARTS = 4
local count, first = support.setting("PAGES", 30), support.setting("SEED", 1)
for _, kind in ipairs({ "chromium", "firefox" }) do
	M["what_is_drawn_in_" .. kind] = function()
		local all = paint_cases()
		-- Not all at once, as each keeps a picture until the browser has its own.
		for at = 1, #all, 70 do
			local some = {}
			--: is(some, List(Case))
			for i = at, math.min(#all, at + 69) do some[#some + 1] = all[i] end
			check(kind, some)
		end
	end
	M["what_is_said_in_" .. kind] = function()
		local cases, there = song_cases(), {}
		--: is(there, Map(String, Boolean))
		for _, case in ipairs(control_cases()) do cases[#cases + 1] = case end
		for _, case in ipairs(other_cases()) do
			-- They only look different, but for what is open.
			local open = case.act and case.act.path or ""
			if not there[open] then cases[#cases + 1] = case end
			there[open] = true
		end
		for _, case in ipairs(side_cases()) do cases[#cases + 1] = case end
		for _, case in ipairs(cases) do case.said, case.sizes = true, { 640 } end
		check(kind, cases)
	end
	M["weights_in_" .. kind] = function() check(kind, weight_cases()) end
	M["the_controls_in_" .. kind] = function() check(kind, control_cases()) end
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
	M["each_word_of_others_in_" .. kind] = function() check(kind, other_cases()) end
	M["each_condition_in_" .. kind] = function() check(kind, condition_cases(kind, CONDITIONS)) end
	M["each_condition_of_others_in_" .. kind] = function() check(kind, condition_cases(kind, OTHER_CONDITIONS)) end
	M["a_rule_over_a_kind_in_" .. kind] = function() check(kind, over_cases()) end
	M["the_focus_in_" .. kind] = function() check(kind, focus_cases()) end
	M["beside_main_in_" .. kind] = function() check(kind, side_cases()) end
	M["behind_the_top_in_" .. kind] = function() check(kind, top_cases()) end
	M["an_arrow_over_a_field_in_" .. kind] = function() check(kind, arrow_cases()) end
	M["random_drawn_in_" .. kind] = function()
		local cases = {}
		--: is(cases, List(Case))
		for i = 1, count do cases[i] = drawn_case(kind, first + i - 1) end
		check(kind, cases)
	end
	M["large_text_in_" .. kind] = function()
		local cases = song_cases()
		for _, more in ipairs({ control_cases(), other_cases() }) do
			for _, case in ipairs(more) do cases[#cases + 1] = case end
		end
		check(kind, cases, 1.5)
	end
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
