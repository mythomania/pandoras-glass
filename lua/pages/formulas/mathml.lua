-- What of MathML formulas.laid knows: MathML Core, and little more. Whatever reads an attribute, reads it here, by the lists that `outside` goes by. So nothing is left out without being said.
--
--   mathml.read(source) -> an Element of pages.dom_tree, or nil and why not
--   mathml.outside(element) -> List(Outside): what in it isn't done
--   mathml.value(element, name) -> what an attribute says, in small letters, if it says something that is known. Names that aren't in the lists are an error
--   mathml.is_true(element, name) -> true or false, or nil if it doesn't say so
--   mathml.length(text) -> a Length; nil if it isn't one. mathml.pixels(length, em, ex, whole): whole: what 100% are
--   mathml.color(text) -> 0xAARRGGBB, or nil
--   mathml.style(element) -> what its attribute `style` says, by property; only what is known
--   mathml.is_known(name), mathml.is_token(name) -> of the name of an element
--   mathml.is_shown(parent, index) -> whether a child is to be seen: of <semantics> and <maction>, only the first is
--   mathml.has_text(element) -> whether it has text or elements that belong into a token
local tags = require("documents.source_mapped_xml")
local trees = require("pages.dom_tree")

--: local Element = trees.Element
--: local Tag = tags.Element

local M = {}

M.DEEPEST = 200

-- unit: "em", "ex", "px" or "%".
--: Length = { value = Number, unit = String }
--: Outside = { what = String, element = Element }

-- CSS Values 4, 6.2, in pixels.
local UNITS = { px = 1, pt = 4 / 3, pc = 16, ["in"] = 96, cm = 96 / 2.54, mm = 96 / 25.4, q = 96 / 101.6 }
--: is(UNITS, Map(String, Number))

local function length_of(text)
	--: is(text, String)
	--: returns(Optional(Length))
	local number, unit = text:lower():match("^%s*([+-]?%d*%.?%d+)([%a%%]*)%s*$")
	local value = number and tonumber(number)
	if not value or not unit then return nil end
	if unit == "em" or unit == "ex" or unit == "%" then return { value = value, unit = unit } end
	local pixels = UNITS[unit]
	if pixels then return { value = value * pixels, unit = "px" } end
	return value == 0 and unit == "" and { value = 0, unit = "px" } or nil
end
M.length = length_of

function M.pixels(length, em, ex, whole)
	--: is(length, Length); is(em, Number); is(ex, Number); is(whole, Number)
	--: returns(Number)
	local unit = length.unit
	return length.value * (unit == "em" and em or unit == "ex" and ex or unit == "%" and whole / 100 or 1)
end

-- CSS Color 4, 6.1: those of HTML 4.
local COLORS = { black = 0x000000, silver = 0xC0C0C0, gray = 0x808080, white = 0xFFFFFF, maroon = 0x800000, red = 0xFF0000, purple = 0x800080, fuchsia = 0xFF00FF, green = 0x008000, lime = 0x00FF00,
	olive = 0x808000, yellow = 0xFFFF00, navy = 0x000080, blue = 0x0000FF, teal = 0x008080, aqua = 0x00FFFF, orange = 0xFFA500 }
--: is(COLORS, Map(String, Number))

local function color_of(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local word = text:lower():match("^%s*(.-)%s*$") or ""
	local digits = word:match("^#(%x+)$") or ""
	if #digits == 3 then digits = digits:gsub(".", "%0%0") end
	local value = #digits == 6 and tonumber(digits, 16) or COLORS[word]
	return value and 0xFF000000 + value
end
M.color = color_of

local function words(text)
	--: is(text, String)
	--: returns(Set(String))
	local out = {}
	--: is(out, Set(String))
	for one in text:gmatch("%S+") do out[one] = true end
	return out
end

local BOOLEANS, FORMS, DISPLAYS, SIDES = words("true false"), words("prefix infix postfix"), words("block inline"), words("left center right")
local VARIANTS = words("normal bold italic bold-italic double-struck bold-fraktur script bold-script fraktur sans-serif bold-sans-serif sans-serif-italic sans-serif-bold-italic monospace")

-- What values are known, by what kind of attribute it is. "nothing": browsers don't draw anything else for it, whatever it says.
local KINDS = {
	nothing = function() return true end,
	boolean = function(text) return BOOLEANS[text] or false end,
	form = function(text) return FORMS[text] or false end,
	display = function(text) return DISPLAYS[text] or false end,
	variant = function(text) return VARIANTS[text] or false end,
	level = function(text) return text:find("^[+-]?%d+$") ~= nil end,
	color = function(text) return text == "transparent" or color_of(text) ~= nil end,
	percentage = function(text) return length_of(text) ~= nil end,
	length = function(text)
		local length = length_of(text)
		return length ~= nil and length.unit ~= "%"
	end,
	direction = function(text) return text == "ltr" end,
	one = function(text) return text == "1" end,
	no = function(text) return text == "false" end,
	sides = function(text)
		for one in text:gmatch("%S+") do
			if not SIDES[one] then return false end
		end
		return true
	end,
}
--: is(KINDS, Map(String, Function({ String }, { Boolean })))

--: Attributes = Map(String, String)
local function attributes(text)
	--: is(text, String)
	--: returns(Attributes)
	local out = {}
	--: is(out, Attributes)
	for kind, names in text:gmatch("(%a+): ([^;]+)") do
		for name in names:gmatch("%S+") do out[name] = kind end
	end
	return out
end

local EVERY = attributes("boolean: displaystyle; level: scriptlevel; percentage: mathsize; color: mathcolor mathbackground; direction: dir; nothing: id class xmlns title lang tabindex nonce intent arg xref " ..
	"style xml:lang xml:space")
local TOKEN = "variant: mathvariant"
local SCRIPTS = "nothing: subscriptshift superscriptshift"
-- MathML Core, section 3 and appendix A. What is "nothing" here, isn't in Core, or isn't for the look.
local ELEMENTS = {
	math = attributes("display: display; nothing: alttext altimg altimg-width altimg-height altimg-valign overflow"),
	mrow = {}, mstyle = {}, mphantom = {}, merror = {}, none = {}, mprescripts = {}, semantics = attributes("nothing: definitionurl encoding"), maction = attributes("nothing: actiontype selection"),
	mi = attributes(TOKEN), mn = attributes(TOKEN), mtext = attributes(TOKEN), ms = attributes(TOKEN .. "; nothing: lquote rquote"),
	mo = attributes(TOKEN .. "; form: form; boolean: stretchy symmetric largeop movablelimits; percentage: lspace rspace minsize maxsize; " ..
		"nothing: fence separator accent linebreak lineleading linebreakstyle linebreakmultchar indentalign indentshift"),
	mspace = attributes("length: width height depth; nothing: linebreak"), mpadded = attributes("length: width height depth lspace voffset"),
	mfrac = attributes("percentage: linethickness; no: bevelled; nothing: numalign denomalign"), msqrt = {}, mroot = {},
	msub = attributes(SCRIPTS), msup = attributes(SCRIPTS), msubsup = attributes(SCRIPTS), mmultiscripts = attributes(SCRIPTS),
	munder = attributes("boolean: accentunder; nothing: align"), mover = attributes("boolean: accent; nothing: align"), munderover = attributes("boolean: accent accentunder; nothing: align"),
	mtable = attributes("sides: columnalign; nothing: rowspacing columnspacing columnlines rowlines frame framespacing equalrows equalcolumns align rowalign width side minlabelspacing alignmentscope columnwidth " ..
		"groupalign"),
	mtr = attributes("sides: columnalign; nothing: rowalign groupalign"), mtd = attributes("sides: columnalign; one: rowspan columnspan; nothing: rowalign groupalign"),
	-- Never seen.
	annotation = attributes("nothing: encoding src cd name definitionurl"), ["annotation-xml"] = attributes("nothing: encoding src cd name definitionurl"),
}
--: is(ELEMENTS, Map(String, Attributes))
local TOKENS = words("mi mn mo mtext ms")

function M.is_known(name)
	--: is(name, String)
	--: returns(Boolean)
	return ELEMENTS[name] ~= nil
end
function M.is_token(name)
	--: is(name, String)
	--: returns(Boolean)
	return TOKENS[name] or false
end

function M.is_child_rendered(parent, index)
	--: is(parent, String); is(index, Number)
	--: returns(Boolean)
	return index == 1 or parent ~= "semantics" and parent ~= "maction"
end

local function trimmed(text)
	--: is(text, String)
	--: returns(String)
	return text:lower():match("^%s*(.-)%s*$") or ""
end

function M.value(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Optional(String))
	local text, own = element.attributes[name], ELEMENTS[element.name]
	local kind = own and own[name] or EVERY[name]
	if not kind then
		if own then error(("nothing says what %s is for <%s>"):format(name, element.name), 0) end
		return nil
	end
	local is_right = KINDS[kind]
	local value = text and trimmed(text)
	return value and is_right and is_right(value) and value or nil
end

function M.is_true(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Optional(Boolean))
	local value = M.value(element, name)
	if value == nil then return nil end
	return value == "true"
end

local ALIGNED = { left = "left", right = "right", center = "center", ["-webkit-left"] = "left", ["-webkit-right"] = "right", ["-webkit-center"] = "center" }
--: is(ALIGNED, Map(String, String))

local function is_border(value)
	--: is(value, String)
	--: returns(Boolean)
	if value == "none" or value == "0" then return true end
	local width, line, color = value:match("^(%S+)%s+(%a+)%s*(.*)$")
	return width ~= nil and length_of(width) ~= nil and line == "solid" and (color == "" or color == "currentcolor" or color_of(color or "") ~= nil)
end
local function is_length(value)
	--: is(value, String)
	--: returns(Boolean)
	return length_of(value) ~= nil
end

--: Properties = Map(String, Function({ String }, { Boolean }))
local CELL = { ["text-align"] = function(value) return ALIGNED[value] ~= nil end, padding = function(value) return value:find("%S") ~= nil and not value:gsub("%S+", function(one)
	return length_of(one) and "" or "x"
end):find("x") end }
--: is(CELL, Properties)
for side in pairs(words("top right bottom left")) do CELL["padding-" .. side], CELL["border-" .. side] = is_length, is_border end
CELL.border = is_border
-- TeX's negative spaces.
local SPACE = { ["margin-left"] = is_length }
--: is(SPACE, Properties)
local LETTERS = { ["font-weight"] = function(value) return value == "bold" or value == "normal" or value:find("^%d+$") ~= nil end, ["font-style"] = function(value) return value == "italic" or value == "normal" end }
--: is(LETTERS, Properties)

-- take(property, value, is known) for each declaration.
local function declarations(element, take)
	--: is(element, Element); is(take, Function({ String, String, Boolean }, {}))
	--: returns()
	local style = element.attributes.style
	if not style then return end
	local known = element.name == "mtd" and CELL or TOKENS[element.name] and LETTERS or element.name == "mspace" and SPACE or nil
	for one in style:gmatch("[^;]+") do
		local name, value = one:match("^%s*([%w-]+)%s*:%s*(.-)%s*$")
		if name and value then
			local small = value:lower()
			local is_right = known and known[name:lower()]
			take(name:lower(), small, is_right ~= nil and is_right(small))
		elseif one:find("%S") then take(one, "", false) end
	end
end

function M.style(element)
	--: is(element, Element)
	--: returns(Map(String, String))
	local out = {}
	--: is(out, Map(String, String))
	declarations(element, function(name, value, is_right)
		if not is_right then return end
		if name == "padding" then
			local all = {}
			--: is(all, List(String))
			for length in value:gmatch("%S+") do all[#all + 1] = length end
			local top = all[1] or "0"
			local right = all[2] or top
			out["padding-top"], out["padding-right"], out["padding-bottom"], out["padding-left"] = top, right, all[3] or top, all[4] or right
		elseif name == "border" then
			for side in ("top right bottom left"):gmatch("%a+") do out["border-" .. side] = value end
		else out[name] = name == "text-align" and ALIGNED[value] or value end
	end)
	return out
end

function M.find_unsupported_features(element)
	--: is(element, Element)
	--: returns(List(Outside))
	local out = {}
	--: is(out, List(Outside))
	local function say(what, one)
		--: is(what, String); is(one, Element)
		--: returns()
		out[#out + 1] = { what = what, element = one }
	end
	local look
	function look(one, deep)
		--: is(one, Element); is(deep, Number)
		--: returns()
		local own = one.element_namespace == "math" and ELEMENTS[one.name] or nil
		if not own then
			say("<" .. one.name .. "> in a formula", one)
			if one.element_namespace ~= "math" then return end
		elseif deep > M.DEEPEST then
			say(("a formula nested more than %d elements deep"):format(M.DEEPEST), one)
			return
		else
			local names = {}
			--: is(names, List(String))
			for name in pairs(one.attributes) do names[#names + 1] = name end
			table.sort(names)
			for _, name in ipairs(names) do
				local value = one.attributes[name] or ""
				local kind = own[name] or EVERY[name]
				local is_right = kind and KINDS[kind]
				if not (is_right and is_right(trimmed(value)) or name:find("^data%-") or name:find("^aria%-") or name:find("^xmlns:")) then say(("<%s %s=\"%s\">"):format(one.name, name, value), one) end
			end
			declarations(one, function(name, value, is_right)
				if not is_right then say(("<%s style=\"%s: %s\">"):format(one.name, name, value), one) end
			end)
		end
		if one.name == "annotation" or one.name == "annotation-xml" then return end
		local index, is_token = 0, TOKENS[one.name]
		for _, node in ipairs(one.child_nodes) do
			if node.discriminator == "text" then
				if own and not is_token and node.text:find("%S") then say("text in <" .. one.name .. ">", one) end
			else
				index = index + 1
				if M.is_child_rendered(one.name, index) then look(node, deep + 1) end
			end
		end
	end
	look(element, 1)
	return out
end

function M.read(source)
	--: is(source, String)
	--: returns(Optional(Element), Optional(String))
	local root, why = tags.read(source, true, true)
	if not root then return nil, why end
	local function made(tag)
		--: is(tag, Tag)
		--: returns(Element)
		local element = trees.create_element(tag.name, tag.attributes, -1, "math")
		for _, node in ipairs(tag.nodes) do
			if node.discriminator == "text" then
				local parts = {}
				--: is(parts, List(String))
				tags.decoded(source, node.start_byte, node.end_byte, true, function(text) parts[#parts + 1] = text end)
				trees.append_child(element, trees.create_text(table.concat(parts)))
			else trees.append_child(element, made(node)) end
		end
		return element
	end
	local function find(tag)
		--: is(tag, Tag)
		--: returns(Optional(Tag))
		for _, node in ipairs(tag.nodes) do
			if node.discriminator == "element" then
				local one = node.name == "math" and node or find(node)
				if one then return one end
			else continue end
		end
		return nil
	end
	local math = find(root)
	if not math then return nil, "no <math> element" end
	return made(math)
end

return M
