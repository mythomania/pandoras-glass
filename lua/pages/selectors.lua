-- Parses selectors and matches elements against them (Selectors 4).
local css = require("pages.css")
local browser_names = require("pages.browser_css_names")
local tree = require("pages.dom_tree")

local M = {}

--: local Token = css.Token
--: local Element = tree.Element
-- "unknown": it depends on something that we don't support. "interactive": only while the user points at, focuses or activates something.
--: MatchResult = OneOf("yes", "no", "unknown", "interactive")
-- operator: "" (the attribute is present), "=", "~=", "|=", "^=", "$=" or "*=".
--: IdSelector = { discriminator = "id", name = String }
--: ClassSelector = { discriminator = "class", name = String }
--: TypeSelector = { discriminator = "type", name = String }
--: AttributeSelector = { discriminator = "attribute", name = String, operator = String, value = String, ignores_case = Boolean }
-- :nth-child(step n + offset) and the like. is_from_end: counts from the last sibling. is_same_type_only: counts only siblings with the
-- same name.
--: NthSelector = { discriminator = "nth", step = Number, offset = Number, is_from_end = Boolean, is_same_type_only = Boolean }
--: SelectorListPseudoClass = { discriminator = "any", selector_list = List(Selector), is_negated = Boolean }
--: StatePseudoClass = { discriminator = "state", name = String }
--: UnsupportedSelector = { discriminator = "unknown", text = String }
--: SimpleSelector = OneOf(IdSelector, ClassSelector, TypeSelector, AttributeSelector, NthSelector, SelectorListPseudoClass, StatePseudoClass, UnsupportedSelector)
-- combinator: the one before this compound: " ", ">", "+" or "~", or "" for the first compound.
--: CompoundSelector = { combinator = String, simple_selectors = List(SimpleSelector) }
-- pseudo_element: its name, or "" if the selector is for the element itself. specificity: a * 1000000 + b * 1000 + c.
--: Selector = { compound_selectors = List(CompoundSelector), pseudo_element = String, specificity = Number, text = String }

local function parse_set(text)
	--: is(text, String)
	--: returns(Set(String))
	local set = {}
	--: is(set, Set(String))
	for name in text:gmatch("%S+") do set[name] = true end
	return set
end

-- Pseudo-classes that match_state decides from the document.
local DOCUMENT_STATES = parse_set("root scope empty link any-link -webkit-any-link visited checked disabled enabled required optional defined")
-- Pseudo-classes that match only after a user interaction.
local INTERACTION_STATES = parse_set("hover active focus focus-visible focus-within target target-current -moz-focusring -webkit-drag -moz-drag-over")
-- Pseudo-classes for states that a page never has while it's only read.
local INACTIVE_STATES = parse_set("fullscreen -webkit-full-screen -moz-full-screen modal picture-in-picture popover-open playing paused seeking stalled buffering muted volume-locked autofill -webkit-autofill current past future user-invalid user-valid host host-context xr-overlay -moz-ui-invalid -moz-ui-valid state")
local SINGLE_COLON_PSEUDO_ELEMENTS = parse_set("before after first-letter first-line")
-- Attributes whose values selectors compare case-insensitively (HTML standard, 4.16.2).
local CASE_INSENSITIVE_ATTRIBUTES = parse_set([[accept accept-charset align alink axis bgcolor charset checked clear codetype color compact declare defer dir direction disabled enctype face frame hreflang http-equiv lang language link media method multiple
	nohref noresize noshade nowrap readonly rel rev rules scope scrolling selected shape target text type valign valuetype vlink]])

local function parse_integer(text)
	--: is(text, String)
	--: returns(Number)
	return tonumber((text:gsub("^%+", ""))) or 0
end

-- Parses the An+B microsyntax (CSS Syntax 3, 6) and returns A and B, or nil if it isn't valid.
local function parse_an_plus_b(text)
	--: is(text, String)
	--: returns(Optional(Number), Number)
	text = text:lower():match("^%s*(.-)%s*$") or ""
	if text == "odd" then return 2, 1 end
	if text == "even" then return 2, 0 end
	if text:find("^[+-]?%d+$") then return 0, parse_integer(text) end
	local step, rest = text:match("^([+-]?%d*)n(.*)$")
	if type(step) ~= "string" or type(rest) ~= "string" then return nil, 0 end
	local signed_step = step == "" and 1 or step == "+" and 1 or step == "-" and -1 or parse_integer(step)
	if rest == "" then return signed_step, 0 end
	local sign, number = rest:match("^%s*([+-])%s*(%d+)$")
	if type(sign) ~= "string" or type(number) ~= "string" then return nil, 0 end
	return signed_step, (sign == "-" and -1 or 1) * parse_integer(number)
end

-- Writes the tokens of an An+B argument as text again, for parse_an_plus_b.
local function serialize_an_plus_b(tokens)
	--: is(tokens, List(Token))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, token in ipairs(tokens) do
		parts[i] = token.token_type == "number" and (token.number >= 0 and i > 1 and "+" or "") .. ("%d"):format(token.number) or token.token_type == "dimension" and ("%d"):format(token.number) .. token.unit or token.text
	end
	return table.concat(parts)
end

local parse_selector_list

-- Returns nil if no browser accepts the selector.
local function parse_complex_selector(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(Selector))
	local compound_selectors, simple_selectors, combinator, pseudo_element = {}, {}, "", ""
	--: is(compound_selectors, List(CompoundSelector)); is(simple_selectors, List(SimpleSelector))
	local id_count, class_count, type_count = 0, 0, 0
	local position = 1
	local function add_simple_selector(simple_selector)
		--: is(simple_selector, SimpleSelector)
		--: returns()
		simple_selectors[#simple_selectors + 1] = simple_selector
	end
	while position <= #tokens do
		local token = tokens[position]
		if not token then break end
		local token_type, next_token = token.token_type, tokens[position + 1]
		if pseudo_element ~= "" and token_type ~= "whitespace" and token_type ~= ":" then return nil end
		if token_type == "whitespace" or token_type == ">" or token_type == "+" or token_type == "~" then
			local next_combinator = " "
			while token and (token.token_type == "whitespace" or token.token_type == ">" or token.token_type == "+" or token.token_type == "~") do
				if token.token_type ~= "whitespace" then
					if next_combinator ~= " " then return nil end
					next_combinator = token.token_type
				end
				position = position + 1
				token = tokens[position]
			end
			if #simple_selectors == 0 or position > #tokens or pseudo_element ~= "" then return nil end
			compound_selectors[#compound_selectors + 1] = { combinator = combinator, simple_selectors = simple_selectors }
			simple_selectors, combinator = {}, next_combinator
		elseif token_type == "ident" or token_type == "*" then
			if #simple_selectors > 0 then return nil end
			if next_token and next_token.token_type == "|" then
				local type_token = tokens[position + 2]
				if token_type ~= "*" or not type_token or type_token.token_type ~= "ident" and type_token.token_type ~= "*" then return nil end
				add_simple_selector({ discriminator = "unknown", text = "*|" .. type_token.text })
				position, next_token = position + 2, nil
			end
			local type_token = tokens[position]
			add_simple_selector({ discriminator = "type", name = type_token and type_token.token_type == "ident" and type_token.text or "*" })
			if type_token and type_token.token_type == "ident" then type_count = type_count + 1 end
			position = position + 1
		elseif token_type == "hash" then
			add_simple_selector({ discriminator = "id", name = token.text })
			id_count, position = id_count + 1, position + 1
		elseif token_type == "." then
			if not next_token or next_token.token_type ~= "ident" then return nil end
			add_simple_selector({ discriminator = "class", name = next_token.text })
			class_count, position = class_count + 1, position + 2
		elseif token_type == "[" then
			local block_tokens, next_position = css.get_block_contents(tokens, position)
			block_tokens = css.trim_whitespace(block_tokens)
			local name_token = block_tokens[1]
			if not name_token or name_token.token_type ~= "ident" then return nil end
			local matcher_tokens, operator, value, ignores_case = {}, "", nil, nil
			--: is(matcher_tokens, List(Token)); is(value, Optional(String)); is(ignores_case, Optional(Boolean))
			for matcher_position = 2, #block_tokens do
				local matcher_token = block_tokens[matcher_position]
				if matcher_token and matcher_token.token_type ~= "whitespace" then matcher_tokens[#matcher_tokens + 1] = matcher_token end
			end
			for _, matcher_token in ipairs(matcher_tokens) do
				if value == nil and (matcher_token.token_type == "~" or matcher_token.token_type == "|" or matcher_token.token_type == "^" or matcher_token.token_type == "$" or matcher_token.token_type == "*") and operator == "" then operator = matcher_token.token_type
				elseif value == nil and matcher_token.token_type == "=" and #operator < 2 and operator ~= "=" then operator = operator .. "="
				elseif value == nil and (matcher_token.token_type == "ident" or matcher_token.token_type == "string") and operator:sub(-1) == "=" then value = matcher_token.text
				elseif value ~= nil and ignores_case == nil and matcher_token.token_type == "ident" and (matcher_token.text:lower() == "i" or matcher_token.text:lower() == "s") then ignores_case = matcher_token.text:lower() == "i"
				else return nil end
			end
			if (value == nil) ~= (operator == "") then return nil end
			if ignores_case == nil then ignores_case = CASE_INSENSITIVE_ATTRIBUTES[name_token.text:lower()] == true end
			add_simple_selector({ discriminator = "attribute", name = name_token.text:lower(), operator = operator, value = value or "", ignores_case = ignores_case })
			class_count, position = class_count + 1, next_position
		elseif token_type == ":" then
			local is_pseudo_element = next_token ~= nil and next_token.token_type == ":"
			local name_token = is_pseudo_element and tokens[position + 2] or next_token
			if not name_token or name_token.token_type ~= "ident" and name_token.token_type ~= "function" then return nil end
			local name, arguments, next_position = name_token.text:lower(), {}, position + (is_pseudo_element and 3 or 2)
			--: is(arguments, List(Token))
			if name_token.token_type == "function" then arguments, next_position = css.get_block_contents(tokens, is_pseudo_element and position + 2 or position + 1) end
			position = next_position
			if is_pseudo_element or SINGLE_COLON_PSEUDO_ELEMENTS[name] and name_token.token_type == "ident" then
				if not browser_names.pseudo_elements[name] and not name:find("^%-webkit%-") then return nil end
				if pseudo_element ~= "" then return nil end
				pseudo_element, type_count = name, type_count + 1
			else
				local step, offset = nil, 0
				--: is(step, Optional(Number))
				if pseudo_element ~= "" and not INTERACTION_STATES[name] then return nil end
				local from_end_prefix, nth_kind = name:match("^nth%-(l?a?s?t?%-?)(.*)$")
				if name_token.token_type == "function" and type(from_end_prefix) == "string" and type(nth_kind) == "string" and (from_end_prefix == "" or from_end_prefix == "last-") and (nth_kind == "child" or nth_kind == "of-type") then
					local argument_text = serialize_an_plus_b(arguments)
					if argument_text:lower():find("%sof%s") then
						add_simple_selector({ discriminator = "unknown", text = ":" .. name .. "(" .. argument_text .. ")" })
					else
						step, offset = parse_an_plus_b(argument_text)
						if not step then return nil end
						add_simple_selector({ discriminator = "nth", step = step, offset = offset, is_from_end = from_end_prefix == "last-", is_same_type_only = nth_kind == "of-type" })
					end
					class_count = class_count + 1
				elseif name == "not" or name == "is" or name == "where" or name == "-webkit-any" or name == "-moz-any" then
					if name_token.token_type ~= "function" then return nil end
					local selector_list = parse_selector_list(arguments, name ~= "not")
					if not selector_list then return nil end
					local max_specificity = 0
					for _, selector in ipairs(selector_list) do max_specificity = math.max(max_specificity, selector.specificity) end
					if name ~= "where" then id_count, class_count, type_count = id_count + math.floor(max_specificity / 1000000), class_count + math.floor(max_specificity / 1000) % 1000, type_count + max_specificity % 1000 end
					add_simple_selector({ discriminator = "any", selector_list = selector_list, is_negated = name == "not" })
				else
					class_count = class_count + 1
					if not browser_names.pseudo_classes[name] then return nil end
					local position_word, sibling_kind = name:match("^(%a+)%-(.+)$")
					if name_token.token_type == "ident" and (position_word == "first" or position_word == "last") and (sibling_kind == "child" or sibling_kind == "of-type") then
						add_simple_selector({ discriminator = "nth", step = 0, offset = 1, is_from_end = position_word == "last", is_same_type_only = sibling_kind == "of-type" })
					elseif name_token.token_type == "ident" and position_word == "only" then
						add_simple_selector({ discriminator = "nth", step = 0, offset = 1, is_from_end = false, is_same_type_only = sibling_kind == "of-type" })
						add_simple_selector({ discriminator = "nth", step = 0, offset = 1, is_from_end = true, is_same_type_only = sibling_kind == "of-type" })
					elseif name_token.token_type == "ident" and DOCUMENT_STATES[name] or INTERACTION_STATES[name] or INACTIVE_STATES[name] then add_simple_selector({ discriminator = "state", name = name })
					else add_simple_selector({ discriminator = "unknown", text = ":" .. name .. (name_token.token_type == "function" and "(" .. css.serialize_tokens(arguments) .. ")" or "") }) end
				end
			end
		else return nil end
	end
	if #simple_selectors == 0 and pseudo_element == "" then return nil end
	compound_selectors[#compound_selectors + 1] = { combinator = combinator, simple_selectors = simple_selectors }
	return { compound_selectors = compound_selectors, pseudo_element = pseudo_element, specificity = id_count * 1000000 + class_count * 1000 + type_count, text = css.serialize_tokens(tokens) }
end

-- is_forgiving: ignores invalid selectors instead of rejecting the list, as in :is() (`<forgiving-selector-list>`).
function parse_selector_list(tokens, is_forgiving)
	--: is(tokens, List(Token)); is(is_forgiving, Boolean)
	--: returns(Optional(List(Selector)))
	local selector_list = {}
	--: is(selector_list, List(Selector))
	for _, selector_tokens in ipairs(css.split_tokens(tokens, ",")) do
		local selector = parse_complex_selector(css.trim_whitespace(selector_tokens))
		if selector and (selector.pseudo_element == "" or not is_forgiving) then selector_list[#selector_list + 1] = selector elseif not is_forgiving then return nil end
	end
	return selector_list
end

-- Returns nil if no browser accepts the selector list.
function M.parse(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(List(Selector)))
	return parse_selector_list(tokens, false)
end

-- Returns something that every matching element has, for indexing rules by it: an "id", "class" or "type" and its name, or "any" and "".
function M.get_required_feature(selector)
	--: is(selector, Selector)
	--: returns(OneOf("id", "class", "type", "any"), String)
	local subject_compound = selector.compound_selectors[#selector.compound_selectors]
	local class_name, type_name = nil, nil
	--: is(class_name, Optional(String)); is(type_name, Optional(String))
	for _, simple_selector in ipairs(subject_compound and subject_compound.simple_selectors or {}) do
		if simple_selector.discriminator == "id" then return "id", simple_selector.name
		elseif simple_selector.discriminator == "class" then class_name = simple_selector.name
		elseif simple_selector.discriminator == "type" then if simple_selector.name ~= "*" then type_name = simple_selector.name:lower() end
		else end
	end
	if class_name then return "class", class_name end
	if type_name then return "type", type_name end
	return "any", ""
end

-- Matching ------------------------------------------------------------------------------------------------------------------

local function combine_and(a, b)
	--: is(a, MatchResult); is(b, MatchResult)
	--: returns(MatchResult)
	if a == "no" or b == "no" then return "no" end
	if a == "unknown" or b == "unknown" then return "unknown" end
	if a == "interactive" or b == "interactive" then return "interactive" end
	return "yes"
end
local function combine_or(a, b)
	--: is(a, MatchResult); is(b, MatchResult)
	--: returns(MatchResult)
	if a == "yes" or b == "yes" then return "yes" end
	if a == "unknown" or b == "unknown" then return "unknown" end
	if a == "interactive" or b == "interactive" then return "interactive" end
	return "no"
end

local function find_sibling_element(element, direction)
	--: is(element, Element); is(direction, Number)
	--: returns(Optional(Element))
	local parent = element.parent
	if not parent then return nil end
	local child_index = element.child_index + direction
	while true do
		local node = parent.child_nodes[child_index]
		if not node then return nil end
		if node.discriminator == "element" then return node end
		child_index = child_index + direction
	end
end

local function matches_nth(element, nth_selector)
	--: is(element, Element); is(nth_selector, NthSelector)
	--: returns(Boolean)
	local position, direction = 1, nth_selector.is_from_end and 1 or -1
	-- With step 0, counting can stop after offset + 1.
	local max_position = nth_selector.step == 0 and nth_selector.offset or math.huge
	local sibling = find_sibling_element(element, direction)
	while sibling and position <= max_position do
		if not nth_selector.is_same_type_only or sibling.name == element.name then position = position + 1 end
		sibling = find_sibling_element(sibling, direction)
	end
	if nth_selector.step == 0 then return position == nth_selector.offset end
	local n = (position - nth_selector.offset) / nth_selector.step
	return n >= 0 and n == math.floor(n)
end

local FORM_CONTROLS = parse_set("button input select textarea optgroup option fieldset")
local function match_state(element, state_name)
	--: is(element, Element); is(state_name, String)
	--: returns(MatchResult)
	local attributes = element.attributes
	if INTERACTION_STATES[state_name] then return "interactive" end
	local is_match = false
	if state_name == "root" or state_name == "scope" then is_match = element.parent == nil or element.name == "html" and element.element_namespace == "html"
	elseif state_name == "link" or state_name == "any-link" or state_name == "-webkit-any-link" then is_match = (element.name == "a" or element.name == "area") and attributes.href ~= nil
	elseif state_name == "empty" then
		is_match = true
		for _, node in ipairs(element.child_nodes) do if node.discriminator == "element" or node.text ~= "" then is_match = false end end
	elseif state_name == "checked" then is_match = element.name == "input" and attributes.checked ~= nil and (attributes.type == "checkbox" or attributes.type == "radio") or element.name == "option" and attributes.selected ~= nil
	elseif state_name == "disabled" then is_match = FORM_CONTROLS[element.name] and attributes.disabled ~= nil
	elseif state_name == "enabled" then is_match = FORM_CONTROLS[element.name] and attributes.disabled == nil
	elseif state_name == "required" then is_match = (element.name == "input" or element.name == "select" or element.name == "textarea") and attributes.required ~= nil
	elseif state_name == "optional" then is_match = (element.name == "input" or element.name == "select" or element.name == "textarea") and attributes.required == nil
	elseif state_name == "defined" then is_match = element.element_namespace ~= "html" or not element.name:find("-", 1, true) end
	return is_match and "yes" or "no"
end

local function matches_attribute(element, attribute_selector)
	--: is(element, Element); is(attribute_selector, AttributeSelector)
	--: returns(Boolean)
	local attribute_value, expected_value, operator = element.attributes[attribute_selector.name], attribute_selector.value, attribute_selector.operator
	if attribute_value == nil then return false end
	if operator == "" then return true end
	if attribute_selector.ignores_case then attribute_value, expected_value = attribute_value:lower(), expected_value:lower() end
	if operator == "=" then return attribute_value == expected_value end
	if operator == "|=" then return attribute_value == expected_value or attribute_value:sub(1, #expected_value + 1) == expected_value .. "-" end
	if expected_value == "" then return false end
	if operator == "^=" then return attribute_value:sub(1, #expected_value) == expected_value end
	if operator == "$=" then return attribute_value:sub(-#expected_value) == expected_value end
	if operator == "*=" then return attribute_value:find(expected_value, 1, true) ~= nil end
	for word in attribute_value:gmatch("[^ \t\r\n\f]+") do if word == expected_value then return true end end
	return false
end

local match

local function match_simple_selector(element, simple_selector, is_quirks_mode)
	--: is(element, Element); is(simple_selector, SimpleSelector); is(is_quirks_mode, Boolean)
	--: returns(MatchResult)
	local is_match = false
	if simple_selector.discriminator == "type" then
		is_match = simple_selector.name == "*" or element.name == (element.element_namespace == "html" and simple_selector.name:lower() or simple_selector.name)
	elseif simple_selector.discriminator == "class" then
		local class_attribute = element.attributes.class
		if class_attribute then
			local class_name = is_quirks_mode and simple_selector.name:lower() or simple_selector.name
			for element_class in (is_quirks_mode and class_attribute:lower() or class_attribute):gmatch("[^ \t\r\n\f]+") do if element_class == class_name then is_match = true end end
		end
	elseif simple_selector.discriminator == "id" then
		local element_id = element.attributes.id
		is_match = element_id ~= nil and (element_id == simple_selector.name or is_quirks_mode and element_id:lower() == simple_selector.name:lower())
	elseif simple_selector.discriminator == "attribute" then is_match = matches_attribute(element, simple_selector)
	elseif simple_selector.discriminator == "nth" then is_match = matches_nth(element, simple_selector)
	elseif simple_selector.discriminator == "state" then return match_state(element, simple_selector.name)
	elseif simple_selector.discriminator == "any" then
		local list_result = "no"
		--: is(list_result, MatchResult)
		for _, selector in ipairs(simple_selector.selector_list) do list_result = combine_or(list_result, match(selector, element, is_quirks_mode)) end
		if simple_selector.is_negated then
			if list_result == "yes" then list_result = "no" elseif list_result == "no" or list_result == "interactive" then list_result = "yes" end
		end
		return list_result
	else return "unknown" end
	return is_match and "yes" or "no"
end

local function match_compounds_up_to(selector, compound_index, element, is_quirks_mode)
	--: is(selector, Selector); is(compound_index, Number); is(element, Element); is(is_quirks_mode, Boolean)
	--: returns(MatchResult)
	local compound = selector.compound_selectors[compound_index]
	if not compound then return "yes" end
	local result = "yes"
	--: is(result, MatchResult)
	for _, simple_selector in ipairs(compound.simple_selectors) do
		result = combine_and(result, match_simple_selector(element, simple_selector, is_quirks_mode))
		if result == "no" then return "no" end
	end
	if compound.combinator == "" then return result end
	local is_sibling_combinator = compound.combinator == "+" or compound.combinator == "~"
	local candidate = nil
	--: is(candidate, Optional(Element))
	if is_sibling_combinator then candidate = find_sibling_element(element, -1) else candidate = element.parent end
	local candidate_result = "no"
	--: is(candidate_result, MatchResult)
	while candidate do
		if candidate.name:sub(1, 1) ~= "#" then candidate_result = combine_or(candidate_result, match_compounds_up_to(selector, compound_index - 1, candidate, is_quirks_mode)) end
		if candidate_result == "yes" or compound.combinator == ">" or compound.combinator == "+" then break end
		if is_sibling_combinator then candidate = find_sibling_element(candidate, -1) else candidate = candidate.parent end
	end
	return combine_and(result, candidate_result)
end

-- is_quirks_mode: classes and ids are compared case-insensitively.
function match(selector, element, is_quirks_mode)
	--: is(selector, Selector); is(element, Element); is(is_quirks_mode, Boolean)
	--: returns(MatchResult)
	return match_compounds_up_to(selector, #selector.compound_selectors, element, is_quirks_mode)
end
M.match = match

return M
