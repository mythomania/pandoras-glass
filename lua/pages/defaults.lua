-- How HTML looks before anybody says anything: the HTML standard, "Rendering", as the browsers have it.
--
--   defaults.SHEET: as CSS. defaults.QUIRKS: what comes to it for a page in quirks mode
--   defaults.hints(element) -> what its attributes from before CSS say, as CSS, or "". It counts less than any style sheet of the page
local bidi = require("unicode.bidi")
local utf8 = require("unicode.utf8")
local tree = require("pages.tree")
local values = require("pages.values")

local M = {}

--: local Element = tree.Element

M.SHEET = [[
html, body { display: block }
address, blockquote, center, dialog, div, figure, figcaption, footer, form, header, hr, legend, listing, main, p, plaintext, pre, search, xmp, article, aside, h1, h2, h3, h4, h5, h6, hgroup, nav, section,
	dir, dd, dl, dt, menu, ol, ul, fieldset, optgroup, option { display: block; unicode-bidi: isolate }
:where(summary) { display: block; unicode-bidi: isolate }
details { display: block }
area, base, basefont, datalist, head, link, meta, noembed, noframes, param, rp, script, style, template, title, [hidden], dialog:not([open]) { display: none }
body { margin: 8px }
blockquote, figure, listing, p, plaintext, pre, xmp, dl, dir, menu, ol, ul { margin-top: 1em; margin-bottom: 1em }
blockquote, figure { margin-left: 40px; margin-right: 40px }
address, cite, dfn, em, i, var { font-style: italic }
listing, plaintext, pre, xmp { font-family: monospace; white-space: pre }
code, kbd, samp, tt { font-family: monospace }
dialog { border: solid; padding: 1em; background-color: canvas; color: canvastext }
a:any-link { color: linktext; text-decoration: underline }
b, strong { font-weight: bolder }
big { font-size: larger }
small, sub, sup { font-size: smaller }
sub { vertical-align: sub }
sup { vertical-align: super }
ruby { display: ruby }
rt { display: ruby-text }
ins, u { text-decoration: underline }
del, s, strike { text-decoration: line-through }
mark { background-color: yellow; color: black }
abbr[title], acronym[title] { text-decoration: dotted underline }
q::before { content: open-quote }
q::after { content: close-quote }
nobr { white-space: nowrap }
bdi, output, [dir=ltr], [dir=rtl] { unicode-bidi: isolate }
bdo, bdo[dir] { unicode-bidi: isolate-override }
[dir=ltr] { direction: ltr }
[dir=rtl] { direction: rtl }
center { text-align: -webkit-center }
h1 { margin-top: 0.67em; margin-bottom: 0.67em; font-size: 2em; font-weight: bold }
h2 { margin-top: 0.83em; margin-bottom: 0.83em; font-size: 1.5em; font-weight: bold }
h3 { margin-top: 1em; margin-bottom: 1em; font-size: 1.17em; font-weight: bold }
h4 { margin-top: 1.33em; margin-bottom: 1.33em; font-weight: bold }
h5 { margin-top: 1.67em; margin-bottom: 1.67em; font-size: 0.83em; font-weight: bold }
h6 { margin-top: 2.33em; margin-bottom: 2.33em; font-size: 0.67em; font-weight: bold }
dd { margin-inline-start: 40px }
dir, menu, ol, ul { padding-inline-start: 40px }
:is(dir, dl, menu, ol, ul) :is(dir, dl, menu, ol, ul) { margin-top: 0; margin-bottom: 0 }
li { display: list-item; unicode-bidi: isolate }
dir, menu, ul { list-style-type: disc }
ol { list-style-type: decimal }
:is(dir, menu, ol, ul) :is(dir, menu, ul) { list-style-type: circle }
:is(dir, menu, ol, ul) :is(dir, menu, ol, ul) :is(dir, menu, ul) { list-style-type: square }
table { display: table; box-sizing: border-box; border-spacing: 2px; border-collapse: separate; text-indent: 0 }
caption { display: table-caption; text-align: -webkit-center }
colgroup { display: table-column-group }
col { display: table-column }
thead { display: table-header-group }
tbody { display: table-row-group }
tfoot { display: table-footer-group }
tr { display: table-row }
td, th { display: table-cell; padding: 1px }
th { font-weight: bold; text-align: -internal-center }
thead, tbody, tfoot, table > tr { vertical-align: middle }
tr, td, th { vertical-align: inherit }
thead, tbody, tfoot, tr { border-color: inherit }
table, caption, colgroup, col, thead, tbody, tfoot, tr, td, th { unicode-bidi: isolate }
input, select, button, textarea { display: inline-block; text-indent: 0; letter-spacing: normal; word-spacing: normal }
input[type=checkbox], input[type=radio] { margin: 3px 3px 3px 4px; padding: 0; width: 13px; height: 13px; box-sizing: border-box }
input[type=radio] { margin: 3px 3px 0 5px }
input[type=hidden] { display: none }
hr { color: gray; border-style: inset; border-width: 1px; margin: 0.5em auto; overflow: hidden }
fieldset { margin-inline: 2px; border: 2px groove; padding: 0.35em 0.75em 0.625em }
legend { padding-inline: 2px }
img { overflow: clip }
:where(details > summary:first-of-type) { display: list-item; list-style: disclosure-closed inside }
details[open] > summary:first-of-type { list-style-type: disclosure-open }
iframe { border: 2px inset }
video { object-fit: contain }
]]

-- "__qem": the usual margin of the element, which is nothing at the edge of the page or of a cell ("margin collapsing quirks" of HTML).
M.QUIRKS = [[
blockquote, dir, dl, listing, menu, ol, p, plaintext, pre, ul, xmp, h3 { margin-top: 1__qem; margin-bottom: 1__qem }
h1 { margin-top: 0.67__qem; margin-bottom: 0.67__qem }
h2 { margin-top: 0.83__qem; margin-bottom: 0.83__qem }
h4 { margin-top: 1.33__qem; margin-bottom: 1.33__qem }
h5 { margin-top: 1.67__qem; margin-bottom: 1.67__qem }
h6 { margin-top: 2.33__qem; margin-bottom: 2.33__qem }
table { color: -internal-quirk-inherit; font-weight: normal; font-style: normal; font-size: medium; line-height: normal; white-space: normal; text-align: start }
li { list-style-position: inside }
li :is(dir, menu, ol, ul) { list-style-position: outside }
:is(dir, menu, ol, ul) :is(dir, menu, ol, ul, li) { list-style-position: unset }
]]

-- "rules for parsing dimension values" and "nonzero dimension values": digits, then what isn't one ends it.
local function length(text, is_nonzero)
	--: is(text, Optional(String)); is(is_nonzero, Boolean)
	if not text then return nil end
	local digits, rest = text:match("^[ \t\r\n\f]*%+?(%d+%.?%d*)(.?)")
	if type(digits) ~= "string" or type(rest) ~= "string" then return nil end
	local value = tonumber(digits) or 0
	if is_nonzero and value == 0 then return nil end
	return ("%g"):format(value) .. (rest == "%" and "%" or "px")
end
--: is_function(length, { Optional(String), Boolean }, { Optional(String) })
local function pixels(text)
	--: is(text, Optional(String))
	if not text then return nil end
	local digits = text:match("^[ \t\r\n\f]*%+?(%d+)")
	return type(digits) == "string" and digits .. "px" or nil
end
--: is_function(pixels, { Optional(String) }, { Optional(String) })
local function color(text)
	--: is(text, Optional(String))
	local argb = text and values.old_color(text)
	return argb and ("#%06x"):format(argb % 0x1000000) or nil
end
--: is_function(color, { Optional(String) }, { Optional(String) })
local function quoted(text)
	--: is(text, String)
	return '"' .. text:gsub('[\\"\n]', { ["\\"] = "\\\\", ['"'] = '\\"', ["\n"] = "\\a " }) .. '"'
end

local BLOCK_ALIGN = { left = "-webkit-left", right = "-webkit-right", center = "-webkit-center", middle = "-webkit-center", justify = "justify" }
--: is(BLOCK_ALIGN, Map(String, String))
local FONT_SIZES = { "x-small", "small", "medium", "large", "x-large", "xx-large", "xxx-large" }
--: is(FONT_SIZES, List(String))
local OL_TYPES = { ["1"] = "decimal", a = "lower-alpha", A = "upper-alpha", i = "lower-roman", I = "upper-roman" }
--: is(OL_TYPES, Map(String, String))

local function table_around(element)
	--: is(element, Element)
	local at = element.parent
	while at and at.name ~= "table" do
		if at.name ~= "tr" and at.name ~= "tbody" and at.name ~= "thead" and at.name ~= "tfoot" then return nil end
		at = at.parent
	end
	return at
end
--: is_function(table_around, { Element }, { Optional(Element) })

local function first_direction(text)
	--: is(text, String)
	for _, cp in ipairs(utf8.decode(text)) do
		local class = bidi.class(cp)
		if class == bidi.classes.L then return false elseif class == bidi.classes.R or class == bidi.classes.AL then return true end
	end
	return nil
end
--: is_function(first_direction, { String }, { Optional(Boolean) })

-- Whether text goes from right to left by its first letter that goes anywhere (dir="auto"). nil: there is none.
local function direction_of(element)
	--: is(element, Element)
	for _, node in ipairs(element.nodes) do
		local found = nil
		--: is(found, Optional(Boolean))
		if node.is == "text" then found = first_direction(node.text)
		elseif node.name ~= "bdi" and node.name ~= "script" and node.name ~= "style" and node.name ~= "textarea" and not node.attributes.dir then found = direction_of(node) end
		if found ~= nil then return found end
	end
	return nil
end
--: is_function(direction_of, { Element }, { Optional(Boolean) })

function M.hints(element)
	--: is(element, Element)
	if element.kind ~= "html" then return "" end
	local own, name, out = element.attributes, element.name, {}
	--: is(out, List(String))
	local function put(property, value)
		--: is(property, String); is(value, Optional(String))
		if value then out[#out + 1] = property .. ":" .. value end
	end
	local align, valign = own.align and own.align:lower(), own.valign and own.valign:lower()
	local dir = own.dir and own.dir:lower()
	if dir == "auto" or name == "bdi" and dir ~= "ltr" and dir ~= "rtl" then
		if direction_of(element) then put("direction", "rtl") else put("direction", "ltr") end
		put("unicode-bidi", (name == "pre" or name == "textarea") and "plaintext" or "isolate")
	end
	if name == "body" then
		put("background-color", color(own.bgcolor))
		put("color", color(own.text))
		for _, side in ipairs({ "top", "bottom" }) do put("margin-" .. side, pixels(own.marginheight or own.topmargin)) end
		for _, side in ipairs({ "left", "right" }) do put("margin-" .. side, pixels(own.marginwidth or own.leftmargin)) end
	elseif name == "a" and own.href then
		-- The color of links stands on <body>.
		local at = element.parent
		while at and at.name ~= "body" do at = at.parent end
		if at and at.attributes.link then put("color", color(at.attributes.link)) end
	elseif name == "table" then
		if align == "left" or align == "right" then put("float", align) elseif align == "center" then put("margin-inline", "auto") end
		put("background-color", color(own.bgcolor))
		put("border-color", color(own.bordercolor))
		put("width", length(own.width, true))
		put("height", length(own.height, false))
		put("border-spacing", pixels(own.cellspacing))
		if own.border then
			local width = pixels(own.border) or "1px"
			if width:find("[1-9]") then
				put("border-width", width)
				put("border-style", own.bordercolor and "solid" or "outset")
			end
		end
	elseif name == "td" or name == "th" or name == "tr" or name == "thead" or name == "tbody" or name == "tfoot" then
		put("background-color", color(own.bgcolor))
		put("text-align", align and BLOCK_ALIGN[align])
		if valign == "top" or valign == "middle" or valign == "bottom" or valign == "baseline" then put("vertical-align", valign) end
		put("height", length(own.height, name == "td" or name == "th"))
		if name == "td" or name == "th" then
			put("width", length(own.width, true))
			if own.nowrap then put("white-space", "nowrap") end
			local around = table_around(element)
			if around then
				put("padding", pixels(around.attributes.cellpadding))
				local border = around.attributes.border
				if border and (pixels(border) or "1px"):find("[1-9]") then
					put("border-width", "1px")
					put("border-style", around.attributes.bordercolor and "solid" or "inset")
					put("border-color", color(around.attributes.bordercolor))
				end
			end
		end
	elseif name == "col" or name == "colgroup" then put("width", length(own.width, false))
	elseif name == "caption" then
		if align == "bottom" then put("caption-side", "bottom") elseif align == "top" then put("caption-side", "top") else put("text-align", align and BLOCK_ALIGN[align]) end
	elseif name == "div" or name == "p" or name == "h1" or name == "h2" or name == "h3" or name == "h4" or name == "h5" or name == "h6" then
		-- What is in a heading isn't moved with it.
		if name == "div" or name == "p" then put("text-align", align and BLOCK_ALIGN[align]) elseif align and BLOCK_ALIGN[align] then put("text-align", align == "middle" and "center" or align) end
	elseif name == "img" or name == "iframe" or name == "embed" or name == "object" or name == "video" or name == "canvas" or name == "input" and own.type == "image" then
		put("width", length(own.width, false))
		put("height", length(own.height, false))
		if name ~= "video" and name ~= "canvas" then
			local x, y = length(own.hspace, false), length(own.vspace, false)
			for _, side in ipairs({ "left", "right" }) do put("margin-" .. side, x) end
			for _, side in ipairs({ "top", "bottom" }) do put("margin-" .. side, y) end
			if align == "left" or align == "right" then 
				put("float", align)
				put("vertical-align", "top")
			elseif align == "top" then put("vertical-align", "top")
			elseif align == "middle" or align == "center" or align == "absmiddle" or align == "abscenter" then put("vertical-align", "middle")
			elseif align == "texttop" then put("vertical-align", "text-top")
			elseif align == "bottom" or align == "baseline" or align == "absbottom" then put("vertical-align", align == "absbottom" and "bottom" or "baseline") end
			local border = pixels(own.border)
			if border and border:find("[1-9]") then
				put("border-width", border)
				put("border-style", "solid")
			end
		end
	elseif name == "hr" then
		if align == "left" then put("margin", "0.5em auto 0.5em 0") elseif align == "right" then put("margin", "0.5em 0 0.5em auto") elseif align == "center" then put("margin-inline", "auto") end
		put("width", length(own.width, false))
		local line = color(own.color) or own.noshade and "#808080" or nil
		put("border-color", line)
		put("background-color", line)
		if own.color or own.noshade then put("border-style", "solid") end
		local size = tonumber(((own.size or ""):match("^%s*(%d+)")))
		if size then
			if size <= 1 then put("border-bottom-width", "0") else put("height", ("%dpx"):format(size - 2)) end
		end
	elseif name == "font" then
		put("color", color(own.color))
		if own.face then
			local all = {}
			--: is(all, List(String))
			for one in own.face:gmatch("[^,]+") do
				local face = one:match("^%s*(.-)%s*$") or ""
				face = face:gsub("^['\"](.*)['\"]$", "%1")
				all[#all + 1] = (face:find("^%l[%l%-]*$") or face:lower() == "monospace") and face or quoted(face)
			end
			put("font-family", table.concat(all, ","))
		end
		local sign, digits = (own.size or ""):match("^%s*([+-]?)(%d+)")
		if type(sign) == "string" and type(digits) == "string" then
			local size = tonumber(digits) or 3
			if sign == "+" then size = 3 + size elseif sign == "-" then size = 3 - size end
			put("font-size", FONT_SIZES[math.max(1, math.min(size, 7))])
		end
	elseif name == "br" then
		local clear = own.clear and own.clear:lower()
		if clear == "left" or clear == "right" then put("clear", clear) elseif clear == "all" or clear == "both" then put("clear", "both") end
	elseif name == "ol" or name == "li" or name == "ul" then
		local kind = own.type
		if kind then
			if name ~= "ul" and OL_TYPES[kind] then put("list-style-type", OL_TYPES[kind])
			elseif name ~= "ol" then
				kind = kind:lower()
				if kind == "disc" or kind == "circle" or kind == "square" or kind == "none" then put("list-style-type", kind) end
			end
		end
	elseif name == "pre" and own.wrap then put("white-space", "pre-wrap") end
	if own.background and (name == "body" or name == "table" or name == "td" or name == "th" or name == "tr" or name == "thead" or name == "tbody" or name == "tfoot") and own.background ~= "" then
		put("background-image", "url(" .. quoted(own.background) .. ")")
	end
	return table.concat(out, ";")
end
--: is_function(M.hints, { Element }, { String })

return M
