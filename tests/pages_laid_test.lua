-- Where lua/pages/laid.lua puts everything, against where a browser does with the same fonts: fixed pages, and random ones.
--
-- DEJAVU_FONTS says where the fonts are (tests/servers), CHROMIUM and BUN where the browser and what drives it are; without them this is skipped. PAGES: how many random ones (150); SEED: the first of
-- them (1). NEAR: how far something may be off, in pixels (1).
--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
local support = ...
local boxes = require("pages.boxes")
local display = require("draw.list")
local fonts = require("pages.fonts")
local formulas = require("pages.formulas")
local html = require("pages.html")
local inline = require("pages.inline")
local json = require("web.json")
local laid = require("pages.laid")
local outside = require("pages.outside")
local paint = require("pages.paint")
local raster = require("draw.raster")
local styles = require("pages.styles")
local system_fonts = require("text.system_fonts")
local tree = require("pages.tree")

local T = {}
local os_from = support.setting("FROM", 0) == 1 and support.root .. "/../pages-work/from.txt" or nil
local os_page = support.setting("ONE", 0) == 1 and support.read(support.root .. "/../pages-work/page.html") or nil

-- For the random pages, each has the letters of Arabic, as browsers have ways of their own to find another font.
local PLAIN = { serif = "DejaVu Serif", ["sans-serif"] = "DejaVu Sans", monospace = "DejaVu Sans Mono" }
local ARABIC = { serif = "DejaVu Sans", ["sans-serif"] = "DejaVu Sans Condensed", monospace = "DejaVu Sans Mono" }

local function fonts_in(directory, families)
	local system = system_fonts({ hb = support.hb, memory = support.memory, files = support.files,
		config = { dirs = { support.files.realpath(directory), support.root .. "/data/fonts" }, accept_filename = function() return true end, accept = function() return true end } })
	local all = support.fonts("C", { database = system.database, preferred = function() return {} end })
	local generic = {}
	for name, own in pairs(families) do generic[name] = { own } end
	return all, fonts.new(all, { system = system, generic = generic, last = assert(all.face(support.BUNDLED)) })
end

-- What <directory>/fonts.conf says, so that the browser has these fonts only.
local function configured(directory, cache, families)
	local out = { '<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd"><fontconfig><dir>' .. directory .. "</dir><dir>" .. support.root .. "/data/fonts</dir><cachedir>" .. cache .. "</cachedir>" }
	local others = { serif = { "serif", "Times New Roman" }, ["sans-serif"] = { "sans-serif", "Arial", "system-ui" }, monospace = { "monospace", "Monospace" } }
	for family, own in pairs(families) do
		for _, name in ipairs(others[family]) do
			out[#out + 1] = ('<match target="pattern"><test name="family"><string>%s</string></test><edit name="family" mode="assign" binding="same"><string>%s</string></edit></match>'):format(name, own)
		end
	end
	return table.concat(out) .. "</fontconfig>"
end

local function laid_out(source, width, all, own_fonts)
	local page = html.read(source)
	local zero = function(families, size) return own_fonts.of(families, 400, false).metrics(size or 1000).zero / (size or 1000) end
	local setting = { w = width, h = 600, screen_w = 1920, screen_h = 1080, density = 1, is_dark = false, text_px = 16, zero = zero }
	local sheets = styles.open(page, {})
	local styling = styles.at(sheets, setting)
	local marks = {}
	for _, item in ipairs(outside.of(page, sheets, { setting = setting, is_any_width = false, is_any_look = false }).items) do marks[#marks + 1] = item.what .. (item.why == "" and "" or " (" .. item.why .. ")") end
	local boxed = boxes.of(page, styling, {})
	local function formula(element, style)
		return formulas.laid(element, { fonts = function(weight, is_italic) return own_fonts.of({ "DejaVu Math TeX Gyre" }, weight, is_italic).list end, size = style.font_size })
	end
	local layer = laid.new(boxed, { fonts = own_fonts, is_old = page.quirks ~= "no", is_quirky = page.quirks == "quirks", picture = function(element)
		local w, h = (element.attributes.src or ""):match("width='(%d+)' height='(%d+)'")
		return w and { tonumber(w), tonumber(h) } or nil
	end, formula = formula })
	local flow = layer.flow(width, 600)
	return page, layer.whole(flow, width), marks, styling, formula
end

-- Everything with its place on the page: the boxes of each element, and the words.
local function places_of(whole)
	local elements, texts = {}, {}
	local function put(element, x, y, w, h)
		local list = elements[element] or {}
		elements[element] = list
		list[#list + 1] = { x, y, w, h }
	end
	local function walk(one, x, y)
		x, y = x + one.x, y + one.y
		if one.element then put(one.element, x, y, one.w, one.h) end
		local content = one.content
		if content and content.is == "lines" then
			local cx, cy = x + one.content_x, y + one.content_y
			if content.number > 0 then texts[#texts + 1] = { number = content.number, laid = content.laid, x = cx, y = cy } end
			for _, line in ipairs(content.laid.lines) do
				for _, box in ipairs(line.boxes) do if box.element then put(box.element, cx + box.x, cy + box.y, box.w, box.h) end end
				for _, bit in ipairs(line.atoms) do walk(content.atoms[bit], cx + bit.x, cy + bit.y) end
			end
		end
		for _, child in ipairs(one.children) do walk(child, x, y) end
	end
	walk(whole, 0, 0)
	return elements, texts
end

-- The words, by the element that they are in, each with its rectangles.
local function words_of(texts)
	table.sort(texts, function(a, b) return a.number < b.number end)
	local by_element = {}
	for _, text in ipairs(texts) do
		local letters = {}
		for _, line in ipairs(text.laid.lines) do
			for _, bit in ipairs(line.texts) do
				if bit.element then
					local metrics = bit.font.metrics(bit.size)
					for _, one in ipairs(inline.letters(bit)) do
						letters[#letters + 1] = { from = one.from, to = one.to, text = bit.para.text:sub(one.from - bit.para.start + 1, one.to - bit.para.start), x0 = text.x + one.x0, x1 = text.x + one.x1, y = text.y + bit.y - metrics.ascent,
							h = metrics.ascent + metrics.descent, element = bit.element }
					end
				end
			end
		end
		table.sort(letters, function(a, b) return a.from < b.from end)
		local word, before
		for _, one in ipairs(letters) do
			if one.text:find("^[ \t\n]") then word = nil
			else
				if not word or before.element ~= one.element or before.to ~= one.from then
					word = { text = "", rects = {} }
					local list = by_element[one.element] or {}
					by_element[one.element] = list
					list[#list + 1] = word
				end
				word.text = word.text .. one.text
				local rect = word.rects[#word.rects]
				if rect and math.abs(rect[2] - one.y) < 0.1 and (math.abs(rect[1] + rect[3] - one.x0) < 0.05 or math.abs(one.x1 - rect[1]) < 0.05) then
					local x0, x1 = math.min(rect[1], one.x0), math.max(rect[1] + rect[3], one.x1)
					rect[1], rect[3] = x0, x1 - x0
				else word.rects[#word.rects + 1] = { one.x0, one.y, one.x1 - one.x0, one.h } end
			end
			before = one
		end
	end
	return by_element
end

local function written(rect) return ("%.2f %.2f %.2fx%.2f"):format(rect[1], rect[2], rect[3], rect[4]) end

local function around(rects)
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, one in ipairs(rects) do x0, y0, x1, y1 = math.min(x0, one[1]), math.min(y0, one[2]), math.max(x1, one[1] + one[3]), math.max(y1, one[2] + one[4]) end
	return { x0, y0, x1 - x0, y1 - y0 }
end

local NEAR = support.setting("NEAR", 1)
local function is_near(a, b)
	return math.abs(a[1] - b[1]) <= NEAR and math.abs(a[2] - b[2]) <= NEAR and math.abs(a[1] + a[3] - b[1] - b[3]) <= NEAR and math.abs(a[2] + a[4] - b[2] - b[4]) <= NEAR
end

local HIDDEN = { head = true, script = true, style = true, svg = true, math = true, select = true, textarea = true }
local function is_hidden(element)
	while element do
		if HIDDEN[element.name] then return true end
		element = element.parent
	end
	return false
end

-- What differs, as text.
local function compared(source, width, theirs, all, own_fonts)
	local page, whole, marks = laid_out(source, width, all, own_fonts)
	local elements, texts = places_of(whole)
	local words = words_of(texts)
	local out, count = {}, 0
	local function differ(text)
		count = count + 1
		if #out < 12 then out[#out + 1] = text end
	end
	local at = 1
	local function next_word(node_text, element)
		for text in node_text:gmatch("[^ \t\r\n\f]+") do
			local list = words[element]
			local own = list and list[1]
			local want = theirs.words[at]
			local is_there = want and want[1] == text
			if is_there then at = at + 1 end
			if own then table.remove(list, 1) end
			local is_seen = is_there and #want > 1
			if is_seen and not own then differ(("%q in <%s> isn't there"):format(text, element.name))
			elseif own and is_seen then
				local rects = {}
				for k = 2, #want do rects[#rects + 1] = want[k] end
				local a, b = around(own.rects), around(rects)
				if b[3] > 0 and not is_near(a, b) then differ(("%q in <%s>: %s and not %s"):format(text, element.name, written(a), written(b))) end
			elseif own then differ(("%q in <%s> is there"):format(text, element.name)) end
		end
	end
	local every = tree.all(page.root)
	table.insert(every, 1, page.root)
	for i, element in ipairs(every) do
		local want, own = theirs.elements[i], elements[element]
		-- An old page is at least as high as the window, which is only to be seen by its background.
		local is_whole = page.quirks == "quirks" and (element.name == "html" or element.name == "body")
		if not want.is_missing and not is_whole and not is_hidden(element.parent) and element.name ~= "br" and element.name ~= "col" and element.name ~= "colgroup" then
			local real = {}
			for _, one in ipairs(want) do if one[3] > 0.01 and one[4] > 0.01 then real[#real + 1] = one end end
			local mine = {}
			for _, one in ipairs(own or {}) do if one[3] > 0.01 and one[4] > 0.01 then mine[#mine + 1] = one end end
			if #real > 0 and #mine == 0 then differ(("<%s> %d isn't there: %s"):format(element.name, i, written(around(real))))
			elseif #mine > 0 and #real == 0 then differ(("<%s> %d is there: %s"):format(element.name, i, written(around(mine))))
			elseif #real > 0 and not is_near(around(mine), around(real)) then differ(("<%s> %d: %s and not %s"):format(element.name, i, written(around(mine)), written(around(real)))) end
		end
	end
	local function walk(node)
		if node.is == "text" then
			if not is_hidden(node.parent) then next_word(node.text, node.parent) end
			return
		end
		for _, child in ipairs(node.nodes) do walk(child) end
	end
	walk(page.root)
	return count, out, marks
end

local function plain(value)
	if type(value) ~= "table" then return value end
	local out = { is_missing = value.is == "null" or nil }
	for key, one in pairs(value.items or value.fields or {}) do out[key] = plain(one) end
	return out
end

-- For each page: how many things are elsewhere, what they are, and what is outside of the subset.
-- pictures: called with each page's number and the browser's picture of it, if there are to be any.
local function compared_all(pages, families, pictures)
	local where = support.program("DEJAVU_FONTS", "", nil, nil) or support.skip("DEJAVU_FONTS doesn't say where the fonts are (tests/servers)")
	local browser, bun = support.program("CHROMIUM", "chromium"), support.program("BUN", "bun")
	if not browser or not bun then support.skip("no Chromium or no Bun") end
	local all, own_fonts = fonts_in(where, families)
	local directory = support.directory()
	directory.write("fonts.conf", configured(where, directory.path .. "/cache", families))
	local quoted = {}
	for i, one in ipairs(pages) do quoted[i] = '{"html":' .. json.text(one.html) .. ',"width":' .. one.width .. "}" end
	directory.write("pages.json", "[" .. table.concat(quoted, ",") .. "]")
	local went_well, printed = support.run(support.LONGEST, "env", "FONTCONFIG_FILE=" .. directory.path .. "/fonts.conf", bun, support.root .. "/tests/pages/placed.mjs", browser, directory.path, pictures and "pictures" or nil)
	local said = went_well and directory.read("places.json") or "[]"
	if pictures and went_well then for i in ipairs(pages) do pictures(i, directory.read(i .. ".png"), all, own_fonts) end end
	directory.remove()
	assert(went_well, printed)
	local theirs = plain(assert(json.read(said)))
	support.eq(#theirs, #pages, "the pages that Chromium read")
	local out = {}
	for i, one in ipairs(pages) do
		local count, list, marks = compared(one.html, one.width, theirs[i], all, own_fonts)
		out[i] = { count = count, list = list, marks = marks }
	end
	return out
end

-- All pages with one thing less.
local function smaller(source)
	local out, doctype = {}, source:match("^<![^>]*>") or ""
	local function try(change)
		local page = html.read(source)
		local every = tree.all(page.root)
		if change(every) then
			local text = doctype .. html.written(page.root):gsub("^<html><head></head>", ""):gsub("</body></html>$", "")
			if #text < #source then out[#out + 1] = text end
		end
	end
	local count = #tree.all(html.read(source).root)
	for i = 3, count do
		try(function(every) tree.remove(every[i]) return true end)
		try(function(every)
			local one = every[i]
			while one.nodes[1] do tree.insert(one.parent, one.nodes[1], one) end
			tree.remove(one)
			return true
		end)
		local style = tree.all(html.read(source).root)[i].attributes.style
		if style then
			local parts = {}
			for part in style:gmatch("[^;]+") do parts[#parts + 1] = part end
			for k = 1, #parts do
				try(function(every)
					local own = {}
					for j, part in ipairs(parts) do if j ~= k then own[#own + 1] = part end end
					every[i].attributes.style = #own > 0 and table.concat(own, ";") or nil
					return true
				end)
			end
		end
	end
	for i = 2, count do
		local nodes = #tree.all(html.read(source).root)[i].nodes
		for k = 1, nodes do
			for half = 1, 2 do
				try(function(every)
					local node = every[i].nodes[k]
					if node.is ~= "text" then return false end
					local words = {}
					for word in node.text:gmatch("%s*[^%s]+%s*") do words[#words + 1] = word end
					if #words < 2 then
						if half == 1 then return false end
						tree.remove(node)
						return true
					end
					local middle = math.floor(#words / 2)
					node.text = table.concat(words, "", half == 1 and 1 or middle + 1, half == 1 and middle or #words)
					return true
				end)
			end
		end
	end
	return out
end

local function shrunk(page, families)
	for _ = 1, 60 do
		local pages = {}
		for i, source in ipairs(smaller(page.html)) do pages[i] = { html = source, width = page.width } end
		if #pages == 0 then return page end
		local best
		for i, one in ipairs(compared_all(pages, families)) do
			if one.count > 0 and #one.marks == 0 and (not best or #pages[i].html < #best.html) then best = pages[i] end
		end
		if not best then return page end
		page = best
	end
	return page
end

-- For each page that is inside. is_outside: it may be outside, and then nothing is said of it. -> how many are inside
local function against_browser(pages, families)
	local wrong, bad, inside, out = 0, 0, 0, {}
	for i, one in ipairs(compared_all(pages, families)) do
		local page = pages[i]
		local count, list, marks = one.count, one.list, one.marks
		one = page
		assert(#marks == 0 or one.is_outside, "outside of the subset: " .. table.concat(marks, "; ") .. " in " .. one.html)
		if os_page then assert(#marks == 0, "outside: " .. table.concat(marks, "; ")) end
		if #marks == 0 then inside = inside + 1 else count = 0 end
		if count > 0 and support.setting("SHRINK", 0) > bad then
			one = shrunk(one, families)
			list = compared_all({ one }, families)[1].list
		end
		if count > 0 then
			wrong, bad = wrong + count, bad + 1
			if #out < support.setting("SHOWN", 5) then out[#out + 1] = ("%d places, %s:\n%s\n  %s"):format(count, one.name or "random " .. i, one.name and support.setting("SHOWN", 5) == 5 and "" or one.html, table.concat(list, "\n  ")) end
		end
	end
	assert(wrong == 0, ("%d of %d pages (%d are inside) have %d things in other places:\n%s"):format(bad, #pages, inside, wrong, table.concat(out, "\n\n")))
	return inside
end

local PAGES = {
	{ "headings and paragraphs", "<!doctype html><body><h1>One heading of it</h1><p>Some words <b>in bold</b> and <i>in italics</i>, <a href=x>a link</a>.</p><h2>Two</h2><p>More of it.</p><h3>Three</h3><h4>Four</h4><h5>Five</h5><h6>Six</h6><hr><p>x<sub>1</sub> and x<sup>2</sup> <small>small</small> <big>big</big></p>" },
	{ "lines", "<!doctype html><body><p style='width: 300px'>The quick brown fox jumps over the lazy dog, and <code>some code()</code> in between, which is as long as it takes to go around more than once.</p><p style='width: 300px; text-align: justify'>The quick brown fox jumps over the lazy dog, and it does so again and again, until there are lines enough.</p><p style='text-align: center'>In the middle<br>of it all<p align=right>right" },
	{ "lists", "<!doctype html><body><ul><li>one<li>two<ul><li>two and<li>a half</ul><li><p>three</p><p>and more</p></ul><ol start=9><li>nine<li>ten</ol><dl><dt>what<dd>that</dl><ul><li></ul>" },
	{ "items without a line of text at their beginning", "<!doctype html><body><ul><li><pre>code\nmore</pre><p>text</p><li><hr><li><p style='font-size: 8px'>small</p><li><h2>large</h2><li><div style='height: 5px'></div><p>later</p><li><ol><li><pre>x</pre></ol><li><div style='font-size: 9px; height: 30px'>small in a box</div><li><img style='display: block' src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='4' height='4'/>\"><li><ul><li></ul></ul><ul><li style='height: 40px'><pre>x</pre><li style='min-height: 9px'><hr></ul>" },
	{ "pictures in tables", "<!doctype html><body><table border=1><tr><td><img  src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"><td><p>x <img width=50 src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"> y<tr><td><img width=50% src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"><td><img style='min-width: 50%' src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"><img style='max-width: 50%' src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"></table>" },
	{ "an old page", "<p>first<table><td><p>in a cell</p><p>and more</p><td><p style='margin: 1em 0'>kept</p></table><p>after", is_old = true },
	{ "tables", "<!doctype html><body><table><tr><th>one<th>two and more<tr><td>a<td>b</table><table border=1 cellpadding=5><caption>What it is</caption><tr><td colspan=2>wide as it is<td rowspan=2>tall<br>a<br>b<br>c<tr><td>x<td>yy</table><table style='border-collapse: collapse; width: 60%'><tr><td style='border: 1px solid'>a<td style='border: 3px solid'>b b b b<tr><td style='border: 1px solid; vertical-align: bottom'>c<td>d<br>e</table>" },
	{ "code and quotes", "<!doctype html><body><pre>one\n  two\n\tthree\n</pre><blockquote><p>said <q>so</q></p><blockquote>deeper</blockquote></blockquote><p><kbd>k</kbd> <samp>s</samp> <var>v</var></p><pre><code>x = 1\ny = 2\n</code></pre>" },
	{ "boxes", "<!doctype html><style>.b { border: 2px solid; padding: 5px 10px; margin: 20px } .c { width: 50%; margin: 0 auto } .d { height: 50px }</style><body><div class=b><p>in it</p><div class='b c'>middle</div></div><div class='b d'>a<p>b</div><div style='background: red'><p>c</p></div><div class=b></div><div></div><p>e<span style='border: 1px solid; padding: 0 5px; margin: 0 7px'>edges all around</span>f" },
	{ "pictures", "<!doctype html><body><p>a <img src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='40' height='30'/>\"> b <img width=20 src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='40' height='30'/>\" style='vertical-align: middle'> c</p><img style='display: block; max-width: 50%; border: 1px solid' src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='900' height='300'/>\">" },
	{ "from right to left", "<!doctype html><body dir=rtl><p>שלום world עולם 123 (abc)</p><ul><li>אחד<li>שתיים</ul><table border=1><tr><td>א<td>ב ב</table><p>مرحبا بالعالم</p><p dir=ltr>left <bdi>שלום</bdi> again 12</p>" },
	{ "Chinese and Japanese", "<!doctype html><body style='font-family: \"M PLUS 1p\"'><p style='width: 200px'>日本語の文章は、どこでも行を分けることができる。「しかし」句読点は行の始めに来ない。English words も あります。</p><p style='width: 200px'>漢字" },
	{ "blocks in lines", "<!doctype html><body><p>a <span style='display: inline-block; width: 100px; border: 1px solid'>in a box of its own</span> b <span style='display: inline-block'><p>x</p>y</span></p><div>a <b>b<div>c</div>d</b> e</div>" },
}

function T.fixed_pages()
	local pages = {}
	if os_page then return against_browser({ { html = os_page, width = support.setting("WIDTH", 800), name = "this", is_outside = true } }, support.setting("ARABIC", 1) == 1 and ARABIC or PLAIN) end
	for _, one in ipairs(PAGES) do
		pages[#pages + 1] = { html = one[2], width = 800, name = one[1] }
		pages[#pages + 1] = { html = one[2], width = 250, name = one[1] .. ", narrow" }
	end
	against_browser(pages, PLAIN)
end

-- Always the same after the same seed (Park and Miller's).
local function random_from(seed)
	local state = seed % 2147483646 + 1
	return function(most)
		state = state * 48271 % 2147483647
		return state % most + 1
	end
end

local WORDS = { "a", "word", "and", "another", "one,", "that", "is", "extraordinarily", "long-winded", "(so", "it", "goes)", "on.", "fi", "AVAW", "12.5%", "naïve", "you—me", "http://x.org/a/b?c=d", "مرحبا", "سلام", "عربي", "&shy;", "un&shy;break&shy;able", "no&nbsp;break", "é", "&#8203;", "…", "<br>", "<wbr>", "\n", "\t", "  " }
local LENGTHS = { "0", "1px", "3px", "7.5px", "1em", "0.4em", "12px", "20px" }
local SIZES = { "50px", "120px", "50%", "90%", "10em", "auto", "auto", "auto" }
local EDGES = { "1px solid", "3px solid", "2px dotted", "0", "5px double red" }
-- For any element; for one that begins a block; for one in a line; for a table; for a cell.
local SAID = {
	any = { { "color", { "red", "#123" } }, { "background", { "#eee", "yellow" } }, { "font-size", { "12px", "20px", "1.3em", "small", "80%" } }, { "font-weight", { "bold", "normal" } }, { "font-style", { "italic" } }, { "font-family", { "monospace", "sans-serif", "serif" } },
		{ "line-height", { "1", "1.5", "30px", "normal", "120%", "0.8" } }, { "letter-spacing", { "2px", "-0.5px", "normal" } }, { "word-spacing", { "5px" } }, { "white-space", { "pre", "nowrap", "pre-wrap", "pre-line", "normal" } }, { "text-transform", { "uppercase", "capitalize" } },
		{ "overflow-wrap", { "break-word", "anywhere" } }, { "word-break", { "break-all" } }, { "direction", { "rtl", "ltr" } }, { "tab-size", { "4", "30px" } }, { "text-decoration", { "underline" } }, { "visibility", { "hidden" } } },
	block = { { "margin", LENGTHS }, { "margin-top", { "-5px", "30px" } }, { "margin-bottom", { "-3px", "2em" } }, { "margin-left", { "auto", "10%" } }, { "margin-right", { "auto", "30px" } }, { "padding", LENGTHS }, { "padding-left", LENGTHS }, { "border", EDGES }, { "border-top", EDGES }, { "width", SIZES }, { "height", { "40px", "100px", "auto" } },
		{ "min-width", { "200px", "0" } }, { "max-width", { "100px", "70%", "none" } }, { "min-height", { "50px" } }, { "max-height", { "30px" } }, { "box-sizing", { "border-box" } }, { "text-align", { "left", "right", "center", "justify", "start", "end" } }, { "text-indent", { "20px", "-10px", "10%" } }, { "overflow", { "hidden" } },
		{ "display", { "flow-root", "inline-block", "block" } }, { "vertical-align", { "top" } }, { "list-style-position", { "inside" } } },
	inline = { { "margin", LENGTHS }, { "padding", LENGTHS }, { "border", EDGES }, { "vertical-align", { "super", "sub", "middle", "top", "bottom", "text-top", "text-bottom", "5px", "-20%", "baseline" } }, { "display", { "inline-block", "inline", "inline-block", "block" } }, { "width", SIZES }, { "unicode-bidi", { "isolate" } } },
	table = { { "margin", { "0 auto", "10px", "0 0 0 auto" } }, { "width", { "50%", "100%", "300px", "auto", "10px" } }, { "border-collapse", { "collapse" } }, { "border-spacing", { "0", "5px 10px" } }, { "border", EDGES }, { "height", { "200px" } }, { "text-align", { "center" } } },
	cell = { { "padding", LENGTHS }, { "border", EDGES }, { "width", { "30%", "80px", "auto", "10%" } }, { "height", { "50px" } }, { "vertical-align", { "top", "middle", "bottom", "baseline" } }, { "text-align", { "right", "center" } }, { "white-space", { "nowrap" } }, { "background", { "#def" } } },
}

local function random_page(random)
	local function one_of(list) return list[random(#list)] end
	local function said(kinds)
		local out = {}
		for _ = 1, random(4) - 1 do
			local own = one_of(SAID[one_of(kinds)])
			out[#out + 1] = own[1] .. ": " .. one_of(own[2])
		end
		return #out > 0 and ' style="' .. table.concat(out, "; ") .. '"' or ""
	end
	local blocks
	-- For Arabic in italics, browsers have ways of their own to find a font.
	local is_italic = false
	local function text(deep)
		local out = {}
		for _ = 1, random(7) do
			local which = random(12)
			if which == 1 and deep > 0 then
				local name = one_of({ "b", "i", "span", "a href=x", "code", "small", "sup", "sub", "q", "u" })
				local outer = is_italic
				is_italic = is_italic or name == "i"
				out[#out + 1] = "<" .. name .. said({ "any", "inline" }) .. ">" .. text(deep - 1) .. "</" .. name:match("%a+") .. ">"
				is_italic = outer
			elseif which == 2 and deep > 0 and random(3) == 1 then out[#out + 1] = "<span style='display: inline-block'>" .. blocks(deep - 1) .. "</span>"
			else
				local word = one_of(WORDS)
				out[#out + 1] = is_italic and word:find("[\216-\219]") and "word" or word
			end
			if random(5) > 1 then out[#out + 1] = " " end
		end
		return table.concat(out)
	end
	local function rows(deep)
		local out = {}
		for _ = 1, random(3) do
			out[#out + 1] = "<tr" .. (random(6) == 1 and said({ "any" }) or "") .. ">"
			for _ = 1, random(4) do
				out[#out + 1] = "<" .. one_of({ "td", "td", "th" }) .. (random(6) == 1 and " colspan=" .. random(3) or "") .. (random(6) == 1 and " rowspan=" .. random(3) or "") .. (random(2) == 1 and said({ "cell", "cell", "any" }) or "") .. ">" .. (random(6) == 1 and blocks(deep - 1) or text(1))
			end
		end
		return table.concat(out)
	end
	function blocks(deep)
		local out = {}
		for _ = 1, random(4) do
			local which = random(14)
			if which <= 5 then
				local name = one_of({ "p", "p", "h2", "h4", "pre", "div", "center" })
				out[#out + 1] = "<" .. name .. said({ "any", "block", "block" }) .. ">" .. text(2) .. "</" .. name .. ">"
			elseif which <= 8 and deep > 0 then
				local name = one_of({ "div", "div", "blockquote", "section" })
				out[#out + 1] = "<" .. name .. said({ "any", "block", "block" }) .. ">" .. blocks(deep - 1) .. "</" .. name .. ">"
			elseif which <= 10 and deep > 0 then
				local name = one_of({ "ul", "ol" })
				out[#out + 1] = "<" .. name .. said({ "any", "block" }) .. ">"
				for _ = 1, random(3) do out[#out + 1] = "<li" .. said({ "any", "block" }) .. ">" .. (random(3) == 1 and blocks(deep - 1) or text(1)) .. "</li>" end
				out[#out + 1] = "</" .. name .. ">"
			elseif which <= 12 and deep > 0 then
				out[#out + 1] = "<table" .. (random(3) == 1 and " border=1" or "") .. said({ "table", "table", "any" }) .. ">" .. (random(4) == 1 and "<caption>" .. text(1) .. "</caption>" or "") .. rows(deep) .. "</table>"
			elseif which == 13 then out[#out + 1] = "<hr" .. said({ "block" }) .. ">"
			else out[#out + 1] = text(1) end
		end
		return table.concat(out)
	end
	return one_of({ "<!doctype html>", "<!doctype html>", "<!doctype html>", '<!DOCTYPE html PUBLIC "-//W3C//DTD XHTML 1.0 Transitional//EN" "http://www.w3.org/TR/xhtml1/DTD/xhtml1-transitional.dtd">' }) .. "<body>" .. blocks(3)
end

-- What Chromium has in a way of its own: the margin above a list twice if there's nothing but an empty block in its first item, and bold letters made bolder once more.
local PECULIAR = { ["<ul>\n<li>\n<div>\n</li>\n<li>foo</li>\n</ul>"] = true, ["<p><strong>foo, <strong>bar</strong>, baz</strong></p>"] = true }
-- The examples of CommonMark, as pages: what programs make of Markdown.
function T.commonmark()
	local path = support.program("COMMONMARK_SPEC", "", nil, nil) or support.skip("COMMONMARK_SPEC doesn't say where CommonMark's spec.txt is (tests/servers)")
	local pages = {}
	for example in support.read(path):gmatch("\n`+ example\n(.-)\n````+") do
		local made = example:match("\n%.\n(.*)$")
		-- A picture that isn't there is its text; Chromium draws an icon before that.
		local whole = made and made:gsub("→", "\t"):gsub('src="[^"]*"', "src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\"")
		if whole and not PECULIAR[whole] then pages[#pages + 1] = { html = "<!doctype html><body>" .. whole, width = 300, name = "example " .. #pages + 1, is_outside = true } end
	end
	assert(#pages > 600, "only " .. #pages .. " examples")
	support.eq(#pages - against_browser(pages, PLAIN), 1, "outside is only the one with a text field")
end

-- With pictures that are there, as Chromium draws something of its own for one that isn't.
local function with_pictures(source)
	return (source:gsub('(<[iI][mM][gG][^>]-%ssrc=)"[^"]*"', "%1\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='30' height='10'/>\""))
end

-- Pages of whoever runs this: each *.html right in the directory that PAGES_FROM says.
function T.pages_from()
	local from = os_from or support.skip("PAGES_FROM names no list of pages")
	local pages, outside_count = {}, 0
	for path in support.read(from):gmatch("[^\n]+") do pages[#pages + 1] = { html = with_pictures(support.read(path)), width = support.setting("WIDTH", 600), name = path, is_outside = true } end
	against_browser(pages, PLAIN)
end

local function drawn(source, width, w, h, all, own_fonts)
	local page, whole, _, styling, formula = laid_out(source, width, all, own_fonts)
	local list = display.new()
	local color, bare = paint.canvas(page, styling)
	paint.into(list, whole, 0, 0, { picture = function() return nil end, formula = formula, look = function() return {} end, bare = bare })
	local surface = raster.new(support.memory, w, h)
	raster.fill(surface, 0, 0, w, h, 0xFFFFFFFF)
	if color > 0 then raster.fill(surface, 0, 0, w, h, color) end
	list:replay(surface, 0, 0, 1, support.glyphs())
	return surface
end

local function ppm(image, stride)
	local out = { "P6 " .. image.w .. " " .. image.h .. " 255\n" }
	for y = 0, image.h - 1 do
		local row = {}
		for x = 0, image.w - 1 do
			local v = image.px:get(y * stride + x)
			row[x + 1] = string.char(math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
		end
		out[#out + 1] = table.concat(row)
	end
	return table.concat(out)
end

-- How different two pictures are in the squares where they differ most: the mean of each color, as letters aren't drawn the same way at their edges.
local SQUARE = 8
local function difference(image, stride, other, other_stride)
	local worst, sum, count, where = 0, 0, 0, ""
	for top = 0, image.h - SQUARE, SQUARE do
		for left = 0, image.w - SQUARE, SQUARE do
			local r, g, b = 0, 0, 0
			for y = top, top + SQUARE - 1 do
				for x = left, left + SQUARE - 1 do
					local v, w = image.px:get(y * stride + x), other.px:get(y * other_stride + x)
					r, g, b = r + math.floor(v / 65536) % 256 - math.floor(w / 65536) % 256, g + math.floor(v / 256) % 256 - math.floor(w / 256) % 256, b + v % 256 - w % 256
				end
			end
			local own = math.max(math.abs(r), math.abs(g), math.abs(b)) / SQUARE / SQUARE
			sum, count = sum + own, count + 1
			if own > worst then worst, where = own, left .. ", " .. top end
		end
	end
	return worst, sum / count, where
end

function T.pictures()
	local pages, out = {}, {}
	for _, one in ipairs(os_page and { { "this", os_page } } or PAGES) do pages[#pages + 1] = { html = one[2], width = 500, name = one[1] } end
	compared_all(pages, PLAIN, function(i, bytes, all, own_fonts)
		local theirs = assert(support.png.decode(bytes))
		local ours = drawn(pages[i].html, 500, theirs.w, theirs.h, all, own_fonts)
		local worst, mean, where = difference(ours, ours.stride, theirs, theirs.w)
		out[#out + 1] = ("%s: %.1f at %s, on the whole %.2f"):format(pages[i].name, worst, where, mean)
		if support.setting("KEEP", 0) == 1 then
			local kept = support.directory()
			kept.write("ours.ppm", ppm(ours, ours.stride))
			kept.write("theirs.png", bytes)
			out[#out] = out[#out] .. " " .. kept.path
		end
	end)
	error(table.concat(out, "\n"))
end

function T.random_pages()
	local pages, seed = {}, support.setting("SEED", 1)
	for i = 1, support.setting("PAGES", 150) do
		local random = random_from((seed + i - 1) * 7919)
		pages[i] = { html = random_page(random), width = ({ 300, 600, 900 })[random(3)], is_outside = true }
	end
	against_browser(pages, ARABIC)
end

return T
