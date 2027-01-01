-- Parses MathML and says which of it pages.formulas.formula_layout supports: MathML Core and little more.
-- All code reads attributes through this file, which uses the same tables as find_unsupported_features. That way nothing is ignored without
-- being reported.
local source_mapped_xml = require("documents.source_mapped_xml")
local dom_tree = require("pages.dom_tree")

--: local Element = dom_tree.Element
--: local XmlElement = source_mapped_xml.SourceElement

local M = {}

M.MAX_NESTING_DEPTH = 200

-- unit: "em", "ex", "px" or "%".
--: Length = { value = Number, unit = String }
--: UnsupportedMathFeature = { description = String, element = Element }

-- CSS Values and Units 4, 6.2.
local PIXELS_PER_UNIT = { px = 1, pt = 4 / 3, pc = 16, ["in"] = 96, cm = 96 / 2.54, mm = 96 / 25.4, q = 96 / 101.6 }
--: is(PIXELS_PER_UNIT, Map(String, Number))

-- Also accepts percentages. Returns nil if the text isn't a length.
local function parse_length(text)
	--: is(text, String)
	--: returns(Optional(Length))
	local number, unit = text:lower():match("^%s*([+-]?%d*%.?%d+)([%a%%]*)%s*$")
	local number_value = number and tonumber(number)
	if not number_value or not unit then return nil end
	if unit == "em" or unit == "ex" or unit == "%" then return { value = number_value, unit = unit } end
	local pixels_per_unit = PIXELS_PER_UNIT[unit]
	if pixels_per_unit then return { value = number_value * pixels_per_unit, unit = "px" } end
	return number_value == 0 and unit == "" and { value = 0, unit = "px" } or nil
end
M.parse_length = parse_length

function M.length_to_pixels(length, font_size, x_height, percentage_basis)
	--: is(length, Length); is(font_size, Number); is(x_height, Number); is(percentage_basis, Number)
	--: returns(Number)
	local unit = length.unit
	return length.value * (unit == "em" and font_size or unit == "ex" and x_height or unit == "%" and percentage_basis / 100 or 1)
end

-- The named colors of HTML 4 (CSS Color 4, 6.1).
local COLORS = { black = 0x000000, silver = 0xC0C0C0, gray = 0x808080, white = 0xFFFFFF, maroon = 0x800000, red = 0xFF0000, purple = 0x800080, fuchsia = 0xFF00FF, green = 0x008000, lime = 0x00FF00,
	olive = 0x808000, yellow = 0xFFFF00, navy = 0x000080, blue = 0x0000FF, teal = 0x008080, aqua = 0x00FFFF, orange = 0xFFA500 }
--: is(COLORS, Map(String, Number))

-- Returns 0xAARRGGBB, or nil if the color isn't supported.
local function parse_color(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local keyword = text:lower():match("^%s*(.-)%s*$") or ""
	local hex_digits = keyword:match("^#(%x+)$") or ""
	if #hex_digits == 3 then hex_digits = hex_digits:gsub(".", "%0%0") end
	local value = #hex_digits == 6 and tonumber(hex_digits, 16) or COLORS[keyword]
	return value and 0xFF000000 + value
end
M.parse_color = parse_color

local function create_word_set(text)
	--: is(text, String)
	--: returns(Set(String))
	local word_set = {}
	--: is(word_set, Set(String))
	for word in text:gmatch("%S+") do word_set[word] = true end
	return word_set
end

local BOOLEANS, FORMS, DISPLAYS, ALIGNMENTS = create_word_set("true false"), create_word_set("prefix infix postfix"), create_word_set("block inline"), create_word_set("left center right")
local VARIANTS = create_word_set("normal bold italic bold-italic double-struck bold-fraktur script bold-script fraktur sans-serif bold-sans-serif sans-serif-italic sans-serif-bold-italic monospace")

-- By the kind of the attribute. ignored: the attribute never changes what browsers draw.
local IS_VALUE_SUPPORTED = {
	ignored = function() return true end,
	boolean = function(text) return BOOLEANS[text] or false end,
	form = function(text) return FORMS[text] or false end,
	display = function(text) return DISPLAYS[text] or false end,
	variant = function(text) return VARIANTS[text] or false end,
	level = function(text) return text:find("^[+-]?%d+$") ~= nil end,
	color = function(text) return text == "transparent" or parse_color(text) ~= nil end,
	percentage = function(text) return parse_length(text) ~= nil end,
	length = function(text)
		local length = parse_length(text)
		return length ~= nil and length.unit ~= "%"
	end,
	direction = function(text) return text == "ltr" end,
	only_1 = function(text) return text == "1" end,
	only_false = function(text) return text == "false" end,
	alignments = function(text)
		for alignment in text:gmatch("%S+") do
			if not ALIGNMENTS[alignment] then return false end
		end
		return true
	end,
}
--: is(IS_VALUE_SUPPORTED, Map(String, Function({ String }, { Boolean })))

-- Maps attribute names to keys of IS_VALUE_SUPPORTED.
--: AttributeKinds = Map(String, String)
-- text: such as "length: width height; ignored: linebreak".
local function parse_attribute_kinds(text)
	--: is(text, String)
	--: returns(AttributeKinds)
	local attribute_kinds = {}
	--: is(attribute_kinds, AttributeKinds)
	for kind, names in text:gmatch("([%w_]+): ([^;]+)") do
		if not IS_VALUE_SUPPORTED[kind] then error("unknown kind of attribute: " .. kind) end
		for name in names:gmatch("%S+") do attribute_kinds[name] = kind end
	end
	return attribute_kinds
end

local GLOBAL_ATTRIBUTE_KINDS = parse_attribute_kinds("boolean: displaystyle; level: scriptlevel; percentage: mathsize; color: mathcolor mathbackground; direction: dir; ignored: id class xmlns title lang tabindex nonce intent arg xref " ..
	"style xml:lang xml:space")
local TOKEN_ATTRIBUTES = "variant: mathvariant"
local SCRIPT_ATTRIBUTES = "ignored: subscriptshift superscriptshift"
-- MathML Core, section 3 and appendix A. The ignored attributes aren't in Core or don't affect the appearance.
local ATTRIBUTE_KINDS_BY_ELEMENT = {
	math = parse_attribute_kinds("display: display; ignored: alttext altimg altimg-width altimg-height altimg-valign overflow"),
	mrow = {}, mstyle = {}, mphantom = {}, merror = {}, none = {}, mprescripts = {}, semantics = parse_attribute_kinds("ignored: definitionurl encoding"), maction = parse_attribute_kinds("ignored: actiontype selection"),
	mi = parse_attribute_kinds(TOKEN_ATTRIBUTES), mn = parse_attribute_kinds(TOKEN_ATTRIBUTES), mtext = parse_attribute_kinds(TOKEN_ATTRIBUTES), ms = parse_attribute_kinds(TOKEN_ATTRIBUTES .. "; ignored: lquote rquote"),
	mo = parse_attribute_kinds(TOKEN_ATTRIBUTES .. "; form: form; boolean: stretchy symmetric largeop movablelimits; percentage: lspace rspace minsize maxsize; " ..
		"ignored: fence separator accent linebreak lineleading linebreakstyle linebreakmultchar indentalign indentshift"),
	mspace = parse_attribute_kinds("length: width height depth; ignored: linebreak"), mpadded = parse_attribute_kinds("length: width height depth lspace voffset"),
	mfrac = parse_attribute_kinds("percentage: linethickness; only_false: bevelled; ignored: numalign denomalign"), msqrt = {}, mroot = {},
	msub = parse_attribute_kinds(SCRIPT_ATTRIBUTES), msup = parse_attribute_kinds(SCRIPT_ATTRIBUTES), msubsup = parse_attribute_kinds(SCRIPT_ATTRIBUTES), mmultiscripts = parse_attribute_kinds(SCRIPT_ATTRIBUTES),
	munder = parse_attribute_kinds("boolean: accentunder; ignored: align"), mover = parse_attribute_kinds("boolean: accent; ignored: align"), munderover = parse_attribute_kinds("boolean: accent accentunder; ignored: align"),
	mtable = parse_attribute_kinds("alignments: columnalign; ignored: rowspacing columnspacing columnlines rowlines frame framespacing equalrows equalcolumns align rowalign width side minlabelspacing alignmentscope columnwidth " ..
		"groupalign"),
	mtr = parse_attribute_kinds("alignments: columnalign; ignored: rowalign groupalign"), mtd = parse_attribute_kinds("alignments: columnalign; only_1: rowspan columnspan; ignored: rowalign groupalign"),
	-- Never rendered.
	annotation = parse_attribute_kinds("ignored: encoding src cd name definitionurl"), ["annotation-xml"] = parse_attribute_kinds("ignored: encoding src cd name definitionurl"),
}
--: is(ATTRIBUTE_KINDS_BY_ELEMENT, Map(String, AttributeKinds))
local IS_TOKEN_ELEMENT = create_word_set("mi mn mo mtext ms")

function M.is_known_element(name)
	--: is(name, String)
	--: returns(Boolean)
	return ATTRIBUTE_KINDS_BY_ELEMENT[name] ~= nil
end
function M.is_token_element(name)
	--: is(name, String)
	--: returns(Boolean)
	return IS_TOKEN_ELEMENT[name] or false
end

-- parent: the name of an element. Only the first child of <semantics> and <maction> is rendered.
function M.is_child_rendered(parent, index)
	--: is(parent, String); is(index, Number)
	--: returns(Boolean)
	return index == 1 or parent ~= "semantics" and parent ~= "maction"
end

local function normalize_value(text)
	--: is(text, String)
	--: returns(String)
	return text:lower():match("^%s*(.-)%s*$") or ""
end

-- Returns the value in lowercase, or nil if it's missing or not supported. Fails if the tables above don't have this attribute for the
-- element.
function M.get_attribute_value(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Optional(String))
	local text, element_attribute_kinds = element.attributes[name], ATTRIBUTE_KINDS_BY_ELEMENT[element.name]
	local kind = element_attribute_kinds and element_attribute_kinds[name] or GLOBAL_ATTRIBUTE_KINDS[name]
	if not kind then
		if element_attribute_kinds then error(("nothing says what %s is for <%s>"):format(name, element.name), 0) end
		return nil
	end
	local is_supported = IS_VALUE_SUPPORTED[kind]
	local value = text and normalize_value(text)
	return value and is_supported and is_supported(value) and value or nil
end

function M.get_boolean_attribute(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Optional(Boolean))
	local value = M.get_attribute_value(element, name)
	if value == nil then return nil end
	return value == "true"
end

local TEXT_ALIGNMENTS = { left = "left", right = "right", center = "center", ["-webkit-left"] = "left", ["-webkit-right"] = "right", ["-webkit-center"] = "center" }
--: is(TEXT_ALIGNMENTS, Map(String, String))

local function is_border_supported(value)
	--: is(value, String)
	--: returns(Boolean)
	if value == "none" or value == "0" then return true end
	local width, line_style, color = value:match("^(%S+)%s+(%a+)%s*(.*)$")
	return width ~= nil and parse_length(width) ~= nil and line_style == "solid" and (color == "" or color == "currentcolor" or parse_color(color or "") ~= nil)
end
local function is_length(value)
	--: is(value, String)
	--: returns(Boolean)
	return parse_length(value) ~= nil
end

--: SupportedProperties = Map(String, Function({ String }, { Boolean }))
local CELL_PROPERTIES = { ["text-align"] = function(value) return TEXT_ALIGNMENTS[value] ~= nil end, padding = function(value) return value:find("%S") ~= nil and not value:gsub("%S+", function(length)
	return parse_length(length) and "" or "x"
end):find("x") end }
--: is(CELL_PROPERTIES, SupportedProperties)
for side in pairs(create_word_set("top right bottom left")) do CELL_PROPERTIES["padding-" .. side], CELL_PROPERTIES["border-" .. side] = is_length, is_border_supported end
CELL_PROPERTIES.border = is_border_supported
-- pages.formulas.tex writes negative spaces this way.
local SPACE_PROPERTIES = { ["margin-left"] = is_length }
--: is(SPACE_PROPERTIES, SupportedProperties)
local TOKEN_PROPERTIES = { ["font-weight"] = function(value) return value == "bold" or value == "normal" or value:find("^%d+$") ~= nil end, ["font-style"] = function(value) return value == "italic" or value == "normal" end }
--: is(TOKEN_PROPERTIES, SupportedProperties)

-- Calls on_declaration with the property, its value and whether that's supported, for each declaration in the style attribute.
local function for_each_declaration(element, on_declaration)
	--: is(element, Element); is(on_declaration, Function({ String, String, Boolean }, {}))
	--: returns()
	local style = element.attributes.style
	if not style then return end
	local supported_properties = element.name == "mtd" and CELL_PROPERTIES or IS_TOKEN_ELEMENT[element.name] and TOKEN_PROPERTIES or element.name == "mspace" and SPACE_PROPERTIES or nil
	for declaration in style:gmatch("[^;]+") do
		local name, value = declaration:match("^%s*([%w-]+)%s*:%s*(.-)%s*$")
		if name and value then
			local lowercase_value = value:lower()
			local is_value_supported = supported_properties and supported_properties[name:lower()]
			on_declaration(name:lower(), lowercase_value, is_value_supported ~= nil and is_value_supported(lowercase_value))
		elseif declaration:find("%S") then on_declaration(declaration, "", false) end
	end
end

-- Returns the supported declarations of the style attribute by property. Splits the shorthands padding and border into one property for
-- each side.
function M.get_css_declarations(element)
	--: is(element, Element)
	--: returns(Map(String, String))
	local values_by_property = {}
	--: is(values_by_property, Map(String, String))
	for_each_declaration(element, function(name, value, is_supported)
		if not is_supported then return end
		if name == "padding" then
			local lengths = {}
			--: is(lengths, List(String))
			for length in value:gmatch("%S+") do lengths[#lengths + 1] = length end
			local top = lengths[1] or "0"
			local right = lengths[2] or top
			values_by_property["padding-top"], values_by_property["padding-right"], values_by_property["padding-bottom"], values_by_property["padding-left"] = top, right, lengths[3] or top, lengths[4] or right
		elseif name == "border" then
			for side in ("top right bottom left"):gmatch("%a+") do values_by_property["border-" .. side] = value end
		else values_by_property[name] = name == "text-align" and TEXT_ALIGNMENTS[value] or value end
	end)
	return values_by_property
end

function M.find_unsupported_features(element)
	--: is(element, Element)
	--: returns(List(UnsupportedMathFeature))
	local unsupported_features = {}
	--: is(unsupported_features, List(UnsupportedMathFeature))
	local function add_feature(description, feature_element)
		--: is(description, String); is(feature_element, Element)
		--: returns()
		unsupported_features[#unsupported_features + 1] = { description = description, element = feature_element }
	end
	local check_element
	function check_element(descendant, nesting_depth)
		--: is(descendant, Element); is(nesting_depth, Number)
		--: returns()
		local attribute_kinds = descendant.element_namespace == "math" and ATTRIBUTE_KINDS_BY_ELEMENT[descendant.name] or nil
		if not attribute_kinds then
			add_feature("<" .. descendant.name .. "> in a formula", descendant)
			if descendant.element_namespace ~= "math" then return end
		elseif nesting_depth > M.MAX_NESTING_DEPTH then
			add_feature(("a formula nested more than %d elements deep"):format(M.MAX_NESTING_DEPTH), descendant)
			return
		else
			local attribute_names = {}
			--: is(attribute_names, List(String))
			for name in pairs(descendant.attributes) do attribute_names[#attribute_names + 1] = name end
			table.sort(attribute_names)
			for _, name in ipairs(attribute_names) do
				local value = descendant.attributes[name] or ""
				local kind = attribute_kinds[name] or GLOBAL_ATTRIBUTE_KINDS[name]
				local is_supported = kind and IS_VALUE_SUPPORTED[kind]
				if not (is_supported and is_supported(normalize_value(value)) or name:find("^data%-") or name:find("^aria%-") or name:find("^xmlns:")) then add_feature(("<%s %s=\"%s\">"):format(descendant.name, name, value), descendant) end
			end
			for_each_declaration(descendant, function(name, value, is_supported)
				if not is_supported then add_feature(("<%s style=\"%s: %s\">"):format(descendant.name, name, value), descendant) end
			end)
		end
		if descendant.name == "annotation" or descendant.name == "annotation-xml" then return end
		local child_index, is_token = 0, IS_TOKEN_ELEMENT[descendant.name]
		for _, node in ipairs(descendant.child_nodes) do
			if node.discriminator == "text" then
				if attribute_kinds and not is_token and node.text:find("%S") then add_feature("text in <" .. descendant.name .. ">", descendant) end
			else
				child_index = child_index + 1
				if M.is_child_rendered(descendant.name, child_index) then check_element(node, nesting_depth + 1) end
			end
		end
	end
	check_element(element, 1)
	return unsupported_features
end

-- Returns the first <math> element of an XML document, or nil and an error message.
function M.parse_mathml(source)
	--: is(source, String)
	--: returns(Optional(Element), Optional(String))
	local root, error_message = source_mapped_xml.parse(source, "XHTML")
	if not root then return nil, error_message end
	local function create_element_from_xml(xml_element)
		--: is(xml_element, XmlElement)
		--: returns(Element)
		local element = dom_tree.create_element(xml_element.name, xml_element.attributes, -1, "math")
		for _, node in ipairs(xml_element.child_nodes) do
			if node.discriminator == "text" then
				local parts = {}
				--: is(parts, List(String))
				source_mapped_xml.decode_text_segments(source, node.start_byte, node.end_byte, true, function(text) parts[#parts + 1] = text end)
				dom_tree.append_child(element, dom_tree.create_text(table.concat(parts)))
			else dom_tree.append_child(element, create_element_from_xml(node)) end
		end
		return element
	end
	local function find_math_element(xml_element)
		--: is(xml_element, XmlElement)
		--: returns(Optional(XmlElement))
		for _, node in ipairs(xml_element.child_nodes) do
			if node.discriminator == "element" then
				local math_element = node.name == "math" and node or find_math_element(node)
				if math_element then return math_element end
			else continue end
		end
		return nil
	end
	local math_element = find_math_element(root)
	if not math_element then return nil, "no <math> element" end
	return create_element_from_xml(math_element)
end

return M
