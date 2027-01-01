-- Reads XKB keymaps in the text format v1, as in wl_keyboard.keymap, and finds the keysyms of keys. Follows libxkbcommon (src/xkbcomp and
-- src/state.c). The names in parentheses are its functions.
--
-- Bit i of a modifier mask is the modifier with index i, as in libxkbcommon. The masks of wl_keyboard.modifiers can contain bits of virtual
-- modifiers, depending on the version of libxkbcommon that the compositor uses. Keymap:compute_effective_modifiers replaces these by their
-- mappings, except for canonical bits: the real modifiers and all bits that virtual modifiers are mapped to. A virtual modifier can be
-- mapped to its own bit, such as Hyper=0x4000 in xkeyboard-config.
--
-- A layout is what keymaps call a group.
local bit = require("bit")
local keysyms = require("input.keysyms")
local utf8 = require("unicode.utf8")

local band, bor, bnot, lshift = bit.band, bit.bor, bit.bnot, bit.lshift

local M = {}

local REAL_MODIFIER_NAMES = { "Shift", "Lock", "Control", "Mod1", "Mod2", "Mod3", "Mod4", "Mod5" }
local ALL_REAL_MODIFIERS = 0xff
local LOCK_MASK = 2
-- XKB_MAX_GROUPS in libxkbcommon.
local MAX_LAYOUTS = 32

-- Set when the keymap that is being parsed is invalid. Distinguishes this from errors in this module.
local parse_error_message = nil --: is(parse_error_message, Optional(String))
local function fail_parsing(error_message)
	--: is(error_message, String)
	parse_error_message = error_message
	error(error_message, 0)
end

-- The index of a modifier is its position in the list - 1.
--: Modifier = { name = String, mapping_mask = Number, is_real = Boolean }
-- declared_mask: As in the keymap, with virtual modifiers.
-- resolved_mask: With real modifiers instead. compute_derived_fields sets it, and resolves preserved_mask, too.
-- preserved_mask: The modifiers that aren't consumed.
--: KeyTypeEntry = { declared_mask = Number, resolved_mask = Number, level_index = Number, preserved_mask = Number }
--: KeyType = { declared_mask = Number, resolved_mask = Number, level_count = Number, entries = List(KeyTypeEntry) }
-- keysyms_by_level: Up to the last level that has keysyms. The key type can have more levels.
--: KeyLayout = { key_type = KeyType, keysyms_by_level = List(List(Number)), has_explicit_actions = Boolean }
-- out_of_range_policy: What happens if the effective layout is one that the key doesn't have: "wrap", "clamp" or "redirect", which uses
-- redirect_layout_index.
-- modifier_map_mask: The real modifiers that modifier_map gives the key.
--: KeymapKey = {
--:   keycode = Number, layouts = List(KeyLayout), out_of_range_policy = String, redirect_layout_index = Number, can_repeat = Boolean,
--:   has_explicit_repeat = Boolean, modifier_map_mask = Number, virtual_modifier_mask = Number, has_explicit_virtual_modifiers = Boolean,
--: }

-- defined_keys: The keys that a symbols section defines, sorted by keycode. keys_by_keycode also contains keys that only modifier_map
-- names.
local Keymap = {}
Keymap.__index = Keymap

-- Token types by lowercase keyword.
local KEYWORDS = {}
for _, keyword in ipairs({ "xkb_keymap", "xkb_keycodes", "xkb_types", "xkb_symbols", "xkb_compatibility", "xkb_geometry",
	"xkb_semantics", "xkb_layout", "include", "override", "augment", "replace", "alternate", "virtual_modifiers",
	"type", "interpret", "action", "key", "alias", "group", "modifier_map", "indicator", "shape", "keys", "row",
	"section", "overlay", "text", "outline", "solid", "logo", "virtual", "partial", "default", "hidden",
	"alphanumeric_keys", "modifier_keys", "keypad_keys", "function_keys", "alternate_group" }) do
	KEYWORDS[keyword] = keyword
end
for _, alias in ipairs({ "xkb_compatibility_map", "xkb_compat", "xkb_compat_map" }) do KEYWORDS[alias] = "xkb_compatibility" end
for _, alias in ipairs({ "modmap", "mod_map" }) do KEYWORDS[alias] = "modifier_map" end

local ESCAPES = { n = "\n", t = "\t", r = "\r", b = "\b", f = "\f", v = "\v", e = "\27", ["\\"] = "\\", ['"'] = '"' }

local function decode_string_literal(literal)
	--: is(literal, String)
	--: returns(String)
	local parts, position = {}, 1
	while position <= #literal do
		local character = literal:sub(position, position)
		if character ~= "\\" then
			local next_position = literal:find("\\", position, true) or #literal + 1
			parts[#parts + 1] = literal:sub(position, next_position - 1)
			position = next_position
		else
			local escaped_character = literal:sub(position + 1, position + 1)
			if ESCAPES[escaped_character] then
				parts[#parts + 1] = ESCAPES[escaped_character]
				position = position + 2
			elseif escaped_character == "u" then
				local _, close_position = literal:find("^{%x+}", position + 2)
				local code_point = close_position and tonumber(literal:sub(position + 3, close_position - 1), 16)
				if code_point and code_point > 0 and code_point <= 0x10ffff then parts[#parts + 1] = utf8.encode_code_point(code_point) end
				position = close_position and close_position + 1 or position + 2
			else
				-- Up to four octal digits, the value below 256 (scanner_oct).
				local _, last_position = literal:find("^[0-7][0-7]?[0-7]?[0-7]?", position + 1)
				local byte_value = last_position and tonumber(literal:sub(position + 1, last_position), 8)
				if byte_value and byte_value > 0 and byte_value < 256 then parts[#parts + 1] = string.char(byte_value) end
				position = last_position and last_position + 1 or position + 2
			end
		end
	end
	return table.concat(parts)
end

-- token_types: For each token, a punctuation character, a keyword, "str", "kname" (<name>), "int", "digit", "float" or "ident".
--: KeymapTokens = { token_types = List(String), texts = List(String) }

-- Returns the tokens, or nil and an error message.
local function tokenize(text)
	--: is(text, String)
	--: returns(Optional(KeymapTokens), Optional(String))
	local token_types, texts, token_count = {}, {}, 0
	local position, byte_count = 1, #text
	local find, sub, byte = string.find, string.sub, string.byte
	while true do
		local _, blank_end = find(text, "^[ \t\r\n\f\v]+", position)
		if blank_end then position = blank_end + 1 end
		if position > byte_count then return { token_types = token_types, texts = texts } end
		local first_byte = byte(text, position)
		if first_byte == 35 or (first_byte == 47 and byte(text, position + 1) == 47) then -- # or //
			position = (find(text, "\n", position, true) or byte_count) + 1
		elseif sub(text, position, position + 2) == "\226\128\142" or sub(text, position, position + 2) == "\226\128\143" then
			position = position + 3 -- U+200E, U+200F
		elseif first_byte == 34 then -- "
			local quote_position = nil
			local search_position = position + 1
			while not quote_position do
				local found_position = find(text, '[\\"\n]', search_position)
				if not found_position or byte(text, found_position) == 10 then return nil, "unterminated string literal" end
				if byte(text, found_position) == 34 then quote_position = found_position end
				search_position = found_position + 2
			end
			token_count = token_count + 1
			token_types[token_count], texts[token_count] = "str", decode_string_literal(sub(text, position + 1, quote_position - 1))
			position = quote_position + 1
		elseif first_byte == 60 then -- <
			local _, close_position = find(text, "^[!-=?-~]*>", position + 1)
			if not close_position then return nil, "unterminated key name literal" end
			token_count = token_count + 1
			token_types[token_count], texts[token_count] = "kname", sub(text, position + 1, close_position - 1)
			position = close_position + 1
		else
			local token_type = nil
			local _, last_position = find(text, "^[A-Za-z_][A-Za-z0-9_]*", position)
			if last_position then
				token_type = KEYWORDS[sub(text, position, last_position):lower()] or "ident"
			else
				_, last_position = find(text, "^0[xX]%x+", position)
				if not last_position then _, last_position = find(text, "^%d+%.?%d*", position) end
				if last_position then
					token_type = last_position == position and "digit" or find(sub(text, position, last_position), ".", 1, true) and "float" or "int"
				elseif find(text, "^[;{}=%[%]().,+%-*/!~]", position) then
					token_type, last_position = sub(text, position, position), position
				end
			end
			if not (token_type and last_position) then return nil, "unrecognized token at byte " .. position end
			token_count = token_count + 1
			token_types[token_count], texts[token_count] = token_type, sub(text, position, last_position)
			position = last_position + 1
		end
	end
end

-- has_action: Whether it has an action other than NoAction.
--: LevelContent = { keysyms = List(Number), has_action = Boolean }
-- default_target_field: The field that a list without a name sets: "symbols" or "actions".
--: LevelList = { default_target_field = String, levels = List(LevelContent) }
--: FunctionCall = { function_name = String, arguments = List(KeymapExpression) }
--: OperandPair = { left_operand = KeymapExpression, right_operand = KeymapExpression }
-- Has one of the fields, or none if it's an expression that no declaration can use.
-- is_reference: A name with an element or an index.
-- positive: +x. negative: -x. negated: !x. inverted: ~x.
--: KeymapExpression = {
--:   number = Optional(Number), boolean_value = Optional(Boolean), string_value = Optional(String), identifier_name = Optional(String),
--:   is_reference = Optional(Boolean), call = Optional(FunctionCall), sum = Optional(OperandPair), difference = Optional(OperandPair),
--:   positive = Optional(KeymapExpression), negative = Optional(KeymapExpression), negated = Optional(KeymapExpression),
--:   inverted = Optional(KeymapExpression), levels = Optional(LevelList),
--: }
-- element.field[index] = value. target_element and target_field are lowercase.
--: Assignment = { target_field = String, target_element = Optional(String), target_index_expression = Optional(KeymapExpression), value_expression = KeymapExpression }
--: VirtualModifierDeclaration = { name = String, mapping_expression = Optional(KeymapExpression) }
--: InterpretDeclaration = { keysym = Number, match_expression = Optional(KeymapExpression), assignments = List(Assignment) }
--: NamedBlock = { name = String, assignments = List(Assignment) }
-- A key, by name or by keysym. keysym: 0 if there is a key_name.
--: ModifierMapItem = { key_name = Optional(String), keysym = Number }
--: ModifierMapDeclaration = { modifier_name = String, items = List(ModifierMapItem) }
--: KeycodeDeclaration = { key_name = String, keycode_expression = KeymapExpression }
--: KeyAliasDeclaration = { alias = String, key_name = String }
-- Has one of the fields, or none if the declaration has no effect here.
--: KeymapDeclaration = {
--:   virtual_modifiers = Optional(List(VirtualModifierDeclaration)), interpret = Optional(InterpretDeclaration), key_type = Optional(NamedBlock),
--:   key = Optional(NamedBlock), modifier_map = Optional(ModifierMapDeclaration), keycode = Optional(KeycodeDeclaration),
--:   key_alias = Optional(KeyAliasDeclaration), assignment = Optional(Assignment),
--: }

local Parser = {}
Parser.__index = Parser

function Parser:peek_token_type() return self.token_types[self.position] or "eof" end
function Parser:peek_second_token_type() return self.token_types[self.position + 1] or "eof" end
function Parser:get_token_text() return self.texts[self.position] or "eof" end
function Parser:fail_at_token(error_message) fail_parsing(error_message .. " (token " .. self.position .. ": " .. self:get_token_text() .. ")") end
function Parser:take_token_type()
	local token_type = self:peek_token_type()
	self.position = self.position + 1
	return token_type
end
function Parser:take_token_text()
	local text = self:get_token_text()
	self.position = self.position + 1
	return text
end
function Parser:is_at(token_type) return self:peek_token_type() == token_type end
function Parser:accept_token(token_type)
	if not self:is_at(token_type) then return false end
	self.position = self.position + 1
	return true
end
-- Returns the text of the token.
function Parser:expect_token(token_type)
	if not self:is_at(token_type) then self:fail_at_token("expected " .. token_type) end
	return self:take_token_text()
end

-- Keywords that can also be names (FieldSpec in the grammar).
local ELEMENT_KEYWORDS = { action = true, interpret = true, type = true, key = true, group = true, modifier_map = true,
	indicator = true, shape = true, row = true, section = true, text = true, default = true }

function Parser:parse_field_name()
	local token_type = self:peek_token_type()
	if token_type ~= "ident" and not ELEMENT_KEYWORDS[token_type] then self:fail_at_token("expected a name") end
	return self:take_token_text()
end

-- Returns the element, the field and the index of element.field[index]. The element and the index are optional.
function Parser:parse_reference()
	--: returns(Optional(String), String, Optional(KeymapExpression))
	local element_name, field_name, index_expression = nil, self:parse_field_name(), nil
	if self:accept_token(".") then element_name, field_name = field_name, self:parse_field_name() end
	if self:accept_token("[") then
		index_expression = self:parse_expression()
		self:expect_token("]")
	end
	return element_name, field_name, index_expression
end

function Parser:parse_expression_list(closing_token_type)
	--: is(closing_token_type, String)
	--: returns(List(KeymapExpression))
	local expressions = {}
	if self:is_at(closing_token_type) then return expressions end
	repeat expressions[#expressions + 1] = self:parse_expression() until not self:accept_token(",")
	return expressions
end

function Parser:parse_term()
	--: returns(KeymapExpression)
	local token_type, text = self:peek_token_type(), self:get_token_text()
	if self:accept_token("-") then
		return { negative = self:parse_term() }
	elseif self:accept_token("+") then
		return { positive = self:parse_term() }
	elseif self:accept_token("!") then
		return { negated = self:parse_term() }
	elseif self:accept_token("~") then
		return { inverted = self:parse_term() }
	elseif token_type == "(" then
		self.position = self.position + 1
		local expression = self:parse_expression()
		self:expect_token(")")
		return expression
	elseif token_type == "{" then
		self.position = self.position + 1
		self:parse_expression_list("}")
		self:expect_token("}")
		return {}
	elseif token_type == "int" or token_type == "digit" then
		self.position = self.position + 1
		return { number = tonumber(text) }
	elseif token_type == "float" or token_type == "kname" then
		self.position = self.position + 1
		return {}
	elseif token_type == "str" then
		self.position = self.position + 1
		return { string_value = text }
	elseif (token_type == "ident" or ELEMENT_KEYWORDS[token_type]) and self:peek_second_token_type() == "(" then
		self.position = self.position + 2
		local arguments = self:parse_expression_list(")")
		self:expect_token(")")
		return { call = { function_name = text, arguments = arguments } }
	end
	local element_name, field_name, index_expression = self:parse_reference()
	if element_name or index_expression then return { is_reference = true } end
	return { identifier_name = field_name }
end

local PRECEDENCE = { ["+"] = 1, ["-"] = 1, ["*"] = 2, ["/"] = 2 }

function Parser:parse_binary_expression(min_precedence)
	--: is(min_precedence, Number)
	--: returns(KeymapExpression)
	local left_operand = self:parse_term()
	--: is(left_operand, KeymapExpression)
	while true do
		local token_type = self:peek_token_type()
		local precedence = PRECEDENCE[token_type]
		if not precedence or precedence < min_precedence then return left_operand end
		self.position = self.position + 1
		local operands = { left_operand = left_operand, right_operand = self:parse_binary_expression(precedence + 1) }
		--: is(operands, OperandPair)
		left_operand = { sum = token_type == "+" and operands or nil, difference = token_type == "-" and operands or nil }
	end
end

function Parser:parse_expression()
	--: returns(KeymapExpression)
	local expression = self:parse_binary_expression(1)
	if (expression.identifier_name or expression.is_reference) and self:accept_token("=") then
		self:parse_expression()
		return {}
	end
	return expression
end

-- Returns nil if the next token isn't a keysym (KeySymLit or STRING in the grammar). 0: NoSymbol, also for names that aren't known.
function Parser:parse_keysym()
	local token_type = self:peek_token_type()
	if token_type ~= "section" and token_type ~= "digit" and token_type ~= "int" and token_type ~= "str" and (token_type ~= "ident" or self:peek_second_token_type() == "(") then
		return nil
	end
	local text = self:take_token_text()
	if token_type == "section" then return 0xa7 end
	if token_type == "digit" then return text:byte() end
	if token_type == "int" then
		local keysym = tonumber(text)
		return keysym and keysym <= 0x1fffffff and keysym or 0
	end
	if token_type == "ident" then
		local name = text:lower()
		if name == "any" or name == "nosymbol" then return 0 end
		if name == "none" or name == "voidsymbol" then return 0xffffff end
		return keysyms.keysym_from_name(text) or 0
	end
	local characters = {}
	for character in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do characters[#characters + 1] = character end
	local character = characters[1]
	if not character or characters[2] then return 0 end
	local byte_count, code_point = #character, 0
	for byte_index, byte in ipairs({ character:byte(1, -1) }) do
		if byte_index > 1 then
			code_point = code_point * 64 + band(byte, 0x3f)
		else
			code_point = byte_count == 1 and byte or band(byte, lshift(1, 7 - byte_count) - 1)
		end
	end
	return keysyms.keysym_from_code_point(code_point) or 0
end

-- Adds a keysym or an action to the level. Returns whether it was an action.
function Parser:parse_level_part(level)
	--: is(level, LevelContent)
	--: returns(Boolean)
	local keysym = self:parse_keysym()
	if keysym then
		if keysym ~= 0 then level.keysyms[#level.keysyms + 1] = keysym end
		return false
	end
	local action = self:parse_term()
	if not action.call or action.call.function_name:lower() ~= "noaction" then level.has_action = true end
	return true
end

-- [ level, level... ], where a level is a keysym, a string, { keysyms }, an action, { actions } or {}.
function Parser:parse_level_list()
	--: returns(LevelList)
	self:expect_token("[")
	local levels, has_actions = {}, false
	--: is(levels, List(LevelContent))
	if not self:is_at("]") then
		repeat
			local level = { keysyms = {}, has_action = false }
			--: is(level, LevelContent)
			if not self:accept_token("{") then
				has_actions = self:parse_level_part(level) or has_actions
			elseif not self:accept_token("}") then
				repeat has_actions = self:parse_level_part(level) or has_actions until not self:accept_token(",")
				self:expect_token("}")
			end
			levels[#levels + 1] = level
		until not self:accept_token(",")
	end
	self:expect_token("]")
	return { default_target_field = has_actions and "actions" or "symbols", levels = levels }
end

-- Skips { ... }; including nested blocks.
function Parser:skip_block()
	local depth = 0
	repeat
		local token_type = self:take_token_type()
		if token_type == "{" then depth = depth + 1 elseif token_type == "}" then depth = depth - 1 elseif token_type == "eof" then
			self:fail_at_token("unexpected end")
		end
	until depth == 0
	self:accept_token(";")
end

-- Skips name = value;
function Parser:skip_assignment()
	self:parse_expression()
	self:expect_token("=")
	self:parse_expression()
	self:expect_token(";")
end

local MERGE_MODES = { include = true, augment = true, override = true, replace = true, alternate = true }
local IGNORED_DECLARATIONS = { shape = true, section = true, text = true, outline = true, solid = true, logo = true,
	overlay = true, row = true, keys = true }

function Parser:parse_declaration()
	--: returns(KeymapDeclaration)
	if MERGE_MODES[self:peek_token_type()] then
		self.position = self.position + 1
		if self:is_at("str") then self:fail_at_token("include statements are not supported") end
	end
	local token_type, second_token_type = self:peek_token_type(), self:peek_second_token_type()
	if token_type == "virtual_modifiers" then
		self.position = self.position + 1
		local declarations = {}
		--: is(declarations, List(VirtualModifierDeclaration))
		repeat
			declarations[#declarations + 1] = { name = self:parse_field_name(), mapping_expression = self:accept_token("=") and self:parse_expression() or nil }
		until not self:accept_token(",")
		self:expect_token(";")
		return { virtual_modifiers = declarations }
	elseif token_type == "interpret" and second_token_type ~= "." then
		self.position = self.position + 1
		local keysym = self:parse_keysym()
		if not keysym then self:fail_at_token("expected a keysym") end
		local match_expression = self:accept_token("+") and self:parse_expression() or nil
		return { interpret = { keysym = keysym, match_expression = match_expression, assignments = self:parse_assignment_block() } }
	elseif token_type == "type" and second_token_type == "str" then
		self.position = self.position + 1
		return { key_type = { name = self:expect_token("str"), assignments = self:parse_assignment_block() } }
	elseif token_type == "key" and second_token_type == "kname" then
		self.position = self.position + 1
		local name = self:expect_token("kname")
		self:expect_token("{")
		local assignments = {}
		if not self:is_at("}") then
			repeat assignments[#assignments + 1] = self:parse_key_assignment() until not self:accept_token(",")
		end
		self:expect_token("}")
		self:expect_token(";")
		return { key = { name = name, assignments = assignments } }
	elseif token_type == "modifier_map" then
		self.position = self.position + 1
		local modifier_name = self:parse_field_name()
		self:expect_token("{")
		local items = {}
		--: is(items, List(ModifierMapItem))
		repeat
			if self:is_at("kname") then
				items[#items + 1] = { key_name = self:take_token_text(), keysym = 0 }
			else
				local keysym = self:parse_keysym()
				if not keysym then self:fail_at_token("expected a key or keysym") end
				items[#items + 1] = { key_name = nil, keysym = keysym }
			end
		until not self:accept_token(",")
		self:expect_token("}")
		self:expect_token(";")
		return { modifier_map = { modifier_name = modifier_name, items = items } }
	elseif token_type == "group" and second_token_type ~= "." and second_token_type ~= "[" then
		self.position = self.position + 1
		self:skip_assignment()
		return {}
	elseif token_type == "indicator" and second_token_type == "str" then
		self.position = self.position + 2
		self:parse_assignment_block()
		return {}
	elseif (token_type == "indicator" and second_token_type ~= ".") or token_type == "virtual" then
		self.position = self.position + 1
		self:accept_token("indicator")
		self:skip_assignment()
		return {}
	elseif token_type == "kname" then
		local name = self:take_token_text()
		self:expect_token("=")
		local keycode_expression = self:parse_expression()
		self:expect_token(";")
		return { keycode = { key_name = name, keycode_expression = keycode_expression } }
	elseif token_type == "alias" then
		self.position = self.position + 1
		local name = self:expect_token("kname")
		self:expect_token("=")
		local key_name = self:expect_token("kname")
		self:expect_token(";")
		return { key_alias = { alias = name, key_name = key_name } }
	elseif IGNORED_DECLARATIONS[token_type] then
		self:skip_block()
		return {}
	end
	return { assignment = self:parse_assignment() }
end

function Parser:parse_assignment_target(default_value)
	--: is(default_value, Optional(KeymapExpression))
	--: returns(Assignment)
	local element_name, field_name, index_expression = self:parse_reference()
	return { target_element = element_name and element_name:lower(), target_field = field_name:lower(), target_index_expression = index_expression, value_expression = default_value or { boolean_value = true } }
end

-- name = value; or name; or !name;
function Parser:parse_assignment()
	if self:accept_token("!") then
		local assignment = self:parse_assignment_target({ boolean_value = false })
		self:expect_token(";")
		return assignment
	end
	local assignment = self:parse_assignment_target()
	if self:accept_token("=") then assignment.value_expression = self:parse_expression() end
	self:expect_token(";")
	return assignment
end

function Parser:parse_assignment_block()
	self:expect_token("{")
	local assignments = {}
	while not self:is_at("}") do assignments[#assignments + 1] = self:parse_assignment() end
	self:expect_token("}")
	self:expect_token(";")
	return assignments
end

function Parser:parse_key_assignment()
	--: returns(Assignment)
	if self:is_at("[") then
		local level_list = self:parse_level_list()
		return { target_element = nil, target_field = level_list.default_target_field, target_index_expression = nil, value_expression = { levels = level_list } }
	end
	if self:accept_token("!") then return self:parse_assignment_target({ boolean_value = false }) end
	local assignment = self:parse_assignment_target()
	if self:accept_token("=") then
		assignment.value_expression = self:is_at("[") and { levels = self:parse_level_list() } or self:parse_expression()
	end
	return assignment
end

local SECTION_KEYWORDS = { xkb_keycodes = true, xkb_types = true, xkb_compatibility = true, xkb_symbols = true,
	xkb_geometry = true }
local SECTION_FLAGS = { partial = true, default = true, hidden = true, alphanumeric_keys = true, modifier_keys = true,
	keypad_keys = true, function_keys = true, alternate_group = true }

-- Returns the declarations by the keyword of their section.
function Parser:parse_sections()
	while SECTION_FLAGS[self:peek_token_type()] do self.position = self.position + 1 end
	local token_type = self:take_token_type()
	if token_type ~= "xkb_keymap" and token_type ~= "xkb_semantics" and token_type ~= "xkb_layout" then self:fail_at_token("expected xkb_keymap") end
	self:accept_token("str")
	self:expect_token("{")
	local declarations_by_section = {}
	--: is(declarations_by_section, Map(String, List(KeymapDeclaration)))
	while not self:is_at("}") do
		while SECTION_FLAGS[self:peek_token_type()] do self.position = self.position + 1 end
		local section = self:take_token_type()
		if not SECTION_KEYWORDS[section] then self:fail_at_token("expected a section") end
		self:accept_token("str")
		if section == "xkb_geometry" then
			self:skip_block()
		else
			self:expect_token("{")
			local declarations = {}
			while not self:is_at("}") do declarations[#declarations + 1] = self:parse_declaration() end
			self:expect_token("}")
			self:expect_token(";")
			declarations_by_section[section] = declarations_by_section[section] or declarations
		end
	end
	self:expect_token("}")
	self:accept_token(";")
	return declarations_by_section
end

local function find_modifier_index(modifiers, name)
	--: is(modifiers, List(Modifier))
	--: is(name, String)
	--: returns(Optional(Number))
	for position, modifier in ipairs(modifiers) do
		if modifier.name == name then return position - 1 end
	end
	for position, modifier in ipairs(modifiers) do
		if modifier.is_real and modifier.name:lower() == name:lower() then return position - 1 end
	end
	return nil
end

local function evaluate_modifier_mask(expression, modifiers)
	--: is(expression, KeymapExpression)
	--: returns(Number)
	if expression.number then return expression.number end
	local name = expression.identifier_name
	if name then
		if name:lower() == "all" then return ALL_REAL_MODIFIERS end
		if name:lower() == "none" then return 0 end
		local modifier_index = find_modifier_index(modifiers, name)
		if not modifier_index then fail_parsing("unknown modifier " .. name) end
		return lshift(1, modifier_index)
	end
	local sum, difference = expression.sum, expression.difference
	if sum then return bor(evaluate_modifier_mask(sum.left_operand, modifiers), evaluate_modifier_mask(sum.right_operand, modifiers)) end
	if difference then return band(evaluate_modifier_mask(difference.left_operand, modifiers), bnot(evaluate_modifier_mask(difference.right_operand, modifiers))) end
	if expression.inverted then return bnot(evaluate_modifier_mask(expression.inverted, modifiers)) end
	fail_parsing("not a modifier mask")
end

local function evaluate_integer(expression)
	--: is(expression, KeymapExpression)
	if expression.number then return expression.number end
	if expression.negative then return -evaluate_integer(expression.negative) end
	if expression.positive then return evaluate_integer(expression.positive) end
	fail_parsing("expected a number")
end

local BOOLEANS = { ["true"] = true, yes = true, on = true, ["false"] = false, no = false, off = false }

local function evaluate_boolean(expression)
	--: is(expression, KeymapExpression)
	--: returns(Boolean)
	local boolean = expression.boolean_value
	if expression.identifier_name then boolean = BOOLEANS[expression.identifier_name:lower()] end
	if boolean ~= nil then return boolean end
	if expression.number then return expression.number ~= 0 end
	local negated_expression = expression.negated or expression.inverted
	if negated_expression then return not evaluate_boolean(negated_expression) end
	fail_parsing("expected a boolean")
end

-- Returns a number that is written as N or with a prefix, such as Group2 or Level3. The first one is 1.
local function evaluate_index(expression, prefix)
	--: is(expression, KeymapExpression)
	--: returns(Number)
	local digits = expression.identifier_name and expression.identifier_name:lower():match("^" .. prefix .. "(%d+)$")
	return digits and tonumber(digits) or evaluate_integer(expression)
end

local function create_real_modifiers()
	local modifiers = {}
	--: is(modifiers, List(Modifier))
	for i, name in ipairs(REAL_MODIFIER_NAMES) do modifiers[i] = { name = name, mapping_mask = lshift(1, i - 1), is_real = true } end
	return modifiers
end

local function declare_virtual_modifiers(modifiers, declarations)
	--: is(modifiers, List(Modifier))
	--: is(declarations, List(VirtualModifierDeclaration))
	--: returns()
	for _, declaration in ipairs(declarations) do
		local modifier_index = find_modifier_index(modifiers, declaration.name)
		local modifier = modifier_index and modifiers[modifier_index + 1]
		if modifier and modifier.is_real then fail_parsing("virtual modifier named like a real one: " .. declaration.name) end
		if not modifier then
			local new_modifier = { name = declaration.name, mapping_mask = 0, is_real = false }
			--: is(new_modifier, Modifier)
			local place = #modifiers + 1
			modifiers[place] = new_modifier
			modifier = modifiers[place]
		end
		if declaration.mapping_expression then modifier.mapping_mask = evaluate_modifier_mask(declaration.mapping_expression, modifiers) end
	end
end

local function map_keycodes_by_key_name(declarations)
	--: is(declarations, List(KeymapDeclaration))
	--: returns(Map(String, Number))
	local keycodes_by_key_name, keycodes_without_aliases = {}, {}
	for _, declaration in ipairs(declarations) do
		if declaration.keycode then keycodes_without_aliases[declaration.keycode.key_name] = evaluate_integer(declaration.keycode.keycode_expression) end
	end
	for _, declaration in ipairs(declarations) do
		if declaration.key_alias then keycodes_by_key_name[declaration.key_alias.alias] = keycodes_without_aliases[declaration.key_alias.key_name] end
	end
	for key_name, keycode in pairs(keycodes_without_aliases) do keycodes_by_key_name[key_name] = keycode end
	return keycodes_by_key_name
end

-- Returns the entries of a key type in the order in which its map and preserve fields first name their modifiers, and the number of levels.
local function read_type_entries(assignments, declared_mask, modifiers)
	--: is(assignments, List(Assignment))
	--: returns(List(KeyTypeEntry), Number)
	local level_index_by_mask, preserved_mask_by_mask, masks, level_count = {}, {}, {}, 1
	for _, assignment in ipairs(assignments) do
		if assignment.target_index_expression and (assignment.target_field == "map" or assignment.target_field == "preserve") then
			local mask = band(evaluate_modifier_mask(assignment.target_index_expression, modifiers), declared_mask)
			if not level_index_by_mask[mask] and not preserved_mask_by_mask[mask] then masks[#masks + 1] = mask end
			if assignment.target_field == "map" then
				local level_number = evaluate_index(assignment.value_expression, "level")
				level_index_by_mask[mask] = level_number - 1
				level_count = math.max(level_count, level_number)
			else
				preserved_mask_by_mask[mask] = band(evaluate_modifier_mask(assignment.value_expression, modifiers), mask)
			end
		end
	end
	local entries = {}
	--: is(entries, List(KeyTypeEntry))
	for _, mask in ipairs(masks) do
		local level_index = level_index_by_mask[mask]
		if level_index then
			entries[#entries + 1] = { declared_mask = mask, resolved_mask = 0, level_index = level_index, preserved_mask = preserved_mask_by_mask[mask] or 0 }
		end
	end
	return entries, level_count
end

-- default_key_type: For layouts whose key type isn't defined.
--: KeyTypes = { key_types = List(KeyType), key_types_by_name = Map(String, KeyType), default_key_type = KeyType }

local function read_key_types(modifiers, declarations)
	--: is(declarations, List(KeymapDeclaration))
	--: is(modifiers, List(Modifier))
	--: returns(KeyTypes)
	local key_types, key_types_by_name = {}, {}
	--: is(key_types, List(KeyType))
	--: is(key_types_by_name, Map(String, KeyType))
	for _, declaration in ipairs(declarations) do
		local type_block = declaration.key_type
		if declaration.virtual_modifiers then
			declare_virtual_modifiers(modifiers, declaration.virtual_modifiers)
		elseif type_block then
			local declared_mask = 0
			for _, assignment in ipairs(type_block.assignments) do
				if assignment.target_field == "modifiers" then declared_mask = evaluate_modifier_mask(assignment.value_expression, modifiers) end
			end
			local existing_key_type = key_types_by_name[type_block.name]
			--: is(existing_key_type, Optional(KeyType))
			local key_type = existing_key_type or { declared_mask = 0, resolved_mask = 0, level_count = 1, entries = {} }
			--: is(key_type, KeyType)
			key_type.declared_mask = declared_mask
			key_type.entries, key_type.level_count = read_type_entries(type_block.assignments, declared_mask, modifiers)
			if not existing_key_type then key_types[#key_types + 1], key_types_by_name[type_block.name] = key_type, key_type end
		end
	end
	local default_key_type = key_types[1] or { declared_mask = 0, resolved_mask = 0, level_count = 1, entries = {} }
	--: is(default_key_type, KeyType)
	if #key_types == 0 then
		key_types[1] = default_key_type
		key_types_by_name.ONE_LEVEL = default_key_type
	end
	return { key_types = key_types, key_types_by_name = key_types_by_name, default_key_type = default_key_type }
end

-- What a key gets because it has a keysym.
-- keysym: 0 means any.
-- match_operation: How modifier_mask is compared with the modifiers of the key: one of MATCH_OPERATIONS.
-- virtual_modifier_index: The modifier that the key gets.
-- is_level_one_only: Keysyms at other levels are matched as if the key had no modifiers, and don't give it a virtual modifier.
--: Interpretation = {
--:   keysym = Number, match_operation = String, modifier_mask = Number, virtual_modifier_index = Optional(Number), can_repeat = Boolean,
--:   is_level_one_only = Boolean,
--: }

-- The most specific first.
local MATCH_OPERATIONS = { "exactly", "allof", "noneof", "anyof", "anyofornone" }

local function read_match_condition(expression, modifiers)
	--: is(expression, Optional(KeymapExpression))
	if not expression then return "anyofornone", ALL_REAL_MODIFIERS end
	local call = expression.call
	if call then
		local mask_expression = call.arguments[1]
		for _, match_operation in ipairs(MATCH_OPERATIONS) do
			if match_operation == call.function_name:lower() and mask_expression and not call.arguments[2] then return match_operation, evaluate_modifier_mask(mask_expression, modifiers) end
		end
		fail_parsing("bad interpret predicate")
	end
	if expression.identifier_name and expression.identifier_name:lower() == "any" then return "anyof", ALL_REAL_MODIFIERS end
	return "exactly", evaluate_modifier_mask(expression, modifiers)
end

local function apply_interpretation_assignment(interpretation, assignment, modifiers)
	--: is(interpretation, Interpretation)
	--: is(assignment, Assignment)
	--: returns()
	local field_name, identifier = assignment.target_field, assignment.value_expression.identifier_name
	if field_name == "virtualmodifier" or field_name == "virtualmod" then
		local modifier_index = identifier and find_modifier_index(modifiers, identifier)
		if not modifier_index or modifier_index < 8 then fail_parsing("interpret virtual modifier must be virtual") end
		interpretation.virtual_modifier_index = modifier_index
	elseif field_name == "repeat" then
		interpretation.can_repeat = evaluate_boolean(assignment.value_expression)
	elseif field_name == "usemodmap" or field_name == "usemodmapmods" then
		local level_rule = identifier and identifier:lower()
		if level_rule == "levelone" or level_rule == "level1" then
			interpretation.is_level_one_only = true
		elseif level_rule == "anylevel" or level_rule == "any" then
			interpretation.is_level_one_only = false
		else
			fail_parsing("bad useModMapMods")
		end
	end
end

-- Returns the most specific interpretations first: the ones for a certain keysym before the ones for any keysym, each in the order of
-- MATCH_OPERATIONS, and then as in the keymap.
local function read_interpretations(modifiers, declarations)
	--: is(declarations, List(KeymapDeclaration))
	--: is(modifiers, List(Modifier))
	--: returns(List(Interpretation))
	local defaults, interpretations = { keysym = 0, match_operation = "", modifier_mask = 0, virtual_modifier_index = nil, can_repeat = false, is_level_one_only = false }, {}
	--: is(defaults, Interpretation)
	--: is(interpretations, List(Interpretation))
	for _, declaration in ipairs(declarations) do
		local interpret_declaration = declaration.interpret
		if declaration.virtual_modifiers then
			declare_virtual_modifiers(modifiers, declaration.virtual_modifiers)
		elseif declaration.assignment and declaration.assignment.target_element == "interpret" then
			apply_interpretation_assignment(defaults, declaration.assignment, modifiers)
		elseif interpret_declaration then
			local match_operation, modifier_mask = read_match_condition(interpret_declaration.match_expression, modifiers)
			local interpretation = { keysym = interpret_declaration.keysym, match_operation = match_operation, modifier_mask = modifier_mask, virtual_modifier_index = defaults.virtual_modifier_index, can_repeat = defaults.can_repeat,
				is_level_one_only = defaults.is_level_one_only }
			--: is(interpretation, Interpretation)
			for _, assignment in ipairs(interpret_declaration.assignments) do apply_interpretation_assignment(interpretation, assignment, modifiers) end
			local position = #interpretations + 1
			for existing_position, existing_interpretation in ipairs(interpretations) do
				if existing_interpretation.keysym == interpretation.keysym and existing_interpretation.modifier_mask == interpretation.modifier_mask and existing_interpretation.match_operation == interpretation.match_operation then position = existing_position end
			end
			interpretations[position] = interpretation
		end
	end
	local sorted_interpretations = {}
	for _, applies_to_any_keysym in ipairs({ false, true }) do
		for _, match_operation in ipairs(MATCH_OPERATIONS) do
			for _, interpretation in ipairs(interpretations) do
				if interpretation.match_operation == match_operation and (interpretation.keysym == 0) == applies_to_any_keysym then sorted_interpretations[#sorted_interpretations + 1] = interpretation end
			end
		end
	end
	return sorted_interpretations
end

-- Layouts and keys as in the symbols section, before key types and interpretations are applied.
--: LayoutDefinition = { key_type_name = Optional(String), keysym_levels = Optional(List(LevelContent)), action_levels = Optional(List(LevelContent)) }
--: KeyDefinition = {
--:   layouts = List(LayoutDefinition), default_key_type_name = Optional(String), virtual_modifier_mask = Optional(Number),
--:   can_repeat = Optional(Boolean), out_of_range_policy = String, redirect_layout_index = Number,
--: }

local function apply_key_assignment(key_definition, assignment, modifiers)
	--: is(key_definition, KeyDefinition)
	--: is(assignment, Assignment)
	--: returns()
	local field_name, value_expression = assignment.target_field, assignment.value_expression
	-- Without an index, returns the first layout for which is_defined returns false.
	local function get_layout_definition(is_defined)
		--: is(is_defined, Function({ LayoutDefinition }, { Boolean }))
		--: returns(LayoutDefinition)
		local layouts, layout_number = key_definition.layouts, 1
		if assignment.target_index_expression then
			layout_number = evaluate_index(assignment.target_index_expression, "group")
		else
			for position, layout in ipairs(layouts) do
				if layout_number == position and is_defined(layout) then layout_number = position + 1 end
			end
		end
		if layout_number < 1 or layout_number > MAX_LAYOUTS then fail_parsing("no group " .. layout_number) end
		for new_position = #layouts + 1, layout_number do layouts[new_position] = { key_type_name = nil, keysym_levels = nil, action_levels = nil } end
		return layouts[layout_number] or fail_parsing("no group " .. layout_number)
	end
	if field_name == "type" then
		if not value_expression.string_value then fail_parsing("key type must be a string") end
		if assignment.target_index_expression then
			get_layout_definition(function() return false end).key_type_name = value_expression.string_value
		else
			key_definition.default_key_type_name = value_expression.string_value
		end
	elseif field_name == "symbols" then
		local layout_definition = get_layout_definition(function(candidate) return candidate.keysym_levels ~= nil end)
		if layout_definition.keysym_levels then fail_parsing("symbols defined twice") end
		layout_definition.keysym_levels = value_expression.levels and value_expression.levels.levels or {}
	elseif field_name == "actions" then
		get_layout_definition(function(candidate) return candidate.action_levels ~= nil end).action_levels = value_expression.levels and value_expression.levels.levels or {}
	elseif field_name == "vmods" or field_name == "virtualmods" or field_name == "virtualmodifiers" then
		key_definition.virtual_modifier_mask = evaluate_modifier_mask(value_expression, modifiers)
	elseif field_name == "repeat" or field_name == "repeats" or field_name == "repeating" then
		if value_expression.identifier_name then
			key_definition.can_repeat = BOOLEANS[value_expression.identifier_name:lower()] -- nil for "default"
		else
			key_definition.can_repeat = value_expression.boolean_value or false
		end
	elseif field_name == "groupswrap" or field_name == "wrapgroups" then
		key_definition.out_of_range_policy = evaluate_boolean(value_expression) and "wrap" or "clamp"
	elseif field_name == "groupsclamp" or field_name == "clampgroups" then
		key_definition.out_of_range_policy = evaluate_boolean(value_expression) and "clamp" or "wrap"
	elseif field_name == "groupsredirect" or field_name == "redirectgroups" then
		key_definition.out_of_range_policy, key_definition.redirect_layout_index = "redirect", evaluate_index(value_expression, "group") - 1
	end
end

local function copy_key_definition(key_definition)
	--: is(key_definition, KeyDefinition)
	--: returns(KeyDefinition)
	local layouts = {}
	--: is(layouts, List(LayoutDefinition))
	for layout_number, layout in ipairs(key_definition.layouts) do layouts[layout_number] = { key_type_name = layout.key_type_name, keysym_levels = layout.keysym_levels, action_levels = layout.action_levels } end
	return { layouts = layouts, default_key_type_name = key_definition.default_key_type_name, virtual_modifier_mask = key_definition.virtual_modifier_mask, can_repeat = key_definition.can_repeat,
		out_of_range_policy = key_definition.out_of_range_policy, redirect_layout_index = key_definition.redirect_layout_index }
end

-- Doesn't count empty levels at the end.
local function count_used_levels(layout_definition)
	--: is(layout_definition, LayoutDefinition)
	--: returns(Number)
	local level_count = 0
	for level_number, level in ipairs(layout_definition.keysym_levels or {}) do
		if #level.keysyms > 0 then level_count = level_number end
	end
	for level_number, level in ipairs(layout_definition.action_levels or {}) do
		if level.has_action then level_count = math.max(level_count, level_number) end
	end
	return level_count
end

-- Returns the key type of a layout that doesn't name one (FindAutomaticType), or nil if it has too many levels.
local function find_automatic_type_name(keysyms_by_level)
	--: is(keysyms_by_level, List(List(Number)))
	local function get_first_keysym(level_number) return keysyms_by_level[level_number] and keysyms_by_level[level_number][1] or 0 end
	if #keysyms_by_level <= 1 then return "ONE_LEVEL" end
	local is_alphabetic = keysyms.is_lowercase(get_first_keysym(1)) and keysyms.is_uppercase_or_titlecase(get_first_keysym(2))
	local is_keypad = keysyms.is_keypad(get_first_keysym(1)) or keysyms.is_keypad(get_first_keysym(2))
	if #keysyms_by_level == 2 then return is_alphabetic and "ALPHABETIC" or is_keypad and "KEYPAD" or "TWO_LEVEL" end
	if #keysyms_by_level > 4 then return nil end
	if is_alphabetic then
		return keysyms.is_lowercase(get_first_keysym(3)) and keysyms.is_uppercase_or_titlecase(get_first_keysym(4)) and "FOUR_LEVEL_ALPHABETIC"
			or "FOUR_LEVEL_SEMIALPHABETIC"
	end
	return is_keypad and "FOUR_LEVEL_KEYPAD" or "FOUR_LEVEL"
end

local function create_key_layout(layout_definition, default_key_type_name, key_types)
	--: is(layout_definition, LayoutDefinition)
	--: is(key_types, KeyTypes)
	--: is(default_key_type_name, Optional(String))
	--: returns(KeyLayout)
	local defined_keysyms_by_level = {}
	for level_number = 1, count_used_levels(layout_definition) do
		local level = layout_definition.keysym_levels and layout_definition.keysym_levels[level_number]
		defined_keysyms_by_level[level_number] = level and level.keysyms or {}
	end
	local key_type_name = layout_definition.key_type_name or default_key_type_name or find_automatic_type_name(defined_keysyms_by_level)
	local key_type = key_type_name and key_types.key_types_by_name[key_type_name] or key_types.default_key_type
	local keysyms_by_level = {}
	for level_number = 1, math.min(key_type.level_count, #defined_keysyms_by_level) do keysyms_by_level[level_number] = defined_keysyms_by_level[level_number] end
	return { key_type = key_type, keysyms_by_level = keysyms_by_level, has_explicit_actions = layout_definition.action_levels ~= nil }
end

local function create_key(keycode, key_definition, key_types)
	--: is(key_definition, KeyDefinition)
	--: returns(KeymapKey)
	-- Empty layouts at the end are left out. Other empty ones are the same as the first layout.
	local layout_count = 0
	for layout_number, layout_definition in ipairs(key_definition.layouts) do
		if count_used_levels(layout_definition) > 0 or key_definition.default_key_type_name or layout_definition.key_type_name then layout_count = layout_number end
	end
	local layouts, first_layout_definition = {}, key_definition.layouts[1]
	--: is(layouts, List(KeyLayout))
	for layout_number, layout_definition in ipairs(key_definition.layouts) do
		local is_empty = not (layout_definition.keysym_levels or layout_definition.action_levels or layout_definition.key_type_name)
		if layout_number <= layout_count then layouts[layout_number] = create_key_layout(is_empty and first_layout_definition or layout_definition, key_definition.default_key_type_name, key_types) end
	end
	return { keycode = keycode, layouts = layouts, out_of_range_policy = key_definition.out_of_range_policy, redirect_layout_index = key_definition.redirect_layout_index,
		can_repeat = key_definition.can_repeat or false, has_explicit_repeat = key_definition.can_repeat ~= nil,
		modifier_map_mask = 0, virtual_modifier_mask = key_definition.virtual_modifier_mask or 0, has_explicit_virtual_modifiers = key_definition.virtual_modifier_mask ~= nil }
end

-- Returns keys_by_keycode and defined_keys of the keymap.
local function read_keys(modifiers, keycodes_by_key_name, key_types, declarations)
	--: is(keycodes_by_key_name, Map(String, Number))
	--: is(declarations, List(KeymapDeclaration))
	--: returns(Map(Number, KeymapKey), List(KeymapKey))
	local default_key_definition = { layouts = {}, default_key_type_name = nil, virtual_modifier_mask = nil, can_repeat = nil, out_of_range_policy = "wrap", redirect_layout_index = 0 }
	--: is(default_key_definition, KeyDefinition)
	local key_definitions_by_keycode = {}
	--: is(key_definitions_by_keycode, Map(Number, KeyDefinition))
	for _, declaration in ipairs(declarations) do
		local key_block = declaration.key
		if declaration.virtual_modifiers then
			declare_virtual_modifiers(modifiers, declaration.virtual_modifiers)
		elseif declaration.assignment and declaration.assignment.target_element == "key" then
			apply_key_assignment(default_key_definition, declaration.assignment, modifiers)
		elseif key_block then
			local key_definition = copy_key_definition(default_key_definition)
			--: is(key_definition, KeyDefinition)
			for _, assignment in ipairs(key_block.assignments) do apply_key_assignment(key_definition, assignment, modifiers) end
			local keycode = keycodes_by_key_name[key_block.name]
			if keycode then key_definitions_by_keycode[keycode] = key_definition end
		end
	end
	local keys_by_keycode, defined_keys = {}, {}
	--: is(keys_by_keycode, Map(Number, KeymapKey))
	--: is(defined_keys, List(KeymapKey))
	for keycode, key_definition in pairs(key_definitions_by_keycode) do
		local key = create_key(keycode, key_definition, key_types)
		--: is(key, KeymapKey)
		keys_by_keycode[keycode] = key
		defined_keys[#defined_keys + 1] = key
	end
	table.sort(defined_keys, function(key, other_key) return key.keycode < other_key.keycode end)
	return keys_by_keycode, defined_keys
end

local function apply_modifier_maps(keymap, keycodes_by_key_name, declarations)
	--: is(keymap, Keymap)
	--: is(keycodes_by_key_name, Map(String, Number))
	--: is(declarations, List(KeymapDeclaration))
	--: returns()
	for _, declaration in ipairs(declarations) do
		local modifier_map = declaration.modifier_map
		if modifier_map and modifier_map.modifier_name:lower() ~= "none" then
			local modifier_index = find_modifier_index(keymap.modifiers, modifier_map.modifier_name)
			if not modifier_index or modifier_index >= 8 then fail_parsing("modifier_map needs a real modifier: " .. modifier_map.modifier_name) end
			for _, item in ipairs(modifier_map.items) do
				local keycode = nil
				if item.key_name then
					keycode = keycodes_by_key_name[item.key_name]
				elseif item.keysym ~= 0 then
					keycode = keymap:find_keycode_by_keysym(item.keysym)
				end
				if keycode then
					local key = keymap.keys_by_keycode[keycode] or { keycode = keycode, layouts = {}, out_of_range_policy = "wrap", redirect_layout_index = 0, can_repeat = false,
						has_explicit_repeat = false, modifier_map_mask = 0, virtual_modifier_mask = 0, has_explicit_virtual_modifiers = false }
					--: is(key, KeymapKey)
					key.modifier_map_mask = bor(key.modifier_map_mask, lshift(1, modifier_index))
					keymap.keys_by_keycode[keycode] = key
				end
			end
		end
	end
end

-- Searches all keys at the first level of the first layout, then at the next level, and then in the next layout (FindKeyForSymbol).
function Keymap:find_keycode_by_keysym(keysym)
	--: is(keysym, Number)
	--: returns(Optional(Number))
	local layout_number = 1
	while true do
		local has_layout, level_number = false, 1
		while true do
			local has_level = false
			for _, key in ipairs(self.defined_keys) do
				local key_layout = key.layouts[layout_number]
				if key_layout then has_layout = true end
				local level_keysyms = key_layout and key_layout.keysyms_by_level[level_number]
				if level_keysyms then
					has_level = true
					for _, level_keysym in ipairs(level_keysyms) do
						if level_keysym == keysym then return key.keycode end
					end
				end
			end
			if not has_level then break end
			level_number = level_number + 1
		end
		if not has_layout then return nil end
		layout_number = layout_number + 1
	end
end

local function does_interpretation_match(interpretation, real_modifier_mask)
	--: is(interpretation, Interpretation)
	--: returns(Boolean)
	if interpretation.match_operation == "noneof" then return band(interpretation.modifier_mask, real_modifier_mask) == 0 end
	if interpretation.match_operation == "anyofornone" then return real_modifier_mask == 0 or band(interpretation.modifier_mask, real_modifier_mask) ~= 0 end
	if interpretation.match_operation == "anyof" then return band(interpretation.modifier_mask, real_modifier_mask) ~= 0 end
	if interpretation.match_operation == "allof" then return band(interpretation.modifier_mask, real_modifier_mask) == interpretation.modifier_mask end
	return interpretation.modifier_mask == real_modifier_mask
end

-- previous_interpretations: Of the keysyms before it at the same level. An interpretation for any keysym only applies to the first of them.
local function find_interpretation(interpretations, keysym, level_number, real_modifier_mask, previous_interpretations)
	--: is(interpretations, List(Interpretation))
	--: is(previous_interpretations, List(Interpretation))
	--: returns(Optional(Interpretation))
	for position, interpretation in ipairs(interpretations) do
		if (interpretation.keysym == keysym or interpretation.keysym == 0) and does_interpretation_match(interpretation, interpretation.is_level_one_only and level_number ~= 1 and 0 or real_modifier_mask) then
			if position > 1 and interpretation.keysym == 0 then
				for _, previous in ipairs(previous_interpretations) do
					if previous == interpretation then return nil end
				end
			end
			return interpretation
		end
	end
	return nil
end

-- See ApplyInterpsToKey.
local function apply_interpretations(key, interpretations)
	--: is(key, KeymapKey)
	--: returns()
	local virtual_modifier_mask = 0
	for layout_number, key_layout in ipairs(key.layouts) do
		for level_number, level_keysyms in ipairs(key_layout.has_explicit_actions and {} or key_layout.keysyms_by_level) do
			local is_first = layout_number == 1 and level_number == 1
			local level_interpretations = {}
			for _, keysym in ipairs(level_keysyms) do
				local interpretation = find_interpretation(interpretations, keysym, level_number, key.modifier_map_mask, level_interpretations)
				if interpretation then level_interpretations[#level_interpretations + 1] = interpretation end
				if is_first and not key.has_explicit_repeat and (not interpretation or interpretation.can_repeat) then key.can_repeat = true end
				if interpretation and interpretation.virtual_modifier_index and (is_first or not interpretation.is_level_one_only) then
					virtual_modifier_mask = bor(virtual_modifier_mask, lshift(1, interpretation.virtual_modifier_index))
				end
			end
		end
	end
	if not key.has_explicit_virtual_modifiers then key.virtual_modifier_mask = virtual_modifier_mask end
end

-- See UpdateDerivedKeymapFields.
local function compute_derived_fields(keymap, interpretations, key_types)
	--: is(keymap, Keymap)
	--: is(key_types, List(KeyType))
	--: returns()
	for _, key in ipairs(keymap.defined_keys) do apply_interpretations(key, interpretations) end
	for position, modifier in ipairs(keymap.modifiers) do
		if not modifier.is_real then
			for _, key in ipairs(keymap.defined_keys) do
				if band(key.virtual_modifier_mask, lshift(1, position - 1)) ~= 0 then modifier.mapping_mask = bor(modifier.mapping_mask, key.modifier_map_mask) end
			end
			keymap.canonical_mask = bor(keymap.canonical_mask, modifier.mapping_mask)
		end
	end
	for _, key_type in ipairs(key_types) do
		key_type.resolved_mask = keymap:resolve_virtual_modifiers(key_type.declared_mask)
		local active_entries = {}
		for _, entry in ipairs(key_type.entries) do
			if not keymap:has_unmapped_modifier(entry.declared_mask) then
				entry.resolved_mask, entry.preserved_mask = keymap:resolve_virtual_modifiers(entry.declared_mask), keymap:resolve_virtual_modifiers(entry.preserved_mask)
				active_entries[#active_entries + 1] = entry
			end
		end
		key_type.entries = active_entries
	end
	for _, key in ipairs(keymap.defined_keys) do keymap.layout_count = math.max(keymap.layout_count, #key.layouts) end
end

-- Replaces virtual modifiers by their mappings (mod_mask_get_effective). Keeps bits that belong to no modifier of the keymap.
function Keymap:resolve_virtual_modifiers(modifier_mask)
	--: is(modifier_mask, Number)
	--: returns(Number)
	local mask = bor(band(modifier_mask, ALL_REAL_MODIFIERS), self:get_virtual_modifier_mappings(modifier_mask))
	if #self.modifiers < 32 then mask = bor(mask, band(modifier_mask, bnot(lshift(1, #self.modifiers) - 1))) end
	return mask
end

function Keymap:get_virtual_modifier_mappings(modifier_mask)
	--: is(modifier_mask, Number)
	--: returns(Number)
	local mask = 0
	if band(modifier_mask, bnot(ALL_REAL_MODIFIERS)) == 0 then return mask end
	for position, modifier in ipairs(self.modifiers) do
		if not modifier.is_real and band(modifier_mask, lshift(1, position - 1)) ~= 0 then mask = bor(mask, modifier.mapping_mask) end
	end
	return mask
end

function Keymap:has_unmapped_modifier(modifier_mask)
	--: is(modifier_mask, Number)
	--: returns(Boolean)
	for position, modifier in ipairs(self.modifiers) do
		if modifier.mapping_mask == 0 and band(modifier_mask, lshift(1, position - 1)) ~= 0 then return true end
	end
	return false
end

-- See resolve_to_canonical_mods.
function Keymap:canonicalize_mask(modifier_mask)
	--: is(modifier_mask, Number)
	--: returns(Number)
	return bor(band(modifier_mask, self.canonical_mask), self:get_virtual_modifier_mappings(band(modifier_mask, bnot(self.canonical_mask))))
end

function Keymap:compute_effective_modifiers(depressed_mask, latched_mask, locked_mask)
	--: is(depressed_mask, Optional(Number)); is(latched_mask, Optional(Number)); is(locked_mask, Optional(Number))
	--: returns(Number)
	return bor(self:canonicalize_mask(depressed_mask or 0), self:canonicalize_mask(latched_mask or 0), self:canonicalize_mask(locked_mask or 0))
end

function Keymap:compute_effective_layout(layout_index)
	--: is(layout_index, Number)
	--: returns(Number)
	local layout_count = self.layout_count
	if layout_count == 0 then return 0 end
	return layout_index % layout_count
end

function Keymap:find_virtual_modifier_mapping(modifier_name)
	--: is(modifier_name, String)
	--: returns(Optional(Number))
	for _, modifier in ipairs(self.modifiers) do
		if not modifier.is_real and modifier.name == modifier_name then return modifier.mapping_mask end
	end
	return nil
end

-- Returns which of its layouts a key uses, from 1 (XkbWrapGroupIntoRange). The key must have at least one.
local function get_layout_number(key, layout_index)
	--: is(key, KeymapKey)
	--: returns(Number)
	local layout_count = #key.layouts
	if layout_index >= 0 and layout_index < layout_count then return layout_index + 1 end
	if key.out_of_range_policy == "redirect" then
		return (key.redirect_layout_index < layout_count and key.redirect_layout_index or 0) + 1
	elseif key.out_of_range_policy == "clamp" then
		return layout_index < 0 and 1 or layout_count
	end
	return layout_index % layout_count + 1
end

-- Returns the keysyms of a key (xkb_state_key_get_syms), the index of the level, from 0, and the number of the layout, from 1. The keysyms
-- are nil if there are none, and the others if the key has no layout. Caps Lock changes the keysyms to uppercase if the key type doesn't
-- use it itself.
function Keymap:find_keysyms(keycode, effective_modifier_mask, effective_layout_index)
	--: is(keycode, Number); is(effective_modifier_mask, Number); is(effective_layout_index, Number)
	--: returns(Optional(List(Number)), Optional(Number), Optional(Number))
	local key = self.keys_by_keycode[keycode]
	if not key or #key.layouts == 0 then return nil end
	local layout_number = get_layout_number(key, effective_layout_index)
	local key_layout = key.layouts[layout_number]
	if not key_layout then return nil end
	local key_type = key_layout.key_type
	local relevant_modifier_mask = band(effective_modifier_mask, key_type.resolved_mask)
	local level_index, preserved_mask = 0, 0
	for _, entry in ipairs(key_type.entries) do
		if entry.resolved_mask == relevant_modifier_mask then
			level_index, preserved_mask = entry.level_index, entry.preserved_mask
			break
		end
	end
	local level_keysyms = key_layout.keysyms_by_level[level_index + 1]
	if not level_keysyms or #level_keysyms == 0 then return nil, level_index, layout_number end
	local consumed_mask = band(key_type.resolved_mask, bnot(preserved_mask))
	if band(effective_modifier_mask, LOCK_MASK) ~= 0 and band(consumed_mask, LOCK_MASK) == 0 then
		local uppercase_keysyms = {}
		for position, keysym in ipairs(level_keysyms) do uppercase_keysyms[position] = keysyms.convert_to_uppercase(keysym) end
		level_keysyms = uppercase_keysyms
	end
	return level_keysyms, level_index, layout_number
end

-- Returns nil and an error message if the keymap is invalid.
function M.parse_keymap(keymap_text)
	--: is(keymap_text, String)
	--: returns(Optional(Keymap), Optional(String))
	local tokens, error_message = tokenize(keymap_text)
	if not tokens then return nil, error_message end
	parse_error_message = nil
	local is_success, keymap_or_error = pcall(function()
		local sections = setmetatable({ token_types = tokens.token_types, texts = tokens.texts, position = 1 }, Parser):parse_sections()
		local modifiers = create_real_modifiers()
		local keycodes_by_key_name = map_keycodes_by_key_name(sections.xkb_keycodes or {})
		local key_types = read_key_types(modifiers, sections.xkb_types or {})
		local interpretations = read_interpretations(modifiers, sections.xkb_compatibility or {})
		local keys_by_keycode, defined_keys = read_keys(modifiers, keycodes_by_key_name, key_types, sections.xkb_symbols or {})
		local keymap = setmetatable({ modifiers = modifiers, keys_by_keycode = keys_by_keycode, defined_keys = defined_keys, canonical_mask = ALL_REAL_MODIFIERS, layout_count = 0 }, Keymap)
		apply_modifier_maps(keymap, keycodes_by_key_name, sections.xkb_symbols or {})
		compute_derived_fields(keymap, interpretations, key_types.key_types)
		return keymap
	end)
	if is_success then return keymap_or_error end
	if parse_error_message then return nil, "xkb keymap: " .. parse_error_message end
	error(keymap_or_error, 0)
end

return M
