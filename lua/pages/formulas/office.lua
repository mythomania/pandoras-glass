-- Converts formulas of Word and PowerPoint, OMML (ECMA-376, part 1, 22.1), to MathML elements.
local mathematical_alphanumerics = require("pages.formulas.mathematical_alphanumerics")
local operators = require("pages.formulas.operators")
local source_mapped_xml = require("documents.source_mapped_xml")
local dom_tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")

--: local Element = dom_tree.Element
--: local XmlElement = source_mapped_xml.SourceElement

local M = {}

-- unsupported_element: the first one found, such as "<m:foo>".
--: Reader = { source = String, unsupported_element = Optional(String), read_children = Function({ Reader, XmlElement }, { List(Element) }) }
--: ElementConverter = Function({ Reader, XmlElement }, { Element })

local function create_element_with_children(name, attributes, children)
	--: is(name, String); is(attributes, Map(String, String)); is(children, List(Element))
	--: returns(Element)
	local element = dom_tree.create_element(name, attributes, -1, "math")
	for _, child in ipairs(children) do dom_tree.append_child(element, child) end
	return element
end
local function create_token(name, text, attributes)
	--: is(name, String); is(text, String); is(attributes, Map(String, String))
	--: returns(Element)
	local element = dom_tree.create_element(name, attributes, -1, "math")
	dom_tree.append_child(element, dom_tree.create_text(text))
	return element
end

-- Converts the content of a child to one element.
local function read_argument(reader, xml_element, name)
	--: is(reader, Reader); is(xml_element, XmlElement); is(name, String)
	--: returns(Element)
	local child = source_mapped_xml.find_child_element(xml_element, name)
	local elements = child and reader.read_children(reader, child) or {}
	local first_element = elements[1]
	return first_element and #elements == 1 and first_element or create_element_with_children("mrow", {}, elements)
end

-- Reads a property, such as <m:chr m:val="→"/> in <m:accPr>. Returns nil if it's missing and "" if it has no value.
local function get_property(xml_element, properties_name, name)
	--: is(xml_element, XmlElement); is(properties_name, String); is(name, String)
	--: returns(Optional(String))
	local properties_element = source_mapped_xml.find_child_element(xml_element, properties_name)
	local property_element = properties_element and source_mapped_xml.find_child_element(properties_element, name)
	if not property_element then return nil end
	return source_mapped_xml.find_attribute_by_local_name(property_element, "val") or ""
end
local function is_property_on(xml_element, properties_name, name)
	--: is(xml_element, XmlElement); is(properties_name, String); is(name, String)
	--: returns(Boolean)
	local value = get_property(xml_element, properties_name, name)
	return value ~= nil and value ~= "0" and value ~= "off" and value ~= "false"
end

local VARIANTS_BY_SCRIPT = { ["double-struck"] = "double-struck", fraktur = "fraktur", script = "script", ["sans-serif"] = "sans-serif", monospace = "monospace" }
--: is(VARIANTS_BY_SCRIPT, Map(String, String))

local function read_run(reader, run_element, elements)
	--: is(reader, Reader); is(run_element, XmlElement); is(elements, List(Element))
	--: returns()
	local parts = {}
	--: is(parts, List(String))
	for _, text_element in ipairs(source_mapped_xml.list_child_elements(run_element, "t")) do parts[#parts + 1] = source_mapped_xml.get_text_content(reader.source, text_element, false) end
	local text = table.concat(parts)
	if is_property_on(run_element, "rPr", "nor") then
		if text ~= "" then elements[#elements + 1] = create_token("mtext", (text:gsub("^ ", "\194\160"):gsub(" $", "\194\160")), {}) end
		return
	end
	local style, script = get_property(run_element, "rPr", "sty") or "i", VARIANTS_BY_SCRIPT[get_property(run_element, "rPr", "scr") or ""]
	local variant = script or style == "p" and "normal" or style == "b" and "bold" or style == "bi" and "bold-italic" or nil
	local pending_characters, pending_element_name = {}, ""
	--: is(pending_characters, List(String))
	local function add_pending_token()
		if #pending_characters == 0 then return end
		local token_text = table.concat(pending_characters)
		elements[#elements + 1] = create_token(pending_element_name, token_text, pending_element_name == "mi" and variant == "normal" and #utf8.decode_lossy(token_text) == 1 and { mathvariant = "normal" } or {})
		pending_characters = {}
	end
	for _, code_point in ipairs(utf8.decode_lossy(text)) do
		local character = utf8.encode_code_point(code_point)
		if character == "-" then character = "−" end
		local is_operator = operators.find_properties(character, "infix") or operators.find_properties(character, "prefix") or operators.find_properties(character, "postfix")
		if character:find("^[%d.]$") and (character ~= "." or pending_element_name == "mn" and #pending_characters > 0) then
			if pending_element_name ~= "mn" then add_pending_token() end
			pending_characters[#pending_characters + 1], pending_element_name = utf8.encode_code_point(mathematical_alphanumerics.get_styled_code_point(code_point, variant or "")), "mn"
		elseif character:find("^%s$") or character == "\194\160" then add_pending_token()
		elseif is_operator then
			add_pending_token()
			-- After another operator, it's a prefix operator. Its position alone doesn't say that.
			local last_element, attributes = elements[#elements], {}
			--: is(attributes, Map(String, String))
			if operators.find_properties(character, "prefix") and operators.find_properties(character, "infix") and last_element and last_element.name == "mo" and not operators.find_properties(dom_tree.get_text_content(last_element), "postfix") then attributes.form = "prefix" end
			elements[#elements + 1] = create_token("mo", character, attributes)
		else
			-- Adjacent upright letters are one word, such as "sin".
			if pending_element_name ~= "mi" or variant ~= "normal" then add_pending_token() end
			pending_characters[#pending_characters + 1], pending_element_name = utf8.encode_code_point(mathematical_alphanumerics.get_styled_code_point(code_point, variant or "")), "mi"
		end
	end
	add_pending_token()
end

local CONVERTERS = {}
--: is(CONVERTERS, Map(String, ElementConverter))

function CONVERTERS.f(reader, xml_element)
	local fraction_type, numerator, denominator = get_property(xml_element, "fPr", "type"), read_argument(reader, xml_element, "num"), read_argument(reader, xml_element, "den")
	if fraction_type == "lin" or fraction_type == "skw" then return create_element_with_children("mrow", {}, { numerator, create_token("mo", "/", { lspace = "0", rspace = "0" }), denominator }) end
	return create_element_with_children("mfrac", fraction_type == "noBar" and { linethickness = "0" } or {}, { numerator, denominator })
end
function CONVERTERS.rad(reader, xml_element)
	local degree = read_argument(reader, xml_element, "deg")
	if is_property_on(xml_element, "radPr", "degHide") or degree.name == "mrow" and #degree.child_nodes == 0 then return create_element_with_children("msqrt", {}, { read_argument(reader, xml_element, "e") }) end
	return create_element_with_children("mroot", {}, { read_argument(reader, xml_element, "e"), degree })
end
function CONVERTERS.sSup(reader, xml_element) return create_element_with_children("msup", {}, { read_argument(reader, xml_element, "e"), read_argument(reader, xml_element, "sup") }) end
function CONVERTERS.sSub(reader, xml_element) return create_element_with_children("msub", {}, { read_argument(reader, xml_element, "e"), read_argument(reader, xml_element, "sub") }) end
function CONVERTERS.sSubSup(reader, xml_element) return create_element_with_children("msubsup", {}, { read_argument(reader, xml_element, "e"), read_argument(reader, xml_element, "sub"), read_argument(reader, xml_element, "sup") }) end
function CONVERTERS.sPre(reader, xml_element)
	return create_element_with_children("mmultiscripts", {}, { read_argument(reader, xml_element, "e"), create_element_with_children("mprescripts", {}, {}), read_argument(reader, xml_element, "sub"), read_argument(reader, xml_element, "sup") })
end
function CONVERTERS.nary(reader, xml_element)
	local operator_text, limit_location = get_property(xml_element, "naryPr", "chr") or "∫", get_property(xml_element, "naryPr", "limLoc")
	-- Without limLoc, the document settings naryLim and intLim apply. This assumes their defaults: limits beside integrals, and above and
	-- below other operators.
	local is_above_and_below = limit_location == "undOvr" or limit_location == nil and not operator_text:find("^\226\136[\171-\179]$")
	local children = { create_token("mo", operator_text ~= "" and operator_text or "∫", is_above_and_below and { movablelimits = "false" } or {}) }
	local has_subscript, has_superscript = not is_property_on(xml_element, "naryPr", "subHide"), not is_property_on(xml_element, "naryPr", "supHide")
	if has_subscript then children[#children + 1] = read_argument(reader, xml_element, "sub") end
	if has_superscript then children[#children + 1] = read_argument(reader, xml_element, "sup") end
	local element_name = has_subscript and has_superscript and (is_above_and_below and "munderover" or "msubsup") or has_subscript and (is_above_and_below and "munder" or "msub") or has_superscript and (is_above_and_below and "mover" or "msup") or "mrow"
	return create_element_with_children("mrow", {}, { create_element_with_children(element_name, {}, children), read_argument(reader, xml_element, "e") })
end
function CONVERTERS.d(reader, xml_element)
	local opening_delimiter, closing_delimiter, separator = get_property(xml_element, "dPr", "begChr") or "(", get_property(xml_element, "dPr", "endChr") or ")", get_property(xml_element, "dPr", "sepChr") or "|"
	local children = {}
	--: is(children, List(Element))
	if opening_delimiter ~= "" then children[1] = create_token("mo", opening_delimiter, { form = "prefix", stretchy = "true" }) end
	for i, argument in ipairs(source_mapped_xml.list_child_elements(xml_element, "e")) do
		if i > 1 and separator ~= "" then children[#children + 1] = create_token("mo", separator, { form = "prefix", stretchy = "true" }) end
		children[#children + 1] = create_element_with_children("mrow", {}, reader.read_children(reader, argument))
	end
	if closing_delimiter ~= "" then children[#children + 1] = create_token("mo", closing_delimiter, { form = "postfix", stretchy = "true" }) end
	return create_element_with_children("mrow", {}, children)
end
CONVERTERS["func"] = function(reader, xml_element) return create_element_with_children("mrow", {}, { read_argument(reader, xml_element, "fName"), dom_tree.create_element("mspace", { width = "0.1667em" }, -1, "math"), read_argument(reader, xml_element, "e") }) end
function CONVERTERS.limLow(reader, xml_element) return create_element_with_children("munder", {}, { read_argument(reader, xml_element, "e"), read_argument(reader, xml_element, "lim") }) end
function CONVERTERS.limUpp(reader, xml_element) return create_element_with_children("mover", {}, { read_argument(reader, xml_element, "e"), read_argument(reader, xml_element, "lim") }) end

-- The spacing characters for the combining characters that Word uses as accents.
local SPACING_MARKS = { ["\204\128"] = "`", ["\204\129"] = "´", ["\204\130"] = "^", ["\204\131"] = "~", ["\204\132"] = "¯", ["\204\133"] = "‾", ["\204\134"] = "˘", ["\204\135"] = "˙", ["\204\136"] = "¨", ["\204\138"] = "˚", ["\204\140"] = "ˇ",
	["\226\131\151"] = "→", ["\226\131\150"] = "←", ["\226\131\161"] = "↔" }
--: is(SPACING_MARKS, Map(String, String))
function CONVERTERS.acc(reader, xml_element)
	local accent = get_property(xml_element, "accPr", "chr") or "\204\130"
	return create_element_with_children("mover", { accent = "true" }, { read_argument(reader, xml_element, "e"), create_token("mo", SPACING_MARKS[accent] or accent, { stretchy = "false" }) })
end
function CONVERTERS.bar(reader, xml_element)
	if get_property(xml_element, "barPr", "pos") == "top" then return create_element_with_children("mover", { accent = "true" }, { read_argument(reader, xml_element, "e"), create_token("mo", "‾", {}) }) end
	return create_element_with_children("munder", { accentunder = "true" }, { read_argument(reader, xml_element, "e"), create_token("mo", "_", {}) })
end
function CONVERTERS.groupChr(reader, xml_element)
	local grouping_character = create_token("mo", get_property(xml_element, "groupChrPr", "chr") or "⏟", { stretchy = "true" })
	if get_property(xml_element, "groupChrPr", "pos") == "top" then return create_element_with_children("mover", { accent = "true" }, { read_argument(reader, xml_element, "e"), grouping_character }) end
	return create_element_with_children("munder", { accentunder = "true" }, { read_argument(reader, xml_element, "e"), grouping_character })
end
function CONVERTERS.m(reader, xml_element)
	local rows = {}
	--: is(rows, List(Element))
	for r, row_element in ipairs(source_mapped_xml.list_child_elements(xml_element, "mr")) do
		local cells = {}
		--: is(cells, List(Element))
		for c, argument in ipairs(source_mapped_xml.list_child_elements(row_element, "e")) do cells[c] = create_element_with_children("mtd", {}, reader.read_children(reader, argument)) end
		rows[r] = create_element_with_children("mtr", {}, cells)
	end
	return create_element_with_children("mtable", {}, rows)
end
function CONVERTERS.eqArr(reader, xml_element)
	local rows = {}
	--: is(rows, List(Element))
	for r, argument in ipairs(source_mapped_xml.list_child_elements(xml_element, "e")) do rows[r] = create_element_with_children("mtr", {}, { create_element_with_children("mtd", { style = "text-align: left; padding-left: 0; padding-right: 0" }, reader.read_children(reader, argument)) }) end
	return create_element_with_children("mtable", { displaystyle = "true" }, rows)
end
function CONVERTERS.box(reader, xml_element) return read_argument(reader, xml_element, "e") end
function CONVERTERS.borderBox(reader, xml_element)
	return create_element_with_children("mtable", { displaystyle = "true" }, { create_element_with_children("mtr", {}, { create_element_with_children("mtd", { style = "border: 0.05em solid; padding: 0.3em 0.3em" }, { read_argument(reader, xml_element, "e") }) }) })
end
function CONVERTERS.phant(reader, xml_element)
	local show = get_property(xml_element, "phantPr", "show")
	return show == "0" and create_element_with_children("mphantom", {}, { read_argument(reader, xml_element, "e") }) or read_argument(reader, xml_element, "e")
end
CONVERTERS.oMath = function(reader, xml_element) return create_element_with_children("mrow", {}, reader.read_children(reader, xml_element)) end

local function read_children(reader, xml_element)
	--: is(reader, Reader); is(xml_element, XmlElement)
	--: returns(List(Element))
	local elements = {}
	--: is(elements, List(Element))
	for _, node in ipairs(xml_element.child_nodes) do
		if node.discriminator == "element" then
			local name, convert = node.name, CONVERTERS[node.name]
			if name == "r" and node.prefix ~= "w" then read_run(reader, node, elements)
			elseif convert then elements[#elements + 1] = convert(reader, node)
			-- These contain parts of the formula. Bookmarks and elements whose names end in "Pr" don't.
			elseif name == "ins" or name == "smartTag" or name == "sdt" or name == "sdtContent" or name == "hyperlink" then
				for _, child in ipairs(read_children(reader, node)) do elements[#elements + 1] = child end
			elseif node.prefix == "m" and not name:find("Pr$") and not reader.unsupported_element then reader.unsupported_element = "<m:" .. name .. ">" end
		else continue end
	end
	return elements
end

-- source: an <m:oMath> or <m:oMathPara> element. Returns a <math> element, or nil and an error message or the first unsupported element,
-- such as "<m:foo>".
function M.parse_omml(source)
	--: is(source, String)
	--: returns(Optional(Element), Optional(String))
	local root, error_message = source_mapped_xml.parse(source, "XML")
	if not root then return nil, error_message end
	local reader = { source = source, unsupported_element = nil, read_children = read_children }
	--: is(reader, Reader)
	local display_formula = source_mapped_xml.find_child_element(root, "oMathPara")
	local elements = read_children(reader, display_formula or root)
	local unsupported_element = reader.unsupported_element
	if unsupported_element then return nil, unsupported_element end
	return create_element_with_children("math", display_formula and { display = "block" } or {}, elements)
end

return M
