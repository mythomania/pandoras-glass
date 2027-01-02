-- Reads the configuration of fontconfig (fonts-conf(5)) without libfontconfig: the font directories, <selectfont>, and the rules in
-- <match target="pattern"> and <alias>. Evaluates them as fontconfig 2.18 does (fcxml.c, fccfg.c). Parses rules for the targets "font" and
-- "scan", but doesn't run them.
local path = require("path")
local utf8 = require("unicode.utf8")

local M = {}

-- XML ------------------------------------------------------------------

-- text: The character data directly inside of the element.
--: XMLElement = { name = String, attributes = Map(String, String), child_elements = List(XMLElement), text = String }

local PREDEFINED_ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }
--: is(PREDEFINED_ENTITIES, Map(String, String))

-- Returns the character for a reference such as "amp" or "#x41", or nil.
local function decode_reference(reference)
	--: is(reference, String)
	--: returns(Optional(String))
	local code_point = nil
	if reference:find("^#x%x+$") then
		code_point = tonumber(reference:sub(3), 16)
	elseif reference:find("^#%d+$") then
		code_point = tonumber(reference:sub(2))
	end
	if not code_point then return PREDEFINED_ENTITIES[reference] end
	return code_point > 0 and code_point <= 0x10FFFF and utf8.encode_code_point(code_point) or nil
end

local function decode_references(text)
	--: is(text, String)
	if not text:find("&", 1, true) then return text end
	local error_message = nil
	local decoded = text:gsub("&([^;&%s]*)(;?)", function(reference, semicolon)
		if reference == "" or semicolon == "" then
			error_message = error_message or "stray '&'"
			return ""
		end
		local character = decode_reference(reference)
		if not character then error_message = error_message or "unknown reference &" .. reference .. ";" end
		return character or ""
	end)
	if error_message then return nil, error_message end
	return decoded
end

-- Returns where the document type declaration that begins at the position ends, or nil.
local function find_doctype_end(text, position)
	--: is(text, String)
	--: returns(Optional(Number))
	local bracket_depth = 0
	position = position + 9
	while position <= #text do
		local character = text:sub(position, position)
		if character == '"' or character == "'" then
			local quote_end = text:find(character, position + 1, true)
			if not quote_end then return nil end
			position = quote_end
		elseif character == "[" then
			bracket_depth = bracket_depth + 1
		elseif character == "]" then
			bracket_depth = bracket_depth - 1
		elseif character == ">" and bracket_depth <= 0 then
			return position
		end
		position = position + 1
	end
	return nil
end

-- Returns the root element, or nil and an error message if the document isn't well-formed.
function M.parse_xml(text)
	--: is(text, String)
	--: returns(Optional(XMLElement), Optional(String))
	text = text:gsub("\r\n?", "\n")
	if text:sub(1, 3) == "\239\187\191" then text = text:sub(4) end
	local root_element = nil
	-- The elements around the current position, and the parts of the text of each.
	local open_elements = {}
	--: is(open_elements, List(OpenElement))
	--: OpenElement = { element = XMLElement, text_parts = List(String) }
	-- start_position: Where the current markup begins. next_position: How far it is parsed.
	local start_position, next_position = 1, 1
	local function create_error(message)
		local _, line_break_count = text:sub(1, start_position):gsub("\n", "")
		return nil, ("line %d: %s"):format(line_break_count + 1, message)
	end
	-- Returns what the pattern matches at next_position, and moves next_position after it. Returns nil if it doesn't match.
	local function match_and_skip(pattern)
		local first_position = next_position
		local _, last_position = text:find(pattern, first_position)
		if not last_position then return nil end
		next_position = last_position + 1
		return text:sub(first_position, last_position)
	end
	while start_position <= #text do
		local parent = open_elements[#open_elements]
		local tag_position = text:find("<", start_position, true) or #text + 1
		local next_character = text:sub(tag_position + 1, tag_position + 1)
		if tag_position > start_position then
			local character_data, error_message = decode_references(text:sub(start_position, tag_position - 1))
			if not character_data then return create_error(error_message) end
			if parent then
				parent.text_parts[#parent.text_parts + 1] = character_data
			elseif character_data:find("%S") then
				return create_error("text outside the root element")
			end
			if tag_position > #text then break end
		end
		start_position, next_position = tag_position, tag_position + 1
		if next_character == "/" then
			next_position = tag_position + 2
			local end_tag = match_and_skip("^[^%s>]+%s*>")
			local element_name = end_tag and end_tag:match("^[^%s>]+")
			if not element_name then return create_error("malformed end tag") end
			if not parent or parent.element.name ~= element_name then return create_error("mismatched </" .. element_name .. ">") end
			parent.element.text = table.concat(parent.text_parts)
			open_elements[#open_elements] = nil
		elseif next_character == "?" then
			local close_position = text:find("?>", tag_position + 2, true)
			if not close_position then return create_error("unterminated processing instruction") end
			next_position = close_position + 2
		elseif text:sub(tag_position, tag_position + 3) == "<!--" then
			local close_position = text:find("-->", tag_position + 4, true)
			if not close_position then return create_error("unterminated comment") end
			next_position = close_position + 3
		elseif text:sub(tag_position, tag_position + 8) == "<![CDATA[" then
			local close_position = text:find("]]>", tag_position + 9, true)
			if not close_position then return create_error("unterminated CDATA section") end
			local character_data = text:sub(tag_position + 9, close_position - 1)
			if parent then
				parent.text_parts[#parent.text_parts + 1] = character_data
			elseif character_data:find("%S") then
				return create_error("text outside the root element")
			end
			next_position = close_position + 3
		elseif text:sub(tag_position, tag_position + 8) == "<!DOCTYPE" then
			local close_position = find_doctype_end(text, tag_position)
			if not close_position then return create_error("unterminated DOCTYPE") end
			next_position = close_position + 1
		else
			local element_name = match_and_skip("^[%a_:][^%s/>]*")
			if not element_name then return create_error("malformed tag") end
			local attributes = {}
			local white_space = match_and_skip("^%s*")
			local tag_end = match_and_skip("^/?>")
			while not tag_end do
				local attribute_start = white_space ~= "" and match_and_skip("^[^%s=/>]+%s*=%s*['\"]")
				local attribute_name = attribute_start and attribute_start:match("^[^%s=]+")
				if not (attribute_start and attribute_name) then return create_error("malformed attribute in <" .. element_name .. ">") end
				local quote_position = text:find(attribute_start:sub(-1), next_position, true)
				if not quote_position then return create_error("unterminated attribute value") end
				local attribute_value, error_message = decode_references((text:sub(next_position, quote_position - 1):gsub("[\t\n]", " ")))
				if not attribute_value then return create_error(error_message) end
				attributes[attribute_name] = attribute_value
				next_position = quote_position + 1
				white_space = match_and_skip("^%s*")
				tag_end = match_and_skip("^/?>")
			end
			if not parent and root_element then return create_error("more than one root element") end
			local element = { name = element_name, attributes = attributes, child_elements = {}, text = "" }
			--: is(element, XMLElement)
			if parent then
				parent.element.child_elements[#parent.element.child_elements + 1] = element
			else
				root_element = element
			end
			if tag_end == ">" then open_elements[#open_elements + 1] = { element = element, text_parts = {} } end
		end
		start_position = next_position
	end
	local unclosed = open_elements[#open_elements]
	if unclosed then return create_error("unclosed <" .. unclosed.element.name .. ">") end
	if not root_element then return create_error("no root element") end
	return root_element
end

-- Values ---------------------------------------------------------------

--: TextValue = { discriminator = "string", text = String }
-- An integer or a double.
--: NumberValue = { discriminator = "number", number = Number }
--: BooleanValue = { discriminator = "boolean", boolean = Boolean }
-- language_tags: In lowercase, without duplicates.
--: LanguageSet = { discriminator = "langset", language_tags = List(String) }
--: Matrix = { discriminator = "matrix", xx = Number, xy = Number, yx = Number, yy = Number }
-- nil stands for FcTypeVoid.
--: Value = OneOf(TextValue, NumberValue, BooleanValue, LanguageSet, Matrix)

local function to_ascii_lowercase(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%u", string.lower))
end

local function create_text_value(text)
	--: is(text, String)
	--: returns(TextValue)
	return { discriminator = "string", text = text }
end
local function create_number_value(number)
	--: is(number, Number)
	--: returns(NumberValue)
	return { discriminator = "number", number = number }
end
local function create_boolean_value(boolean)
	--: is(boolean, Boolean)
	--: returns(BooleanValue)
	return { discriminator = "boolean", boolean = boolean }
end

local function create_language_set(language_names)
	--: is(language_names, List(String))
	--: returns(LanguageSet)
	local language_tags, is_tag_listed = {}, {}
	for _, name in ipairs(language_names) do
		local tag = to_ascii_lowercase(name)
		if not is_tag_listed[tag] then
			is_tag_listed[tag] = true
			language_tags[#language_tags + 1] = tag
		end
	end
	return { discriminator = "langset", language_tags = language_tags }
end

local EMPTY_LANGUAGE_SET = create_language_set({})
local IDENTITY_MATRIX = { discriminator = "matrix", xx = 1, xy = 0, yx = 0, yy = 1 }
--: is(IDENTITY_MATRIX, Matrix)

-- Parses "ja" or "en|fr".
local function parse_language_set(text)
	--: is(text, String)
	--: returns(LanguageSet)
	local tags = {}
	for tag in text:gmatch("[^|]+") do tags[#tags + 1] = tag end
	return create_language_set(tags)
end

-- FcLangContains: Returns whether the languages are the same, and the territories too unless one has none.
local function does_language_contain(containing_tag, contained_tag)
	--: is(containing_tag, String); is(contained_tag, String)
	--: returns(Boolean)
	if containing_tag == contained_tag then return true end
	if #containing_tag > #contained_tag then return containing_tag:sub(1, #contained_tag) == contained_tag and containing_tag:sub(#contained_tag + 1, #contained_tag + 1) == "-" end
	return contained_tag:sub(1, #containing_tag) == containing_tag and contained_tag:sub(#containing_tag + 1, #containing_tag + 1) == "-"
end

local function does_any_language_contain(tags, tag)
	--: is(tags, List(String))
	--: returns(Boolean)
	for _, containing_tag in ipairs(tags) do
		if does_language_contain(containing_tag, tag) then return true end
	end
	return false
end

local function contains_all_languages(containing_tags, contained_tags)
	--: is(contained_tags, List(String))
	--: returns(Boolean)
	for _, contained_tag in ipairs(contained_tags) do
		if not does_any_language_contain(containing_tags, contained_tag) then return false end
	end
	return true
end

local function subtract_tags(all_tags, removed_tags)
	--: is(all_tags, List(String))
	--: is(removed_tags, List(String))
	--: returns(List(String))
	local is_removed, remaining_tags = {}, {}
	for _, tag in ipairs(removed_tags) do is_removed[tag] = true end
	for _, tag in ipairs(all_tags) do
		if not is_removed[tag] then remaining_tags[#remaining_tags + 1] = tag end
	end
	return remaining_tags
end

local function concatenate_tags(first_tags, second_tags)
	--: is(first_tags, List(String))
	--: is(second_tags, List(String))
	--: returns(List(String))
	local tags = {}
	for _, tag in ipairs(first_tags) do tags[#tags + 1] = tag end
	for _, tag in ipairs(second_tags) do tags[#tags + 1] = tag end
	return tags
end

-- FcConfigPromote: Returns the value, converted for use with the other one.
local function promote_value(value, other_value)
	--: is(value, Optional(Value))
	--: is(other_value, Optional(Value))
	--: returns(Optional(Value))
	local other_type = other_value and other_value.discriminator
	if not value then return other_type == "matrix" and IDENTITY_MATRIX or other_type == "langset" and EMPTY_LANGUAGE_SET or nil end
	return other_type == "langset" and value.discriminator == "string" and create_language_set({ value.text }) or value
end

-- Folds only the case of ASCII letters. fontconfig folds that of all of Unicode.
local function fold_for_comparison(text, ignores_blanks)
	--: is(text, String)
	--: returns(String)
	text = to_ascii_lowercase(text)
	if ignores_blanks then text = text:gsub(" ", "") end
	return text
end

-- FcConfigCompareValue. operator: One of IS_COMPARISON_OPERATOR, or "listing" (FcOpListing), which is "eq" for strings and "contains" for
-- all else.
local function compare_values(left, operator, right, ignores_blanks)
	--: is(left, Optional(Value))
	--: is(right, Optional(Value))
	--: is(operator, String); is(ignores_blanks, Boolean)
	--: returns(Boolean)
	if operator == "not_eq" then return not compare_values(left, "eq", right, ignores_blanks) end
	if operator == "not_contains" then return not compare_values(left, "contains", right, ignores_blanks) end
	left = promote_value(left, right)
	right = promote_value(right, left)
	local is_equality_operator = operator == "eq" or operator == "contains" or operator == "listing"
	if not left or not right then return is_equality_operator and left == right end
	if left.discriminator == "number" and right.discriminator == "number" then
		local a, b = left.number, right.number
		if operator == "less" then return a < b end
		if operator == "less_eq" then return a <= b end
		if operator == "more" then return a > b end
		if operator == "more_eq" then return a >= b end
		return is_equality_operator and a == b
	elseif left.discriminator == "boolean" and right.discriminator == "boolean" then
		return (is_equality_operator or operator == "less_eq" or operator == "more_eq") and left.boolean == right.boolean
	elseif left.discriminator == "string" and right.discriminator == "string" then
		if operator == "contains" then return to_ascii_lowercase(left.text):find(to_ascii_lowercase(right.text), 1, true) ~= nil end
		return is_equality_operator and fold_for_comparison(left.text, ignores_blanks) == fold_for_comparison(right.text, ignores_blanks)
	elseif left.discriminator == "matrix" and right.discriminator == "matrix" then
		return is_equality_operator and left.xx == right.xx and left.xy == right.xy and left.yx == right.yx and left.yy == right.yy
	elseif left.discriminator == "langset" and right.discriminator == "langset" then
		if operator == "eq" then return #left.language_tags == #right.language_tags and #subtract_tags(right.language_tags, left.language_tags) == 0 end
		return is_equality_operator and contains_all_languages(left.language_tags, right.language_tags)
	end
	return false
end

-- Objects and constants ------------------------------------------------

-- The types of fontconfig's built-in objects (fcobjs.h). Other objects accept any value.
local TYPE_BY_OBJECT = {}
for type_name, names in pairs({
	string = "family familylang style stylelang fullname fullnamelang foundry file rasterizer capability "
		.. "fontformat namelang fontfeatures prgname hash postscriptname fontvariations desktop fontwrapper",
	number = "slant weight width size aspect pixelsize spacing hintstyle index dpi rgba scale charwidth "
		.. "charheight fontversion lcdfilter order genericfamily",
	boolean = "antialias hinting verticallayout autohint globaladvance outline scalable minspace embolden "
		.. "embeddedbitmap decorative color symbol variable fonthashint namedinstance",
	matrix = "matrix",
	charset = "charset",
	langset = "lang",
}) do
	for name in names:gmatch("%S+") do TYPE_BY_OBJECT[name] = type_name end
end

local function is_type_valid(object, value)
	--: is(value, Value)
	--: returns(Boolean)
	local expected_type = TYPE_BY_OBJECT[object]
	return not expected_type or value.discriminator == expected_type or (expected_type == "langset" and value.discriminator == "string")
end

-- Named constants (fc-const/fcconst.list). Those of boolean objects are FcTrue, which is 1.
local CONSTANTS_BY_OBJECT = {
	weight = {
		thin = 0, extralight = 40, ultralight = 40, light = 50, demilight = 55, semilight = 55, book = 75,
		regular = 80, normal = 80, medium = 100, demibold = 180, semibold = 180, bold = 200,
		extrabold = 205, ultrabold = 205, black = 210, heavy = 210, extrablack = 215, ultrablack = 215,
	},
	slant = { roman = 0, italic = 100, oblique = 110 },
	width = {
		ultracondensed = 50, extracondensed = 63, condensed = 75, semicondensed = 87, normal = 100,
		semiexpanded = 113, expanded = 125, extraexpanded = 150, ultraexpanded = 200,
	},
	spacing = { proportional = 0, dual = 90, mono = 100, charcell = 110 },
	rgba = { unknown = 0, rgb = 1, bgr = 2, vrgb = 3, vbgr = 4, none = 5 },
	hintstyle = { hintnone = 0, hintslight = 1, hintmedium = 2, hintfull = 3 },
	lcdfilter = { lcdnone = 0, lcddefault = 1, lcdlight = 2, lcdlegacy = 3 },
	genericfamily = {
		serif = 1, ["sans-serif"] = 2, monospace = 3, cursive = 4, fantasy = 5, ["system-ui"] = 6,
		["ui-serif"] = 7, ["ui-sans-serif"] = 8, ["ui-monospace"] = 9, ["ui-rounded"] = 10, emoji = 11,
		math = 12, fangsong = 13,
	},
}
--: is(CONSTANTS_BY_OBJECT, Map(String, Map(String, Number)))
for _, name in ipairs({ "antialias", "hinting", "verticallayout", "autohint", "globaladvance", "outline",
	"scalable", "minspace", "embolden", "embeddedbitmap", "decorative" }) do
	CONSTANTS_BY_OBJECT[name] = { [name] = 1 }
end

-- For <patelt>, which finds constants by name alone. Without the names that several objects define.
local UNAMBIGUOUS_CONSTANTS, is_ambiguous = {}, {}
for _, names in pairs(CONSTANTS_BY_OBJECT) do
	for name, constant in pairs(names) do
		if UNAMBIGUOUS_CONSTANTS[name] then is_ambiguous[name] = true end
		UNAMBIGUOUS_CONSTANTS[name] = constant
	end
end
for name in pairs(is_ambiguous) do UNAMBIGUOUS_CONSTANTS[name] = nil end

-- Expressions ----------------------------------------------------------

--: BinaryExpression = { operator = String, left = Expression, right = Expression }
--: UnaryExpression = { operator = String, operand = Expression }
--: PropertyReference = { object = String, target = String }
--: MatrixExpression = { xx = Expression, xy = Expression, yx = Expression, yy = Expression }
-- Its value is that of branches.conditional.condition or of branches.conditional.branches.
--: ConditionalExpression = { condition = Expression, branches = Expression }
-- Has one of these fields, or none for a void value. constant_name: The name of a constant. is_unsupported: Contains a value that this
-- module can't represent. list: The content of <prefer>, <accept> or <default>, which is only a value where several values can be.
--: Expression = { value = Optional(Value), property = Optional(PropertyReference), constant_name = Optional(String), matrix = Optional(MatrixExpression), conditional = Optional(ConditionalExpression), binary = Optional(BinaryExpression), unary = Optional(UnaryExpression), list = Optional(List(Expression)), is_unsupported = Optional(Boolean) }

-- The pattern that rules are applied to: the values of each object.
--: BoundValue = { value = Value, binding = String }
--: ValuesByObject = Map(String, List(BoundValue))

local IS_COMPARISON_OPERATOR = {
	eq = true, not_eq = true, less = true, less_eq = true, more = true, more_eq = true,
	contains = true, not_contains = true,
}

local function multiply_matrices(left, right)
	--: is(left, Matrix)
	--: is(right, Matrix)
	--: returns(Matrix)
	return { discriminator = "matrix", xx = left.xx * right.xx + left.xy * right.yx, xy = left.xx * right.xy + left.xy * right.yy,
		yx = left.yx * right.xx + left.yy * right.yx, yy = left.yx * right.xy + left.yy * right.yy }
end

-- Returns the result of an operator such as <plus>, or nil.
local function combine_values(left, operator, right)
	--: is(left, Optional(Value))
	--: is(right, Optional(Value))
	--: is(operator, String)
	--: returns(Optional(Value))
	left = promote_value(left, right)
	right = promote_value(right, left)
	if not left or not right then return nil end
	if left.discriminator == "number" and right.discriminator == "number" then
		if operator == "plus" then return create_number_value(left.number + right.number) end
		if operator == "minus" then return create_number_value(left.number - right.number) end
		if operator == "times" then return create_number_value(left.number * right.number) end
		if operator == "divide" then return create_number_value(left.number / right.number) end
	elseif left.discriminator == "boolean" and right.discriminator == "boolean" then
		if operator == "or" then return create_boolean_value(left.boolean or right.boolean) end
		if operator == "and" then return create_boolean_value(left.boolean and right.boolean) end
	elseif left.discriminator == "string" and right.discriminator == "string" then
		if operator == "plus" then return create_text_value(left.text .. right.text) end
	elseif left.discriminator == "matrix" and right.discriminator == "matrix" then
		if operator == "times" then return multiply_matrices(left, right) end
	elseif left.discriminator == "langset" and right.discriminator == "langset" then
		if operator == "plus" then return create_language_set(concatenate_tags(left.language_tags, right.language_tags)) end
		if operator == "minus" then return create_language_set(subtract_tags(left.language_tags, right.language_tags)) end
	else
		return nil
	end
	return nil
end

-- Returns the value of an expression that is used for the object, or nil.
local function evaluate(pattern, object, expression)
	--: is(pattern, ValuesByObject)
	--: is(expression, Expression)
	--: is(object, String)
	--: returns(Optional(Value))
	local property, matrix, conditional, binary, unary = expression.property, expression.matrix, expression.conditional, expression.binary, expression.unary
	if expression.value then return expression.value end
	if property then
		local first_value = property.target ~= "font" and (pattern[property.object] or {})[1]
		return first_value and first_value.value or nil
	elseif expression.constant_name then
		local number = (CONSTANTS_BY_OBJECT[object] or {})[to_ascii_lowercase(expression.constant_name)]
		return number and create_number_value(number)
	elseif matrix then
		local xx, xy = evaluate(pattern, object, matrix.xx), evaluate(pattern, object, matrix.xy)
		local yx, yy = evaluate(pattern, object, matrix.yx), evaluate(pattern, object, matrix.yy)
		if xx and xx.discriminator == "number" and xy and xy.discriminator == "number" and yx and yx.discriminator == "number"
			and yy and yy.discriminator == "number" then
			return { discriminator = "matrix", xx = xx.number, xy = xy.number, yx = yx.number, yy = yy.number }
		end
	elseif conditional then
		local condition, branches = evaluate(pattern, object, conditional.condition), conditional.branches.conditional
		if condition and condition.discriminator == "boolean" and branches then
			return evaluate(pattern, object, condition.boolean and branches.condition or branches.branches)
		end
	elseif binary then
		local left, right = evaluate(pattern, object, binary.left), evaluate(pattern, object, binary.right)
		if IS_COMPARISON_OPERATOR[binary.operator] then return create_boolean_value(compare_values(left, binary.operator, right, false)) end
		return combine_values(left, binary.operator, right)
	elseif unary then
		local operand, operator = evaluate(pattern, object, unary.operand), unary.operator
		if not operand then
			return nil
		elseif operand.discriminator == "boolean" then
			return operator == "not" and create_boolean_value(not operand.boolean) or nil
		elseif operand.discriminator == "number" then
			local number = operand.number
			if operator == "floor" then return create_number_value(math.floor(number)) end
			if operator == "ceil" then return create_number_value(math.ceil(number)) end
			if operator == "round" then return create_number_value(math.floor(number + 0.5)) end
			if operator == "trunc" then return create_number_value(number >= 0 and math.floor(number) or -math.floor(-number)) end
		else
			return nil
		end
	end
	return nil
end

local function contains_unsupported(expression)
	--: is(expression, Expression)
	--: returns(Boolean)
	if expression.is_unsupported then return true end
	local matrix, conditional, binary, unary = expression.matrix, expression.conditional, expression.binary, expression.unary
	if matrix then
		return contains_unsupported(matrix.xx) or contains_unsupported(matrix.xy) or contains_unsupported(matrix.yx) or contains_unsupported(matrix.yy)
	end
	if conditional then return contains_unsupported(conditional.condition) or contains_unsupported(conditional.branches) end
	if binary then return contains_unsupported(binary.left) or contains_unsupported(binary.right) end
	if unary then return contains_unsupported(unary.operand) end
	for _, listed_expression in ipairs(expression.list or {}) do
		if contains_unsupported(listed_expression) then return true end
	end
	return false
end

-- Configuration elements -------------------------------------------------
-- Each element is handled after its children. It gets the items that they returned, and returns one item at most. This corresponds to
-- fontconfig's value stack, limited to the parent element.

-- target: As in the attribute. A <match> or <alias> replaces "default".
--: RuleTest = { discriminator = "test", target = String, qualifier = String, object = String, operator = String, ignores_blanks = Boolean, expressions = List(Expression) }
--: RuleEdit = { discriminator = "edit", object = String, mode = String, binding = String, expressions = List(Expression) }
--: RuleStep = OneOf(RuleTest, RuleEdit)
--: Rule = List(RuleStep)
-- The content of <pattern> and <patelt>.
--: FontSelector = Map(String, List(Value))
-- What an element returns to its parent. expression: If it can be part of an expression. value: If a <patelt> can use it. is_unknown: It
-- has a value that this module can't represent. is_family: It is a <family>. preference_kind: "prefer", "accept" or "default". is_known:
-- Whether all of font_selector is.
--: ParsedItem = { expression = Optional(Expression), value = Optional(Value), is_unknown = Optional(Boolean), is_family = Optional(Boolean), preference_kind = Optional(String), glob = Optional(String), test = Optional(RuleTest), edit = Optional(RuleEdit), font_selector = Optional(FontSelector), is_known = Optional(Boolean) }

-- FcNameBool: Returns "true", "false" or "dontcare", or nil for anything else.
local function parse_boolean(text)
	--: is(text, String)
	local first_characters = to_ascii_lowercase(text:sub(1, 2))
	if first_characters:find("^[ty1]") or first_characters == "on" then return "true" end
	if first_characters:find("^[fn0]") or first_characters == "of" then return "false" end
	if first_characters:find("^[dx2]") or first_characters == "or" then return "dontcare" end
	return nil
end

-- FcConfigLexBool: A missing or invalid value is false.
local function get_boolean_attribute(element, attribute_name)
	--: is(element, XMLElement)
	--: returns(Boolean)
	local attribute_value = element.attributes[attribute_name]
	local boolean_name = attribute_value and parse_boolean(attribute_value)
	return boolean_name == "true" or boolean_name == "dontcare"
end

-- Does the same as strtol with base 0 for the whole text. Returns nil if it isn't an integer.
local function parse_integer(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local unsigned_text = text:gsub("^%s*[+-]?", "")
	local number = nil
	if unsigned_text:find("^0[xX]%x+$") then
		number = tonumber(unsigned_text:sub(3), 16)
	elseif unsigned_text:find("^0[0-7]*$") then
		number = tonumber(unsigned_text, 8)
	elseif unsigned_text:find("^[1-9]%d*$") then
		number = tonumber(unsigned_text)
	end
	return number and text:find("^%s*%-") and -number or number
end

local function is_nil_element(element) return get_boolean_attribute(element, "xsi:nil") end

-- Returns the expressions of the last items, up to the last item that isn't one.
local function list_last_expressions(items)
	--: is(items, List(ParsedItem))
	--: returns(List(Expression))
	local collected_expressions = {}
	--: is(collected_expressions, List(Expression))
	for _, item in ipairs(items) do
		if item.expression then collected_expressions[#collected_expressions + 1] = item.expression else collected_expressions = {} end
	end
	return collected_expressions
end

-- Returns the values of an element that can have several. If the last one is a <prefer> or similar, its families count one by one.
local function list_values(items)
	--: is(items, List(ParsedItem))
	--: returns(List(Expression))
	local value_expressions = list_last_expressions(items)
	local last_expression = value_expressions[#value_expressions]
	if last_expression and last_expression.list then
		value_expressions[#value_expressions] = nil
		for _, expression in ipairs(last_expression.list) do value_expressions[#value_expressions + 1] = expression end
	end
	return value_expressions
end

-- Joins the expressions from right to left. Returns nil if there are none.
local function fold_expressions(joined_expressions, join_expressions)
	--: is(joined_expressions, List(Expression))
	--: is(join_expressions, Function({ Expression, Expression }, { Expression }))
	--: returns(Optional(Expression))
	local folded_expression = nil
	for index = #joined_expressions, 1, -1 do
		local left = joined_expressions[index]
		if left and folded_expression then folded_expression = join_expressions(left, folded_expression) else folded_expression = left end
	end
	return folded_expression
end

local IS_QUALIFIER = { any = true, all = true, first = true, not_first = true }
local IS_EDIT_MODE = {
	assign = true, assign_replace = true, prepend = true, prepend_first = true, append = true,
	append_last = true, delete = true, delete_all = true,
}
local IS_BINDING = { weak = true, strong = true, same = true }
local IS_TARGET = { pattern = true, font = true, scan = true }

-- As in linux.files.
local FileAccess = {} --: is_interface(FileAccess)
function FileAccess.read_file(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileAccess.list_directory(directory_path)
	--: is(directory_path, String)
	--: returns(Optional(List(path.DirectoryEntry)), Optional(String))
end
function FileAccess.find_file_type(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function FileAccess.realpath(file_path)
	--: is(file_path, String)
	--: returns(Optional(String), Optional(String))
end
function FileAccess.is_link(file_path)
	--: is(file_path, String)
	--: returns(Boolean)
end

local Config = {}
Config.__index = Config

-- Loads all files into one configuration.
local Loader = {}
Loader.__index = Loader

-- Reads one file. has_failed: Whether including another file failed.
local FileReader = {}
FileReader.__index = FileReader

--: ElementHandler = Function({ FileReader, XMLElement, List(ParsedItem) }, { Optional(ParsedItem) })
local ELEMENT_HANDLERS = {}
--: is(ELEMENT_HANDLERS, Map(String, ElementHandler))

-- Always returns nil, so that a handler can return the result.
function FileReader:add_warning(element, message)
	--: is(element, XMLElement)
	local warnings = self.loader.configuration.warnings
	warnings[#warnings + 1] = ("%s: <%s>: %s"):format(self.file_path, element.name, message)
	return nil
end

-- Returns the directories that a <dir> or <remap-dir> stands for (_get_real_paths_from_prefix).
function FileReader:resolve_prefixed_paths(directory_path, prefix)
	--: is(prefix, Optional(String))
	local loader = self.loader
	if prefix == "relative" then return { path.dirname(loader.files.realpath(self.file_path) or self.file_path) .. "/" .. directory_path } end
	if prefix ~= "xdg" then return { directory_path } end
	local user_directory = loader:get_xdg_data_home() .. "/" .. directory_path
	local directories = { user_directory }
	for _, data_directory in ipairs(loader:get_xdg_data_directories()) do
		local system_directory = data_directory .. "/" .. directory_path
		if system_directory ~= user_directory then directories[#directories + 1] = system_directory end
	end
	return directories
end

local VOID_ITEM = { expression = {} }
--: is(VOID_ITEM, ParsedItem)
local UNKNOWN_ITEM = { is_unknown = true, expression = { is_unsupported = true } }
--: is(UNKNOWN_ITEM, ParsedItem)

local function create_value_item(value)
	--: is(value, Value)
	--: returns(ParsedItem)
	return { value = value, expression = { value = value } }
end
local function create_expression_item(expression)
	--: is(expression, Expression)
	--: returns(ParsedItem)
	return { expression = expression }
end

ELEMENT_HANDLERS.string = function(_, element) return is_nil_element(element) and VOID_ITEM or create_value_item(create_text_value(element.text)) end
ELEMENT_HANDLERS.const = function(_, element)
	if is_nil_element(element) then return VOID_ITEM end
	local constant = UNAMBIGUOUS_CONSTANTS[to_ascii_lowercase(element.text)]
	return { value = constant and create_number_value(constant), expression = { constant_name = element.text } }
end
ELEMENT_HANDLERS.glob = function(_, element) return is_nil_element(element) and VOID_ITEM or { glob = element.text } end
ELEMENT_HANDLERS.family = function(_, element) return { is_family = true, expression = { value = create_text_value(element.text) } } end

ELEMENT_HANDLERS.int = function(reading, element)
	if is_nil_element(element) then return VOID_ITEM end
	local number = parse_integer(element.text)
	if not number then return reading:add_warning(element, "not a valid integer: " .. element.text) end
	return create_value_item(create_number_value(number))
end

ELEMENT_HANDLERS.double = function(reading, element)
	if is_nil_element(element) then return VOID_ITEM end
	local number = not element.text:find("%s$") and tonumber(element.text)
	if not number then return reading:add_warning(element, "not a valid double: " .. element.text) end
	return create_value_item(create_number_value(number))
end

ELEMENT_HANDLERS.bool = function(_, element)
	if is_nil_element(element) then return VOID_ITEM end
	local boolean_name = parse_boolean(element.text)
	return boolean_name == "dontcare" and UNKNOWN_ITEM or create_value_item(create_boolean_value(boolean_name == "true"))
end

ELEMENT_HANDLERS.name = function(reading, element)
	local target = element.attributes.target or "default"
	if target ~= "pattern" and target ~= "font" and target ~= "default" then
		return reading:add_warning(element, "invalid name target " .. target)
	end
	return create_expression_item({ property = { object = element.text, target = target } })
end

ELEMENT_HANDLERS.matrix = function(reading, element, items)
	if #items ~= 4 then return reading:add_warning(element, "a matrix needs four values") end
	local matrix_expressions = list_last_expressions(items)
	local xx, xy, yx, yy = matrix_expressions[1], matrix_expressions[2], matrix_expressions[3], matrix_expressions[4]
	if not (xx and xy and yx and yy) then return reading:add_warning(element, "invalid matrix element") end
	return create_expression_item({ matrix = { xx = xx, xy = xy, yx = yx, yy = yy } })
end

ELEMENT_HANDLERS.langset = function(_, element, items)
	if is_nil_element(element) then return nil end
	local language_tags = {}
	for _, item in ipairs(items) do
		language_tags[#language_tags + 1] = item.value and item.value.discriminator == "string" and item.value.text or nil
	end
	return #language_tags > 0 and create_value_item(create_language_set(language_tags)) or nil
end

ELEMENT_HANDLERS.charset = function() return UNKNOWN_ITEM end
ELEMENT_HANDLERS.range = ELEMENT_HANDLERS.charset

for _, operator in ipairs({ "or", "and", "eq", "not_eq", "less", "less_eq", "more", "more_eq", "contains",
	"not_contains", "plus", "minus", "times", "divide" }) do
	ELEMENT_HANDLERS[operator] = function(_, _, items)
		local expression = fold_expressions(list_last_expressions(items), function(left, right)
			return { binary = { operator = operator, left = left, right = right } }
		end)
		return expression and create_expression_item(expression)
	end
end
ELEMENT_HANDLERS["if"] = function(_, _, items)
	local expression = fold_expressions(list_last_expressions(items), function(condition, branches)
		return { conditional = { condition = condition, branches = branches } }
	end)
	return expression and create_expression_item(expression)
end
for _, operator in ipairs({ "not", "floor", "ceil", "round", "trunc" }) do
	ELEMENT_HANDLERS[operator] = function(_, _, items)
		local last_item = items[#items]
		return last_item and last_item.expression and create_expression_item({ unary = { operator = operator, operand = last_item.expression } })
	end
end

for _, preference_kind in ipairs({ "prefer", "accept", "default" }) do
	ELEMENT_HANDLERS[preference_kind] = function(reading, element, items)
		local family_expressions = {}
		--: is(family_expressions, List(Expression))
		for _, item in ipairs(items) do
			if item.is_family and item.expression then family_expressions[#family_expressions + 1] = item.expression else reading:add_warning(element, "non-family") end
		end
		if #family_expressions == 0 then return nil end
		return { preference_kind = preference_kind, expression = #family_expressions == 1 and family_expressions[1] or { list = family_expressions } }
	end
end

ELEMENT_HANDLERS.test = function(reading, element, items)
	local attributes, object = element.attributes, element.attributes.name
	local target = attributes.target or "default"
	if target ~= "default" and not IS_TARGET[target] then return reading:add_warning(element, "invalid test target " .. target) end
	local qualifier = attributes.qual or "any"
	if not IS_QUALIFIER[qualifier] then return reading:add_warning(element, "invalid test qual " .. qualifier) end
	if not object then return reading:add_warning(element, "missing test name") end
	local operator = attributes.compare or "eq"
	if not IS_COMPARISON_OPERATOR[operator] then return reading:add_warning(element, "invalid test compare " .. operator) end
	local test_expressions = list_values(items)
	if #test_expressions == 0 then return reading:add_warning(element, "missing test expression") end
	return { test = { discriminator = "test", target = target, qualifier = qualifier, object = object, operator = operator,
		ignores_blanks = get_boolean_attribute(element, "ignore-blanks"), expressions = test_expressions } }
end

ELEMENT_HANDLERS.edit = function(reading, element, items)
	local attributes, object = element.attributes, element.attributes.name
	if not object then return reading:add_warning(element, "missing edit name") end
	local mode = attributes.mode or "assign"
	if not IS_EDIT_MODE[mode] then return reading:add_warning(element, "invalid edit mode " .. mode) end
	local binding = attributes.binding or "weak"
	if not IS_BINDING[binding] then return reading:add_warning(element, "invalid binding " .. binding) end
	local is_deletion = mode == "delete" or mode == "delete_all"
	return { edit = { discriminator = "edit", object = object, mode = mode, binding = binding,
		expressions = is_deletion and {} or list_values(items) } }
end

-- Leaves out a rule that contains something unsupported.
function Loader:add_rule(rule)
	--: is(rule, Rule)
	--: returns()
	for _, step in ipairs(rule) do
		for _, expression in ipairs(step.expressions) do
			if contains_unsupported(expression) then return end
		end
	end
	local rules = self.configuration.rules
	rules[#rules + 1] = rule
end

ELEMENT_HANDLERS.match = function(reading, element, items)
	local target = element.attributes.target or "pattern"
	if not IS_TARGET[target] then return reading:add_warning(element, "invalid match target " .. target) end
	local rule = {}
	--: is(rule, Rule)
	for _, item in ipairs(items) do
		local test, edit = item.test, item.edit
		if test then
			if test.target == "default" then test.target = target end
			rule[#rule + 1] = test
		elseif edit then
			rule[#rule + 1] = edit
		end
	end
	if target == "pattern" and #rule > 0 then reading.loader:add_rule(rule) end
	return nil
end

-- An <alias> is a rule with its <test> elements and a test for its <family>, which ignores blanks. The rule inserts <prefer> before the
-- tested family, <accept> after it, and <default> at the end of the list.
ELEMENT_HANDLERS.alias = function(reading, element, items)
	local binding = element.attributes.binding or "weak"
	if not IS_BINDING[binding] then return reading:add_warning(element, "invalid binding " .. binding) end
	local family_expressions, expression_by_preference_kind, rule = {}, {}, {}
	--: is(family_expressions, List(Expression))
	--: is(expression_by_preference_kind, Map(String, Expression))
	--: is(rule, Rule)
	for _, item in ipairs(items) do
		local test = item.test
		if item.is_family then
			family_expressions[#family_expressions + 1] = item.expression
		elseif item.preference_kind then
			expression_by_preference_kind[item.preference_kind] = expression_by_preference_kind[item.preference_kind] or item.expression
		elseif test then
			if test.target == "default" then test.target = "pattern" end
			rule[#rule + 1] = test
		end
	end
	if #family_expressions == 0 then return reading:add_warning(element, "missing family in alias") end
	rule[#rule + 1] = { discriminator = "test", target = "pattern", qualifier = "any", object = "family", operator = "eq", ignores_blanks = true,
		expressions = family_expressions }
	local test_count = #rule
	for _, edit_kind in ipairs({ { preference_kind = "prefer", mode = "prepend" }, { preference_kind = "accept", mode = "append" },
		{ preference_kind = "default", mode = "append_last" } }) do
		local expression = expression_by_preference_kind[edit_kind.preference_kind]
		if expression then
			rule[#rule + 1] = { discriminator = "edit", object = "family", mode = edit_kind.mode, binding = binding, expressions = expression.list or { expression } }
		end
	end
	if #rule > test_count then reading.loader:add_rule(rule) end
	return nil
end

-- FcPopValue: <patelt> only uses the values after the last item that isn't one.
ELEMENT_HANDLERS.patelt = function(reading, element, items)
	local object = element.attributes.name
	if not object then return reading:add_warning(element, "missing pattern element name") end
	local values, is_known = {}, true
	--: is(values, List(Value))
	for _, item in ipairs(items) do
		if item.value then
			values[#values + 1] = item.value
		else
			values, is_known = {}, not item.is_unknown
		end
	end
	return { font_selector = { [object] = values }, is_known = is_known }
end

ELEMENT_HANDLERS.pattern = function(_, _, items)
	local font_selector, is_known = {}, true
	--: is(font_selector, FontSelector)
	for _, item in ipairs(items) do
		if item.font_selector then
			is_known = is_known and item.is_known or false
			for object, values in pairs(item.font_selector) do
				local values_of_object = font_selector[object] or {}
				for _, value in ipairs(values) do values_of_object[#values_of_object + 1] = value end
				font_selector[object] = values_of_object
			end
		end
	end
	return { font_selector = font_selector, is_known = is_known }
end

--: FontFilter = { globs = List(String), font_selectors = List(FontSelector) }
local function add_to_filter(reading, items, font_filter)
	--: is(reading, FileReader)
	--: is(items, List(ParsedItem))
	--: is(font_filter, FontFilter)
	for _, item in ipairs(items) do
		if item.glob then
			font_filter.globs[#font_filter.globs + 1] = reading.loader:expand_path(item.glob, true)
		elseif item.font_selector and item.is_known then
			font_filter.font_selectors[#font_filter.font_selectors + 1] = item.font_selector
		end
	end
	return nil
end
ELEMENT_HANDLERS.acceptfont = function(reading, _, items) return add_to_filter(reading, items, reading.loader.configuration.accept_filter) end
ELEMENT_HANDLERS.rejectfont = function(reading, _, items) return add_to_filter(reading, items, reading.loader.configuration.reject_filter) end

ELEMENT_HANDLERS.dir = function(reading, element)
	if element.text == "" then return reading:add_warning(element, "empty font directory name ignored") end
	for _, directory in ipairs(reading:resolve_prefixed_paths(element.text, element.attributes.prefix)) do reading.loader:add_directory(directory, nil) end
	return nil
end

ELEMENT_HANDLERS["remap-dir"] = function(reading, element)
	if element.text == "" then return reading:add_warning(element, "empty font directory name ignored") end
	local as_path = element.attributes["as-path"]
	if not as_path then return reading:add_warning(element, "missing as-path in remap-dir") end
	for _, directory in ipairs(reading:resolve_prefixed_paths(element.text, element.attributes.prefix)) do reading.loader:add_directory(directory, as_path) end
	return nil
end

ELEMENT_HANDLERS["reset-dirs"] = function(reading)
	reading.loader.configuration.directories = {}
	reading.loader.configuration.as_path_by_directory = {}
	return nil
end

ELEMENT_HANDLERS.include = function(reading, element)
	local file_name = element.text
	if element.attributes.prefix == "xdg" then file_name = reading.loader:get_xdg_config_home() .. "/" .. file_name end
	if not reading.loader:load_configuration(file_name, not get_boolean_attribute(element, "ignore_missing")) then reading.has_failed = true end
	return nil
end

function FileReader:process_element(element)
	--: is(element, XMLElement)
	--: returns(Optional(ParsedItem))
	local items = {}
	--: is(items, List(ParsedItem))
	for _, child_element in ipairs(element.child_elements) do items[#items + 1] = self:process_element(child_element) end
	local handler = ELEMENT_HANDLERS[element.name]
	return handler and handler(self, element, items)
end

-- Loading --------------------------------------------------------------

function Loader:get_home_directory() return self.getenv("HOME") end

function Loader:get_xdg_config_home()
	return self.getenv("XDG_CONFIG_HOME") or (self:get_home_directory() or "") .. "/.config"
end

function Loader:get_xdg_data_home()
	return self.getenv("XDG_DATA_HOME") or (self:get_home_directory() or "") .. "/.local/share"
end

function Loader:get_xdg_data_directories()
	local environment_value = self.getenv("XDG_DATA_DIRS")
	if not environment_value or environment_value == "" then return { "/usr/local/share", "/usr/share" } end
	local directories, is_directory_listed = {}, {}
	for path_entry in environment_value:gmatch("[^:]+") do
		local directory = path_entry:gsub("(.)/+$", "%1")
		if not is_directory_listed[directory] then
			is_directory_listed[directory] = true
			directories[#directories + 1] = directory
		end
	end
	return directories
end

-- FcStrCopyFilename: Expands ~, and makes the path absolute and normalized. Returns nil if there is no home directory for ~.
-- can_stay_relative: For globs.
function Loader:expand_path(file_path, can_stay_relative)
	--: is(file_path, String)
	--: is(can_stay_relative, Optional(Boolean))
	--: returns(Optional(String))
	if file_path:sub(1, 1) == "~" then
		local home_directory = self:get_home_directory()
		if not home_directory then return nil end
		file_path = home_directory .. file_path:sub(2)
	end
	if path.is_absolute(file_path) then return path.normalize(file_path) end
	-- There is no working directory if it was removed. Then no relative path can be found.
	if can_stay_relative or not self.cwd then return file_path end
	return path.normalize(self.cwd .. "/" .. file_path)
end

-- A directory that is added again moves to the end, as with FcStrSetAddFilenamePairWithSalt.
function Loader:add_directory(directory_path, as_path)
	--: is(as_path, Optional(String))
	--: returns()
	local directory = self:expand_path(directory_path)
	if not directory then return end
	local config, directories = self.configuration, {}
	for _, other_directory in ipairs(config.directories) do
		if other_directory ~= directory then directories[#directories + 1] = other_directory end
	end
	directories[#directories + 1] = directory
	config.directories = directories
	config.as_path_by_directory[directory] = as_path
end

-- FcConfigGetFilename: Returns the path of the file, or nil. "" stands for the main file. Searches for a relative name in the directories
-- of $FONTCONFIG_PATH and the default directory. The second result contains the paths that don't exist.
function Loader:find_configuration_file(file_name)
	--: is(file_name, String)
	--: returns(Optional(String), List(String))
	if file_name == "" then file_name = self.getenv("FONTCONFIG_FILE") or "fonts.conf" end
	local function append_path(directory, relative_path)
		if directory == "" or (directory:sub(-1) ~= "/" and relative_path:sub(1, 1) ~= "/") then return directory .. "/" .. relative_path end
		return directory .. relative_path
	end
	local candidates = {}
	if file_name:sub(1, 1) == "/" then
		candidates[1] = file_name
	elseif file_name:sub(1, 1) == "~" then
		local home_directory = self:get_home_directory()
		if home_directory then candidates[1] = append_path(home_directory, file_name:sub(2)) end
	else
		-- An empty entry stands for the root directory. An empty one after the last colon is ignored.
		for directory in ((self.getenv("FONTCONFIG_PATH") or ""):gsub("([^:])$", "%1:")):gmatch("([^:]*):") do
			candidates[#candidates + 1] = append_path(directory, file_name)
		end
		candidates[#candidates + 1] = append_path(self.default_directory, file_name)
	end
	local missing_paths = {}
	for _, candidate in ipairs(candidates) do
		if self.files.find_file_type(candidate) then return candidate, missing_paths end
		missing_paths[#missing_paths + 1] = candidate
	end
	return nil, missing_paths
end

-- Records the error if the file is required. Returns whether loading can continue.
function Loader:handle_failure(message, is_required)
	--: is(message, String)
	--: is(is_required, Boolean)
	--: returns(Boolean)
	local errors = self.configuration.errors
	if is_required then errors[#errors + 1] = message end
	return not is_required
end

-- _FcConfigParse: Loads a file, or the files of a directory whose names begin with a digit and end in ".conf". Loads each only once.
-- Returns false if something failed that is required.
function Loader:load_configuration(file_name, is_required)
	--: is(file_name, String); is(is_required, Boolean)
	--: returns(Boolean)
	local config, files = self.configuration, self.files
	local file_path, missing_paths = self:find_configuration_file(file_name)
	for _, missing_path in ipairs(missing_paths) do config.missing_paths[#config.missing_paths + 1] = missing_path end
	if not file_path then
		return self:handle_failure(("cannot load config file %q: file not found"):format(file_name), is_required)
	end
	local resolved_path = files.realpath(file_path) or file_path
	if self.is_loaded[resolved_path] then return true end
	self.is_loaded[resolved_path] = true
	config.loaded_paths[#config.loaded_paths + 1] = file_path
	if files.find_file_type(resolved_path) == "dir" then
		-- fontconfig lists a directory under the name that it was found by. Only a link in the last component is resolved.
		return self:load_directory(files.is_link(file_path) and resolved_path or file_path, is_required)
	end
	local text, read_error = files.read_file(resolved_path)
	if not text then return self:handle_failure(file_path .. ": " .. tostring(read_error), is_required) end
	local root_element, parse_error = M.parse_xml(text)
	if not root_element then return self:handle_failure(file_path .. ": " .. tostring(parse_error), is_required) end
	local reading = setmetatable({ loader = self, file_path = file_path, has_failed = false }, FileReader)
	reading:process_element(root_element)
	return not (reading.has_failed and is_required)
end

function Loader:load_directory(directory, is_required)
	--: is(directory, String)
	--: is(is_required, Boolean)
	--: returns(Boolean)
	local entries, error_message = self.files.list_directory(directory)
	if not entries then return self:handle_failure(tostring(error_message), is_required) end
	local file_names = {}
	for _, entry in ipairs(entries) do
		if entry.name:find("^%d.*%.conf$") then file_names[#file_names + 1] = entry.name end
	end
	table.sort(file_names)
	for _, file_name in ipairs(file_names) do
		if not self:load_configuration(directory .. "/" .. file_name, is_required) then return false end
	end
	return true
end

-- Patterns -------------------------------------------------------------

-- For each object a value, or a list of them. Those of `lang` are language tags; "a|b" stands for a set of them.
--: PlainValue = OneOf(String, Number, Boolean)
--: FontProperties = Map(String, OneOf(String, Number, Boolean, List(String)))

local function create_value(object, plain_value)
	--: is(plain_value, PlainValue)
	--: is(object, String)
	--: returns(Value)
	if type(plain_value) == "string" then return object == "lang" and parse_language_set(plain_value) or create_text_value(plain_value) end
	if type(plain_value) == "number" then return create_number_value(plain_value) end
	return create_boolean_value(plain_value)
end

local function create_pattern(properties)
	--: is(properties, FontProperties)
	--: returns(ValuesByObject)
	local pattern = {}
	--: is(pattern, ValuesByObject)
	for object, plain_values in pairs(properties) do
		local bound_values = {}
		--: is(bound_values, List(BoundValue))
		if type(plain_values) == "table" then
			for index, plain_value in ipairs(plain_values) do bound_values[index] = { value = create_value(object, plain_value), binding = "strong" } end
		else
			bound_values[1] = { value = create_value(object, plain_values), binding = "strong" }
		end
		if #bound_values > 0 then pattern[object] = bound_values end
	end
	return pattern
end

--: ExportedValue = OneOf(String, Number, Boolean, Matrix)
local function export_value(value)
	--: is(value, Value)
	--: returns(ExportedValue)
	if value.discriminator == "string" then return value.text end
	if value.discriminator == "number" then return value.number end
	if value.discriminator == "boolean" then return value.boolean end
	if value.discriminator == "langset" then return table.concat(value.language_tags, "|") end
	return value
end

local function find_value_index(bound_values, bound_value)
	--: is(bound_values, List(BoundValue))
	--: returns(Optional(Number))
	for index, other_value in ipairs(bound_values) do
		if other_value == bound_value then return index end
	end
	return nil
end

-- FcConfigAdd: Inserts the values at the index. Inserts nothing if one doesn't have the type of the object. inherited_binding: What the
-- binding "same" stands for. Returns whether anything was inserted.
local function insert_values(target_values, index, values, object, inherited_binding)
	--: is(target_values, List(BoundValue))
	--: is(values, List(BoundValue))
	--: returns(Boolean)
	for _, bound_value in ipairs(values) do
		if not is_type_valid(object, bound_value.value) then return false end
	end
	for value_index, bound_value in ipairs(values) do
		if bound_value.binding == "same" then bound_value.binding = inherited_binding end
		table.insert(target_values, index + value_index - 1, bound_value)
	end
	return #values > 0
end

-- FcConfigValues: Leaves out void values.
local function evaluate_edit(pattern, edit)
	--: is(pattern, ValuesByObject)
	--: is(edit, RuleEdit)
	--: returns(List(BoundValue))
	local bound_values = {}
	--: is(bound_values, List(BoundValue))
	for _, expression in ipairs(edit.expressions) do
		local value = evaluate(pattern, edit.object, expression)
		if value then bound_values[#bound_values + 1] = { value = value, binding = edit.binding } end
	end
	return bound_values
end

local function contains_family(values, family, ignores_blanks)
	--: is(values, List(BoundValue))
	--: is(family, Optional(Value))
	--: returns(Boolean)
	if not family or family.discriminator ~= "string" then return false end
	local folded_family = fold_for_comparison(family.text, ignores_blanks)
	for _, bound_value in ipairs(values) do
		if bound_value.value.discriminator == "string" and fold_for_comparison(bound_value.value.text, ignores_blanks) == folded_family then return true end
	end
	return false
end

-- Returns the first of the values that the test accepts for one tested value, or nil. previous_match: The result for the tested values
-- before.
local function find_match_for_value(test, values, tested_value, previous_match)
	--: is(test, RuleTest)
	--: is(values, List(BoundValue))
	--: is(tested_value, Optional(Value))
	--: is(previous_match, Optional(BoundValue))
	--: returns(Optional(BoundValue))
	-- fontconfig looks into its table of families first, which decides these cases.
	if test.object == "family" then
		if test.operator == "eq" and not contains_family(values, tested_value, test.ignores_blanks) then return nil end
		if test.operator == "not_eq" and test.qualifier == "all" then
			return not contains_family(values, tested_value, test.ignores_blanks) and values[1] or nil
		end
	end
	for _, bound_value in ipairs(values) do
		if compare_values(bound_value.value, test.operator, tested_value, test.ignores_blanks) then
			previous_match = previous_match or bound_value
			if test.qualifier ~= "all" then break end
		elseif test.qualifier == "all" then
			return nil
		end
	end
	return previous_match
end

-- FcConfigMatchValueList: Returns the value that the test matches, or nil.
local function find_match(pattern, test, values)
	--: is(pattern, ValuesByObject)
	--: is(test, RuleTest)
	--: returns(Optional(BoundValue))
	local match = nil
	for _, expression in ipairs(test.expressions) do match = find_match_for_value(test, values, evaluate(pattern, test.object, expression), match) end
	return match
end

-- For an object that no test has matched, or whose matched value was removed.
local function edit_whole_list(pattern, edit, values)
	--: is(pattern, ValuesByObject)
	--: is(edit, RuleEdit)
	--: is(values, List(BoundValue))
	--: returns()
	local mode, object = edit.mode, edit.object
	local bound_values = (mode == "prepend" or mode == "prepend_first" or mode == "append" or mode == "append_last")
		and pattern[object] or {}
	insert_values(bound_values, (mode == "prepend" or mode == "prepend_first") and 1 or #bound_values + 1, values, object, "weak")
	pattern[object] = #bound_values > 0 and bound_values or nil
end

-- Does the same as FcConfigSubstituteWithPat for one rule of the kind FcMatchPattern.
local function apply_rule(pattern, rule)
	--: is(pattern, ValuesByObject)
	--: is(rule, Rule)
	--: returns()
	-- For each object, the value that its first test matched. If it was deleted, fontconfig's behavior is undefined; here, there is no
	-- match then.
	local match_by_object = {}
	--: is(match_by_object, Map(String, BoundValue))
	for _, step in ipairs(rule) do
		local object = step.object
		local bound_values = pattern[object]
		if step.discriminator == "test" then
			if bound_values then
				local match = find_match(pattern, step, bound_values)
				if step.target == "pattern" then match_by_object[object] = match_by_object[object] or match end
				if not match or (step.qualifier == "first" and match ~= bound_values[1])
					or (step.qualifier == "not_first" and match == bound_values[1]) then
					return
				end
			elseif step.qualifier == "all" then
				match_by_object[object] = nil
			else
				return
			end
		else
			local values, mode, match_index = evaluate_edit(pattern, step), step.mode, nil
			local match = match_by_object[object]
			if bound_values and match then match_index = find_value_index(bound_values, match) end
			local inherited_binding = match and match.binding or "weak"
			if bound_values and match_index and mode == "assign" then
				match_by_object[object] = insert_values(bound_values, match_index + 1, values, object, inherited_binding) and values[1] or nil
				table.remove(bound_values, match_index)
			elseif bound_values and match_index and mode == "prepend" then
				insert_values(bound_values, match_index, values, object, inherited_binding)
			elseif bound_values and match_index and mode == "append" then
				insert_values(bound_values, match_index + 1, values, object, inherited_binding)
			elseif bound_values and match_index and mode == "delete" then
				table.remove(bound_values, match_index)
				match_by_object[object] = nil
			else
				edit_whole_list(pattern, step, values)
				if mode == "assign" or mode == "assign_replace" then match_by_object[object] = nil end
			end
			if bound_values and #bound_values == 0 then pattern[object] = nil end
		end
	end
end

-- Configuration --------------------------------------------------------

-- Applies the pattern rules and aliases in the order of the configuration. The given values have a strong binding. Returns the values by
-- object, with languages as tags, and the binding of each value ("strong" or "weak").
--
-- Unlike FcConfigSubstitute, this neither adds the languages of the locale to `lang` nor sets `prgname`. The caller has to add those to the
-- properties.
function Config:substitute_pattern(properties)
	--: is(properties, FontProperties)
	--: returns(Map(String, List(ExportedValue)), Map(String, List(String)))
	local substituted_pattern = create_pattern(properties)
	for _, rule in ipairs(self.rules) do apply_rule(substituted_pattern, rule) end
	local exported_pattern, bindings_by_object = {}, {}
	--: is(exported_pattern, Map(String, List(ExportedValue)))
	--: is(bindings_by_object, Map(String, List(String)))
	for object, bound_values in pairs(substituted_pattern) do
		local exported_values, value_bindings = {}, {}
		for index, bound_value in ipairs(bound_values) do exported_values[index], value_bindings[index] = export_value(bound_value.value), bound_value.binding end
		exported_pattern[object], bindings_by_object[object] = exported_values, value_bindings
	end
	return exported_pattern, bindings_by_object
end

-- Returns whether the glob matches the text, both from the given positions on.
local function does_glob_match(glob, text, glob_position, text_position)
	--: is(glob, String)
	--: is(text, String)
	--: is(glob_position, Number); is(text_position, Number)
	--: returns(Boolean)
	while glob_position <= #glob do
		local glob_character = glob:sub(glob_position, glob_position)
		if glob_character == "*" then
			for next_text_position = text_position, #text + 1 do
				if does_glob_match(glob, text, glob_position + 1, next_text_position) then return true end
			end
			return false
		elseif glob_character == "?" then
			if text_position > #text then return false end
		elseif text:sub(text_position, text_position) ~= glob_character then
			return false
		end
		glob_position, text_position = glob_position + 1, text_position + 1
	end
	return text_position > #text
end

local function does_any_glob_match(globs, text)
	--: is(globs, List(String))
	--: returns(Boolean)
	for _, glob in ipairs(globs) do
		if does_glob_match(glob, text, 1, 1) then return true end
	end
	return false
end

-- FcConfigAcceptFilename: Returns whether <selectfont> accepts the path of a font file or directory. <acceptfont> is stronger than
-- <rejectfont>.
function Config:accepts_path(file_path)
	--: is(file_path, String)
	--: returns(Boolean)
	return does_any_glob_match(self.accept_filter.globs, file_path) or not does_any_glob_match(self.reject_filter.globs, file_path)
end

local function is_any_value_listed(values, value)
	--: is(values, List(BoundValue))
	--: returns(Boolean)
	for _, bound_value in ipairs(values) do
		if compare_values(bound_value.value, "listing", value, true) then return true end
	end
	return false
end

-- FcListPatternMatchAny: Returns whether each value of the selector matches one of the font's values for that object.
local function does_selector_match(font_selector, font)
	--: is(font_selector, FontSelector)
	--: is(font, ValuesByObject)
	--: returns(Boolean)
	for object, values_to_match in pairs(font_selector) do
		if object ~= "namelang" then
			local values = font[object]
			if not values then return false end
			for _, value in ipairs(values_to_match) do
				if not is_any_value_listed(values, value) then return false end
			end
		end
	end
	return true
end

local function does_any_selector_match(font_selectors, font)
	--: is(font_selectors, List(FontSelector))
	--: returns(Boolean)
	for _, font_selector in ipairs(font_selectors) do
		if does_selector_match(font_selector, font) then return true end
	end
	return false
end

-- Returns whether <selectfont> accepts a font: its `file` by the globs, and all properties by the patterns. In both, <acceptfont> is
-- stronger than <rejectfont>.
function Config:accepts_font(properties)
	--: is(properties, FontProperties)
	--: returns(Boolean)
	if type(properties.file) == "string" and not self:accepts_path(properties.file) then return false end
	local font = create_pattern(properties)
	return does_any_selector_match(self.accept_filter.font_selectors, font) or not does_any_selector_match(self.reject_filter.font_selectors, font)
end

-- Loads the same configuration as libfontconfig: $FONTCONFIG_FILE, or else fonts.conf. Searches for a relative name in the directories of
-- $FONTCONFIG_PATH and then in default_directory, which is /etc/fonts in usual builds of fontconfig. cwd: The working directory.
--
-- Returns nil and an error message if there is no configuration file. Otherwise, a configuration:
--   directories: Absolute paths of the font directories, in order.
--   as_path_by_directory: From <remap-dir>.
--   loaded_paths: The files and directories that were read, in order.
--   missing_paths: Paths that don't exist, but would change the configuration if they did.
--   errors: What libfontconfig treats as fatal, such as a missing file that is required, or a malformed one. libfontconfig then uses its
--     built-in configuration instead.
--   warnings: Invalid elements, which are ignored as in fontconfig.
function M.load_configuration(options)
	--: Options = { getenv = Function({ String }, { Optional(String) }), files = FileAccess, cwd = Optional(String), default_directory = String }
	--: is_data_type(Options)
	--: is(options, Options)
	--: returns(Config, Nil)
	--: returns(Nil, String)
	-- rules: Those for the target "pattern".
	local rules, accept_filter, reject_filter = {}, { globs = {}, font_selectors = {} }, { globs = {}, font_selectors = {} }
	--: is(rules, List(Rule))
	--: is(accept_filter, FontFilter)
	--: is(reject_filter, FontFilter)
	local configuration = setmetatable({
		directories = {}, as_path_by_directory = {}, loaded_paths = {}, missing_paths = {}, errors = {}, warnings = {},
		rules = rules, accept_filter = accept_filter, reject_filter = reject_filter,
	}, Config)
	local loader = setmetatable({
		getenv = options.getenv, files = options.files, cwd = options.cwd, default_directory = options.default_directory,
		is_loaded = {}, configuration = configuration,
	}, Loader)
	local main_file_path, missing_paths = loader:find_configuration_file("")
	if not main_file_path then
		return nil, "no fontconfig configuration file (looked for " .. table.concat(missing_paths, ", ") .. ")"
	end
	loader:load_configuration("", true)
	return configuration
end

M.FileAccess = FileAccess

return M
