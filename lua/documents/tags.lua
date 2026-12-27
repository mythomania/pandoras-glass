-- XML and HTML as a tree in which each part knows where it is in the source, so that it can be changed there. lua/net/xml.lua is for what is only read.
--
--   tags.read(text, is_html, is_xhtml) -> the outermost Element, whose name is "", or nil and why not. HTML is read as people write it: ends can be missing, and nothing is an error. It isn't what
--     the HTML standard makes of broken pages, such as what is in a table but in no cell. is_xhtml: "<p/>" has nothing in it, as in ebooks
--   tags.decoded(text, from, to, is_html, emit): a stretch of the source as what it says: emit(what it says, from, to, is_exact), piece by piece
--   tags.plain(text, element, is_html) -> all text in it
--   tags.attribute(element, name) -> its value, or nil
--   tags.child(element, name) -> the first Element in it with this name, or nil. tags.children(element, name): all; name: nil for any
--   tags.escaped(text) -> as it's written in a text or an attribute of both
--   tags.said(text, is_html) -> what a piece of the source without any tags says
--   Element: name: without a prefix, and small in HTML. prefix: such as "w". from, to: all of it, with its tags; the first byte is 0. inner_from, inner_to: without. If something has
--     no end of its own, its end is where it's clear that it's over. is_single: written as one tag
local utf8 = require("unicode.utf8")

local M = {}

--: Text = { is = "text", from = Number, to = Number }
--: Element = { is = "element", name = String, prefix = String, attributes = Map(String, String), nodes = List(Node), from = Number, inner_from = Number, inner_to = Number, to = Number, is_single = Boolean }
--: Node = OneOf(Text, Element)

local DEEPEST = 200
local function set(text)
	--: is(text, String)
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end
-- The HTML standard, 13.1.2: elements without content, and those whose content isn't HTML.
local VOID = set("area base br col embed hr img input link meta source track wbr param")
local RAW = set("script style textarea title xmp iframe noembed noframes")
-- 13.1.2.4: what ends a paragraph that has no end of its own.
local ENDS_P = set("address article aside blockquote details dialog div dl fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hgroup hr main menu nav ol p pre search section table ul")
-- What the beginning of one ends of those that are open, up to the one in the second place.
local ENDS = { li = { set("li p"), set("ul ol menu") }, dt = { set("dt dd p"), set("dl") }, dd = { set("dt dd p"), set("dl") }, tr = { set("tr td th p caption colgroup"), set("table thead tbody tfoot") }, td = { set("td th p"), set("tr table") },
	th = { set("td th p"), set("tr table") }, tbody = { set("thead tbody tfoot tr td th p caption colgroup"), set("table") }, tfoot = { set("thead tbody tfoot tr td th p"), set("table") }, thead = { set("caption colgroup p"), set("table") },
	option = { set("option"), set("select") } }
--: is(ENDS, Map(String, List(Set(String))))

local NAMED = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'" }
--: is(NAMED, Map(String, String))
do
	local at = 160
	for name in ("nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest " ..
		"Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig " ..
		"agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml"):gmatch("%S+") do
		NAMED[name] = utf8.char(at)
		at = at + 1
	end
	for name, code in ("OElig 338 oelig 339 Scaron 352 scaron 353 Yuml 376 fnof 402 circ 710 tilde 732 Alpha 913 Beta 914 Gamma 915 Delta 916 Epsilon 917 Zeta 918 Eta 919 Theta 920 Iota 921 Kappa 922 Lambda 923 Mu 924 Nu 925 Xi 926 Omicron 927 Pi 928 " ..
		"Rho 929 Sigma 931 Tau 932 Upsilon 933 Phi 934 Chi 935 Psi 936 Omega 937 alpha 945 beta 946 gamma 947 delta 948 epsilon 949 zeta 950 eta 951 theta 952 iota 953 kappa 954 lambda 955 mu 956 nu 957 xi 958 omicron 959 pi 960 rho 961 " ..
		"sigmaf 962 sigma 963 tau 964 upsilon 965 phi 966 chi 967 psi 968 omega 969 ensp 8194 emsp 8195 thinsp 8201 zwnj 8204 zwj 8205 lrm 8206 rlm 8207 ndash 8211 mdash 8212 lsquo 8216 rsquo 8217 sbquo 8218 ldquo 8220 rdquo 8221 bdquo 8222 " ..
		"dagger 8224 Dagger 8225 bull 8226 hellip 8230 permil 8240 prime 8242 Prime 8243 lsaquo 8249 rsaquo 8250 oline 8254 euro 8364 trade 8482 larr 8592 uarr 8593 rarr 8594 darr 8595 harr 8596 lArr 8656 rArr 8658 hArr 8660 forall 8704 part 8706 " ..
		"exist 8707 empty 8709 nabla 8711 isin 8712 notin 8713 ni 8715 prod 8719 sum 8721 minus 8722 lowast 8727 radic 8730 prop 8733 infin 8734 ang 8736 and 8743 or 8744 cap 8745 cup 8746 int 8747 there4 8756 sim 8764 cong 8773 asymp 8776 ne 8800 " ..
		"equiv 8801 le 8804 ge 8805 sub 8834 sup 8835 nsub 8836 sube 8838 supe 8839 oplus 8853 otimes 8855 perp 8869 sdot 8901 loz 9674 spades 9824 clubs 9827 hearts 9829 diams 9830"):gmatch("(%a+%d*) (%d+)") do NAMED[name] = utf8.char(tonumber(code) or 0) end
end

-- What "&...;" at a place stands for, and where it ends; nil if it stands for itself.
function M.entity(text, at, is_html)
	--: is(text, String); is(at, Number); is(is_html, Boolean)
	local name, after = text:match("^&(#?%w+);()", at)
	if not name or not after then return nil, at end
	local known = NAMED[name]
	if known and (is_html or #known == 1) then return known, after end
	local code = name:match("^#(%d+)$")
	local hex = name:match("^#[xX](%x+)$")
	local number = code and #code < 8 and tonumber(code) or hex and #hex < 7 and tonumber(hex, 16) or nil
	if not number then return nil, at end
	if number == 0 or number > 0x10FFFF or number >= 0xD800 and number <= 0xDFFF then return "\239\191\189", after end
	return utf8.char(number), after
end
--: is_function(M.entity, { String, Number, Boolean }, { Optional(String), Number })

function M.decoded(text, from, to, is_html, emit)
	--: is(text, String); is(from, Number); is(to, Number); is(is_html, Boolean); is(emit, Function({ String, Number, Number, Boolean }, {}))
	local at, plain = from, from
	while at < to do
		local found = text:find("&", at + 1, true)
		if not found or found > to then break end
		local said, after = M.entity(text, found, is_html)
		if said then
			if found - 1 > plain then emit(text:sub(plain + 1, found - 1), plain, found - 1, true) end
			emit(said, found - 1, after - 1, false)
			at, plain = after - 1, after - 1
		else at = found end
	end
	if to > plain then emit(text:sub(plain + 1, to), plain, to, true) end
end
--: is_function(M.decoded, { String, Number, Number, Boolean, Function({ String, Number, Number, Boolean }, {}) }, {})

local function said(text, is_html)
	--: is(text, String); is(is_html, Boolean)
	if not text:find("&", 1, true) then return text end
	local parts = {}
	--: is(parts, List(String))
	M.decoded(text, 0, #text, is_html, function(one) parts[#parts + 1] = one end)
	return table.concat(parts)
end

-- The name, the attributes and where it goes on, of a tag that begins at `at` (counted from 1).
local function tag(text, at, is_html)
	--: is(text, String); is(at, Number); is(is_html, Boolean)
	local name, after = text:match("^<([%a_:][^%s/>]*)()", at)
	if not name or not after then return nil end
	local attributes = {}
	--: is(attributes, Map(String, String))
	while true do
		after = text:match("^[%s/]*()", after) or after
		if text:sub(after, after) == ">" then break end
		local key, stop = text:match("^([^%s=/>]+)%s*()", after)
		if not key or not stop then return nil end
		if is_html then key = key:lower() end
		local value = ""
		if text:sub(stop, stop) == "=" then
			local quote, begins = text:match("^=%s*([\"'])()", stop)
			if quote and begins then
				local ends = text:find(quote, begins, true)
				if not ends then return nil end
				value, stop = text:sub(begins, ends - 1), ends + 1
			else
				local bare, ends = text:match("^=%s*([^%s>]*)()", stop)
				value, stop = bare or "", ends or stop + 1
			end
		end
		if attributes[key] == nil then attributes[key] = said(value, is_html) end
		after = stop
	end
	return { name = name, attributes = attributes, after = after + 1, is_single = text:sub(after - 1, after - 1) == "/" }
end

local function new_element(name, prefix, attributes, from, inner_from)
	--: is(name, String); is(prefix, String); is(attributes, Map(String, String)); is(from, Number); is(inner_from, Number)
	return { is = "element", name = name, prefix = prefix, attributes = attributes, nodes = {}, from = from, inner_from = inner_from, inner_to = inner_from, to = inner_from, is_single = false }
end
--: is_function(new_element, { String, String, Map(String, String), Number, Number }, { Element })

function M.read(text, is_html, is_xhtml)
	--: is(text, String); is(is_html, Boolean); is(is_xhtml, Boolean)
	local top = new_element("", "", {}, 0, 0)
	top.to, top.inner_to = #text, #text
	local open = { top }
	--: is(open, List(Element))
	local at = 1
	local function add(node)
		--: is(node, Node)
		local parent = open[#open] or top
		parent.nodes[#parent.nodes + 1] = node
	end
	local function say(from, to)
		--: is(from, Number); is(to, Number)
		if to > from then add({ is = "text", from = from, to = to }) end
	end
	-- Ends all that is open down to this one, whose end tag reaches from `from` to `to`.
	local function close(depth, from, to)
		--: is(depth, Number); is(from, Number); is(to, Number)
		while #open >= depth do
			local own = table.remove(open)
			if own then own.inner_to, own.to = from, #open + 1 == depth and to or from end
		end
	end
	local begun = 0
	while true do
		local start = text:find("<", at, true)
		if not start then break end
		local follows, stop = text:sub(start + 1, start + 1), nil
		--: is(stop, Optional(Number))
		if text:sub(start, start + 3) == "<!--" then
			local _, ends = text:find("-->", start + 4, true)
			if not ends and not is_html then return nil, "unclosed comment" end
			stop = ends or #text
			say(begun, start - 1)
		elseif not is_html and text:sub(start, start + 8) == "<![CDATA[" then
			return nil, "CDATA sections aren't supported"
		elseif follows == "!" or follows == "?" then
			local ends = text:find(">", start, true)
			-- Declarations could define names for texts, as lua/net/xml.lua says.
			if not is_html and text:find("^<!DOCTYPE[^>]*%[", start) then return nil, "a DOCTYPE with an internal subset isn't supported" end
			stop = ends or #text
			say(begun, start - 1)
		elseif follows == "/" then
			local name, after = text:match("^</([^%s>]+)[^>]*>()", start)
			if name and after then
				if is_html then name = name:lower() end
				say(begun, start - 1)
				local own_name, depth = name:match("[^:]*$") or name, nil
				--: is(depth, Optional(Number))
				for i = #open, 2, -1 do
					local one = open[i]
					if one and one.name == own_name then depth = i break end
					if not is_html then return nil, "unmatched closing tag: " .. name end
				end
				if depth then close(depth, start - 1, after - 1) elseif not is_html then return nil, "unmatched closing tag: " .. name end
				stop = after - 1
			elseif not is_html then return nil, "malformed closing tag" end
		else
			local own = tag(text, start, is_html)
			if own then
				say(begun, start - 1)
				local prefix, name = own.name:match("^([^:]*):(.+)$")
				if is_html then prefix, name = "", own.name:lower() end
				name = name or own.name
				if is_html then
					if ENDS_P[name] then
						-- Only one that is right around it, as an inline element in between would be broken.
						local last = open[#open]
						if last and last.name == "p" then close(#open, start - 1, start - 1) end
					end
					local ends = ENDS[name]
					local which, up_to = ends and ends[1], ends and ends[2]
					if which and up_to then
						local depth = nil
						--: is(depth, Optional(Number))
						for i = #open, 2, -1 do
							local one = open[i]
							if not one or up_to[one.name] then break end
							if which[one.name] then depth = i end
						end
						if depth then close(depth, start - 1, start - 1) end
					end
				end
				if #open > DEEPEST then return nil, "elements are nested too deep" end
				local element = new_element(name, prefix or "", own.attributes, start - 1, own.after - 1)
				add(element)
				if is_html and VOID[name] or own.is_single and (is_xhtml or not is_html) then element.is_single = true
				elseif is_html and RAW[name] then
					local ends = text:find("</" .. name:gsub("%a", function(one) return "[" .. one .. one:upper() .. "]" end), own.after) or #text + 1
					local after = text:match("^[^>]*>()", ends) or #text + 1
					if ends - 1 > own.after - 1 then element.nodes[1] = { is = "text", from = own.after - 1, to = ends - 1 } end
					element.inner_to, element.to = ends - 1, after - 1
					own.after = after
				else open[#open + 1] = element end
				stop = own.after - 1
			elseif not is_html then return nil, ("there is a tag that isn't one at byte %d"):format(start - 1) end
		end
		if stop then
			at, begun = stop + 1, stop
		else at = start + 1 end
	end
	say(begun, #text)
	if #open > 1 then
		if not is_html then return nil, "unclosed element: " .. (open[#open] or top).name end
		close(2, #text, #text)
	end
	return top
end
--: is_function(M.read, { String, Boolean, Boolean }, { Optional(Element), Optional(String) })

function M.plain(text, element, is_html)
	--: is(text, String); is(element, Element); is(is_html, Boolean)
	local parts = {}
	--: is(parts, List(String))
	for _, node in ipairs(element.nodes) do
		if node.is == "text" then parts[#parts + 1] = said(text:sub(node.from + 1, node.to), is_html) else parts[#parts + 1] = M.plain(text, node, is_html) end
	end
	return table.concat(parts)
end
--: is_function(M.plain, { String, Element, Boolean }, { String })

function M.children(element, name)
	--: is(element, Element); is(name, Optional(String))
	local found = {}
	--: is(found, List(Element))
	for _, node in ipairs(element.nodes) do
		if node.is == "element" then
			if not name or node.name == name then found[#found + 1] = node end
		else continue end
	end
	return found
end
--: is_function(M.children, { Element, Optional(String) }, { List(Element) })
function M.child(element, name) return M.children(element, name)[1] end
--: is_function(M.child, { Element, String }, { Optional(Element) })

-- By its name without a prefix.
function M.attribute(element, name)
	--: is(element, Element); is(name, String)
	local own = element.attributes[name]
	if own then return own end
	for key, value in pairs(element.attributes) do if key:match("^[^:]*:(.+)$") == name then return value end end
	return nil
end
--: is_function(M.attribute, { Element, String }, { Optional(String) })

local ESCAPES = { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;", ['"'] = "&quot;" }
--: is(ESCAPES, Map(String, String))
function M.escaped(text)
	--: is(text, String)
	return (text:gsub('[<>&"]', ESCAPES))
end
M.said = said

return M
