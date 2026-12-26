-- HTML: read into a tree as the standard of WHATWG says it (https://html.spec.whatwg.org/multipage/parsing.html), and written again.
--
--   html.read(source) -> a Page, contents. As a browser reads it that runs no scripts. source: UTF-8, as from html.decoded; from_byte in the tree counts its bytes. Comments aren't in
--     the tree. contents: what the page's templates hold, which isn't in the tree either: an element with it for each <template>
--   html.piece(source, context) -> an element that holds what the source is inside of the element `context`, contents. As what is set as its innerHTML. context: tree.element("div", …)
--   html.decoded(bytes, said) -> text in UTF-8; or nil, why. said: the charset according to whoever sent it, or nil. It's read from the first of these that says it:
--     its first bytes (a byte order mark), said, the page itself (<meta charset>); else it's Windows-1252
--   html.written(element) -> the element in HTML, as outerHTML would be, but that attributes are in the order of the alphabet, and a line break at the beginning of a <pre> is written so
--     that it's still there when it's read
--   html.quieted(page) -> the same page, changed: without what runs, loads another page or changes where addresses lead, and so that it stays without it if it's written and
--     another engine reads it, with scripts or without. Pictures and styles stay, with their addresses: whoever shows it has to keep the network away from it
--   html.reader(names), html.text(element), html.each(element, hear): pages.html_rough's, for feeds, stores and what is on a page, which work on net.xml's tree
-- TODO: one reader for both. What html.read makes has all that the rough one has, but as another tree.
local build = require("pages.html_tree")
local charsets = require("pages.charsets")
local encodings = require("unicode.encodings")
local rough = require("pages.html_rough")
local tokens = require("pages.html_tokens")
local tree = require("pages.tree")
local utf8 = require("unicode.utf8")

local M = {}

function M.read(source)
	--: is(source, String)
	return build.page(source)
end
--: is_function(M.read, { String }, { tree.Page, Map(tree.Element, tree.Element) })

function M.piece(source, context)
	--: is(source, String); is(context, tree.Element)
	return build.piece(source, context)
end
--: is_function(M.piece, { String, tree.Element }, { tree.Element, Map(tree.Element, tree.Element) })

-- Charsets: https://encoding.spec.whatwg.org/

local REPLACEMENT = "\239\191\189"

-- The lead bytes of UTF-8: how many bytes follow, and between which the first of them is.
local function lead_of(byte)
	--: is(byte, Number)
	if byte >= 0xC2 and byte <= 0xDF then return 1, 0x80, 0xBF end
	if byte >= 0xE0 and byte <= 0xEF then return 2, byte == 0xE0 and 0xA0 or 0x80, byte == 0xED and 0x9F or 0xBF end
	if byte >= 0xF0 and byte <= 0xF4 then return 3, byte == 0xF0 and 0x90 or 0x80, byte == 0xF4 and 0x8F or 0xBF end
	return 0, 0, 0
end
--: is_function(lead_of, { Number }, { Number, Number, Number })

local function from_utf8(bytes)
	--: is(bytes, String)
	local at = bytes:find("[\128-\255]")
	if not at then return bytes end
	local out, from = {}, 1
	--: is(out, List(String))
	while at do
		local count, low, high = lead_of(bytes:byte(at) or 0)
		local good = 1
		while good <= count do
			local byte = bytes:byte(at + good)
			if not byte or byte < low or byte > high then break end
			low, high, good = 0x80, 0xBF, good + 1
		end
		if count == 0 or good <= count then
			out[#out + 1] = bytes:sub(from, at - 1)
			out[#out + 1] = REPLACEMENT
			from = at + good
		end
		at = bytes:find("[\128-\255]", at + good)
	end
	if from == 1 then return bytes end
	out[#out + 1] = bytes:sub(from)
	return table.concat(out)
end
--: is_function(from_utf8, { String }, { String })

local function from_utf16(bytes, is_big)
	--: is(bytes, String); is(is_big, Boolean)
	local out, first = {}, nil
	--: is(out, List(String)); is(first, Optional(Number))
	for i = 1, #bytes - 1, 2 do
		local one, two = bytes:byte(i, i + 1)
		local unit = is_big and (one or 0) * 256 + (two or 0) or (two or 0) * 256 + (one or 0)
		if first and unit >= 0xDC00 and unit < 0xE000 then
			out[#out + 1] = utf8.char(0x10000 + (first - 0xD800) * 1024 + unit - 0xDC00)
			first = nil
		else
			if first then out[#out + 1] = REPLACEMENT end
			first = nil
			if unit >= 0xD800 and unit < 0xDC00 then first = unit
			elseif unit >= 0xDC00 and unit < 0xE000 then out[#out + 1] = REPLACEMENT
			else out[#out + 1] = utf8.char(unit) end
		end
	end
	if first or #bytes % 2 == 1 then out[#out + 1] = REPLACEMENT end
	return table.concat(out)
end
--: is_function(from_utf16, { String, Boolean }, { String })

local function from_single(bytes, letters)
	--: is(bytes, String); is(letters, String)
	local of, byte = {}, 128
	--: is(of, Map(String, String))
	for letter in letters:gmatch("[^\128-\191][\128-\191]*") do
		of[string.char(byte)] = letter
		byte = byte + 1
	end
	return (bytes:gsub("[\128-\255]", of))
end
--: is_function(from_single, { String, String }, { String })

local TWO_BYTES = { shift_jis = true, ["euc-jp"] = true, gb18030 = true, big5 = true, ["euc-kr"] = true } --: is(TWO_BYTES, Set(String))

local function charset_of(label)
	--: is(label, String)
	return charsets.labels[(label:gsub("^[\t\n\f\r ]+", ""):gsub("[\t\n\f\r ]+$", "")):lower()]
end
--: is_function(charset_of, { String }, { Optional(String) })

-- The charset in a "text/html; charset=…": https://html.spec.whatwg.org/multipage/urls-and-fetching.html#extracting-character-encodings-from-meta-elements
local function charset_in(content)
	--: is(content, String)
	local at = 1
	local small = content:lower()
	while true do
		local _, finish = small:find("charset", at, true)
		if not finish then return nil end
		local value = content:match("^[\t\n\f\r ]*=[\t\n\f\r ]*(.*)", finish + 1)
		if value then
			if value:find('^"') then return value:match('^"([^"]*)"') end
			if value:find("^'") then return value:match("^'([^']*)'") end
			return value:match("^[^\t\n\f\r ;]*")
		end
		at = finish + 1
	end
end
--: is_function(charset_in, { String }, { Optional(String) })

-- What the page says itself in its first 1024 bytes, as a label: https://html.spec.whatwg.org/multipage/parsing.html#prescan-a-byte-stream-to-determine-its-encoding
local function label_in(bytes)
	--: is(bytes, String)
	local start = bytes:sub(1, 1024)
	if start:sub(1, 6) == "<\0?\0x\0" then return "utf-16le" elseif start:sub(1, 6) == "\0<\0?\0x" then return "utf-16be" end
	local all = tokens.new(start)
	while true do
		local kind = all:next()
		if kind == "over" then return nil end
		if kind == "start" and all.name == "meta" then
			local label = all.attributes.charset
			local content = all.attributes.content
			if not label and content and (all.attributes["http-equiv"] or ""):lower() == "content-type" then label = charset_in(content) end
			if label and charset_of(label) then return label end
		end
	end
end
--: is_function(label_in, { String }, { Optional(String) })

function M.decoded(bytes, said)
	--: is(bytes, String); is(said, Optional(String))
	if bytes:sub(1, 3) == "\239\187\191" then return from_utf8(bytes:sub(4)) end
	if bytes:sub(1, 2) == "\255\254" then return from_utf16(bytes:sub(3), false) end
	if bytes:sub(1, 2) == "\254\255" then return from_utf16(bytes:sub(3), true) end
	local charset = nil
	--: is(charset, Optional(String))
	if said and said ~= "" then
		charset = charset_of(said)
		if not charset then return nil, "Unknown character encoding “" .. said .. "”." end
	else
		charset = charset_of(label_in(bytes) or "windows-1252")
		-- Whoever could read that it says so has read single bytes.
		if (charset == "utf-16le" or charset == "utf-16be") and not bytes:sub(1, 6):find("%z") then charset = "utf-8" end
		if charset == "x-user-defined" then charset = "windows-1252" end
	end
	if charset == "utf-8" then return from_utf8(bytes) end
	if charset == "utf-16le" or charset == "utf-16be" then return from_utf16(bytes, charset == "utf-16be") end
	local letters = charsets.bytes[charset or ""]
	if letters then return from_single(bytes, letters) end
	if charset == "gbk" then charset = "gb18030" end
	if charset and TWO_BYTES[charset] then return (encodings.decoded(bytes, charset):gsub("\239[\158\159][\128-\191]", REPLACEMENT)) end
	return nil, "The character encoding " .. (charset or "") .. " isn't supported yet."
end
--: is_function(M.decoded, { String, Optional(String) }, { Optional(String), Optional(String) })

-- Writing: https://html.spec.whatwg.org/multipage/parsing.html#serialising-html-fragments

local EMPTY = { area = true, base = true, basefont = true, bgsound = true, br = true, col = true, embed = true, frame = true, hr = true, img = true, input = true, keygen = true, link = true,
	meta = true, param = true, source = true, track = true, wbr = true }
--: is(EMPTY, Map(String, Boolean))
-- What is in these is written as it is. <noscript> isn't one of them, as in a browser without scripts.
local RAW = { style = true, script = true, xmp = true, iframe = true, noembed = true, noframes = true, plaintext = true }
--: is(RAW, Map(String, Boolean))

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["\194\160"] = "&nbsp;" }
--: is(ESCAPES, Map(String, String))

local function escaped(text)
	--: is(text, String)
	return (text:gsub("[&<>]", ESCAPES):gsub("\194\160", "&nbsp;"))
end
--: is_function(escaped, { String }, { String })

function M.written(element)
	--: is(element, tree.Element)
	local out = {}
	--: is(out, List(String))
	-- What is still to be written, the next one last: a node, or the end of an element.
	local todo, ends = { element }, { false }
	--: is(todo, List(tree.Node)); is(ends, List(Boolean))
	while #todo > 0 do
		local node, is_end = table.remove(todo), table.remove(ends)
		if not node then break end
		if node.is == "text" then
			local parent = node.parent
			out[#out + 1] = parent and parent.kind == "html" and RAW[parent.name] and node.text or escaped(node.text)
		elseif is_end then out[#out + 1] = "</" .. node.name .. ">"
		else
			local names = {}
			--: is(names, List(String))
			for name in pairs(node.attributes) do names[#names + 1] = name end
			table.sort(names)
			out[#out + 1] = "<" .. node.name
			for _, name in ipairs(names) do out[#out + 1] = " " .. name .. '="' .. escaped(node.attributes[name] or ""):gsub('"', "&quot;") .. '"' end
			out[#out + 1] = ">"
			local first = node.nodes[1]
			if node.kind == "html" and (node.name == "pre" or node.name == "listing" or node.name == "textarea") and first and first.is == "text" and first.text:sub(1, 1) == "\n" then out[#out + 1] = "\n" end
			if node.kind ~= "html" or not EMPTY[node.name] then
				todo[#todo + 1], ends[#ends + 1] = node, true
				for i = #node.nodes, 1, -1 do
					local inner = node.nodes[i]
					if inner then todo[#todo + 1], ends[#ends + 1] = inner, false end
				end
			end
		end
	end
	return table.concat(out)
end
--: is_function(M.written, { tree.Element }, { String })

-- Elements that go with all that is in them. SVG's <set> and <animate> can give an element another address or an "onclick" after it was looked at.
local LOUD = { script = true, base = true, link = true, object = true, embed = true, applet = true, iframe = true, frame = true, portal = true, fencedframe = true,
	template = true, noembed = true, noframes = true, set = true, animate = true, animatemotion = true, animatetransform = true, animatecolor = true, handler = true, listener = true }
--: is(LOUD, Map(String, Boolean))
-- Attributes that are the address of what is opened, run or loaded.
local ADDRESSES = { href = true, ["xlink:href"] = true, src = true, action = true, formaction = true, data = true, background = true, poster = true, cite = true, longdesc = true, lowsrc = true,
	dynsrc = true, codebase = true, from = true, to = true, values = true, by = true }
--: is(ADDRESSES, Map(String, Boolean))
-- ping: tells others which link was followed. srcdoc: a page. manifest and profile: loaded with it. target and the others stay.
local DROPPED = { srcdoc = true, ping = true, manifest = true, autofocus = true, nonce = true, is = true, attributionsrc = true, ["xml:base"] = true }
--: is(DROPPED, Map(String, Boolean))

-- Whether an address runs what it says. Browsers leave out what no address has in it (https://url.spec.whatwg.org/#concept-basic-url-parser).
local function runs(address)
	--: is(address, String)
	local scheme = address:gsub("[%z\1-\32\127]", ""):lower():match("^([%w+.-]+):")
	return scheme == "javascript" or scheme == "vbscript" or scheme == "livescript"
end
--: is_function(runs, { String }, { Boolean })

local function quieted_attributes(element)
	--: is(element, tree.Element)
	local kept = {}
	--: is(kept, Map(String, String))
	for name, value in pairs(element.attributes) do
		local small = name:lower()
		-- "<svg:a xlink:href" and any other name before the ":" mean the same to some.
		local last = small:match("[^:]*$") or small
		if small:sub(1, 2) ~= "on" and last:sub(1, 2) ~= "on" and not DROPPED[small] and not ((ADDRESSES[small] or ADDRESSES[last]) and runs(value)) then kept[name] = value end
	end
	element.attributes = kept
end

local function is_loud(element)
	--: is(element, tree.Element)
	local name = element.name:lower()
	name = name:match("[^:]*$") or name
	if name ~= "meta" then return LOUD[name] == true end
	-- Any other can go to another page or say what is allowed. What is written is in UTF-8, whatever it was before.
	if not element.attributes.charset then return true end
	element.attributes = { charset = "utf-8" }
	return false
end
--: is_function(is_loud, { tree.Element }, { Boolean })

-- What is in a <style> is written as it is, so that nothing in it may look like a tag: in another place than it was, it could be one. "\3c " is "<" in CSS.
local function quieted_style(element)
	--: is(element, tree.Element)
	for _, node in ipairs(element.nodes) do
		if node.is == "text" then node.text = node.text:gsub("<([%a/!?])", "\\3c %1") else continue end
	end
end

function M.quieted(page)
	--: is(page, tree.Page)
	local todo = { page.root }
	--: is(todo, List(tree.Element))
	while #todo > 0 do
		local element = table.remove(todo)
		if not element then break end
		quieted_attributes(element)
		local kept = {}
		--: is(kept, List(tree.Node))
		local waiting = {}
		--: is(waiting, List(tree.Node))
		local function wait(nodes)
			--: is(nodes, List(tree.Node))
			for i = #nodes, 1, -1 do
				local node = nodes[i]
				if node then waiting[#waiting + 1] = node end
			end
		end
		--: is_function(wait, { List(tree.Node) }, {})
		wait(element.nodes)
		while #waiting > 0 do
			local node = table.remove(waiting)
			if not node then break end
			node.parent, node.index = nil, 0
			if node.is == "text" then kept[#kept + 1] = node
			elseif node.name:lower() == "noscript" then
				-- With scripts, a browser doesn't take what is in it for elements, so that something else would be in it than what was looked at.
				wait(node.nodes)
			elseif not is_loud(node) then
				if node.kind == "html" then
					if node.name == "style" then quieted_style(node) elseif node.name == "xmp" or node.name == "plaintext" then node.name = "pre" end
				end
				kept[#kept + 1] = node
				todo[#todo + 1] = node
			else continue end
		end
		element.nodes = kept
		for i, node in ipairs(kept) do node.parent, node.index = element, i end
	end
	return page
end
--: is_function(M.quieted, { tree.Page }, { tree.Page })

M.reader, M.text, M.each = rough.reader, rough.text, rough.each

return M
