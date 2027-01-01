-- Builds the tree of an HTML page, as "tree construction" in the HTML standard (13.2.6) describes it for a browser with scripting disabled.
-- The code follows the order of the standard, with its insertion modes.
local tree = require("pages.dom_tree")
local html_tokenizer = require("pages.html_tokenizer")

local M = {}

-- Limits that aren't in the standard, against pages that are made to use up time and memory.
-- MAX_DEPTH: Elements that would be nested deeper become siblings, as in Chromium.
-- MAX_OPEN_ELEMENTS: Beyond this number, opening an element closes the previous one. This doesn't move the new one, because it's beyond
-- MAX_DEPTH anyway.
-- MAX_ACTIVE_FORMATTING_ELEMENTS: "<b a=1><b a=2>…<p>x<p>x…" repeats all formatting elements in each paragraph. `remaining_reconstructions`
-- limits that as well.
local MAX_DEPTH, MAX_OPEN_ELEMENTS, MAX_ACTIVE_FORMATTING_ELEMENTS = 512, 1024, 512

--: InsertionMode = OneOf("initial", "before html", "before head", "in head", "in head noscript", "after head", "in body", "text", "in table", "in caption", "in column group", "in table body", "in row", "in cell", "in template", "after body", "in frameset", "after frameset", "after after body", "after after frameset")
-- element: nil for a marker.
-- identity_key: Equal for elements with the same name and attributes.
--: ActiveFormattingElement = { element = Optional(tree.Element), name = String, identity_key = String }

local function create_active_formatting_element(element, name, identity_key)
	--: is(element, Optional(tree.Element)); is(name, String); is(identity_key, String)
	--: returns(ActiveFormattingElement)
	return { element = element, name = name, identity_key = identity_key }
end

local function create_name_set(text)
	--: is(text, String)
	--: returns(Set(String))
	local names = {}
	--: is(names, Set(String))
	for name in text:gmatch("%S+") do names[name] = true end
	return names
end

-- Maps the lowercase form of each name to the name.
local function map_from_lowercase(text)
	--: is(text, String)
	--: returns(Map(String, String))
	local spellings = {}
	--: is(spellings, Map(String, String))
	for name in text:gmatch("%S+") do spellings[name:lower()] = name end
	return spellings
end

local SPECIAL_ELEMENTS = create_name_set("address applet area article aside base basefont bgsound blockquote body br button caption center col colgroup dd details dir div dl dt embed fieldset figcaption figure footer form frame frameset h1 h2 h3 h4 h5 h6 head header hgroup hr html iframe img input keygen li link listing main marquee menu meta nav noembed noframes noscript object ol p param plaintext pre script search section select source style summary table tbody td template textarea tfoot th thead title tr track ul wbr xmp")
local SPECIAL_FOREIGN_ELEMENTS = { html = create_name_set(""), math = create_name_set("mi mo mn ms mtext annotation-xml"), svg = create_name_set("foreignObject desc title") }
--: is(SPECIAL_FOREIGN_ELEMENTS, Map(String, Set(String)))
local SCOPE_BOUNDARIES = create_name_set("applet caption html table td th marquee object select template")
local LIST_ITEM_SCOPE_BOUNDARIES = create_name_set("applet caption html table td th marquee object select template ol ul")
local BUTTON_SCOPE_BOUNDARIES = create_name_set("applet caption html table td th marquee object select template button")
local TABLE_SCOPE_BOUNDARIES = create_name_set("html table template")
local IMPLIED_END_TAGS = create_name_set("dd dt li optgroup option p rb rp rt rtc")
local THOROUGHLY_IMPLIED_END_TAGS = create_name_set("dd dt li optgroup option p rb rp rt rtc caption colgroup tbody td tfoot th thead tr")
local HEADING_ELEMENTS = create_name_set("h1 h2 h3 h4 h5 h6")
local FOSTER_PARENTED_IN = create_name_set("table tbody tfoot thead tr")
-- The elements that MAX_OPEN_ELEMENTS doesn't close, because insertion modes rely on them.
local STRUCTURAL_ELEMENTS = create_name_set("html head body frameset table tbody tfoot thead tr td th caption colgroup template select applet marquee object")

local HEAD_CONTENT_ELEMENTS = create_name_set("base basefont bgsound link meta noframes script style template title")
local BLOCK_START_TAGS = create_name_set("address article aside blockquote center details dialog dir div dl fieldset figcaption figure footer header hgroup main menu nav ol p search section summary ul")
local BLOCK_END_TAGS = create_name_set("address article aside blockquote button center details dialog dir div dl fieldset figcaption figure footer header hgroup listing main menu nav ol pre search section select summary ul")
local FORMATTING_ELEMENTS = create_name_set("a b big code em font i nobr s small strike strong tt u")
local TABLE_STRUCTURE_TAGS = create_name_set("caption col colgroup tbody td tfoot th thead tr")
local IGNORED_START_TAGS_IN_BODY = create_name_set("caption col colgroup frame head tbody td tfoot th thead tr")

local FOREIGN_CONTENT_BREAKOUT_TAGS = create_name_set("b big blockquote body br center code dd div dl dt em embed h1 h2 h3 h4 h5 h6 head hr i img li listing menu meta nobr ol p pre ruby s small span strong strike sub sup table tt u ul var")
local SVG_TAG_NAMES = map_from_lowercase("altGlyph altGlyphDef altGlyphItem animateColor animateMotion animateTransform clipPath feBlend feColorMatrix feComponentTransfer feComposite feConvolveMatrix feDiffuseLighting feDisplacementMap feDistantLight feDropShadow feFlood feFuncA feFuncB feFuncG feFuncR feGaussianBlur feImage feMerge feMergeNode feMorphology feOffset fePointLight feSpecularLighting feSpotLight feTile feTurbulence foreignObject glyphRef linearGradient radialGradient textPath")
local SVG_ATTRIBUTE_NAMES = map_from_lowercase("attributeName attributeType baseFrequency baseProfile calcMode clipPathUnits diffuseConstant edgeMode filterUnits glyphRef gradientTransform gradientUnits kernelMatrix kernelUnitLength keyPoints keySplines keyTimes lengthAdjust limitingConeAngle markerHeight markerUnits markerWidth maskContentUnits maskUnits numOctaves pathLength patternContentUnits patternTransform patternUnits pointsAtX pointsAtY pointsAtZ preserveAlpha preserveAspectRatio primitiveUnits refX refY repeatCount repeatDur requiredExtensions requiredFeatures specularConstant specularExponent spreadMethod startOffset stdDeviation stitchTiles surfaceScale systemLanguage tableValues targetX targetY textLength viewBox viewTarget xChannelSelector yChannelSelector zoomAndPan")
local MATHML_ATTRIBUTE_NAMES = map_from_lowercase("definitionURL")

-- 13.2.6.4.1, in lowercase.
local QUIRKS_PUBLIC_IDENTIFIER_PREFIXES = { "+//silmaril//dtd html pro v0r11 19970101//", "-//as//dtd html 3.0 aswedit + extensions//", "-//advasoft ltd//dtd html 3.0 aswedit + extensions//", "-//ietf//dtd html 2.0 level 1//",
	"-//ietf//dtd html 2.0 level 2//", "-//ietf//dtd html 2.0 strict level 1//", "-//ietf//dtd html 2.0 strict level 2//", "-//ietf//dtd html 2.0 strict//", "-//ietf//dtd html 2.0//",
	"-//ietf//dtd html 2.1e//", "-//ietf//dtd html 3.0//", "-//ietf//dtd html 3.2 final//", "-//ietf//dtd html 3.2//", "-//ietf//dtd html 3//", "-//ietf//dtd html level 0//",
	"-//ietf//dtd html level 1//", "-//ietf//dtd html level 2//", "-//ietf//dtd html level 3//", "-//ietf//dtd html strict level 0//", "-//ietf//dtd html strict level 1//",
	"-//ietf//dtd html strict level 2//", "-//ietf//dtd html strict level 3//", "-//ietf//dtd html strict//", "-//ietf//dtd html//", "-//metrius//dtd metrius presentational//",
	"-//microsoft//dtd internet explorer 2.0 html strict//", "-//microsoft//dtd internet explorer 2.0 html//", "-//microsoft//dtd internet explorer 2.0 tables//",
	"-//microsoft//dtd internet explorer 3.0 html strict//", "-//microsoft//dtd internet explorer 3.0 html//", "-//microsoft//dtd internet explorer 3.0 tables//",
	"-//netscape comm. corp.//dtd html//", "-//netscape comm. corp.//dtd strict html//", "-//o'reilly and associates//dtd html 2.0//", "-//o'reilly and associates//dtd html extended 1.0//",
	"-//o'reilly and associates//dtd html extended relaxed 1.0//", "-//sq//dtd html 2.0 hotmetal + extensions//", "-//softquad software//dtd hotmetal pro 6.0::19990601::extensions to html 4.0//",
	"-//softquad//dtd hotmetal pro 4.0::19971010::extensions to html 4.0//", "-//spyglass//dtd html 2.0 extended//", "-//sun microsystems corp.//dtd hotjava html//",
	"-//sun microsystems corp.//dtd hotjava strict html//", "-//w3c//dtd html 3 1995-03-24//", "-//w3c//dtd html 3.2 draft//", "-//w3c//dtd html 3.2 final//", "-//w3c//dtd html 3.2//",
	"-//w3c//dtd html 3.2s draft//", "-//w3c//dtd html 4.0 frameset//", "-//w3c//dtd html 4.0 transitional//", "-//w3c//dtd html experimental 19960712//",
	"-//w3c//dtd html experimental 970421//", "-//w3c//dtd w3 html//", "-//w3o//dtd w3 html 3.0//", "-//webtechs//dtd mozilla html 2.0//", "-//webtechs//dtd mozilla html//" }

local function has_any_prefix(text, prefixes)
	--: is(text, String); is(prefixes, List(String))
	--: returns(Boolean)
	for _, prefix in ipairs(prefixes) do
		if text:sub(1, #prefix) == prefix then return true end
	end
	return false
end

local function quirks_mode_from_doctype(name, public_identifier, system_identifier, has_system_identifier, is_force_quirks)
	--: is(name, String); is(public_identifier, String); is(system_identifier, String); is(has_system_identifier, Boolean); is(is_force_quirks, Boolean)
	--: returns(OneOf("no", "limited", "quirks"))
	public_identifier, system_identifier = public_identifier:lower(), system_identifier:lower()
	if is_force_quirks or name ~= "html" or public_identifier == "-//w3o//dtd w3 html strict 3.0//en//" or public_identifier == "-/w3c/dtd html 4.0 transitional/en" or public_identifier == "html"
		or system_identifier == "http://www.ibm.com/data/dtd/v11/ibmxhtml1-transitional.dtd" or has_any_prefix(public_identifier, QUIRKS_PUBLIC_IDENTIFIER_PREFIXES) then return "quirks" end
	if has_any_prefix(public_identifier, { "-//w3c//dtd html 4.01 frameset//", "-//w3c//dtd html 4.01 transitional//" }) then return has_system_identifier and system_identifier ~= "" and "limited" or "quirks" end
	if has_any_prefix(public_identifier, { "-//w3c//dtd xhtml 1.0 frameset//", "-//w3c//dtd xhtml 1.0 transitional//" }) then return "limited" end
	return "no"
end

-- reference_node: The child before which the node is inserted; nil means at the end.
local function insert_at(parent, node, reference_node)
	--: is(parent, tree.Element); is(node, tree.Node); is(reference_node, Optional(tree.Node))
	--: returns()
	if reference_node then tree.insert_before(parent, node, reference_node) else tree.append_child(parent, node) end
end

local function create_attributes()
	local attributes = {}
	--: is(attributes, Map(String, String))
	return attributes
end

local function copy_attributes(attributes)
	--: is(attributes, Map(String, String))
	--: returns(Map(String, String))
	local copy = create_attributes()
	for name, value in pairs(attributes) do copy[name] = value end
	return copy
end

local TreeBuilder = {}
TreeBuilder.__index = TreeBuilder

local function create_tree_builder(source)
	--: is(source, String)
	--: returns(TreeBuilder)
	local self = setmetatable({ tokenizer = html_tokenizer.create_tokenizer(source), insertion_mode = "initial", original_insertion_mode = "in body", open_elements = {}, open_html_element_counts = {}, open_foreign_element_counts = {}, is_open_element = {}, active_formatting_elements = {}, is_active_formatting_element = {}, template_insertion_modes = {}, template_contents = {},
		pending_text_parts = {}, head_element = nil, form_element = nil, context_element = nil, quirks_mode = "quirks", is_frameset_ok = true, is_foster_parenting_enabled = false, should_skip_newline = false, remaining_reconstructions = 100000 + #source / 4 }, TreeBuilder)
	--: is(self.insertion_mode, InsertionMode)
	--: is(self.original_insertion_mode, InsertionMode)
	--: is(self.open_elements, List(tree.Element))
	-- The number of open elements by name. The names of foreign elements are in lowercase.
	--: is(self.open_html_element_counts, Map(String, Number)); is(self.open_foreign_element_counts, Map(String, Number))
	--: is(self.is_open_element, Map(tree.Element, Boolean))
	--: is(self.active_formatting_elements, List(ActiveFormattingElement))
	--: is(self.is_active_formatting_element, Map(tree.Element, Boolean))
	--: is(self.template_insertion_modes, List(InsertionMode))
	--: is(self.template_contents, Map(tree.Element, tree.Element))
	-- The parts of texts that something was appended to. `normalize_tree` joins them.
	--: is(self.pending_text_parts, Map(tree.Text, List(String)))
	--: is(self.head_element, Optional(tree.Element))
	--: is(self.form_element, Optional(tree.Element))
	--: is(self.context_element, Optional(tree.Element))
	--: is(self.quirks_mode, OneOf("no", "limited", "quirks"))
	return self
end

-- The stack of open elements (13.2.4.2).

function TreeBuilder:get_current_node()
	--: returns(tree.Element)
	local last = self.open_elements[#self.open_elements]
	return last or error("html: nothing is open")
end

function TreeBuilder:is_current_node_named(name)
	--: is(name, String)
	--: returns(Boolean)
	local current = self:get_current_node()
	return current.element_namespace == "html" and current.name == name
end

function TreeBuilder:add_to_open_count(element, change)
	--: is(element, tree.Element); is(change, Number)
	--: returns()
	if element.element_namespace == "html" then self.open_html_element_counts[element.name] = (self.open_html_element_counts[element.name] or 0) + change else
		local name = element.name:lower()
		self.open_foreign_element_counts[name] = (self.open_foreign_element_counts[name] or 0) + change
	end
	self.is_open_element[element] = change > 0 or nil
end

function TreeBuilder:push_element(element)
	--: is(element, tree.Element)
	--: returns()
	self.open_elements[#self.open_elements + 1] = element
	self:add_to_open_count(element, 1)
end

function TreeBuilder:pop_element()
	local last = table.remove(self.open_elements)
	if last then self:add_to_open_count(last, -1) end
end

function TreeBuilder:is_in_template()
	--: returns(Boolean)
	return self:has_open_element("template") or self.context_element ~= nil and self.context_element.element_namespace == "html" and self.context_element.name == "template"
end

-- Returns 0 if the element isn't open.
function TreeBuilder:find_open_element_index(element)
	--: is(element, tree.Element)
	--: returns(Number)
	if not self.is_open_element[element] then return 0 end
	for i = #self.open_elements, 1, -1 do
		if self.open_elements[i] == element then return i end
	end
	return 0
end

function TreeBuilder:remove_open_element(element)
	--: is(element, tree.Element)
	--: returns()
	local index = self:find_open_element_index(element)
	if index > 0 then
		table.remove(self.open_elements, index)
		self:add_to_open_count(element, -1)
	end
end

function TreeBuilder:has_open_element(name)
	--: is(name, String)
	--: returns(Boolean)
	return (self.open_html_element_counts[name] or 0) > 0
end

-- Closes elements up to and including the last one with this name. "h" means any heading.
function TreeBuilder:pop_until_named(name)
	--: is(name, String)
	--: returns()
	while #self.open_elements > 1 do
		local current = self:get_current_node()
		self:pop_element()
		if current.element_namespace == "html" and (current.name == name or name == "h" and HEADING_ELEMENTS[current.name]) then return end
	end
end

local function is_special(element)
	--: is(element, tree.Element)
	--: returns(Boolean)
	if element.element_namespace == "html" then return SPECIAL_ELEMENTS[element.name] == true end
	local foreign = SPECIAL_FOREIGN_ELEMENTS[element.element_namespace]
	return foreign ~= nil and foreign[element.name] == true
end

-- Returns whether an element with this name is open, without an element of `boundary_names` that was opened after it.
-- name: "h" means any heading.
-- required_element: If given, only this element counts.
function TreeBuilder:has_element_in_scope(name, boundary_names, required_element)
	--: is(name, String); is(boundary_names, Set(String)); is(required_element, Optional(tree.Element))
	--: returns(Boolean)
	if name ~= "h" and not self:has_open_element(name) then return false end
	for i = #self.open_elements, 1, -1 do
		local element = self.open_elements[i]
		if not element then return false end
		if element.element_namespace == "html" then
			if required_element and element == required_element or not required_element and (element.name == name or name == "h" and HEADING_ELEMENTS[element.name]) then return true end
			if boundary_names[element.name] then return false end
		elseif boundary_names ~= TABLE_SCOPE_BOUNDARIES and is_special(element) then return false end
	end
	return false
end

function TreeBuilder:generate_implied_end_tags(implied_names, excluded_name)
	--: is(implied_names, Set(String)); is(excluded_name, String)
	--: returns()
	while true do
		local current = self:get_current_node()
		if current.element_namespace ~= "html" or not implied_names[current.name] or current.name == excluded_name then return end
		self:pop_element()
	end
end

function TreeBuilder:close_p_element()
	if self:has_element_in_scope("p", BUTTON_SCOPE_BOUNDARIES, nil) then
		self:generate_implied_end_tags(IMPLIED_END_TAGS, "p")
		self:pop_until_named("p")
	end
end

function TreeBuilder:clear_stack_back_to(names)
	--: is(names, Set(String))
	--: returns()
	while true do
		local current = self:get_current_node()
		if current.element_namespace == "html" and (names[current.name] or current.name == "template" or current.name == "html") then return end
		self:pop_element()
	end
end

-- Creating and inserting nodes (13.2.6.1).

-- Returns the parent for the next node, and the child before which it's inserted; nil means at the end.
-- override_target: Used in place of the current node.
function TreeBuilder:find_insertion_location(override_target)
	--: is(override_target, Optional(tree.Element))
	--: returns(tree.Element, Optional(tree.Element))
	local parent = override_target or self:get_current_node()
	if self.is_foster_parenting_enabled and parent.element_namespace == "html" and FOSTER_PARENTED_IN[parent.name] then
		for index = #self.open_elements, 1, -1 do
			local element = self.open_elements[index]
			if element and element.element_namespace == "html" and (element.name == "template" or element.name == "table") then
				if element.name == "template" then return self.template_contents[element] or element, nil end
				if element.parent then return element.parent, element end
				return self.open_elements[index - 1] or element, nil
			end
		end
		return self.open_elements[1] or parent, nil
	end
	return self.template_contents[parent] or parent, nil
end

function TreeBuilder:insert_characters(text)
	--: is(text, String)
	--: returns()
	if text == "" then return end
	local parent, reference_node = self:find_insertion_location(nil)
	local last = parent.child_nodes[(reference_node and reference_node.child_index or #parent.child_nodes + 1) - 1]
	if last and last.discriminator == "text" then
		local parts = self.pending_text_parts[last]
		if parts then parts[#parts + 1] = text else self.pending_text_parts[last] = { last.text, text } end
	else insert_at(parent, tree.create_text(text), reference_node) end
end

function TreeBuilder:insert_element(name, attributes, start_byte, namespace)
	--: is(name, String); is(attributes, Map(String, String)); is(start_byte, Number); is(namespace, tree.ElementNamespace)
	--: returns(tree.Element)
	if #self.open_elements > MAX_OPEN_ELEMENTS then
		local current = self:get_current_node()
		if current.element_namespace ~= "html" and not is_special(current) or current.element_namespace == "html" and not STRUCTURAL_ELEMENTS[current.name] then self:pop_element() end
	end
	local element = tree.create_element(name, attributes, start_byte, namespace)
	local parent, reference_node = self:find_insertion_location(nil)
	if #self.open_elements > MAX_DEPTH and not reference_node and parent.parent then parent = parent.parent end
	insert_at(parent, element, reference_node)
	self:push_element(element)
	return element
end

-- Inserts an element for the current start tag.
function TreeBuilder:insert_element_for_token()
	--: returns(tree.Element)
	return self:insert_element(self.tokenizer.name, self.tokenizer.attributes, self.tokenizer.start_byte, "html")
end

function TreeBuilder:insert_void_element()
	self:insert_element_for_token()
	self:pop_element()
end

function TreeBuilder:insert_element_without_token(name)
	--: is(name, String)
	--: returns(tree.Element)
	return self:insert_element(name, create_attributes(), -1, "html")
end

function TreeBuilder:start_text_element(tokenizer_state)
	--: is(tokenizer_state, html_tokenizer.TokenizerState)
	--: returns()
	self:insert_element_for_token()
	self.tokenizer.tokenizer_state, self.tokenizer.appropriate_end_tag_name = tokenizer_state, self.tokenizer.name
	self.original_insertion_mode, self.insertion_mode = self.insertion_mode, "text"
end

-- The list of active formatting elements (13.2.4.3).

function TreeBuilder:insert_marker()
	self.active_formatting_elements[#self.active_formatting_elements + 1] = create_active_formatting_element(nil, "", "")
end

function TreeBuilder:remove_active_formatting_element(index)
	--: is(index, Number)
	--: returns()
	local entry = table.remove(self.active_formatting_elements, index)
	if entry and entry.element then self.is_active_formatting_element[entry.element] = nil end
end

function TreeBuilder:clear_active_formatting_elements_to_marker()
	while true do
		local last = self.active_formatting_elements[#self.active_formatting_elements]
		if not last then return end
		self:remove_active_formatting_element(#self.active_formatting_elements)
		if not last.element then return end
	end
end

function TreeBuilder:find_active_formatting_element_index(element)
	--: is(element, tree.Element)
	--: returns(Number)
	if not self.is_active_formatting_element[element] then return 0 end
	for i = #self.active_formatting_elements, 1, -1 do
		local entry = self.active_formatting_elements[i]
		if entry and entry.element == element then return i end
	end
	return 0
end

-- Searches only after the last marker.
function TreeBuilder:find_active_formatting_element_by_name(name)
	--: is(name, String)
	--: returns(Optional(tree.Element))
	for i = #self.active_formatting_elements, 1, -1 do
		local entry = self.active_formatting_elements[i]
		if not entry or not entry.element then return nil end
		if entry.name == name then return entry.element end
	end
	return nil
end

function TreeBuilder:insert_formatting_element()
	local element = self:insert_element_for_token()
	local names, parts = {}, { element.name }
	--: is(names, List(String))
	for name in pairs(element.attributes) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		parts[#parts + 1] = name
		parts[#parts + 1] = element.attributes[name] or ""
	end
	local identity_key = table.concat(parts, "\0")
	local equal_count, first_equal_index, count = 0, 0, 0
	for i = #self.active_formatting_elements, 1, -1 do
		local entry = self.active_formatting_elements[i]
		if not entry or not entry.element then break end
		count = count + 1
		if entry.identity_key == identity_key then equal_count, first_equal_index = equal_count + 1, i end
		if count == MAX_ACTIVE_FORMATTING_ELEMENTS and equal_count < 3 then
			equal_count, first_equal_index = 3, i
			break
		end
	end
	if equal_count >= 3 then self:remove_active_formatting_element(first_equal_index) end
	self.active_formatting_elements[#self.active_formatting_elements + 1] = create_active_formatting_element(element, element.name, identity_key)
	self.is_active_formatting_element[element] = true
end

function TreeBuilder:reconstruct_active_formatting_elements()
	local first_index = #self.active_formatting_elements + 1
	while first_index > 1 do
		local entry = self.active_formatting_elements[first_index - 1]
		if not entry or not entry.element or self.is_open_element[entry.element] then break end
		first_index = first_index - 1
	end
	for i = first_index, #self.active_formatting_elements do
		local entry = self.active_formatting_elements[i]
		if entry and entry.element then
			self.remaining_reconstructions = self.remaining_reconstructions - 1
			if self.remaining_reconstructions < 0 then
				while #self.active_formatting_elements >= i do self:remove_active_formatting_element(#self.active_formatting_elements) end
				return
			end
			local old_element = entry.element
			local new_element = self:insert_element(old_element.name, copy_attributes(old_element.attributes), old_element.start_byte, "html")
			self.is_active_formatting_element[old_element], self.is_active_formatting_element[new_element] = nil, true
			self.active_formatting_elements[i] = create_active_formatting_element(new_element, entry.name, entry.identity_key)
		end
	end
end

function TreeBuilder:close_any_element(name)
	--: is(name, String)
	--: returns()
	if not self:has_open_element(name) then return end
	for i = #self.open_elements, 1, -1 do
		local element = self.open_elements[i]
		if not element then return end
		if element.element_namespace == "html" and element.name == name then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, name)
			while #self.open_elements >= i do self:pop_element() end
			return
		end
		if is_special(element) then return end
	end
end

-- Handles the end tag of a formatting element, or a start tag that implies it (13.2.6.4.7, "adoption agency algorithm").
function TreeBuilder:run_adoption_agency_algorithm(name)
	--: is(name, String)
	--: returns()
	local current = self:get_current_node()
	if current.element_namespace == "html" and current.name == name and not self.is_active_formatting_element[current] then return self:pop_element() end
	for _ = 1, 8 do
		local formatting_element = self:find_active_formatting_element_by_name(name)
		if not formatting_element then return self:close_any_element(name) end
		local formatting_element_index = self:find_open_element_index(formatting_element)
		if formatting_element_index == 0 then return self:remove_active_formatting_element(self:find_active_formatting_element_index(formatting_element)) end
		if not self:has_element_in_scope(name, SCOPE_BOUNDARIES, formatting_element) then return end
		local furthest_block_index = 0
		for i = formatting_element_index + 1, #self.open_elements do
			local element = self.open_elements[i]
			if element and is_special(element) then
				furthest_block_index = i
				break
			end
		end
		local furthest_block = self.open_elements[furthest_block_index]
		if not furthest_block then
			while #self.open_elements >= formatting_element_index do self:pop_element() end
			return self:remove_active_formatting_element(self:find_active_formatting_element_index(formatting_element))
		end
		local common_ancestor = self.open_elements[formatting_element_index - 1] or formatting_element
		local bookmark, last_node = self:find_active_formatting_element_index(formatting_element), furthest_block
		local inner_loop_count = 0
		for i = furthest_block_index - 1, formatting_element_index + 1, -1 do
			inner_loop_count = inner_loop_count + 1
			local node = self.open_elements[i]
			if not node then break end
			local list_index = self:find_active_formatting_element_index(node)
			if inner_loop_count > 3 and list_index > 0 then
				self:remove_active_formatting_element(list_index)
				if list_index < bookmark then bookmark = bookmark - 1 end
				list_index = 0
			end
			local entry = self.active_formatting_elements[list_index]
			if not entry then self:remove_open_element(node) else
				local clone = tree.create_element(node.name, copy_attributes(node.attributes), node.start_byte, "html")
				self:add_to_open_count(node, -1)
				self:add_to_open_count(clone, 1)
				self.open_elements[i] = clone
				self.is_active_formatting_element[node], self.is_active_formatting_element[clone] = nil, true
				self.active_formatting_elements[list_index] = create_active_formatting_element(clone, entry.name, entry.identity_key)
				if last_node == furthest_block then bookmark = list_index + 1 end
				tree.append_child(clone, last_node)
				last_node = clone
			end
		end
		tree.remove_node(last_node)
		local parent, reference_node = self:find_insertion_location(common_ancestor)
		insert_at(parent, last_node, reference_node)
		local clone = tree.create_element(formatting_element.name, copy_attributes(formatting_element.attributes), formatting_element.start_byte, "html")
		local block_container = self.template_contents[furthest_block] or furthest_block
		clone.child_nodes, block_container.child_nodes = block_container.child_nodes, {}
		for _, node in ipairs(clone.child_nodes) do node.parent = clone end
		tree.append_child(block_container, clone)
		local old_list_index = self:find_active_formatting_element_index(formatting_element)
		local entry = self.active_formatting_elements[old_list_index]
		self:remove_active_formatting_element(old_list_index)
		if old_list_index < bookmark then bookmark = bookmark - 1 end
		table.insert(self.active_formatting_elements, bookmark, create_active_formatting_element(clone, name, entry and entry.identity_key or name))
		self.is_active_formatting_element[clone] = true
		self:remove_open_element(formatting_element)
		table.insert(self.open_elements, self:find_open_element_index(furthest_block) + 1, clone)
		self:add_to_open_count(clone, 1)
	end
end

-- 13.2.4.1
function TreeBuilder:reset_insertion_mode()
	for i = #self.open_elements, 1, -1 do
		local node = self.open_elements[i]
		local is_last = i == 1
		if is_last and self.context_element then node = self.context_element end
		if node and node.element_namespace == "html" then
			local name = node.name
			local mode = nil
			--: is(mode, Optional(InsertionMode))
			if (name == "td" or name == "th") and not is_last then mode = "in cell"
			elseif name == "tr" then mode = "in row"
			elseif name == "tbody" or name == "thead" or name == "tfoot" then mode = "in table body"
			elseif name == "caption" then mode = "in caption"
			elseif name == "colgroup" then mode = "in column group"
			elseif name == "table" then mode = "in table"
			elseif name == "template" then mode = self.template_insertion_modes[#self.template_insertion_modes]
			elseif name == "head" and not is_last then mode = "in head"
			elseif name == "body" then mode = "in body"
			elseif name == "frameset" then mode = "in frameset"
			elseif name == "html" then mode = self.head_element and "after head" or "before head" end
			if mode then
				self.insertion_mode = mode
				return
			end
		end
	end
	self.insertion_mode = "in body"
end

-- Tags, by insertion mode. The current token is in `self.tokenizer`.

function TreeBuilder:is_input_hidden()
	--: returns(Boolean)
	return (self.tokenizer.attributes.type or ""):lower() == "hidden"
end

function TreeBuilder:merge_html_attributes()
	local root = self.open_elements[1]
	if not root or self:has_open_element("template") then return end
	for name, value in pairs(self.tokenizer.attributes) do
		if not root.attributes[name] then root.attributes[name] = value end
	end
end

-- Returns false if the tag isn't one of HEAD_CONTENT_ELEMENTS.
function TreeBuilder:process_start_tag_in_head()
	--: returns(Boolean)
	local name = self.tokenizer.name
	if name == "base" or name == "basefont" or name == "bgsound" or name == "link" or name == "meta" then self:insert_void_element()
	elseif name == "title" then self:start_text_element("rcdata")
	elseif name == "noframes" or name == "style" then self:start_text_element("rawtext")
	elseif name == "script" then self:start_text_element("script_data")
	elseif name == "template" then
		local template = self:insert_element_for_token()
		self.template_contents[template] = tree.create_element("template", create_attributes(), -1, "html")
		self:insert_marker()
		self.is_frameset_ok, self.insertion_mode = false, "in template"
		self.template_insertion_modes[#self.template_insertion_modes + 1] = "in template"
	else return false end
	return true
end

function TreeBuilder:close_template()
	if not self:has_open_element("template") then return end
	self:generate_implied_end_tags(THOROUGHLY_IMPLIED_END_TAGS, "")
	self:pop_until_named("template")
	self:clear_active_formatting_elements_to_marker()
	table.remove(self.template_insertion_modes)
	self:reset_insertion_mode()
end

function TreeBuilder:close_list_item(name, other_name)
	--: is(name, String); is(other_name, String)
	--: returns()
	self.is_frameset_ok = false
	for i = #self.open_elements, 1, -1 do
		local element = self.open_elements[i]
		if not element then break end
		if element.element_namespace == "html" and (element.name == name or element.name == other_name) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, element.name)
			self:pop_until_named(element.name)
			break
		end
		if is_special(element) and not (element.element_namespace == "html" and (element.name == "address" or element.name == "div" or element.name == "p")) then break end
	end
	self:close_p_element()
end

function TreeBuilder:process_start_tag_in_body()
	local tokenizer = self.tokenizer
	local name = tokenizer.name
	if name == "html" then self:merge_html_attributes()
	elseif HEAD_CONTENT_ELEMENTS[name] then self:process_start_tag_in_head()
	elseif name == "body" then
		local body = self.open_elements[2]
		if not body or body.element_namespace ~= "html" or body.name ~= "body" or self:has_open_element("template") then return end
		self.is_frameset_ok = false
		for attribute_name, value in pairs(tokenizer.attributes) do
			if not body.attributes[attribute_name] then body.attributes[attribute_name] = value end
		end
	elseif name == "frameset" then
		local body = self.open_elements[2]
		if not body or body.element_namespace ~= "html" or body.name ~= "body" or not self.is_frameset_ok then return end
		tree.remove_node(body)
		while #self.open_elements > 1 do self:pop_element() end
		self:insert_element_for_token()
		self.insertion_mode = "in frameset"
	elseif BLOCK_START_TAGS[name] then
		self:close_p_element()
		self:insert_element_for_token()
	elseif HEADING_ELEMENTS[name] then
		self:close_p_element()
		local current = self:get_current_node()
		if current.element_namespace == "html" and HEADING_ELEMENTS[current.name] then self:pop_element() end
		self:insert_element_for_token()
	elseif name == "pre" or name == "listing" then
		self:close_p_element()
		self:insert_element_for_token()
		self.should_skip_newline, self.is_frameset_ok = true, false
	elseif name == "form" then
		local is_in_template = self:is_in_template()
		if self.form_element and not is_in_template then return end
		self:close_p_element()
		local form = self:insert_element_for_token()
		if not is_in_template then self.form_element = form end
	elseif name == "li" then
		self:close_list_item("li", "li")
		self:insert_element_for_token()
	elseif name == "dd" or name == "dt" then
		self:close_list_item("dd", "dt")
		self:insert_element_for_token()
	elseif name == "plaintext" then
		self:close_p_element()
		self:insert_element_for_token()
		tokenizer.tokenizer_state = "plaintext"
	elseif name == "button" then
		if self:has_element_in_scope("button", SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
			self:pop_until_named("button")
		end
		self:reconstruct_active_formatting_elements()
		self:insert_element_for_token()
		self.is_frameset_ok = false
	elseif name == "a" then
		local previous_link = self:find_active_formatting_element_by_name("a")
		if previous_link then
			self:run_adoption_agency_algorithm("a")
			local index = self:find_active_formatting_element_index(previous_link)
			if index > 0 then self:remove_active_formatting_element(index) end
			self:remove_open_element(previous_link)
		end
		self:reconstruct_active_formatting_elements()
		self:insert_formatting_element()
	elseif name == "nobr" then
		self:reconstruct_active_formatting_elements()
		if self:has_element_in_scope("nobr", SCOPE_BOUNDARIES, nil) then
			self:run_adoption_agency_algorithm("nobr")
			self:reconstruct_active_formatting_elements()
		end
		self:insert_formatting_element()
	elseif FORMATTING_ELEMENTS[name] then
		self:reconstruct_active_formatting_elements()
		self:insert_formatting_element()
	elseif name == "applet" or name == "marquee" or name == "object" then
		self:reconstruct_active_formatting_elements()
		self:insert_element_for_token()
		self:insert_marker()
		self.is_frameset_ok = false
	elseif name == "table" then
		if self.quirks_mode ~= "quirks" then self:close_p_element() end
		self:insert_element_for_token()
		self.is_frameset_ok, self.insertion_mode = false, "in table"
	elseif name == "area" or name == "br" or name == "embed" or name == "img" or name == "keygen" or name == "wbr" then
		self:reconstruct_active_formatting_elements()
		self:insert_void_element()
		self.is_frameset_ok = false
	elseif name == "input" then
		if self.context_element and self.context_element.element_namespace == "html" and self.context_element.name == "select" then return end
		if self:has_element_in_scope("select", SCOPE_BOUNDARIES, nil) then self:pop_until_named("select") end
		self:reconstruct_active_formatting_elements()
		self:insert_void_element()
		if not self:is_input_hidden() then self.is_frameset_ok = false end
	elseif name == "param" or name == "source" or name == "track" then self:insert_void_element()
	elseif name == "hr" then
		self:close_p_element()
		if self:has_element_in_scope("select", SCOPE_BOUNDARIES, nil) then self:generate_implied_end_tags(IMPLIED_END_TAGS, "") end
		self:insert_void_element()
		self.is_frameset_ok = false
	elseif name == "image" then
		tokenizer.name = "img"
		self:process_start_tag()
	elseif name == "textarea" then
		self:start_text_element("rcdata")
		self.should_skip_newline, self.is_frameset_ok = true, false
	elseif name == "xmp" then
		self:close_p_element()
		self:reconstruct_active_formatting_elements()
		self.is_frameset_ok = false
		self:start_text_element("rawtext")
	elseif name == "iframe" then
		self.is_frameset_ok = false
		self:start_text_element("rawtext")
	elseif name == "noembed" then self:start_text_element("rawtext")
	elseif name == "select" then
		if self.context_element and self.context_element.element_namespace == "html" and self.context_element.name == "select" then return end
		if self:has_element_in_scope("select", SCOPE_BOUNDARIES, nil) then return self:pop_until_named("select") end
		self:reconstruct_active_formatting_elements()
		self:insert_element_for_token()
		self.is_frameset_ok = false
	elseif name == "option" or name == "optgroup" then
		if self:has_element_in_scope("select", SCOPE_BOUNDARIES, nil) then self:generate_implied_end_tags(IMPLIED_END_TAGS, name == "option" and "optgroup" or "")
		elseif self:is_current_node_named("option") then self:pop_element() end
		self:reconstruct_active_formatting_elements()
		self:insert_element_for_token()
	elseif name == "rb" or name == "rtc" then
		if self:has_element_in_scope("ruby", SCOPE_BOUNDARIES, nil) then self:generate_implied_end_tags(IMPLIED_END_TAGS, "") end
		self:insert_element_for_token()
	elseif name == "rp" or name == "rt" then
		if self:has_element_in_scope("ruby", SCOPE_BOUNDARIES, nil) then self:generate_implied_end_tags(IMPLIED_END_TAGS, "rtc") end
		self:insert_element_for_token()
	elseif name == "math" then
		self:reconstruct_active_formatting_elements()
		self:insert_foreign_element("math")
	elseif name == "svg" then
		self:reconstruct_active_formatting_elements()
		self:insert_foreign_element("svg")
	elseif not IGNORED_START_TAGS_IN_BODY[name] then
		self:reconstruct_active_formatting_elements()
		self:insert_element_for_token()
	end
end

function TreeBuilder:process_end_tag_in_body()
	local name = self.tokenizer.name
	if name == "template" then self:close_template()
	elseif name == "body" then
		if self:has_element_in_scope("body", SCOPE_BOUNDARIES, nil) then self.insertion_mode = "after body" end
	elseif name == "html" then
		if self:has_element_in_scope("body", SCOPE_BOUNDARIES, nil) then
			self.insertion_mode = "after body"
			self:process_end_tag()
		end
	elseif BLOCK_END_TAGS[name] then
		if self:has_element_in_scope(name, SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
			self:pop_until_named(name)
		end
	elseif name == "form" then
		if self:is_in_template() then
			if self:has_element_in_scope("form", SCOPE_BOUNDARIES, nil) then
				self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
				self:pop_until_named("form")
			end
		else
			local form = self.form_element
			self.form_element = nil
			if form and self:has_element_in_scope("form", SCOPE_BOUNDARIES, form) then
				self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
				self:remove_open_element(form)
			end
		end
	elseif name == "p" then
		if not self:has_element_in_scope("p", BUTTON_SCOPE_BOUNDARIES, nil) then self:insert_element_without_token("p") end
		self:close_p_element()
	elseif name == "li" then
		if self:has_element_in_scope("li", LIST_ITEM_SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, "li")
			self:pop_until_named("li")
		end
	elseif name == "dd" or name == "dt" then
		if self:has_element_in_scope(name, SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, name)
			self:pop_until_named(name)
		end
	elseif HEADING_ELEMENTS[name] then
		if self:has_element_in_scope("h", SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
			self:pop_until_named("h")
		end
	elseif FORMATTING_ELEMENTS[name] then self:run_adoption_agency_algorithm(name)
	elseif name == "applet" or name == "marquee" or name == "object" then
		if self:has_element_in_scope(name, SCOPE_BOUNDARIES, nil) then
			self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
			self:pop_until_named(name)
			self:clear_active_formatting_elements_to_marker()
		end
	elseif name == "br" then
		self:reconstruct_active_formatting_elements()
		self:insert_element_without_token("br")
		self:pop_element()
		self.is_frameset_ok = false
	else self:close_any_element(name) end
end

function TreeBuilder:close_caption()
	--: returns(Boolean)
	if not self:has_element_in_scope("caption", TABLE_SCOPE_BOUNDARIES, nil) then return false end
	self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
	self:pop_until_named("caption")
	self:clear_active_formatting_elements_to_marker()
	self.insertion_mode = "in table"
	return true
end

function TreeBuilder:close_cell()
	self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
	while #self.open_elements > 1 and not self:is_current_node_named("td") and not self:is_current_node_named("th") do self:pop_element() end
	if #self.open_elements > 1 then self:pop_element() end
	self:clear_active_formatting_elements_to_marker()
	self.insertion_mode = "in row"
end

function TreeBuilder:process_start_tag_with_foster_parenting()
	self.is_foster_parenting_enabled = true
	self:process_start_tag_in_body()
	self.is_foster_parenting_enabled = false
end

function TreeBuilder:process_start_tag_in_table()
	local name = self.tokenizer.name
	if name == "caption" then
		self:clear_stack_back_to(TABLE_SCOPE_BOUNDARIES)
		self:insert_marker()
		self:insert_element_for_token()
		self.insertion_mode = "in caption"
	elseif name == "colgroup" then
		self:clear_stack_back_to(TABLE_SCOPE_BOUNDARIES)
		self:insert_element_for_token()
		self.insertion_mode = "in column group"
	elseif name == "col" then
		self:clear_stack_back_to(TABLE_SCOPE_BOUNDARIES)
		self:insert_element_without_token("colgroup")
		self.insertion_mode = "in column group"
		self:process_start_tag()
	elseif name == "tbody" or name == "tfoot" or name == "thead" then
		self:clear_stack_back_to(TABLE_SCOPE_BOUNDARIES)
		self:insert_element_for_token()
		self.insertion_mode = "in table body"
	elseif name == "td" or name == "th" or name == "tr" then
		self:clear_stack_back_to(TABLE_SCOPE_BOUNDARIES)
		self:insert_element_without_token("tbody")
		self.insertion_mode = "in table body"
		self:process_start_tag()
	elseif name == "table" then
		if not self:has_element_in_scope("table", TABLE_SCOPE_BOUNDARIES, nil) then return end
		self:pop_until_named("table")
		self:reset_insertion_mode()
		self:process_start_tag()
	elseif name == "style" or name == "script" or name == "template" then self:process_start_tag_in_head()
	elseif name == "input" and self:is_input_hidden() then self:insert_void_element()
	elseif name == "form" then
		local is_in_template = self:is_in_template()
		if self.form_element and not is_in_template then return end
		local form = self:insert_element_for_token()
		if not is_in_template then self.form_element = form end
		self:pop_element()
	else self:process_start_tag_with_foster_parenting() end
end

function TreeBuilder:process_end_tag_in_table()
	local name = self.tokenizer.name
	if name == "table" then
		if not self:has_element_in_scope("table", TABLE_SCOPE_BOUNDARIES, nil) then return end
		self:pop_until_named("table")
		self:reset_insertion_mode()
	elseif name == "body" or name == "html" or TABLE_STRUCTURE_TAGS[name] then return
	elseif name == "template" then self:close_template()
	else
		self.is_foster_parenting_enabled = true
		self:process_end_tag_in_body()
		self.is_foster_parenting_enabled = false
	end
end

local TABLE_SECTIONS, TABLE_ROWS = create_name_set("tbody tfoot thead"), create_name_set("tr")

-- Returns whether a <tbody>, <thead> or <tfoot> was open.
function TreeBuilder:close_table_section()
	--: returns(Boolean)
	if not self:has_element_in_scope("tbody", TABLE_SCOPE_BOUNDARIES, nil) and not self:has_element_in_scope("thead", TABLE_SCOPE_BOUNDARIES, nil) and not self:has_element_in_scope("tfoot", TABLE_SCOPE_BOUNDARIES, nil) then return false end
	self:clear_stack_back_to(TABLE_SECTIONS)
	self:pop_element()
	self.insertion_mode = "in table"
	return true
end

function TreeBuilder:close_table_row()
	--: returns(Boolean)
	if not self:has_element_in_scope("tr", TABLE_SCOPE_BOUNDARIES, nil) then return false end
	self:clear_stack_back_to(TABLE_ROWS)
	self:pop_element()
	self.insertion_mode = "in table body"
	return true
end

-- Goes from a mode before "in body" to the next one, and inserts the elements that the page omits.
function TreeBuilder:advance_insertion_mode()
	if self.insertion_mode == "initial" then self.insertion_mode = "before html"
	elseif self.insertion_mode == "before html" then
		self:push_element(tree.create_element("html", create_attributes(), -1, "html"))
		self.insertion_mode = "before head"
	elseif self.insertion_mode == "before head" then
		self.head_element = self:insert_element_without_token("head")
		self.insertion_mode = "in head"
	elseif self.insertion_mode == "in head" then
		self:pop_element()
		self.insertion_mode = "after head"
	elseif self.insertion_mode == "in head noscript" then
		self:pop_element()
		self.insertion_mode = "in head"
	else
		self:insert_element_without_token("body")
		self.is_frameset_ok, self.insertion_mode = true, "in body"
	end
end

function TreeBuilder:advance_to_body()
	while self.insertion_mode == "initial" or self.insertion_mode == "before html" or self.insertion_mode == "before head" or self.insertion_mode == "in head" or self.insertion_mode == "in head noscript" or self.insertion_mode == "after head" do self:advance_insertion_mode() end
end

function TreeBuilder:process_start_tag_by_mode()
	local mode, name = self.insertion_mode, self.tokenizer.name
	if mode == "in body" or mode == "text" then self:process_start_tag_in_body()
	elseif mode == "initial" then
		self:advance_insertion_mode()
		self:process_start_tag()
	elseif mode == "before html" then
		if name == "html" then
			self:push_element(tree.create_element("html", self.tokenizer.attributes, self.tokenizer.start_byte, "html"))
			self.insertion_mode = "before head"
		else
			self:advance_insertion_mode()
			self:process_start_tag()
		end
	elseif name == "html" and mode ~= "in template" then self:merge_html_attributes()
	elseif mode == "before head" then
		if name == "head" then
			self.head_element = self:insert_element_for_token()
			self.insertion_mode = "in head"
		else
			self:advance_insertion_mode()
			self:process_start_tag()
		end
	elseif mode == "in head" then
		if name == "noscript" then
			self:insert_element_for_token()
			self.insertion_mode = "in head noscript"
		elseif name ~= "head" and not self:process_start_tag_in_head() then
			self:advance_insertion_mode()
			self:process_start_tag()
		end
	elseif mode == "in head noscript" then
		if name == "basefont" or name == "bgsound" or name == "link" or name == "meta" or name == "noframes" or name == "style" then self:process_start_tag_in_head()
		elseif name ~= "head" and name ~= "noscript" then
			self:advance_insertion_mode()
			self:process_start_tag()
		end
	elseif mode == "after head" then
		if name == "body" then
			self:insert_element_for_token()
			self.is_frameset_ok, self.insertion_mode = false, "in body"
		elseif name == "frameset" then
			self:insert_element_for_token()
			self.insertion_mode = "in frameset"
		elseif HEAD_CONTENT_ELEMENTS[name] and self.head_element then
			local head = self.head_element
			self:push_element(head)
			self:process_start_tag_in_head()
			self:remove_open_element(head)
		elseif name ~= "head" then
			self:advance_insertion_mode()
			self:process_start_tag()
		end
	elseif mode == "in table" then self:process_start_tag_in_table()
	elseif mode == "in caption" then
		if not TABLE_STRUCTURE_TAGS[name] then self:process_start_tag_in_body() elseif self:close_caption() then self:process_start_tag() end
	elseif mode == "in column group" then
		if name == "col" then self:insert_void_element()
		elseif name == "template" then self:process_start_tag_in_head()
		elseif self:is_current_node_named("colgroup") then
			self:pop_element()
			self.insertion_mode = "in table"
			self:process_start_tag()
		end
	elseif mode == "in table body" then
		if name == "tr" then
			self:clear_stack_back_to(TABLE_SECTIONS)
			self:insert_element_for_token()
			self.insertion_mode = "in row"
		elseif name == "th" or name == "td" then
			self:clear_stack_back_to(TABLE_SECTIONS)
			self:insert_element_without_token("tr")
			self.insertion_mode = "in row"
			self:process_start_tag()
		elseif TABLE_STRUCTURE_TAGS[name] then
			if self:close_table_section() then self:process_start_tag() end
		else self:process_start_tag_in_table() end
	elseif mode == "in row" then
		if name == "th" or name == "td" then
			self:clear_stack_back_to(TABLE_ROWS)
			self:insert_element_for_token()
			self.insertion_mode = "in cell"
			self:insert_marker()
		elseif TABLE_STRUCTURE_TAGS[name] then
			if self:close_table_row() then self:process_start_tag() end
		else self:process_start_tag_in_table() end
	elseif mode == "in cell" then
		if TABLE_STRUCTURE_TAGS[name] then
			if self:has_element_in_scope("td", TABLE_SCOPE_BOUNDARIES, nil) or self:has_element_in_scope("th", TABLE_SCOPE_BOUNDARIES, nil) then
				self:close_cell()
				self:process_start_tag()
			end
		else self:process_start_tag_in_body() end
	elseif mode == "in template" then
		if HEAD_CONTENT_ELEMENTS[name] then self:process_start_tag_in_head() else
			local next_mode = "in body"
			--: is(next_mode, InsertionMode)
			if name == "caption" or name == "colgroup" or name == "tbody" or name == "tfoot" or name == "thead" then next_mode = "in table"
			elseif name == "col" then next_mode = "in column group"
			elseif name == "tr" then next_mode = "in table body"
			elseif name == "td" or name == "th" then next_mode = "in row" end
			self.template_insertion_modes[math.max(#self.template_insertion_modes, 1)], self.insertion_mode = next_mode, next_mode
			self:process_start_tag()
		end
	elseif mode == "after body" or mode == "after after body" then
		self.insertion_mode = "in body"
		self:process_start_tag()
	elseif name == "noframes" then self:process_start_tag_in_head()
	elseif mode == "in frameset" then
		if name == "frameset" then self:insert_element_for_token() elseif name == "frame" then self:insert_void_element() end
	end
end

function TreeBuilder:process_end_tag_by_mode()
	local mode, name = self.insertion_mode, self.tokenizer.name
	if mode == "in body" then self:process_end_tag_in_body()
	elseif mode == "text" then
		self:pop_element()
		self.insertion_mode, self.tokenizer.tokenizer_state = self.original_insertion_mode, "data"
	elseif mode == "initial" or mode == "before html" or mode == "before head" then
		if mode == "initial" or name == "head" or name == "body" or name == "html" or name == "br" then
			self:advance_insertion_mode()
			self:process_end_tag()
		end
	elseif mode == "in head" then
		if name == "head" then self:advance_insertion_mode()
		elseif name == "template" then self:close_template()
		elseif name == "body" or name == "html" or name == "br" then
			self:advance_insertion_mode()
			self:process_end_tag()
		end
	elseif mode == "in head noscript" then
		if name == "noscript" then self:advance_insertion_mode() elseif name == "br" then
			self:advance_insertion_mode()
			self:process_end_tag()
		end
	elseif mode == "after head" then
		if name == "template" then self:close_template() elseif name == "body" or name == "html" or name == "br" then
			self:advance_insertion_mode()
			self:process_end_tag()
		end
	elseif mode == "in table" then self:process_end_tag_in_table()
	elseif mode == "in caption" then
		if name == "caption" then self:close_caption()
		elseif name == "table" then
			if self:close_caption() then self:process_end_tag() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STRUCTURE_TAGS[name] then self:process_end_tag_in_body() end
	elseif mode == "in column group" then
		if name == "template" then self:close_template()
		elseif name ~= "col" and self:is_current_node_named("colgroup") then
			self:pop_element()
			self.insertion_mode = "in table"
			if name ~= "colgroup" then self:process_end_tag() end
		end
	elseif mode == "in table body" then
		if TABLE_SECTIONS[name] then
			if self:has_element_in_scope(name, TABLE_SCOPE_BOUNDARIES, nil) then self:close_table_section() end
		elseif name == "table" then
			if self:close_table_section() then self:process_end_tag() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STRUCTURE_TAGS[name] then self:process_end_tag_in_table() end
	elseif mode == "in row" then
		if name == "tr" then self:close_table_row()
		elseif name == "table" then
			if self:close_table_row() then self:process_end_tag() end
		elseif TABLE_SECTIONS[name] then
			if self:has_element_in_scope(name, TABLE_SCOPE_BOUNDARIES, nil) and self:close_table_row() then self:process_end_tag() end
		elseif name ~= "body" and name ~= "html" and not TABLE_STRUCTURE_TAGS[name] then self:process_end_tag_in_table() end
	elseif mode == "in cell" then
		if name == "td" or name == "th" then
			if self:has_element_in_scope(name, TABLE_SCOPE_BOUNDARIES, nil) then
				self:generate_implied_end_tags(IMPLIED_END_TAGS, "")
				self:pop_until_named(name)
				self:clear_active_formatting_elements_to_marker()
				self.insertion_mode = "in row"
			end
		elseif name == "table" or name == "tr" or TABLE_SECTIONS[name] then
			if self:has_element_in_scope(name, TABLE_SCOPE_BOUNDARIES, nil) then
				self:close_cell()
				self:process_end_tag()
			end
		elseif name ~= "body" and name ~= "html" and not TABLE_STRUCTURE_TAGS[name] then self:process_end_tag_in_body() end
	elseif mode == "in template" then
		if name == "template" then self:close_template() end
	elseif mode == "after body" or mode == "after after body" then
		if mode == "after body" and name == "html" then
			if not self.context_element then self.insertion_mode = "after after body" end
		else
			self.insertion_mode = "in body"
			self:process_end_tag()
		end
	elseif mode == "in frameset" then
		if name == "frameset" and #self.open_elements > 1 then
			self:pop_element()
			if not self.context_element and not self:is_current_node_named("frameset") then self.insertion_mode = "after frameset" end
		end
	elseif mode == "after frameset" and name == "html" then self.insertion_mode = "after after frameset" end
end

-- Text, by insertion mode.

function TreeBuilder:insert_characters_in_body(text)
	--: is(text, String)
	--: returns()
	if text:find("%z") then text = text:gsub("%z", "") end
	if text == "" then return end
	self:reconstruct_active_formatting_elements()
	self:insert_characters(text)
	if text:find("[^\t\n\f\r ]") then self.is_frameset_ok = false end
end

function TreeBuilder:process_characters_by_mode(text)
	--: is(text, String)
	--: returns()
	while text ~= "" do
		local mode = self.insertion_mode
		if mode == "text" then return self:insert_characters(text)
		elseif mode == "in body" or mode == "in caption" or mode == "in cell" or mode == "in template" then return self:insert_characters_in_body(text)
		elseif mode == "in table" or mode == "in table body" or mode == "in row" then
			local current = self:get_current_node()
			if current.element_namespace == "html" and (FOSTER_PARENTED_IN[current.name] or current.name == "template") then
				text = text:gsub("%z", "")
				if not text:find("[^\t\n\f\r ]") then return self:insert_characters(text) end
			end
			self.is_foster_parenting_enabled = true
			self:insert_characters_in_body(text)
			self.is_foster_parenting_enabled = false
			return
		elseif mode == "after body" or mode == "after after body" then
			if not text:find("[^\t\n\f\r ]") then return self:insert_characters_in_body(text) end
			self.insertion_mode = "in body"
		elseif mode == "in frameset" or mode == "after frameset" then return self:insert_characters((text:gsub("[^\t\n\f\r ]", "")))
		elseif mode == "after after frameset" then return self:insert_characters_in_body((text:gsub("[^\t\n\f\r ]", "")))
		else
			local leading_whitespace = text:match("^[\t\n\f\r ]*") or ""
			if mode ~= "initial" and mode ~= "before html" and mode ~= "before head" then self:insert_characters(leading_whitespace) end
			text = text:sub(#leading_whitespace + 1)
			if text == "" then return end
			if mode ~= "in column group" then self:advance_insertion_mode()
			elseif self:is_current_node_named("colgroup") then
				self:pop_element()
				self.insertion_mode = "in table"
			else text = text:gsub("^[^\t\n\f\r ]+", "") end
		end
	end
end

-- Foreign content: SVG and MathML (13.2.6.5).

local function is_html_integration_point(element)
	--: is(element, tree.Element)
	--: returns(Boolean)
	if element.element_namespace == "svg" then return is_special(element) end
	if element.element_namespace == "math" and element.name == "annotation-xml" then
		local encoding = (element.attributes.encoding or ""):lower()
		return encoding == "text/html" or encoding == "application/xhtml+xml"
	end
	return false
end

local function is_mathml_text_integration_point(element)
	--: is(element, tree.Element)
	--: returns(Boolean)
	return element.element_namespace == "math" and element.name ~= "annotation-xml" and is_special(element)
end

function TreeBuilder:get_adjusted_current_node()
	--: returns(Optional(tree.Element))
	if #self.open_elements == 1 and self.context_element then return self.context_element end
	return self.open_elements[#self.open_elements]
end

function TreeBuilder:is_in_foreign_content(token_type)
	--: is(token_type, OneOf("start_tag", "end_tag", "text"))
	--: returns(Boolean)
	local current_node = self:get_adjusted_current_node()
	if not current_node or current_node.element_namespace == "html" then return false end
	if token_type == "end_tag" then return true end
	if is_html_integration_point(current_node) then return false end
	local name = self.tokenizer.name
	if is_mathml_text_integration_point(current_node) then return token_type == "start_tag" and (name == "mglyph" or name == "malignmark") end
	return not (token_type == "start_tag" and name == "svg" and current_node.element_namespace == "math" and current_node.name == "annotation-xml")
end

function TreeBuilder:insert_foreign_element(namespace)
	--: is(namespace, tree.ElementNamespace)
	--: returns()
	local tokenizer = self.tokenizer
	local name, attribute_names = tokenizer.name, MATHML_ATTRIBUTE_NAMES
	if namespace == "svg" then name, attribute_names = SVG_TAG_NAMES[name] or name, SVG_ATTRIBUTE_NAMES end
	local adjusted_attributes = create_attributes()
	for attribute_name, value in pairs(tokenizer.attributes) do adjusted_attributes[attribute_names[attribute_name] or attribute_name] = value end
	self:insert_element(name, adjusted_attributes, tokenizer.start_byte, namespace)
	if tokenizer.is_self_closing then self:pop_element() end
end

function TreeBuilder:leave_foreign_content()
	while #self.open_elements > 1 do
		local current = self:get_current_node()
		if current.element_namespace == "html" or is_html_integration_point(current) or is_mathml_text_integration_point(current) then return end
		self:pop_element()
	end
end

function TreeBuilder:process_start_tag()
	--: returns()
	if not self:is_in_foreign_content("start_tag") then return self:process_start_tag_by_mode() end
	local tokenizer = self.tokenizer
	if FOREIGN_CONTENT_BREAKOUT_TAGS[tokenizer.name] or tokenizer.name == "font" and (tokenizer.attributes.color or tokenizer.attributes.face or tokenizer.attributes.size) then
		self:leave_foreign_content()
		return self:process_start_tag_by_mode()
	end
	local current_node = self:get_adjusted_current_node()
	self:insert_foreign_element(current_node and current_node.element_namespace or "html")
end

function TreeBuilder:process_end_tag()
	--: returns()
	if not self:is_in_foreign_content("end_tag") then return self:process_end_tag_by_mode() end
	local name = self.tokenizer.name
	if name == "br" or name == "p" then
		self:leave_foreign_content()
		return self:process_end_tag_by_mode()
	end
	local is_any_open = (self.open_foreign_element_counts[name] or 0) > 0
	for i = #self.open_elements, 2, -1 do
		local element = self.open_elements[i]
		if not element then return end
		if element.element_namespace == "html" then return self:process_end_tag_by_mode() end
		if is_any_open and element.name:lower() == name then
			while #self.open_elements >= i do self:pop_element() end
			return
		end
	end
end

function TreeBuilder:process_characters(text)
	--: is(text, String)
	--: returns()
	if not self:is_in_foreign_content("text") then return self:process_characters_by_mode(text) end
	if text:find("[^%z\t\n\f\r ]") then self.is_frameset_ok = false end
	self:insert_characters((text:gsub("%z", "\239\191\189")))
end

function TreeBuilder:build_tree()
	local tokenizer = self.tokenizer
	while true do
		local current_node = self:get_adjusted_current_node()
		tokenizer.is_cdata_allowed = current_node ~= nil and current_node.element_namespace ~= "html"
		local token_type = tokenizer:read_next_token()
		local should_skip_newline = self.should_skip_newline
		self.should_skip_newline = false
		if token_type == "text" and tokenizer.text == "" then self.should_skip_newline = should_skip_newline
		elseif token_type == "text" then
			self:process_characters(should_skip_newline and tokenizer.text:sub(1, 1) == "\n" and tokenizer.text:sub(2) or tokenizer.text)
		elseif token_type == "start_tag" then self:process_start_tag()
		elseif token_type == "end_tag" then self:process_end_tag()
		elseif token_type == "doctype" then
			if self.insertion_mode == "initial" then
				self.quirks_mode, self.insertion_mode = quirks_mode_from_doctype(tokenizer.name, tokenizer.public_identifier, tokenizer.system_identifier, tokenizer.has_system_identifier, tokenizer.is_force_quirks), "before html"
			end
		elseif token_type == "end_of_file" then break end
	end
end

-- Joins the parts of texts, and texts that became siblings. Also applies MAX_DEPTH again, because the adoption agency algorithm moves
-- elements with their descendants.
function TreeBuilder:normalize_tree(root)
	--: is(root, tree.Element)
	--: returns()
	local pending_elements, pending_depths = { root }, { 1 }
	--: is(pending_elements, List(tree.Element)); is(pending_depths, List(Number))
	while #pending_elements > 0 do
		local element, depth = table.remove(pending_elements), table.remove(pending_depths) or 1
		if not element then break end
		local child_nodes = {}
		--: is(child_nodes, List(tree.Node))
		local last_text, parts = nil, {}
		--: is(last_text, Optional(tree.Text)); is(parts, List(String))
		local function add_node(node)
			--: is(node, tree.Node)
			--: returns()
			if node.discriminator == "text" then
				if not last_text then
					last_text, parts = node, {}
					child_nodes[#child_nodes + 1] = node
				end
				local text_parts = self.pending_text_parts[node]
				if text_parts then
					for _, part in ipairs(text_parts) do parts[#parts + 1] = part end
				else parts[#parts + 1] = node.text end
			else
				if last_text then last_text.text = table.concat(parts) end
				last_text = nil
				child_nodes[#child_nodes + 1] = node
			end
		end
		local pending_nodes = {}
		--: is(pending_nodes, List(tree.Node))
		for i = #element.child_nodes, 1, -1 do
			local node = element.child_nodes[i]
			if node then pending_nodes[#pending_nodes + 1] = node end
		end
		while #pending_nodes > 0 do
			local node = table.remove(pending_nodes)
			if not node then break end
			add_node(node)
			if node.discriminator == "element" and depth >= MAX_DEPTH then
				local text_nodes, other_nodes = {}, {}
				--: is(text_nodes, List(tree.Node)); is(other_nodes, List(tree.Node))
				for _, child_node in ipairs(node.child_nodes) do
					if child_node.discriminator == "text" then text_nodes[#text_nodes + 1] = child_node else other_nodes[#other_nodes + 1] = child_node end
				end
				node.child_nodes = text_nodes
				for i = #other_nodes, 1, -1 do
					local child_node = other_nodes[i]
					if child_node then pending_nodes[#pending_nodes + 1] = child_node end
				end
			else continue end
		end
		if last_text then last_text.text = table.concat(parts) end
		element.child_nodes = child_nodes
		for i, node in ipairs(child_nodes) do
			node.parent, node.child_index = element, i
			if node.discriminator == "element" and #node.child_nodes > 0 then
				pending_elements[#pending_elements + 1] = node
				pending_depths[#pending_depths + 1] = depth + 1
			else continue end
		end
	end
end

-- Parses a page in UTF-8. Also returns the content of each <template>, which isn't part of the tree, as an element by its template.
function M.parse_page(source)
	--: is(source, String)
	--: returns(tree.Page, Map(tree.Element, tree.Element))
	local self = create_tree_builder(source)
	self:build_tree()
	if self.insertion_mode == "text" then
		self:pop_element()
		self.insertion_mode = self.original_insertion_mode
	end
	while self:has_open_element("template") do
		self:pop_until_named("template")
		self:clear_active_formatting_elements_to_marker()
		table.remove(self.template_insertion_modes)
		self:reset_insertion_mode()
	end
	self:advance_to_body()
	local root = self.open_elements[1] or tree.create_element("html", create_attributes(), -1, "html")
	self:normalize_tree(root)
	for _, content_root in pairs(self.template_contents) do self:normalize_tree(content_root) end
	return { root = root, quirks_mode = self.quirks_mode }, self.template_contents
end

-- 13.4, "parsing HTML fragments".
local STATES_BY_CONTEXT_NAME = { title = "rcdata", textarea = "rcdata", style = "rawtext", xmp = "rawtext", iframe = "rawtext", noembed = "rawtext", noframes = "rawtext", script = "script_data", plaintext = "plaintext" }
--: is(STATES_BY_CONTEXT_NAME, Map(String, html_tokenizer.TokenizerState))

-- Parses HTML as if it were the content of `context_element`, like setting its innerHTML. Doesn't change `context_element`.
-- Returns an "html" element with the result, and the content of each <template> as in `parse_page`.
function M.parse_fragment(source, context_element)
	--: is(source, String); is(context_element, tree.Element)
	--: returns(tree.Element, Map(tree.Element, tree.Element))
	local self = create_tree_builder(source)
	self.context_element, self.quirks_mode = context_element, "no"
	local root = tree.create_element("html", create_attributes(), -1, "html")
	self:push_element(root)
	if context_element.element_namespace == "html" then
		-- Names of tags are lowercase, so no end tag matches this one.
		self.tokenizer.tokenizer_state, self.tokenizer.appropriate_end_tag_name = STATES_BY_CONTEXT_NAME[context_element.name] or "data", "NONE"
		if context_element.name == "template" then self.template_insertion_modes[1] = "in template" end
	end
	self:reset_insertion_mode()
	local ancestor = context_element
	--: is(ancestor, Optional(tree.Element))
	while ancestor and not self.form_element do
		if ancestor.element_namespace == "html" and ancestor.name == "form" then self.form_element = ancestor end
		ancestor = ancestor.parent
	end
	self:build_tree()
	self:advance_to_body()
	self:normalize_tree(root)
	for _, content_root in pairs(self.template_contents) do self:normalize_tree(content_root) end
	return root, self.template_contents
end

return M
