-- lua/pages/html.lua and what it is made of, with the tests that browsers use, and with what a browser makes of the same.
--
-- tests/pages/trees: the tests of tree construction of web-platform-tests (html/syntax/parsing/resources; see its LICENSE.md).
-- tests/pages/tokens: tests of tokens of html5lib-tests (see its LICENSE). Left out, as they are big and pass: test3 and namedEntities.
local support = ...
local eq = support.eq
local html = require("pages.html")
local json = require("web.json")
local tokens = require("pages.html_tokens")
local tree = require("pages.tree")
local utf8 = require("unicode.utf8")

local T = {}

local NAMES = "adoption01 adoption02 blocks comments01 doctype01 domjs-unsafe entities01 entities02 foreign-fragment html5test-com inbody01 isindex main-element math menuitem-element namespace-sensitivity noscript01 " ..
	"pending-spec-changes pending-spec-changes-plain-text-unsafe plain-text-unsafe processing-instructions quirks01 ruby scriptdata01 scripted_adoption01 scripted_ark scripted_foster01 scripted_webkit01 " ..
	"search-element svg tables01 template tests1 tests2 tests3 tests4 tests5 tests6 tests7 tests8 tests9 tests10 tests11 tests12 tests14 tests15 tests16 tests17 tests18 tests19 tests20 tests21 tests22 tests23 " ..
	"tests24 tests25 tests26 tests_innerHTML_1 tricky01 void-in-phrasing webkit01 webkit02"

local NAMESPACED = { ["xml:lang"] = "xml lang", ["xml:space"] = "xml space", ["xmlns:xlink"] = "xmlns xlink", ["xlink:actuate"] = "xlink actuate", ["xlink:arcrole"] = "xlink arcrole",
	["xlink:href"] = "xlink href", ["xlink:role"] = "xlink role", ["xlink:show"] = "xlink show", ["xlink:title"] = "xlink title", ["xlink:type"] = "xlink type" }
--: is(NAMESPACED, Map(String, String))

-- A line of a tree as the tests write it. text: nil for anything else than text.
--: Line = { depth = Number, says = String, is_text = Boolean }

-- As one text, with the texts together that have only a comment between them.
local function joined(lines)
	--: is(lines, List(Line))
	local out, last = {}, nil
	--: is(out, List(String)); is(last, Optional(Line))
	local function done()
		if not last then return end
		local says = last.says
		if last.is_text then says = '"' .. says .. '"' end
		out[#out + 1] = ("  "):rep(last.depth) .. says
	end
	for _, line in ipairs(lines) do
		if last and last.is_text and line.is_text and last.depth == line.depth then last.says = last.says .. line.says else
			done()
			last = line
		end
	end
	done()
	return table.concat(out, "\n")
end
--: is_function(joined, { List(Line) }, { String })

local function lines_of(root, contents, depth)
	--: is(root, tree.Element); is(contents, Map(tree.Element, tree.Element)); is(depth, Number)
	local lines = {}
	--: is(lines, List(Line))
	local function add(at, says, is_text)
		--: is(at, Number); is(says, String); is(is_text, Boolean)
		lines[#lines + 1] = { depth = at, says = says, is_text = is_text }
	end
	local function look(element, at)
		--: is(element, tree.Element); is(at, Number)
		for i, node in ipairs(element.nodes) do
			eq(node.index, i, "the index of a node")
			assert(node.parent == element, "a node doesn't know its parent")
			if node.is == "text" then add(at, node.text, true) else
				add(at, "<" .. (node.kind == "html" and "" or node.kind .. " ") .. node.name .. ">", false)
				local attributes = {}
				--: is(attributes, List(String))
				for name, value in pairs(node.attributes) do attributes[#attributes + 1] = (node.kind ~= "html" and NAMESPACED[name] or name) .. '="' .. value .. '"' end
				table.sort(attributes)
				for _, attribute in ipairs(attributes) do add(at + 1, attribute, false) end
				local content = contents[node]
				if content then
					add(at + 1, "content", false)
					look(content, at + 2)
				end
				look(node, at + 1)
			end
		end
	end
	--: is_function(look, { tree.Element, Number }, {})
	look(root, depth)
	return lines
end
--: is_function(lines_of, { tree.Element, Map(tree.Element, tree.Element), Number }, { List(Line) })

-- What a test expects, without what isn't in our trees.
local function expected(text)
	--: is(text, String)
	local lines, says, depth = {}, "", -1
	--: is(lines, List(Line))
	local function done()
		if depth < 0 or says:find("^<!") or says:find("^<%?") then return end
		local words = says:match('^"(.*)"$')
		lines[#lines + 1] = { depth = depth, says = words or says, is_text = words ~= nil }
	end
	for line in (text .. "\n"):gmatch("(.-)\n") do
		local space, rest = line:match("^| ( *)(.*)$")
		if type(space) == "string" and type(rest) == "string" then
			done()
			depth, says = #space / 2, rest
		else says = says .. "\n" .. line end
	end
	done()
	return joined(lines)
end
--: is_function(expected, { String }, { String })

-- The parts of a file, each from its "#data" on.
local function tests_in(file)
	--: is(file, String)
	local tests, from = {}, 1
	--: is(tests, List(String))
	file = "\n" .. file
	while true do
		local start = file:find("\n#data\n", from, true)
		if not start then return tests end
		local after = file:find("\n#data\n", start + 6, true)
		tests[#tests + 1] = file:sub(start + 7, (after or #file + 1) - 1)
		from = start + 6
	end
end
--: is_function(tests_in, { String }, { List(String) })

-- The standard has a <selectedcontent> show a copy of the option that is chosen. We don't make it.
local DIFFERENT = { ["webkit02 45"] = true, ["webkit02 46"] = true, ["webkit02 47"] = true, ["webkit02 48"] = true }
--: is(DIFFERENT, Map(String, Boolean))

function T.trees_are_those_of_browsers()
	local right, wrong, scripts = 0, {}, 0
	--: is(wrong, List(String))
	for name in NAMES:gmatch("%S+") do
		for number, test in ipairs(tests_in(support.read("tests/pages/trees/" .. name .. ".dat"))) do
			local source = test:match("^(.-)\n#errors") or test:match("^#errors") and "" or error(name .. ": no #errors")
			local wanted = (test:match("\n#document\n(.*)$") or test:match("\n#document()$") and "" or error(name .. ": no #document")):gsub("\n#description\n.*$", ""):gsub("\n+$", "")
			local context = test:match("\n#document%-fragment\n([^\n]*)\n")
			if test:find("\n#script-on\n", 1, true) then scripts = scripts + 1 else
				local got = ""
				if context then
					local kind, word = context:match("^(%a+) (%S+)$")
					local at = kind == "svg" and tree.element(word or "", {}, -1, "svg") or kind == "math" and tree.element(word or "", {}, -1, "math") or tree.element(context, {}, -1, "html")
					local root, contents = html.piece(source, at)
					got = joined(lines_of(root, contents, 0))
				else
					local page, contents = html.read(source)
					local all = tree.element("", {}, -1, "html")
					tree.add(all, page.root)
					got = joined(lines_of(all, contents, 0))
				end
				if got == expected(wanted) then right = right + 1 elseif not DIFFERENT[name .. " " .. number] then
					wrong[#wrong + 1] = name .. " " .. number .. ": " .. source .. "\n" .. got .. "\nand not\n" .. expected(wanted)
				end
			end
		end
	end
	eq((table.concat(wrong, "\n\n"):gsub("%z", "\\0")), "", #wrong .. " of the trees")
	eq(right, 1955, "the right trees")
	eq(scripts, 14, "the tests of browsers that run scripts")
end

local STATES = { ["Data state"] = "data", ["PLAINTEXT state"] = "plain", ["RCDATA state"] = "words", ["RAWTEXT state"] = "raw", ["Script data state"] = "script", ["CDATA section state"] = "cdata" }
--: is(STATES, Map(String, String))

local function text_in(value)
	--: is(value, Optional(json.Json))
	return type(value) == "string" and value or ""
end
--: is_function(text_in, { Optional(json.Json) }, { String })

local function list_in(value)
	--: is(value, Optional(json.Json))
	if type(value) == "table" and value.is == "list" then return value.items end
	return {}
end
--: is_function(list_in, { Optional(json.Json) }, { List(json.Json) })

local function pairs_of(attributes)
	--: is(attributes, Map(String, String))
	local all = {}
	--: is(all, List(String))
	for name, value in pairs(attributes) do all[#all + 1] = name .. "=" .. value end
	table.sort(all)
	return table.concat(all, " ")
end
--: is_function(pairs_of, { Map(String, String) }, { String })

-- "\\u0000" within a text, as some of the tests write what JSON can't say.
local function unescaped(text)
	--: is(text, String)
	return (text:gsub("\\u(%x%x%x%x)", function(digits)
		--: is(digits, String)
		return utf8.char(tonumber(digits, 16) or 0)
	end))
end
--: is_function(unescaped, { String }, { String })

function T.tokens_are_those_of_the_standard()
	local right, wrong = 0, {}
	--: is(wrong, List(String))
	for name in ("test1 test2 test4 contentModelFlags escapeFlag entities domjs numericEntities unicodeChars unicodeCharsProblematic pendingSpecChanges"):gmatch("%S+") do
		local text = support.read("tests/pages/tokens/" .. name .. ".test")
		-- Halves of pairs aren't letters, and no text in UTF-8 has them.
		text = text:gsub("(\\u[dD][89aAbB]%x%x)(\\u[dD][c-fC-F]%x%x)", function(first, second)
			--: is(first, String); is(second, String)
			return utf8.char(0x10000 + ((tonumber(first:sub(3), 16) or 0) - 0xD800) * 1024 + (tonumber(second:sub(3), 16) or 0) - 0xDC00)
		end)
		local file = assert(json.read((text:gsub("\\u[dD][89a-fA-F]%x%x", "\\uFFFD"))))
		assert(type(file) == "table" and file.is == "object")
		for _, test in ipairs(list_in(file.fields.tests)) do
			assert(type(test) == "table" and test.is == "object")
			local fields = test.fields
			local function said(value)
				--: is(value, Optional(json.Json))
				return fields.doubleEscaped and unescaped(text_in(value)) or text_in(value)
			end
			--: is_function(said, { Optional(json.Json) }, { String })
			local wanted, last = {}, ""
			--: is(wanted, List(String))
			for _, token in ipairs(list_in(fields.output)) do
				local parts = list_in(token)
				local kind = text_in(parts[1])
				if kind == "Character" and last == "Character" then wanted[#wanted] = (wanted[#wanted] or "") .. said(parts[2])
				elseif kind == "Character" then wanted[#wanted + 1] = "text " .. said(parts[2])
				elseif kind == "Comment" or kind == "ProcessingInstruction" then wanted[#wanted + 1] = "comment"
				elseif kind == "DOCTYPE" then
					wanted[#wanted + 1] = ("doctype %s|%s|%s|%s"):format(said(parts[2]), type(parts[3]) == "string" and said(parts[3]) or "-", type(parts[4]) == "string" and said(parts[4]) or "-", tostring(parts[5] ~= true))
				elseif kind == "StartTag" then
					local attributes, given = {}, assert(parts[3])
					--: is(attributes, Map(String, String))
					if type(given) ~= "table" then error("attributes that aren't an object") elseif given.is == "object" then
						for attribute, value in pairs(given.fields) do attributes[unescaped(attribute)] = said(value) end
					else error("attributes that aren't an object") end
					wanted[#wanted + 1] = "start " .. said(parts[2]) .. " " .. pairs_of(attributes) .. (parts[4] == true and "/" or "")
				elseif kind == "EndTag" then wanted[#wanted + 1] = "end " .. said(parts[2])
				else error("no kind " .. kind) end
				last = kind
			end
			local states = list_in(fields.initialStates)
			for _, state in ipairs(#states > 0 and states or { "Data state" }) do
				local within = STATES[text_in(state)] or error("no state " .. text_in(state))
				local source = said(fields.input)
				local all = tokens.new(within == "cdata" and "<![CDATA[" .. source or source)
				all.has_cdata = within == "cdata"
				all.within = within == "words" and "words" or within == "raw" and "raw" or within == "script" and "script" or within == "plain" and "plain" or "data"
				all.until_name = fields.lastStartTag and text_in(fields.lastStartTag) or "NONE"
				local got, before = {}, ""
				--: is(got, List(String))
				while true do
					local kind = all:next()
					if kind == "over" then break end
					if kind == "text" then
						if before == "text" then got[#got] = (got[#got] or "") .. all.text elseif all.text ~= "" then got[#got + 1] = "text " .. all.text end
					elseif kind == "comment" then got[#got + 1] = "comment"
					elseif kind == "doctype" then
						got[#got + 1] = ("doctype %s|%s|%s|%s"):format(all.name, all.has_public and all.public or "-", all.has_system and all.system or "-", tostring(all.is_broken))
					elseif kind == "start" then got[#got + 1] = "start " .. all.name .. " " .. pairs_of(all.attributes) .. (all.is_closed and "/" or "")
					else
						got[#got + 1] = "end " .. all.name
						all.within = "data"
					end
					before = kind
				end
				local one, other = table.concat(got, "\n"), table.concat(wanted, "\n")
				if one == other then right = right + 1 else wrong[#wrong + 1] = name .. ": " .. text_in(fields.description) .. " (" .. within .. "): " .. source .. "\n" .. one .. "\nand not\n" .. other end
			end
		end
	end
	eq((table.concat(wrong, "\n\n"):gsub("%z", "\\0")), "", #wrong .. " of the tokens")
	eq(right, 1034, "the right tokens")
end

-- As math.random(most), always the same numbers for the same seed.
local function random_from(seed)
	--: is(seed, Number)
	local state = seed % 2147483646 + 1
	return function(most)
		--: is(most, Number)
		state = state * 48271 % 2147483647
		return state % most + 1
	end
end
--: is_function(random_from, { Number }, { Function({ Number }, { Number }) })

local function words_of(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(String))
	for one in text:gmatch("%S+") do all[#all + 1] = one end
	return all
end
--: is_function(words_of, { String }, { List(String) })

-- Which elements a page is made of: one with all sorts has few that matter to each other. Not in here is what Chromium 158 does otherwise than the standard and its tests, which we follow:
-- <search> isn't special there, so that a <li> closes one around it; a zero byte right after "<" is shown, and one before anything else doesn't begin the <body>.
local KINDS = {
	words_of("table tr td th tbody thead tfoot caption colgroup col table tr td b i a p div form input select template style script"),
	words_of("a b i u em font nobr code p div a b i nobr span li ul button object marquee h1 h2 address"),
	words_of("p div ul ol li dl dt dd h1 h3 pre blockquote section main button form br hr img textarea address span b listing"),
	words_of("svg math foreignObject desc title mi mo mtext annotation-xml mglyph malignmark path style script p b table td div font clipPath image a"),
	words_of("select option optgroup hr input button div p table tr td b keygen textarea span selectedoption datalist svg"),
	words_of("html head body frameset frame noframes title meta link base style script noscript template bgsound p b table div plaintext"),
	words_of("ruby rb rt rtc rp p b span template div details summary dialog menu nav xmp iframe noembed video source track param embed object applet image wbr area center custom-tag"),
	words_of("template table tr td tbody col colgroup caption b p div form template select option svg"),
}
local ATTRIBUTES = { ' id="a"', " class=b", " a='1' b=2 a=3", ' href="?a=1&copy=2&amp;b&lt=3"', " checked", ' type="hidden"', ' type=text', ' encoding="text/html"', ' viewbox="0 0 1 1" xlink:href=x definitionurl=y',
	" color=red", ' title="&notit; &#x80; &hellip"', " /", ' A="Ä&nbsp"', " =x", ' a"b=c', " a = b", ' onclick="x()"', ' href=" java\tscript:x()"', ' title="</style></title><img src=x onerror=y()>"', '\n\tstyle\r\n=\r\n"a\rb"' }
local TEXTS = { "x", "Hello", " ", "\n", "\r\n", "  \t", " y ", "&amp;", "&notin;&notit;", "&#0;&#x41;&#128;&#xD800;", "&AMP", "&nosuch;", "a<b", "<", "<3", "&", "x\0y", "ä😀", "-->", "]]>", "\f" }
local ODD = { "<!-- c -->", "<!---->", "<!-->", "<!--->x", "<!-- a -- b --!>", "<!doctype html>", "<!x>", "</>", "</ x>", "<?php a > b ?>", "<?xml version='1.0'?>", "<![CDATA[a<b>\0]]>", "<![CDATA[ ]]>", "<!--[if mso]><p>x<![endif]-->", "<a b", "<!--<script>",
	"</script x>", "</br>", "</p>", "</body>", "</html>", "</title>", "</style>", "</textarea>", "</xmp>", "<!DOCTYPE html PUBLIC \"-//W3C//DTD HTML 4.01 Transitional//EN\">" }

local function random_page(random)
	--: is(random, Function({ Number }, { Number }))
	local kind = KINDS[random(#KINDS)] or {}
	local parts, open = {}, {}
	--: is(parts, List(String)); is(open, List(String))
	local function one_of(all)
		--: is(all, List(String))
		return all[random(#all)] or ""
	end
	--: is_function(one_of, { List(String) }, { String })
	if random(3) > 1 then parts[1] = "<!DOCTYPE html>" end
	for _ = 1, random(40) do
		local what = random(20)
		if what <= 9 then
			local name = random(12) == 1 and one_of(KINDS[random(#KINDS)] or {}) or one_of(kind)
			open[#open + 1] = name
			parts[#parts + 1] = "<" .. (random(20) == 1 and name:upper() or name) .. (random(4) == 1 and one_of(ATTRIBUTES) or "") .. (random(30) == 1 and "/>" or ">")
		elseif what <= 13 then
			-- Mostly what is open, but not always the last.
			local name = random(5) == 1 and one_of(kind) or #open > 0 and open[math.max(1, #open + 1 - random(3))] or one_of(kind)
			parts[#parts + 1] = "</" .. name .. ">"
		elseif what <= 18 then parts[#parts + 1] = one_of(TEXTS)
		else parts[#parts + 1] = one_of(ODD) end
	end
	return table.concat(parts)
end
--: is_function(random_page, { Function({ Number }, { Number }) }, { String })

-- What a browser makes of pages, each as the kind of layout and the lines of its tree.
local function read_by_browser(pages, kind, variable, ...)
	--: is(pages, List(String)); is(kind, String); is(variable, String)
	local bun = support.program("BUN", "bun")
	if not bun then support.skip("there is no bun, which drives the browser (BUN says where it is)") end
	local browser = support.program(variable, ...)
	if not browser then support.skip(("there is no %s in PATH (%s says where it is)"):format(kind, variable)) end
	local quoted = {}
	--: is(quoted, List(String))
	for i, page in ipairs(pages) do quoted[i] = json.text(page) end
	local directory = support.directory()
	directory.write("pages.json", "[" .. table.concat(quoted, ",") .. "]")
	local went_well, printed = support.run(support.LONGEST, bun, support.root .. "/tests/pages/parsed.mjs", kind, browser, directory.path)
	local trees = went_well and directory.read("trees.json") or ""
	directory.remove()
	assert(went_well, printed)
	local all = {}
	--: is(all, List(String))
	for i, one in ipairs(list_in(json.read(trees))) do all[i] = text_in(one) end
	eq(#all, #pages, "the pages that the browser read")
	return all
end

local function random_pages()
	local random, pages = random_from(support.setting("SEED", 1)), {}
	--: is(pages, List(String))
	for i = 1, support.setting("PAGES", 400) do pages[i] = random_page(random) end
	return pages
end
--: is_function(random_pages, {}, { List(String) })

-- With PAGES=20000 SEED=2 in the environment there are more and others, of which about one in a thousand differs, where Chromium 158 does otherwise than the standard says:
-- after "<foreignObject><svg>" (or another name with a large letter in SVG, outside of it), "</foreignObject>" ends nothing. In a template, "</form>" doesn't end what is open in the form,
-- "</title></br>" makes a <br>, and spaces between what is misplaced in a table stand in another element. A zero byte is shown in "<math><mi><![CDATA[".
function T.random_pages_are_what_chromium_makes_of_them()
	local pages = random_pages()
	-- Deeper than what is laid out: Chromium has the rest beside, too.
	pages[#pages + 1] = ("<div>"):rep(600) .. "x<p>y<b>z" .. ("</div>"):rep(80) .. "a"
	local trees, wrong = read_by_browser(pages, "chromium", "CHROMIUM", "chromium", "chromium-browser", "google-chrome"), {}
	--: is(wrong, List(String))
	for i, source in ipairs(pages) do
		local page, contents = html.read(source)
		local top = tree.element("", {}, -1, "html")
		tree.add(top, page.root)
		local got = (page.quirks == "quirks" and "BackCompat" or "CSS1Compat") .. "\n" .. joined(lines_of(top, contents, 0))
		if got ~= trees[i] then wrong[#wrong + 1] = source .. "\n" .. got .. "\nand not\n" .. (trees[i] or "") end
	end
	eq((table.concat(wrong, "\n\n"):gsub("%z", "\\0")), "", #wrong .. " of the pages")
end

-- What makes a page do something, as a line of its tree.
local function is_loud(line)
	--: is(line, String)
	local element = line:match("^ *<%a* ?([^ ]+)>$")
	if element then
		for _, name in ipairs({ "script", "base", "link", "object", "embed", "applet", "iframe", "frame", "noscript", "template" }) do
			if element == name then return true end
		end
		return false
	end
	return line:find("^ *on%a+=") ~= nil or line:find('^ *href=" *java%s*script:') ~= nil
end
--: is_function(is_loud, { String }, { Boolean })

function T.a_quieted_page_is_quiet_in_chromium()
	local pages, loud, before = random_pages(), {}, 0
	--: is(loud, List(String))
	for i, source in ipairs(pages) do
		local page = html.read(source)
		local top = tree.element("", {}, -1, "html")
		tree.add(top, page.root)
		if ("\n" .. joined(lines_of(top, {}, 0))):find("\n *<script>") then before = before + 1 end
		pages[i] = html.written(html.quieted(page).root)
	end
	assert(before > 0, "no page has a script")
	-- Ways around it that were found in others: what is text in one place is a tag in another.
	for _, source in ipairs({ '<form><math><mtext></form><form><mglyph><style></math><img src onerror=x()>', '<svg></p><style><a title="</style><img src onerror=x()>">', '<noscript><p title="</noscript><img src onerror=x()>">',
		'<math><mtext><table><mglyph><style><!--</style><img title="--&gt;&lt;img src onerror=x()&gt;">', '<xmp><p title="</xmp><script>x()</script>">', '<svg><style>&lt;/style>&lt;script>x()&lt;/script>', '<plaintext><script>x()</script>',
		'<svg><a><animate attributeName=href values=javascript:x() /></a>', '<svg:script>x()</svg:script>', '<style>a::after { content: "</styl" "<script>x()" }</style>' }) do pages[#pages + 1] = html.written(html.quieted((html.read(source))).root) end
	for i, lines in ipairs(read_by_browser(pages, "chromium", "CHROMIUM", "chromium", "chromium-browser", "google-chrome")) do
		for line in lines:gmatch("[^\n]+") do
			if is_loud(line) then loud[#loud + 1] = line .. " in " .. (pages[i] or "") end
		end
	end
	eq((table.concat(loud, "\n\n"):gsub("%z", "\\0")), "", #loud .. " loud lines")
end

local function quiet(source)
	--: is(source, String)
	return html.written(html.quieted((html.read(source))).root)
end
--: is_function(quiet, { String }, { String })

function T.a_quieted_page_keeps_what_is_shown()
	eq(quiet('<!doctype html><meta charset=latin1><meta http-equiv=refresh content="0;url=x"><base href=x><link rel=stylesheet href=x><title>A&B</title><style>a > b { c: "<b>" }</style><script>x()</script><body onload=x()>' ..
		'<a href="https://example.org/?a&b" ping=x target=_blank>a</a><a href="JavaScript:x()">b</a><img src="cid:1" onerror=x()><object data=x>c</object><iframe src=x></iframe><noscript><b>d</b></noscript><svg><use xlink:href="#a"/></svg>'),
		'<html><head><meta charset="utf-8"><title>A&amp;B</title><style>a > b { c: "\\3c b>" }</style></head><body><a href="https://example.org/?a&amp;b" target="_blank">a</a><a>b</a><img src="cid:1"><b>d</b><svg><use xlink:href="#a"></use></svg></body></html>')
	for _, address in ipairs({ "javascript:x()", " \1javascript:x()", "java\nscript:x()", "JAVASCRIPT&colon;x()", "&#106;avascript:x()", "vbscript:x()" }) do
		eq(quiet('<a href="' .. address .. '">'), "<html><head></head><body><a></a></body></html>", address)
	end
end

function T.what_is_written_is_the_same_again()
	for _, source in ipairs({ "<pre>\n\nx</pre><textarea>\n\n&lt;b></textarea>", '<p title="&quot;&nbsp;<&amp;">a&nbsp;&lt;<br>b', "<svg viewBox='0 0 1 1'><foreignObject><p>x</foreignObject></svg>", "<style>a > b & c</style><xmp><b></xmp>" }) do
		local once = html.written(html.read(source).root)
		eq(html.written(html.read(once).root), once)
	end
	eq(html.written(html.read('<p b="1" a=\'"<>\'>&amp;&lt;&gt;"').root), '<html><head></head><body><p a="&quot;&lt;&gt;" b="1">&amp;&lt;&gt;"</p></body></html>')
end

function T.elements_know_where_they_began()
	local source = "<!doctype html>\r\n<body>ä<b>x<p>y</b>z"
	local page = html.read(source)
	local places = {}
	--: is(places, List(String))
	for i, element in ipairs(tree.all(page.root, nil)) do places[i] = element.name .. " " .. element.from_byte end
	eq(table.concat(places, ", "), "head -1, body 17, b 25, p 29, b 25")
	eq(source:sub(26, 28), "<b>")
end

function T.charsets()
	local function reads(bytes, said, text)
		--: is(bytes, String); is(said, Optional(String)); is(text, String)
		local got, why = html.decoded(bytes, said)
		eq(got, text, why)
	end
	reads("\239\187\191ä", "windows-1252", "ä")
	reads("\255\254a\0\61\216\0\222", nil, "a😀")
	reads("\254\255\0a\216\61\0b", nil, "a\239\191\189b")
	reads("\228", " ISO-8859-1 ", "ä")
	reads("\128\228", nil, "€ä")
	reads("a\0\228\0", "utf-16", "aä")
	reads("\164", "ISO-8859-15", "€")
	reads("\207\240", "windows-1251", "Пр")
	reads("\240\210", "koi8-r", "Пр")
	reads("<meta charset=utf-8>ä", nil, "<meta charset=utf-8>ä")
	reads("<meta charset=utf-16>ä", nil, "<meta charset=utf-16>ä")
	reads("\130\160\129", "sjis", "あ\239\191\189")
	reads("\196\227", "gb2312", "你")
	reads("<!-- <meta charset=utf-8> -->\228", nil, "<!-- <meta charset=utf-8> -->ä")
	reads('<META content="text/html; Charset = \'utf-8\'" http-equiv=content-type>ä', nil, '<META content="text/html; Charset = \'utf-8\'" http-equiv=content-type>ä')
	-- As many replacements as browsers make: one for each beginning that could have been a letter.
	reads("a\240\159\152b\192\175\237\160\128\255", "utf-8", "a\239\191\189b" .. ("\239\191\189"):rep(6))
	for charset, why in pairs({ ["iso-2022-jp"] = "The character encoding iso-2022-jp isn't supported yet.", ["klingon"] = "Unknown character encoding “klingon”." }) do
		local text, told = html.decoded("a", charset)
		eq(text, nil)
		eq(told, why)
	end
end

-- Pages made to take long or to be too deep: a quarter of a megabyte of the same.
function T.hostile_pages_are_read()
	for _, part in ipairs({ "<div>", "<b>", "<a><div>", "<table><tr><td>", "<table>", "<svg><p>", "<svg>", "<template>", "<select><option>x", "<object><p><b>", "<!--", "</", "<a =", "&a", "<b><i><u></b>x</i>", "</x>", "<title></titl", "<a><table><a>", "<" }) do
		local page = html.read(part:rep(math.floor(2 ^ 18 / #part)))
		local deepest, todo, depths = 0, { page.root }, { 1 }
		--: is(todo, List(tree.Element)); is(depths, List(Number))
		while #todo > 0 do
			local element, depth = table.remove(todo), table.remove(depths) or 0
			deepest = math.max(deepest, depth)
			for _, node in ipairs(element and element.nodes or {}) do
				if node.is == "element" then todo[#todo + 1], depths[#depths + 1] = node, depth + 1 else continue end
			end
		end
		assert(deepest <= 513, part .. " is " .. deepest .. " deep")
		html.written(html.quieted(page).root)
	end
	-- Each paragraph opens all of the formats again.
	local formats = {}
	--: is(formats, List(String))
	for i = 1, 500 do formats[i] = "<b a=" .. i .. ">" end
	assert(#tree.all(html.read(table.concat(formats) .. ("<p>x"):rep(20000)).root, nil) < 400000)
end

return T
