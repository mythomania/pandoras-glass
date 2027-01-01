-- Matches paths with the patterns of .gitignore files (gitignore(5)).
local M = {}

-- discriminator: "text": exactly byte_value. "any": one character ("?"). "many": any text ("*"). "set": one character in one of the ranges,
--   or in none of them if is_negated.
--: NameToken = { discriminator = String, byte_value = Number, is_negated = Boolean, ranges = List(List(Number)) }
-- tokens: nil for "**".
-- name: The text, if it contains no wildcards.
--: PathSegment = { tokens = Optional(List(NameToken)), name = Optional(String) }
-- is_negated: The rule begins with "!", so what it matches isn't ignored.
-- matches_whole_path: The rule contains a slash that isn't at its end. Otherwise it applies to the name in any folder.
--: IgnoreRule = { segments = List(PathSegment), is_negated = Boolean, is_only_for_folders = Boolean, matches_whole_path = Boolean }
--: Rules = List(IgnoreRule)

local function parse_segment(text)
	--: is(text, String)
	--: returns(PathSegment)
	if text == "**" then return { tokens = nil, name = nil } end
	local tokens, position, has_no_wildcards = {}, 1, true --: is(tokens, List(NameToken))
	local function add(discriminator, byte_value, is_negated, ranges)
		--: is(discriminator, String); is(byte_value, Number); is(is_negated, Boolean); is(ranges, List(List(Number)))
		--: returns()
		tokens[#tokens + 1] = { discriminator = discriminator, byte_value = byte_value, is_negated = is_negated, ranges = ranges }
	end
	while position <= #text do
		local character = text:sub(position, position)
		local character_set = character == "[" and text:match("^%[([!^]?%]?[^%]]*)%]", position) or nil
		if character == "*" then
			has_no_wildcards = false
			local last_token = tokens[#tokens]
			if not last_token or last_token.discriminator ~= "many" then add("many", 0, false, {}) end
		elseif character == "?" then
			has_no_wildcards = false
			add("any", 0, false, {})
		elseif type(character_set) == "string" and character_set:find("[^!^]") then
			has_no_wildcards = false
			position = position + #character_set + 1
			local is_negated, ranges = character_set:find("^[!^]") ~= nil, {} --: is(ranges, List(List(Number)))
			if is_negated then character_set = character_set:sub(2) end
			local index = 1
			while index <= #character_set do
				local first_byte = character_set:byte(index) or 0
				local last_byte = first_byte
				if character_set:sub(index + 1, index + 1) == "-" and index + 2 <= #character_set then last_byte, index = character_set:byte(index + 2) or 0, index + 2 end
				ranges[#ranges + 1] = { first_byte, last_byte }
				index = index + 1
			end
			add("set", 0, is_negated, ranges)
		else
			if character == "\\" and position < #text then position = position + 1 end
			add("text", text:byte(position) or 0, false, {})
		end
		position = position + 1
	end
	local name = {} --: is(name, List(String))
	if has_no_wildcards then for index, token in ipairs(tokens) do name[index] = string.char(token.byte_value) end end
	return { tokens = tokens, name = has_no_wildcards and table.concat(name) or nil }
end

local function parse_rule(line)
	--: is(line, String)
	--: returns(Optional(IgnoreRule))
	local is_not = line:sub(1, 1) == "!"
	if is_not then line = line:sub(2) end
	local is_for_folders = line:sub(-1) == "/"
	if is_for_folders then line = line:gsub("/+$", "") end
	if line == "" then return nil end
	local is_whole = line:find("/", 1, true) ~= nil
	local segments = {} --: is(segments, List(PathSegment))
	for segment_text in line:gmatch("[^/]+") do segments[#segments + 1] = parse_segment(segment_text) end
	return { segments = segments, is_negated = is_not, is_only_for_folders = is_for_folders, matches_whole_path = is_whole }
end

-- Parses a .gitignore file.
function M.parse(text)
	--: is(text, String)
	--: returns(Rules)
	local rules = {} --: is(rules, Rules)
	for line in text:gmatch("[^\r\n]+") do
		if line:sub(1, 1) ~= "#" then
			-- Spaces at the end count only after a backslash.
			local rule = parse_rule((line:gsub("([^\\ ]) +$", "%1")))
			if rule then rules[#rules + 1] = rule end
		end
	end
	return rules
end

-- Braces multiply, so a short text could become very many rules.
local MAX_COMMA_SEPARATED_RULES = 200

-- Parses rules that a user typed, separated by commas. {a,b} stands for either.
function M.parse_comma_separated(text)
	--: is(text, String)
	--: returns(Rules)
	local rule_texts, brace_depth, start_position = {}, 0, 1 --: is(rule_texts, List(String))
	for position = 1, #text + 1 do
		local character = text:sub(position, position)
		if character == "{" then brace_depth = brace_depth + 1 elseif character == "}" then brace_depth = math.max(0, brace_depth - 1)
		elseif position > #text or character == "," and brace_depth == 0 then
			rule_texts[#rule_texts + 1] = text:sub(start_position, position - 1):match("^%s*(.-)%s*$")
			start_position = position + 1
		end
	end
	local rules, index = {}, 1 --: is(rules, Rules)
	while index <= #rule_texts and #rule_texts < MAX_COMMA_SEPARATED_RULES do
		local rule_text = rule_texts[index] or ""
		local prefix, alternatives, suffix = rule_text:match("^(.-){([^{}]*)}(.*)$")
		if type(prefix) == "string" and type(alternatives) == "string" and type(suffix) == "string" then
			for alternative in (alternatives .. ","):gmatch("([^,]*),") do rule_texts[#rule_texts + 1] = prefix .. alternative .. suffix end
		else
			local rule = parse_rule((rule_text:gsub("^%./", "/")))
			if rule then rules[#rules + 1] = rule end
		end
		index = index + 1
	end
	return rules
end

-- Only goes back to the last "*", which is sufficient and keeps the time short.
local function matches_tokens(tokens, name)
	--: is(tokens, List(NameToken)); is(name, String)
	--: returns(Boolean)
	local position, index, wildcard_index, wildcard_position = 1, 1, nil, 1 --: is(wildcard_index, Optional(Number))
	while position <= #name do
		local token, byte_value, matched_byte_count = tokens[index], name:byte(position) or 0, 0
		if token and token.discriminator == "many" then
			wildcard_index, wildcard_position, index = index, position, index + 1
		else
			if token and token.discriminator == "text" then matched_byte_count = token.byte_value == byte_value and 1 or 0
			elseif token then
				matched_byte_count = #(name:match("^[\192-\255]?[\128-\191]*", position) or "")
				if matched_byte_count == 0 then matched_byte_count = 1 end
				if token.discriminator == "set" then
					local is_in_set = false
					for _, range in ipairs(token.ranges) do if byte_value >= (range[1] or 0) and byte_value <= (range[2] or 0) then is_in_set = true end end
					if is_in_set == token.is_negated then matched_byte_count = 0 end
				end
			end
			if matched_byte_count > 0 then position, index = position + matched_byte_count, index + 1
			elseif wildcard_index then
				wildcard_position = wildcard_position + 1
				position, index = wildcard_position, wildcard_index + 1
			else return false end
		end
	end
	local last_token = tokens[index]
	while last_token and last_token.discriminator == "many" do
		index = index + 1
		last_token = tokens[index]
	end
	return last_token == nil
end
local function matches_segment(segment, name)
	--: is(segment, PathSegment); is(name, String)
	--: returns(Boolean)
	local tokens = segment.tokens
	if segment.name then return segment.name == name end
	return tokens ~= nil and matches_tokens(tokens, name)
end
-- Works like matches_tokens, for the names in a path and "**".
local function matches_segments(segments, names)
	--: is(segments, List(PathSegment)); is(names, List(String))
	--: returns(Boolean)
	local name_index, segment_index, wildcard_index, wildcard_position = 1, 1, nil, 1 --: is(wildcard_index, Optional(Number))
	while name_index <= #names do
		local segment = segments[segment_index]
		if segment and not segment.tokens then
			-- "**" at the end matches what is in the folder, but not the folder itself.
			if segment_index == #segments then return true end
			wildcard_index, wildcard_position, segment_index = segment_index, name_index, segment_index + 1
		elseif segment and matches_segment(segment, names[name_index] or "") then name_index, segment_index = name_index + 1, segment_index + 1
		elseif wildcard_index then
			wildcard_position = wildcard_position + 1
			name_index, segment_index = wildcard_position, wildcard_index + 1
		else return false end
	end
	return segment_index > #segments
end

-- Returns true if the path is ignored, false if a rule with "!" excludes it from that, or nil if no rule matches. The last matching rule
-- counts. path: Relative to the folder of the rules.
-- Doesn't check the parent folders, because callers don't enter folders that are ignored.
function M.match_path(rules, path, is_folder)
	--: is(rules, Rules); is(path, String); is(is_folder, Boolean)
	--: returns(Optional(Boolean))
	local name, known_names = path:match("[^/]*$") or path, nil --: is(known_names, Optional(List(String)))
	for rule_index = #rules, 1, -1 do
		local rule = rules[rule_index]
		if rule and (is_folder or not rule.is_only_for_folders) then
			local is_match, first_segment = false, rule.segments[1]
			if rule.matches_whole_path then
				local names = known_names or {} --: is(names, List(String))
				if not known_names then for name_in_path in path:gmatch("[^/]+") do names[#names + 1] = name_in_path end end
				known_names = names
				is_match = matches_segments(rule.segments, names)
			elseif first_segment then is_match = not first_segment.tokens or matches_segment(first_segment, name) end
			if is_match then return not rule.is_negated end
		end
	end
	return nil
end

-- Returns whether the path or one of its parent folders is ignored.
function M.is_path_or_ancestor_matched(rules, path, is_folder)
	--: is(rules, Rules); is(path, String); is(is_folder, Boolean)
	--: returns(Boolean)
	if M.match_path(rules, path, is_folder) then return true end
	for position in path:gmatch("()/") do if M.match_path(rules, path:sub(1, position - 1), true) then return true end end
	return false
end

return M
