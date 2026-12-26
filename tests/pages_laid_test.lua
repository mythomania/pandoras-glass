-- Where lua/pages/laid.lua puts everything, against where a browser does with the same fonts: fixed pages, and random ones.
--
-- DEJAVU_FONTS says where the fonts are (tests/servers), CHROMIUM and BUN where the browser and what drives it are; without them this is skipped. PAGES: how many random ones (150); SEED: the first of
-- them (1). NEAR: how far something may be off, in pixels (1).
--: Directory = { path = String, write = Function({ String, String }, {}), read = Function({ String }, { String }), remove = Function({}, {}) }
local support = ...
local boxes = require("pages.boxes")
local fonts = require("pages.fonts")
local formulas = require("pages.formulas")
local html = require("pages.html")
local inline = require("pages.inline")
local json = require("web.json")
local laid = require("pages.laid")
local styles = require("pages.styles")
local system_fonts = require("text.system_fonts")
local tree = require("pages.tree")

local T = {}
local os_page = support.setting("ONE", 0) == 1 and support.read(support.root .. "/../pages-work/page.html") or nil

local GENERIC = { serif = { "DejaVu Serif" }, ["sans-serif"] = { "DejaVu Sans" }, monospace = { "DejaVu Sans Mono" }, ["system-ui"] = { "DejaVu Sans" }, cursive = { "DejaVu Serif" }, fantasy = { "DejaVu Serif" } }

local function fonts_in(directory)
	local system = system_fonts({ hb = support.hb, memory = support.memory, files = support.files,
		config = { dirs = { support.files.realpath(directory) }, accept_filename = function() return true end, accept = function() return true end } })
	local all = support.fonts("C", { database = system.database, preferred = function() return {} end })
	return all, fonts.new(all, { system = system, generic = GENERIC, last = assert(all.face(support.BUNDLED)) })
end

-- What <directory>/fonts.conf says, so that the browser has these fonts only.
local function configured(directory, cache)
	local out = { '<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd"><fontconfig><dir>' .. directory .. "</dir><cachedir>" .. cache .. "</cachedir>" }
	for name, own in pairs({ serif = "DejaVu Serif", ["Times New Roman"] = "DejaVu Serif", ["sans-serif"] = "DejaVu Sans", Arial = "DejaVu Sans", monospace = "DejaVu Sans Mono", Monospace = "DejaVu Sans Mono", ["system-ui"] = "DejaVu Sans" }) do
		out[#out + 1] = ('<match target="pattern"><test name="family"><string>%s</string></test><edit name="family" mode="assign" binding="same"><string>%s</string></edit></match>'):format(name, own)
	end
	return table.concat(out) .. "</fontconfig>"
end

local function laid_out(source, width, all, own_fonts)
	local page = html.read(source)
	local zero = function(families, size) return own_fonts.of(families, 400, false).metrics(size or 1000).zero / (size or 1000) end
	local setting = { w = width, h = 600, screen_w = 1920, screen_h = 1080, density = 1, is_dark = false, text_px = 16, zero = zero }
	local styling = styles.at(styles.open(page, {}), setting)
	local marks = {}
	for _, element in ipairs(tree.all(page.root)) do
		for _, mark in ipairs(styling.of(element).marks) do marks[#marks + 1] = mark.what end
	end
	local boxed = boxes.of(page, styling, {})
	local layer = laid.new(boxed, { fonts = own_fonts, is_old = page.quirks ~= "no", picture = function(element)
		local w, h = (element.attributes.src or ""):match("width='(%d+)' height='(%d+)'")
		return w and { tonumber(w), tonumber(h) } or nil
	end, formula = function(element, style)
		return formulas.laid(element, { fonts = function(weight, is_italic) return own_fonts.of({ "DejaVu Math TeX Gyre" }, weight, is_italic).list end, size = style.font_size })
	end })
	local flow = layer.flow(width, 600)
	return page, layer.whole(flow, width), marks, boxed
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
			if is_there and not own then differ(("%q in <%s> isn't there"):format(text, element.name))
			elseif own and is_there then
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
		if not want.is_missing and not is_hidden(element.parent) and element.name ~= "br" and element.name ~= "col" and element.name ~= "colgroup" then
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

local function against_browser(pages)
	local where = support.program("DEJAVU_FONTS", "", nil, nil) or support.skip("DEJAVU_FONTS doesn't say where the fonts are (tests/servers)")
	local browser, bun = support.program("CHROMIUM", "chromium"), support.program("BUN", "bun")
	if not browser or not bun then support.skip("no Chromium or no Bun") end
	local all, own_fonts = fonts_in(where)
	local directory = support.directory()
	directory.write("fonts.conf", configured(where, directory.path .. "/cache"))
	local quoted = {}
	for i, one in ipairs(pages) do quoted[i] = '{"html":' .. json.text(one.html) .. ',"width":' .. one.width .. "}" end
	directory.write("pages.json", "[" .. table.concat(quoted, ",") .. "]")
	local went_well, printed = support.run(support.LONGEST, "env", "FONTCONFIG_FILE=" .. directory.path .. "/fonts.conf", bun, support.root .. "/tests/pages/placed.mjs", browser, directory.path)
	local said = went_well and directory.read("places.json") or "[]"
	directory.remove()
	assert(went_well, printed)
	local theirs = plain(assert(json.read(said)))
	support.eq(#theirs, #pages, "the pages that Chromium read")
	local wrong, bad, out = 0, 0, {}
	for i, one in ipairs(pages) do
		local count, list, marks = compared(one.html, one.width, theirs[i], all, own_fonts)
		assert(#marks == 0 or one.is_outside, "outside of the subset: " .. table.concat(marks, "; ") .. " in " .. one.html)
		if count > 0 then
			wrong, bad = wrong + count, bad + 1
			if #out < support.setting("SHOWN", 5) then out[#out + 1] = ("%d places, %s:\n%s\n  %s"):format(count, one.name or "random " .. i, one.name and support.setting("SHOWN", 5) == 5 and "" or one.html, table.concat(list, "\n  ")) end
		end
	end
	assert(wrong == 0, ("%d of %d pages have %d things in other places:\n%s"):format(bad, #pages, wrong, table.concat(out, "\n\n")))
end

local PAGES = {
	{ "headings and paragraphs", "<!doctype html><body><h1>One heading of it</h1><p>Some words <b>in bold</b> and <i>in italics</i>, <a href=x>a link</a>.</p><h2>Two</h2><p>More of it.</p><h3>Three</h3><h4>Four</h4><h5>Five</h5><h6>Six</h6><hr><p>x<sub>1</sub> and x<sup>2</sup> <small>small</small> <big>big</big></p>" },
	{ "lines", "<!doctype html><body><p style='width: 300px'>The quick brown fox jumps over the lazy dog, and <code>some code()</code> in between, which is as long as it takes to go around more than once.</p><p style='width: 300px; text-align: justify'>The quick brown fox jumps over the lazy dog, and it does so again and again, until there are lines enough.</p><p style='text-align: center'>In the middle<br>of it all<p align=right>right" },
	{ "lists", "<!doctype html><body><ul><li>one<li>two<ul><li>two and<li>a half</ul><li><p>three</p><p>and more</p></ul><ol start=9><li>nine<li>ten</ol><dl><dt>what<dd>that</dl><ul><li></ul>" },
	{ "tables", "<!doctype html><body><table><tr><th>one<th>two and more<tr><td>a<td>b</table><table border=1 cellpadding=5><caption>What it is</caption><tr><td colspan=2>wide as it is<td rowspan=2>tall<br>a<br>b<br>c<tr><td>x<td>yy</table><table style='border-collapse: collapse; width: 60%'><tr><td style='border: 1px solid'>a<td style='border: 3px solid'>b b b b<tr><td style='border: 1px solid; vertical-align: bottom'>c<td>d<br>e</table>" },
	{ "code and quotes", "<!doctype html><body><pre>one\n  two\n\tthree\n</pre><blockquote><p>said <q>so</q></p><blockquote>deeper</blockquote></blockquote><p><kbd>k</kbd> <samp>s</samp> <var>v</var></p><pre><code>x = 1\ny = 2\n</code></pre>" },
	{ "boxes", "<!doctype html><style>.b { border: 2px solid; padding: 5px 10px; margin: 20px } .c { width: 50%; margin: 0 auto } .d { height: 50px }</style><body><div class=b><p>in it</p><div class='b c'>middle</div></div><div class='b d'>a<p>b</div><div style='background: red'><p>c</p></div><div class=b></div><div></div><p>e<span style='border: 1px solid; padding: 0 5px; margin: 0 7px'>edges all around</span>f" },
	{ "pictures", "<!doctype html><body><p>a <img src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='40' height='30'/>\"> b <img width=20 src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='40' height='30'/>\" style='vertical-align: middle'> c</p><img style='display: block; max-width: 50%; border: 1px solid' src=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' width='900' height='300'/>\">" },
	{ "from right to left", "<!doctype html><body dir=rtl><p>שלום world עולם 123 (abc)</p><ul><li>אחד<li>שתיים</ul><table border=1><tr><td>א<td>ב ב</table><p>مرحبا بالعالم</p><p dir=ltr>left <bdi>שלום</bdi> again 12</p>" },
	{ "blocks in lines", "<!doctype html><body><p>a <span style='display: inline-block; width: 100px; border: 1px solid'>in a box of its own</span> b <span style='display: inline-block'><p>x</p>y</span></p><div>a <b>b<div>c</div>d</b> e</div>" },
}

function T.fixed_pages()
	local pages = {}
	if os_page then return against_browser({ { html = os_page, width = support.setting("WIDTH", 800), name = "this", is_outside = true } }) end
	for _, one in ipairs(PAGES) do
		pages[#pages + 1] = { html = one[2], width = 800, name = one[1] }
		pages[#pages + 1] = { html = one[2], width = 250, name = one[1] .. ", narrow" }
	end
	against_browser(pages)
end

return T
