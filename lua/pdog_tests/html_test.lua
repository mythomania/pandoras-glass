-- lua/pages/html.lua and what it is made of, with the tests that browsers use, and with what a browser makes of the same.
--
-- data/tests/pages/trees: the tests of tree construction of web-platform-tests (html/syntax/parsing/resources; see its LICENSE.md).
-- data/tests/pages/tokens: tests of tokens of html5lib-tests (see its LICENSE). Left out, as they are big and pass: test3 and namedEntities.
local support = ...
local eq = support.eq
local html = require("pages.html")
local json = require("web.json")
local tokens = require("pages.html_tokenizer")
local tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")

local shared = support.load("pages/lines.lua")
local joined, lines_of, text_in, list_in = shared.joined, shared.lines_of, shared.text_in, shared.list_in

-- As lua/pdog_tests/pages/lines.lua has it.
--: Line = { depth = Number, says = String, is_text = Boolean }

local T = {}

local NAMES = "adoption01 adoption02 blocks comments01 doctype01 domjs-unsafe entities01 entities02 foreign-fragment html5test-com inbody01 isindex main-element math menuitem-element namespace-sensitivity noscript01 " ..
	"pending-spec-changes pending-spec-changes-plain-text-unsafe plain-text-unsafe processing-instructions quirks01 ruby scriptdata01 scripted_adoption01 scripted_ark scripted_foster01 scripted_webkit01 " ..
	"search-element svg tables01 template tests1 tests2 tests3 tests4 tests5 tests6 tests7 tests8 tests9 tests10 tests11 tests12 tests14 tests15 tests16 tests17 tests18 tests19 tests20 tests21 tests22 tests23 " ..
	"tests24 tests25 tests26 tests_innerHTML_1 tricky01 void-in-phrasing webkit01 webkit02"

-- What a test expects, without what isn't in our trees.
local function expected(text)
	--: is(text, String)
	--: returns(String)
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

-- The parts of a file, each from its "#data" on.
local function tests_in(file)
	--: is(file, String)
	--: returns(List(String))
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

-- The standard has a <selectedcontent> show a copy of the option that is chosen. We don't make it.
local DIFFERENT = { ["webkit02 45"] = true, ["webkit02 46"] = true, ["webkit02 47"] = true, ["webkit02 48"] = true }
--: is(DIFFERENT, Map(String, Boolean))

function T.trees_are_those_of_browsers()
	local right, wrong, scripts = 0, {}, 0
	--: is(wrong, List(String))
	for name in NAMES:gmatch("%S+") do
		for number, test in ipairs(tests_in(support.read("data/tests/pages/trees/" .. name .. ".dat"))) do
			local source = test:match("^(.-)\n#errors") or test:match("^#errors") and "" or error(name .. ": no #errors")
			local wanted = (test:match("\n#document\n(.*)$") or test:match("\n#document()$") and "" or error(name .. ": no #document")):gsub("\n#description\n.*$", ""):gsub("\n+$", "")
			local context = test:match("\n#document%-fragment\n([^\n]*)\n")
			if test:find("\n#script-on\n", 1, true) then scripts = scripts + 1 else
				local got = ""
				if context then
					local kind, word = context:match("^(%a+) (%S+)$")
					local at = kind == "svg" and tree.create_element(word or "", {}, -1, "svg") or kind == "math" and tree.create_element(word or "", {}, -1, "math") or tree.create_element(context, {}, -1, "html")
					local root, contents = html.parse_fragment(source, at)
					got = joined(lines_of(root, contents, 0))
				else
					local page, contents = html.parse_page(source)
					local all = tree.create_element("", {}, -1, "html")
					tree.append_child(all, page.root)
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

local STATES = { ["Data state"] = "data", ["PLAINTEXT state"] = "plaintext", ["RCDATA state"] = "rcdata", ["RAWTEXT state"] = "rawtext", ["Script data state"] = "script_data", ["CDATA section state"] = "cdata" }
--: is(STATES, Map(String, String))

local function pairs_of(attributes)
	--: is(attributes, Map(String, String))
	--: returns(String)
	local all = {}
	--: is(all, List(String))
	for name, value in pairs(attributes) do all[#all + 1] = name .. "=" .. value end
	table.sort(all)
	return table.concat(all, " ")
end

-- "\\u0000" within a text, as some of the tests write what JSON can't say.
local function unescaped(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\\u(%x%x%x%x)", function(digits)
		--: is(digits, String)
		return utf8.encode_code_point(tonumber(digits, 16) or 0)
	end))
end

function T.tokens_are_those_of_the_standard()
	local right, wrong = 0, {}
	--: is(wrong, List(String))
	for name in ("test1 test2 test4 contentModelFlags escapeFlag entities domjs numericEntities unicodeChars unicodeCharsProblematic pendingSpecChanges"):gmatch("%S+") do
		local text = support.read("data/tests/pages/tokens/" .. name .. ".test")
		-- Halves of pairs aren't letters, and no text in UTF-8 has them.
		text = text:gsub("(\\u[dD][89aAbB]%x%x)(\\u[dD][c-fC-F]%x%x)", function(first, second)
			--: is(first, String); is(second, String)
			return utf8.encode_code_point(0x10000 + ((tonumber(first:sub(3), 16) or 0) - 0xD800) * 1024 + (tonumber(second:sub(3), 16) or 0) - 0xDC00)
		end)
		local file = assert(json.parse((text:gsub("\\u[dD][89a-fA-F]%x%x", "\\uFFFD"))))
		assert(type(file) == "table" and file.discriminator == "object")
		for _, test in ipairs(list_in(file.fields.tests)) do
			assert(type(test) == "table" and test.discriminator == "object")
			local fields = test.fields
			local function said(value)
				--: is(value, Optional(json.Json))
				--: returns(String)
				return fields.doubleEscaped and unescaped(text_in(value)) or text_in(value)
			end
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
					if type(given) ~= "table" then error("attributes that aren't an object") elseif given.discriminator == "object" then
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
				local all = tokens.create_tokenizer(within == "cdata" and "<![CDATA[" .. source or source)
				all.is_cdata_allowed = within == "cdata"
				all.tokenizer_state = within == "cdata" and "data" or within
				all.appropriate_end_tag_name = fields.lastStartTag and text_in(fields.lastStartTag) or "NONE"
				local got, before = {}, ""
				--: is(got, List(String))
				while true do
					local kind = all:read_next_token()
					if kind == "end_of_file" then break end
					if kind == "text" then
						if before == "text" then got[#got] = (got[#got] or "") .. all.text elseif all.text ~= "" then got[#got + 1] = "text " .. all.text end
					elseif kind == "comment" then got[#got + 1] = "comment"
					elseif kind == "doctype" then
						got[#got + 1] = ("doctype %s|%s|%s|%s"):format(all.name, all.has_public_identifier and all.public_identifier or "-", all.has_system_identifier and all.system_identifier or "-", tostring(all.is_force_quirks))
					elseif kind == "start_tag" then got[#got + 1] = "start " .. all.name .. " " .. pairs_of(all.attributes) .. (all.is_self_closing and "/" or "")
					else
						got[#got + 1] = "end " .. all.name
						all.tokenizer_state = "data"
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

local function quiet(source)
	--: is(source, String)
	--: returns(String)
	return html.serialize(html.sanitize_page((html.parse_page(source))).root)
end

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
		local once = html.serialize(html.parse_page(source).root)
		eq(html.serialize(html.parse_page(once).root), once)
	end
	eq(html.serialize(html.parse_page('<p b="1" a=\'"<>\'>&amp;&lt;&gt;"').root), '<html><head></head><body><p a="&quot;&lt;&gt;" b="1">&amp;&lt;&gt;"</p></body></html>')
end

function T.elements_know_where_they_began()
	local source = "<!doctype html>\r\n<body>ä<b>x<p>y</b>z"
	local page = html.parse_page(source)
	local places = {}
	--: is(places, List(String))
	for i, element in ipairs(tree.list_descendant_elements(page.root)) do places[i] = element.name .. " " .. element.start_byte end
	eq(table.concat(places, ", "), "head -1, body 17, b 25, p 29, b 25")
	eq(source:sub(26, 28), "<b>")
end

function T.charsets()
	local function reads(bytes, said, text)
		--: is(bytes, String); is(said, Optional(String)); is(text, String)
		local got, why = html.decode_to_utf8(bytes, said)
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
	for charset, why in pairs({ ["iso-2022-jp"] = "The character encoding iso-2022-jp isn't supported.", ["klingon"] = "Unknown character encoding “klingon”." }) do
		local text, told = html.decode_to_utf8("a", charset)
		eq(text, nil)
		eq(told, why)
	end
end

-- Pages made to take long or to be too deep: a quarter of a megabyte of the same.
function T.hostile_pages_are_read()
	for _, part in ipairs({ "<div>", "<b>", "<a><div>", "<table><tr><td>", "<table>", "<svg><p>", "<svg>", "<template>", "<select><option>x", "<object><p><b>", "<!--", "</", "<a =", "&a", "<b><i><u></b>x</i>", "</x>", "<title></titl", "<a><table><a>", "<" }) do
		local page = html.parse_page(part:rep(math.floor(2 ^ 18 / #part)))
		local deepest, todo, depths = 0, { page.root }, { 1 }
		--: is(todo, List(tree.Element)); is(depths, List(Number))
		while #todo > 0 do
			local element, depth = table.remove(todo), table.remove(depths) or 0
			deepest = math.max(deepest, depth)
			for _, node in ipairs(element and element.child_nodes or {}) do
				if node.discriminator == "element" then todo[#todo + 1], depths[#depths + 1] = node, depth + 1 else continue end
			end
		end
		assert(deepest <= 513, part .. " is " .. deepest .. " deep")
		html.serialize(html.sanitize_page(page).root)
	end
	-- Each paragraph opens all of the formats again.
	local formats = {}
	--: is(formats, List(String))
	for i = 1, 500 do formats[i] = "<b a=" .. i .. ">" end
	assert(#tree.list_descendant_elements(html.parse_page(table.concat(formats) .. ("<p>x"):rep(20000)).root) < 400000)
end

return T
