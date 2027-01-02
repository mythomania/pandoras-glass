-- Parses CSS into tokens, rules and declarations as CSS Syntax 3 defines them. pages.properties and pages.selectors parse what is in them.
local utf8 = require("unicode.utf8")

local M = {}

-- A token of CSS Syntax 3.
-- token_type: "ident", "function" (including its "("), "at-keyword", "hash", "string", "url", "bad" (an unclosed string or URL), "number",
-- "percentage", "dimension", "whitespace", "cdo", "cdc", or for any other character, that character, such as ":", ";", ",", "(", "{" or
-- ">".
-- text: the value without quotes, "@", "#", "(" or "url(". Names of functions and at-keywords are in lowercase, other names as in the
-- source.
-- number, unit: of a number, percentage or dimension, otherwise 0 and "". unit is in lowercase. is_whole: the number has no decimal point
-- and no exponent.
-- start_byte: offset in the source, from 0.
--: Token = { token_type = String, text = String, number = Number, unit = String, start_byte = Number, is_whole = Boolean }
--: Declaration = { name = String, value_tokens = List(Token), is_important = Boolean, start_byte = Number }
--: StyleRule = { discriminator = "style_rule", prelude = List(Token), declarations = List(Declaration), rules = List(Rule), start_byte = Number }
-- name: without "@", in lowercase. declarations: those directly in its block, such as in @font-face.
--: AtRule = { discriminator = "at_rule", name = String, prelude = List(Token), rules = List(Rule), declarations = List(Declaration), has_block = Boolean, start_byte = Number }
--: Rule = OneOf(StyleRule, AtRule)

-- Returns the character that the escape at `position` (of the "\") stands for, and the position after it.
local function consume_escape(text, position)
	--: is(text, String); is(position, Number)
	--: returns(String, Number)
	local hex_digits, next_position = text:match("^\\(%x%x?%x?%x?%x?%x?)()", position)
	if type(hex_digits) == "string" and type(next_position) == "number" then
		local code_point = tonumber(hex_digits, 16) or 0
		if code_point == 0 or code_point > 0x10FFFF or code_point >= 0xD800 and code_point < 0xE000 then code_point = 0xFFFD end
		local position_after_whitespace = text:match("^\r\n()", next_position) or text:match("^%s()", next_position)
		return utf8.encode_code_point(code_point), type(position_after_whitespace) == "number" and position_after_whitespace or next_position
	end
	local character = text:match("^[%z\1-\127\194-\244][\128-\191]*", position + 1) or "\239\191\189"
	return character, position + 1 + math.max(1, #character)
end

-- Returns the ident sequence that starts at start_position, or nil if none does, and the position after it.
local function consume_name(text, start_position)
	--: is(text, String); is(start_position, Number)
	--: returns(Optional(String), Number)
	local parts, position = {}, start_position
	--: is(parts, List(String))
	while true do
		local plain_part, next_position = text:match("^([%w_%-\128-\255]+)()", position)
		if type(plain_part) == "string" and type(next_position) == "number" then
			parts[#parts + 1], position = plain_part, next_position
		elseif text:find("^\\[^\n\r\f]", position) then
			local character, position_after_escape = consume_escape(text, position)
			parts[#parts + 1], position = character, position_after_escape
		else break end
	end
	if position == start_position then return nil, start_position end
	return table.concat(parts), position
end

local function starts_identifier(text, position)
	--: is(text, String); is(position, Number)
	--: returns(Boolean)
	return text:find("^%-?[%a_\128-\255]", position) ~= nil or text:find("^%-%-", position) ~= nil or text:find("^%-?\\[^\n\r\f]", position) ~= nil
end

local WHITESPACE_PATTERN = "^[ \t\r\n\f]+()"

-- Splits a text into tokens. Comments are left out.
function M.tokenize(text)
	--: is(text, String)
	--: returns(List(Token))
	local tokens, position, byte_count = {}, 1, #text
	--: is(tokens, List(Token))
	local function add_token(token_type, value, next_position, number, unit, is_whole)
		--: is(token_type, String); is(value, String); is(next_position, Number); is(number, Optional(Number)); is(unit, Optional(String)); is(is_whole, Optional(Boolean))
		--: returns()
		tokens[#tokens + 1] = { token_type = token_type, text = value, number = number or 0, unit = unit or "", start_byte = position - 1, is_whole = is_whole or false }
		position = next_position
	end
	while position <= byte_count do
		local character = text:sub(position, position)
		local position_after_whitespace = text:match(WHITESPACE_PATTERN, position)
		if type(position_after_whitespace) == "number" then add_token("whitespace", " ", position_after_whitespace)
		elseif character == "/" and text:sub(position + 1, position + 1) == "*" then
			local _, comment_end = text:find("*/", position + 2, true)
			position = (comment_end or byte_count) + 1
		elseif character == '"' or character == "'" then
			local parts, end_position, token_type = {}, position + 1, "string"
			--: is(parts, List(String))
			while true do
				local plain_part, next_position = text:match("^([^\"'\\\n\r\f]+)()", end_position)
				if type(plain_part) == "string" and type(next_position) == "number" then parts[#parts + 1], end_position = plain_part, next_position end
				local current_character = text:sub(end_position, end_position)
				if current_character == "" then break
				elseif current_character == character then end_position = end_position + 1 break
				elseif current_character == "\\" then
					local position_after_newline = text:match("^\\\r\n()", end_position) or text:match("^\\[\n\r\f]()", end_position)
					if type(position_after_newline) == "number" then end_position = position_after_newline
					elseif end_position == byte_count then end_position = end_position + 1
					else
						local escaped_character, position_after_escape = consume_escape(text, end_position)
						parts[#parts + 1], end_position = escaped_character, position_after_escape
					end
				elseif current_character == '"' or current_character == "'" then parts[#parts + 1], end_position = current_character, end_position + 1
				else token_type = "bad" break end
			end
			add_token(token_type, table.concat(parts), end_position)
		elseif text:find("^[+-]?%.?%d", position) then
			local number_match, match_end = text:match("^([+-]?%d*%.%d+[eE][+-]?%d+)()", position)
			if not number_match then number_match, match_end = text:match("^([+-]?%d+[eE][+-]?%d+)()", position) end
			if not number_match then number_match, match_end = text:match("^([+-]?%d*%.%d+)()", position) end
			if not number_match then number_match, match_end = text:match("^([+-]?%d+)()", position) end
			local number_text, number_end = type(number_match) == "string" and number_match or "0", type(match_end) == "number" and match_end or position + 1
			local numeric_value, is_whole = tonumber((number_text:gsub("^%+", ""))) or 0, not number_text:find("[%.eE]")
			if text:sub(number_end, number_end) == "%" then add_token("percentage", number_text, number_end + 1, numeric_value, "%", is_whole)
			elseif starts_identifier(text, number_end) then
				local unit, next_position = consume_name(text, number_end)
				add_token("dimension", number_text, next_position, numeric_value, (unit or ""):lower(), is_whole)
			else add_token("number", number_text, number_end, numeric_value, "", is_whole) end
		elseif character == "#" and (text:find("^[%w_%-\128-\255]", position + 1) or text:find("^\\[^\n\r\f]", position + 1)) then
			local name, next_position = consume_name(text, position + 1)
			add_token("hash", name or "", next_position)
		elseif character == "@" and starts_identifier(text, position + 1) then
			local name, next_position = consume_name(text, position + 1)
			add_token("at-keyword", (name or ""):lower(), next_position)
		elseif text:sub(position, position + 3) == "<!--" then add_token("cdo", "", position + 4)
		elseif text:sub(position, position + 2) == "-->" then add_token("cdc", "", position + 3)
		elseif starts_identifier(text, position) then
			local name, next_position = consume_name(text, position)
			local name_text = name or ""
			if text:sub(next_position, next_position) ~= "(" then add_token("ident", name_text, next_position)
			elseif name_text:lower() == "url" and not text:find("^[ \t\r\n\f]*[\"']", next_position + 1) then
				local parts, end_position, token_type = {}, next_position + 1, "url"
				--: is(parts, List(String))
				local content_start = text:match(WHITESPACE_PATTERN, end_position)
				if type(content_start) == "number" then end_position = content_start end
				while true do
					local plain_part, position_after_part = text:match("^([^ \t\r\n\f\"'%(%)\\%c]+)()", end_position)
					if type(plain_part) == "string" and type(position_after_part) == "number" then parts[#parts + 1], end_position = plain_part, position_after_part end
					local current_character = text:sub(end_position, end_position)
					local position_after_url = text:match("^[ \t\r\n\f]*%)()", end_position)
					if type(position_after_url) == "number" then end_position = position_after_url break
					elseif current_character == "" or text:find("^[ \t\r\n\f]*$", end_position) then end_position = byte_count + 1 break
					elseif current_character == "\\" and text:find("^\\[^\n\r\f]", end_position) then
						local escaped_character, position_after_escape = consume_escape(text, end_position)
						parts[#parts + 1], end_position = escaped_character, position_after_escape
					else
						token_type = "bad"
						-- The remnants of a bad URL, up to its ")".
						while end_position <= byte_count and text:sub(end_position, end_position) ~= ")" do end_position = end_position + (text:sub(end_position, end_position) == "\\" and 2 or 1) end
						end_position = math.min(end_position, byte_count) + 1
						break
					end
				end
				add_token(token_type, table.concat(parts), end_position)
			else add_token("function", name_text:lower(), next_position + 1) end
		else add_token(character, character, position + 1) end
	end
	return tokens
end

local CLOSING_TOKEN_TYPES = { ["("] = ")", ["function"] = ")", ["["] = "]", ["{"] = "}" }
--: is(CLOSING_TOKEN_TYPES, Map(String, String))

-- Returns the position of the token that closes the block that opens at opening_position, or #tokens + 1 if none does.
local function find_closing_token(tokens, opening_position)
	--: is(tokens, List(Token)); is(opening_position, Number)
	--: returns(Number)
	local expected_closings, position = {}, opening_position
	--: is(expected_closings, List(String))
	while position <= #tokens do
		local token = tokens[position]
		local token_type = token and token.token_type or ""
		if CLOSING_TOKEN_TYPES[token_type] then expected_closings[#expected_closings + 1] = CLOSING_TOKEN_TYPES[token_type] or ""
		elseif token_type == expected_closings[#expected_closings] then
			expected_closings[#expected_closings] = nil
			if #expected_closings == 0 then return position end
		end
		position = position + 1
	end
	return position
end

local function slice_tokens(tokens, first_position, last_position)
	--: is(tokens, List(Token)); is(first_position, Number); is(last_position, Number)
	--: returns(List(Token))
	local slice = {}
	--: is(slice, List(Token))
	for i = first_position, last_position do
		local token = tokens[i]
		if token then slice[#slice + 1] = token end
	end
	return slice
end

-- Returns the tokens inside the block or function that opens at opening_position, and the position after its closing token.
function M.get_block_contents(tokens, opening_position)
	--: is(tokens, List(Token)); is(opening_position, Number)
	--: returns(List(Token), Number)
	local closing_position = find_closing_token(tokens, opening_position)
	return slice_tokens(tokens, opening_position + 1, closing_position - 1), closing_position + 1
end

-- Removes whitespace tokens from both ends. Returns the same list if there are none.
function M.trim_whitespace(tokens)
	--: is(tokens, List(Token))
	--: returns(List(Token))
	local first_position, last_position = 1, #tokens
	local function is_whitespace(position)
		local token = tokens[position]
		return token ~= nil and token.token_type == "whitespace"
	end
	while is_whitespace(first_position) do first_position = first_position + 1 end
	while last_position >= first_position and is_whitespace(last_position) do last_position = last_position - 1 end
	if first_position == 1 and last_position == #tokens then return tokens end
	return slice_tokens(tokens, first_position, last_position)
end

-- Splits a list at each token of separator_type that isn't inside a block or function. Whitespace at both ends of each part is removed.
function M.split_tokens(tokens, separator_type)
	--: is(tokens, List(Token)); is(separator_type, String)
	--: returns(List(List(Token)))
	local slices, slice_start, position = {}, 1, 1
	--: is(slices, List(List(Token)))
	while position <= #tokens do
		local token = tokens[position]
		local token_type = token and token.token_type or ""
		if CLOSING_TOKEN_TYPES[token_type] then position = find_closing_token(tokens, position)
		elseif token_type == separator_type then
			slices[#slices + 1] = M.trim_whitespace(slice_tokens(tokens, slice_start, position - 1))
			slice_start = position + 1
		end
		position = position + 1
	end
	slices[#slices + 1] = M.trim_whitespace(slice_tokens(tokens, slice_start, #tokens))
	return slices
end

-- Writes tokens as text to show to people. Strings aren't escaped, so the result isn't always valid CSS.
function M.serialize_tokens(tokens)
	--: is(tokens, List(Token))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, token in ipairs(tokens) do
		local token_type = token.token_type
		parts[i] = token_type == "function" and token.text .. "(" or token_type == "at-keyword" and "@" .. token.text or token_type == "hash" and "#" .. token.text or token_type == "string" and '"' .. token.text .. '"'
			or token_type == "url" and "url(" .. token.text .. ")" or token_type == "percentage" and token.text .. "%" or token_type == "dimension" and token.text .. token.unit or token.text
	end
	return table.concat(parts)
end

-- Parses the tokens between two ";" as a declaration, or returns nil if they aren't one (CSS Syntax 3, 5.4.4).
local function parse_declaration(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(Declaration))
	tokens = M.trim_whitespace(tokens)
	local name_token = tokens[1]
	if not name_token or name_token.token_type ~= "ident" then return nil end
	local colon_position = 2
	local second_token = tokens[2]
	if second_token and second_token.token_type == "whitespace" then colon_position = 3 end
	local colon = tokens[colon_position]
	if not colon or colon.token_type ~= ":" then return nil end
	local value_tokens, is_important = M.trim_whitespace(slice_tokens(tokens, colon_position + 1, #tokens)), false
	local last_token = value_tokens[#value_tokens]
	if last_token and last_token.token_type == "ident" and last_token.text:lower() == "important" then
		local mark_position = #value_tokens - 1
		local mark = value_tokens[mark_position]
		if mark and mark.token_type == "whitespace" then
			mark_position = mark_position - 1
			mark = value_tokens[mark_position]
		end
		if mark and mark.token_type == "!" then value_tokens, is_important = M.trim_whitespace(slice_tokens(value_tokens, 1, mark_position - 1)), true end
	end
	local name = name_token.text
	if name:sub(1, 2) ~= "--" then name = name:lower() end
	return { name = name, value_tokens = value_tokens, is_important = is_important, start_byte = name_token.start_byte }
end

-- Parses the tokens inside the braces of a rule: its declarations and the rules nested in it.
local function parse_block_contents(tokens)
	--: is(tokens, List(Token))
	--: returns(List(Declaration), List(Rule))
	local declarations, rules, position = {}, {}, 1
	--: is(declarations, List(Declaration)); is(rules, List(Rule))
	while position <= #tokens do
		local first_token = tokens[position]
		local first_token_type = first_token and first_token.token_type or ""
		if first_token_type == "whitespace" or first_token_type == ";" then position = position + 1
		else
			local start_position, brace_position = position, nil
			--: is(brace_position, Optional(Number))
			local is_at_rule = first_token_type == "at-keyword"
			while position <= #tokens do
				local token = tokens[position]
				local token_type = token and token.token_type or ""
				if token_type == ";" then break end
				if token_type == "{" then brace_position = brace_position or position end
				if CLOSING_TOKEN_TYPES[token_type] then position = find_closing_token(tokens, position) end
				position = position + 1
				-- A rule ends after its block, a declaration only at ";".
				if token_type == "{" and (is_at_rule or not parse_declaration(slice_tokens(tokens, start_position, (brace_position or position) - 1))) then break end
			end
			local parsed_declaration = not is_at_rule and parse_declaration(slice_tokens(tokens, start_position, position - 1)) or nil
			if parsed_declaration and brace_position then
				-- "a:hover { ... }" looks like a declaration up to its brace. A value may only contain a block if it consists of that
				-- block.
				local first_value_token = parsed_declaration.value_tokens[1]
				if parsed_declaration.name:sub(1, 2) ~= "--" and not (first_value_token and first_value_token.token_type == "{") then parsed_declaration = nil end
			end
			if parsed_declaration then declarations[#declarations + 1] = parsed_declaration
			elseif brace_position and first_token then
				local prelude, block_tokens = M.trim_whitespace(slice_tokens(tokens, is_at_rule and start_position + 1 or start_position, brace_position - 1)), (M.get_block_contents(tokens, brace_position))
				position = find_closing_token(tokens, brace_position) + 1
				local inner_declarations, inner_rules = parse_block_contents(block_tokens)
				if is_at_rule then rules[#rules + 1] = { discriminator = "at_rule", name = first_token.text, prelude = prelude, rules = inner_rules, declarations = inner_declarations, has_block = true, start_byte = first_token.start_byte }
				else rules[#rules + 1] = { discriminator = "style_rule", prelude = prelude, declarations = inner_declarations, rules = inner_rules, start_byte = first_token.start_byte } end
			end
		end
	end
	return declarations, rules
end

function M.parse_style_attribute(text)
	--: is(text, String)
	--: returns(List(Declaration))
	local declarations = parse_block_contents(M.tokenize(text))
	return declarations
end

-- At-rules whose block contains rules instead of declarations.
local AT_RULES_WITH_RULES = { media = true, supports = true, layer = true, container = true, scope = true, ["starting-style"] = true, document = true, ["-moz-document"] = true }
--: is(AT_RULES_WITH_RULES, Map(String, Boolean))

local function parse_rules(tokens, is_top_level)
	--: is(tokens, List(Token)); is(is_top_level, Boolean)
	--: returns(List(Rule))
	local rules, position = {}, 1
	--: is(rules, List(Rule))
	while position <= #tokens do
		local first_token = tokens[position]
		local first_token_type = first_token and first_token.token_type or ""
		if first_token_type == "whitespace" or is_top_level and (first_token_type == "cdo" or first_token_type == "cdc") then position = position + 1
		else
			local start_position, brace_position, is_at_rule = position, nil, first_token_type == "at-keyword"
			--: is(brace_position, Optional(Number))
			while position <= #tokens and not brace_position do
				local token = tokens[position]
				local token_type = token and token.token_type or ""
				if token_type == "{" then brace_position = position
				elseif token_type == ";" and is_at_rule then break
				elseif CLOSING_TOKEN_TYPES[token_type] then position = find_closing_token(tokens, position) + 1
				else position = position + 1 end
			end
			if first_token and is_at_rule then
				local prelude = M.trim_whitespace(slice_tokens(tokens, start_position + 1, position - 1))
				local block_tokens = {}
				--: is(block_tokens, List(Token))
				if brace_position then block_tokens, position = M.get_block_contents(tokens, brace_position) else position = position + 1 end
				local declarations, inner_rules = {}, {}
				--: is(declarations, List(Declaration)); is(inner_rules, List(Rule))
				if brace_position and AT_RULES_WITH_RULES[first_token.text] then inner_rules = parse_rules(block_tokens, false) elseif brace_position then declarations, inner_rules = parse_block_contents(block_tokens) end
				rules[#rules + 1] = { discriminator = "at_rule", name = first_token.text, prelude = prelude, rules = inner_rules, declarations = declarations, has_block = brace_position ~= nil, start_byte = first_token.start_byte }
			elseif first_token and brace_position then
				local prelude = M.trim_whitespace(slice_tokens(tokens, start_position, brace_position - 1))
				local block_tokens, next_position = M.get_block_contents(tokens, brace_position)
				position = next_position
				local declarations, inner_rules = parse_block_contents(block_tokens)
				rules[#rules + 1] = { discriminator = "style_rule", prelude = prelude, declarations = declarations, rules = inner_rules, start_byte = first_token.start_byte }
			end
		end
	end
	return rules
end

-- Never fails: as CSS Syntax requires, invalid parts are ignored.
function M.parse_style_sheet(text)
	--: is(text, String)
	--: returns(List(Rule))
	return parse_rules(M.tokenize(text), true)
end

return M
