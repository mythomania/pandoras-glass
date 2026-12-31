-- Regular expressions for searching in texts. The time grows with the length of the text times the length of the expression, because a
-- choice that failed at a position isn't tried there again.
--
-- Supports, as in JavaScript: . [a-z] [^a-z] \d \D \w \W \s \S \b \B ^ $ | ( ) (?: ) * + ? {2} {2,} {2,5}, each quantifier also with ? for
-- as few as possible, \n \t \r \f \v \0 \x41 \u00e9 \u{e9}, and \ before a sign. ^ and $ match at each line, and . doesn't match line
-- breaks. \w matches all letters and digits, also beyond ASCII. Refuses (?= ), (?! ), (?<= ) and \1 with an error message.
local char, max, min = string.char, math.max, math.min
local utf8 = require("unicode.utf8")
local casing = require("pages.text_transform")

local M = {}

-- Returns the lowercase form of a single character. As a sigma alone isn't at the end of a word, Σ, σ and ς are the same.
local lowercase_by_character = { ["\207\130"] = "\207\131" } --: is(lowercase_by_character, Map(String, String))
local function get_lowercase_character(character)
	--: is(character, String)
	--: returns(String)
	local lowercase_character = lowercase_by_character[character]
	if lowercase_character then return lowercase_character end
	lowercase_character = casing.apply(character, "lowercase", nil, "")
	-- A character whose lowercase form has another length stays as it is, so that all offsets stay the same.
	if #lowercase_character ~= #character then lowercase_character = character end
	lowercase_by_character[character] = lowercase_character
	return lowercase_character
end

-- Limits, because each repetition is written out as instructions.
local MAX_REPEAT_COUNT, MAX_INSTRUCTION_COUNT = 1000, 20000

--: Span = { start_byte = Number, end_byte = Number }
-- groups: By the number of the group. nil for a group that isn't part of this match.
--: Match = { start_byte = Number, end_byte = Number, groups = Map(Number, Span) }
-- Both ends are included.
--: CodePointInterval = { first_code_point = Number, last_code_point = Number }
--: CharacterSet = { discriminator = "set", ranges = List(CodePointInterval), is_negated = Boolean }
--: Assertion = { discriminator = "at", assertion_sign = String }
--: Repetition = { discriminator = "several", inner_node = Node, min_count = Number, max_count = Number, is_lazy = Boolean }
--: Group = { discriminator = "group", inner_node = Node, group_number = Number }
--: Sequence = { discriminator = "row", sequence_nodes = List(Node) }
--: Alternation = { discriminator = "either", alternatives = List(Node) }
--: Node = OneOf(CharacterSet, Assertion, Repetition, Group, Sequence, Alternation)
-- discriminator:
--   "set": Matches one code point.
--   "at": Matches a position, by assertion_sign.
--   "split": Continues at first_target, and at second_target if that fails.
--   "save": Saves the start or the end of a group.
--   "jump": Continues at first_target.
--   "match": Ends the match.
--: Instruction = { discriminator = String, character_set = Optional(CharacterSet), assertion_sign = Optional(String), first_target = Number, second_target = Number }
-- find(text, start_byte, max_work): Returns the first match that begins at start_byte or later, or nil. The text has to come from
-- prepare_search_text; the offsets are the same in the original. max_work: About how many instructions it may run, or nil for no limit. If
-- it stops because of that, the second result is the offset to continue at. The third result is how many it ran. A single attempt is never
-- interrupted, but ends without a match after MAX_TRIED_CHOICES choices, such as how often something is repeated.
-- required_text: A text that is in every match, in lowercase if the expression ignores case. nil if none is known.
--: RegularExpression = { find = Function({ String, Number, Optional(Number) }, { Optional(Match), Optional(Number), Number }), required_text = Optional(String), group_count = Number }

-- Returns the text in the form that `find` needs. It has the same number of bytes.
function M.prepare_search_text(text, ignores_case)
	--: is(text, String); is(ignores_case, Boolean)
	--: returns(String)
	if not ignores_case then return text end
	text = text:lower()
	if not text:find("[\194-\244]") then return text end
	return (text:gsub("[\194-\244][\128-\191]+", get_lowercase_character))
end

local function create_interval(first_code_point, last_code_point)
	--: is(first_code_point, Number); is(last_code_point, Number)
	--: returns(CodePointInterval)
	return { first_code_point = first_code_point, last_code_point = last_code_point }
end
local DIGIT_INTERVALS, SPACE_INTERVALS = { create_interval(48, 57) }, { create_interval(9, 13), create_interval(32, 32), create_interval(160, 160), create_interval(0x1680, 0x1680), create_interval(0x2000, 0x200a), create_interval(0x2028, 0x2029), create_interval(0x202f, 0x202f), create_interval(0x205f, 0x205f), create_interval(0x3000, 0x3000), create_interval(0xfeff, 0xfeff) }
--: is(DIGIT_INTERVALS, List(CodePointInterval)); is(SPACE_INTERVALS, List(CodePointInterval))
-- Beyond ASCII, everything is a letter except for signs and spaces.
local WORD_INTERVALS = { create_interval(48, 57), create_interval(65, 90), create_interval(95, 95), create_interval(97, 122), create_interval(0xaa, 0xaa), create_interval(0xb5, 0xb5), create_interval(0xba, 0xba), create_interval(0xc0, 0xd6), create_interval(0xd8, 0xf6), create_interval(0xf8, 0x1fff), create_interval(0x2070, 0x209f), create_interval(0x2100, 0x214f), create_interval(0x2c00, 0x2dff), create_interval(0x3005, 0x3007), create_interval(0x3031, 0xfdff), create_interval(0xfe70, 0xfefe), create_interval(0xff10, 0xff19), create_interval(0xff21, 0xff3a), create_interval(0xff41, 0xff5a), create_interval(0xff66, 0xffdc), create_interval(0x10000, 0x1efff), create_interval(0x20000, 0x3ffff) }
--: is(WORD_INTERVALS, List(CodePointInterval))

local function invert_intervals(intervals)
	--: is(intervals, List(CodePointInterval))
	--: returns(List(CodePointInterval))
	local inverted_intervals, next_code_point = {}, 0 --: is(inverted_intervals, List(CodePointInterval))
	for _, one in ipairs(intervals) do
		if one.first_code_point > next_code_point then inverted_intervals[#inverted_intervals + 1] = create_interval(next_code_point, one.first_code_point - 1) end
		next_code_point = one.last_code_point + 1
	end
	inverted_intervals[#inverted_intervals + 1] = create_interval(next_code_point, 0x10ffff)
	return inverted_intervals
end

local function contains_code_point(intervals, code_point)
	--: is(intervals, List(CodePointInterval)); is(code_point, Number)
	--: returns(Boolean)
	for i = 1, #intervals do
		local interval = intervals[i]
		if interval and code_point >= interval.first_code_point and code_point <= interval.last_code_point then return true end
	end
	return false
end

-- Returns the code point at the position (from 1) and its number of bytes, or nil at the end of the text.
local function read_code_point(text, position)
	--: is(text, String); is(position, Number)
	--: returns(Optional(Number), Number)
	local first_byte = text:byte(position)
	if not first_byte then return nil, 0 end
	if first_byte < 0xc2 then return first_byte, 1 end
	local second_byte = text:byte(position + 1) or 0
	if first_byte < 0xe0 then return (first_byte - 0xc0) * 64 + second_byte - 128, 2 end
	local third_byte = text:byte(position + 2) or 0
	if first_byte < 0xf0 then return ((first_byte - 0xe0) * 64 + second_byte - 128) * 64 + third_byte - 128, 3 end
	return (((first_byte - 0xf0) * 64 + second_byte - 128) * 64 + third_byte - 128) * 64 + (text:byte(position + 3) or 0) - 128, 4
end

-- Returns whether a letter or digit begins at the position (from 1), or with is_before, ends before it.
local function is_word_character_at(text, position, is_before)
	--: is(text, String); is(position, Number); is(is_before, Boolean)
	--: returns(Boolean)
	if is_before then
		position = position - 1
		while position > 1 and (text:byte(position) or 0) >= 128 and (text:byte(position) or 0) < 192 do position = position - 1 end
		if position < 1 then return false end
	end
	local code_point = read_code_point(text, position)
	return code_point ~= nil and contains_code_point(WORD_INTERVALS, code_point)
end
-- Returns whether the offset (from 0) is not in the middle of a word.
function M.is_edge(text, offset)
	--: is(text, String); is(offset, Number)
	--: returns(Boolean)
	return not (is_word_character_at(text, offset + 1, true) and is_word_character_at(text, offset + 1, false))
end
-- Returns the offset (from 0) of the next character.
function M.get_next_character_offset(text, offset)
	--: is(text, String); is(offset, Number)
	--: returns(Number)
	local _, size = read_code_point(text, offset + 1)
	return offset + max(1, size)
end

local CHARACTER_CLASSES = { d = DIGIT_INTERVALS, s = SPACE_INTERVALS, w = WORD_INTERVALS, D = invert_intervals(DIGIT_INTERVALS), S = invert_intervals(SPACE_INTERVALS), W = invert_intervals(WORD_INTERVALS) } --: is(CHARACTER_CLASSES, Map(String, List(CodePointInterval)))
local CONTROL_ESCAPES = { n = 10, t = 9, r = 13, f = 12, v = 11, ["0"] = 0 } --: is(CONTROL_ESCAPES, Map(String, Number))

local function parse(source, ignores_case)
	--: is(source, String); is(ignores_case, Boolean)
	--: returns(Node, Number, Optional(String))
	local position, group_count, error_message = 1, 0, nil --: is(error_message, Optional(String))
	local function fail(message)
		--: is(message, String)
		--: returns()
		error_message = error_message or message
	end
	-- Returns the code point in the form that the prepared text has it in.
	local function to_lowercase_if_ignored(code_point)
		--: is(code_point, Number)
		--: returns(Number)
		if not ignores_case then return code_point end
		return (read_code_point(M.prepare_search_text(utf8.encode_code_point(code_point), true), 1)) or code_point
	end
	-- Parses what follows a backslash. Returns a character class, or nil and a code point.
	local function parse_escape()
		--: returns(Optional(List(CodePointInterval)), Number)
		local escape_sign = source:sub(position, position)
		if escape_sign == "" then fail("Trailing backslash.") return nil, 0 end
		position = position + 1
		local character_class = CHARACTER_CLASSES[escape_sign]
		if character_class then return character_class, 0 end
		if CONTROL_ESCAPES[escape_sign] then return nil, CONTROL_ESCAPES[escape_sign] end
		if escape_sign == "x" or escape_sign == "u" then
			local digits = source:match("^%x%x", position)
			if escape_sign == "u" then digits = source:match("^%x%x%x%x", position) end
			local braces = escape_sign == "u" and source:match("^{(%x+)}", position)
			if braces then position = position + #braces + 2 elseif digits then position = position + #digits else fail("Expected hexadecimal digits after \\" .. escape_sign .. ".") end
			return nil, min(tonumber(braces or digits or "0", 16) or 0, 0x10ffff)
		end
		if escape_sign:find("%d") then fail("Backreferences (\\" .. escape_sign .. ") aren't supported.") elseif escape_sign:find("%a") then fail("Unknown escape: \\" .. escape_sign) end
		local code_point, size = read_code_point(source, position - 1)
		position = position - 1 + max(1, size)
		return nil, code_point or 0
	end

	local function parse_character_set()
		--: returns(CharacterSet)
		local intervals, is_negated = {}, false --: is(intervals, List(CodePointInterval))
		if source:sub(position, position) == "^" then is_negated, position = true, position + 1 end
		local function parse_set_item()
			--: returns(Optional(List(CodePointInterval)), Number)
			if source:sub(position, position) == "\\" then
				position = position + 1
				-- In a character set, \b is a backspace, not a word boundary.
				if source:sub(position, position) == "b" then position = position + 1 return nil, 8 end
				return parse_escape()
			end
			local code_point, size = read_code_point(source, position)
			position = position + size
			return nil, code_point or 0
		end
		while not error_message do
			if position > #source then fail("Unclosed “[”.") break end
			if source:sub(position, position) == "]" then position = position + 1 break end
			local character_class, first_code_point = parse_set_item()
			if character_class then
				for _, one in ipairs(character_class) do intervals[#intervals + 1] = one end
			else
				local last_code_point = first_code_point
				if source:sub(position, position) == "-" and source:sub(position + 1, position + 1) ~= "]" and position < #source then
					position = position + 1
					local end_class, end_code_point = parse_set_item()
					if end_class or end_code_point < first_code_point then fail("Reversed range in “[…]”.") end
					last_code_point = end_code_point
				end
				intervals[#intervals + 1] = create_interval(first_code_point, last_code_point)
				if ignores_case then
					-- Adds the lowercase letters for A to Z, and those of all other characters one by one, unless the range has 1000 or
					-- more.
					if first_code_point <= 90 and last_code_point >= 65 then intervals[#intervals + 1] = create_interval(max(first_code_point, 65) + 32, min(last_code_point, 90) + 32) end
					if last_code_point >= 192 and last_code_point - first_code_point < 1000 then for point = max(first_code_point, 192), last_code_point do intervals[#intervals + 1] = create_interval(to_lowercase_if_ignored(point), to_lowercase_if_ignored(point)) end end
				end
			end
		end
		return { discriminator = "set", ranges = intervals, is_negated = is_negated }
	end

	local parse_alternation = nil --: is(parse_alternation, Optional(Function({}, { Node })))
	local function parse_atom()
		--: returns(Node)
		local character = source:sub(position, position)
		if character == "(" then
			position = position + 1
			local group_number = 0
			if source:sub(position, position + 1) == "?:" then position = position + 2
			elseif source:sub(position, position) == "?" then fail("“(" .. source:sub(position, position + 1) .. "” isn't supported.")
			else group_count = group_count + 1 group_number = group_count end
			local group_content = parse_alternation and parse_alternation() or { discriminator = "row", sequence_nodes = {} } --: is(group_content, Node)
			if source:sub(position, position) ~= ")" then fail("Unclosed “(”.") end
			position = position + 1
			if group_number == 0 then return group_content end
			return { discriminator = "group", inner_node = group_content, group_number = group_number }
		elseif character == "[" then
			position = position + 1
			return parse_character_set()
		elseif character == "." then
			position = position + 1
			return { discriminator = "set", ranges = { create_interval(10, 10), create_interval(13, 13) }, is_negated = true }
		elseif character == "^" or character == "$" then
			position = position + 1
			return { discriminator = "at", assertion_sign = character }
		elseif character == "\\" then
			position = position + 1
			local word_boundary_sign = source:match("^[bB]", position)
			if word_boundary_sign then
				position = position + 1
				return { discriminator = "at", assertion_sign = word_boundary_sign }
			end
			local character_class, code_point = parse_escape()
			return { discriminator = "set", ranges = character_class or { create_interval(to_lowercase_if_ignored(code_point), to_lowercase_if_ignored(code_point)) }, is_negated = false }
		elseif character == "*" or character == "+" or character == "?" then
			fail("Nothing to repeat before “" .. character .. "”.")
		end
		local code_point, size = read_code_point(source, position)
		position = position + max(1, size)
		return { discriminator = "set", ranges = { create_interval(to_lowercase_if_ignored(code_point or 0), to_lowercase_if_ignored(code_point or 0)) }, is_negated = false }
	end
	local function parse_sequence()
		--: returns(Node)
		local nodes = {} --: is(nodes, List(Node))
		while position <= #source and not error_message and not source:find("^[|)]", position) do
			local node = parse_atom() --: is(node, Node)
			while not error_message do
				local quantifier, min_count, max_count = source:sub(position, position), nil, nil --: is(min_count, Optional(Number)); is(max_count, Optional(Number))
				if quantifier == "*" then min_count, max_count = 0, math.huge elseif quantifier == "+" then min_count, max_count = 1, math.huge elseif quantifier == "?" then min_count, max_count = 0, 1 end
				local quantifier_size = 1
				if quantifier == "{" then
					local braces, min_digits, comma, max_digits = source:match("^({(%d+)(,?)(%d*)})", position)
					if braces and min_digits then
						quantifier_size, min_count = #braces, tonumber(min_digits)
						max_count = comma == "" and min_count or max_digits ~= "" and tonumber(max_digits) or math.huge
						if (min_count or 0) > MAX_REPEAT_COUNT or max_count ~= math.huge and (max_count or 0) > MAX_REPEAT_COUNT then fail("A quantifier can repeat at most " .. MAX_REPEAT_COUNT .. " times.") end
						if (max_count or 0) < (min_count or 0) then fail("“" .. braces .. "”: the minimum is larger than the maximum.") end
					end
				end
				if not min_count or not max_count then break end
				local kind = node.discriminator --: is(kind, String)
				if kind == "at" or kind == "several" then fail("Nothing to repeat before “" .. quantifier .. "”.") end
				position = position + quantifier_size
				local is_lazy = source:sub(position, position) == "?"
				if is_lazy then position = position + 1 end
				node = { discriminator = "several", inner_node = node, min_count = min_count, max_count = max_count, is_lazy = is_lazy }
			end
			nodes[#nodes + 1] = node
		end
		if #nodes == 1 and nodes[1] then return nodes[1] end
		return { discriminator = "row", sequence_nodes = nodes }
	end
	parse_alternation = function()
		local first_alternative = parse_sequence()
		if source:sub(position, position) ~= "|" then return first_alternative end
		local alternatives = { first_alternative } --: is(alternatives, List(Node))
		while source:sub(position, position) == "|" and not error_message do
			position = position + 1
			alternatives[#alternatives + 1] = parse_sequence()
		end
		return { discriminator = "either", alternatives = alternatives }
	end
	local root_node = parse_alternation()
	if not error_message and position <= #source then fail("Unmatched “)”.") end
	return root_node, group_count, error_message
end

local function compile(node, instructions)
	--: is(node, Node); is(instructions, List(Instruction))
	--: returns()
	if #instructions > MAX_INSTRUCTION_COUNT then return end
	local function add_instruction(discriminator)
		--: is(discriminator, String)
		--: returns(Instruction)
		local instruction = { discriminator = discriminator, character_set = nil, assertion_sign = nil, first_target = 0, second_target = 0 } --: is(instruction, Instruction)
		instructions[#instructions + 1] = instruction
		return instruction
	end
	if node.discriminator == "set" then add_instruction("set").character_set = node
	elseif node.discriminator == "at" then add_instruction("at").assertion_sign = node.assertion_sign
	elseif node.discriminator == "group" then
		add_instruction("save").first_target = node.group_number * 2
		compile(node.inner_node, instructions)
		add_instruction("save").first_target = node.group_number * 2 + 1
	elseif node.discriminator == "row" then for _, one in ipairs(node.sequence_nodes) do compile(one, instructions) end
	elseif node.discriminator == "either" then
		local jumps = {} --: is(jumps, List(Instruction))
		for i, one in ipairs(node.alternatives) do
			if i < #node.alternatives then
				local split = add_instruction("split")
				split.first_target = #instructions + 1
				compile(one, instructions)
				jumps[#jumps + 1] = add_instruction("jump")
				split.second_target = #instructions + 1
			else compile(one, instructions) end
		end
		for _, one in ipairs(jumps) do one.first_target = #instructions + 1 end
	else
		for _ = 1, node.min_count do compile(node.inner_node, instructions) end
		local function set_targets(split, repeat_target, exit_target)
			--: is(split, Instruction); is(repeat_target, Number); is(exit_target, Number)
			--: returns()
			if node.is_lazy then split.first_target, split.second_target = exit_target, repeat_target else split.first_target, split.second_target = repeat_target, exit_target end
		end
		if node.max_count == math.huge then
			local split, split_index = add_instruction("split"), #instructions
			compile(node.inner_node, instructions)
			add_instruction("jump").first_target = split_index
			set_targets(split, split_index + 1, #instructions + 1)
		else
			local splits = {} --: is(splits, Map(Number, Instruction))
			for _ = node.min_count + 1, node.max_count do
				local split = add_instruction("split")
				splits[#instructions] = split
				compile(node.inner_node, instructions)
				if #instructions > MAX_INSTRUCTION_COUNT then return end
			end
			for index, split in pairs(splits) do set_targets(split, index + 1, #instructions + 1) end
		end
	end
end

-- Returns the only text that a node can match, or nil if it can match several.
local function get_fixed_text(node)
	--: is(node, Node)
	--: returns(Optional(String))
	if node.discriminator == "set" then
		local interval = node.ranges[1]
		return interval and #node.ranges == 1 and not node.is_negated and interval.first_code_point == interval.last_code_point and utf8.encode_code_point(interval.first_code_point) or nil
	elseif node.discriminator == "group" then return get_fixed_text(node.inner_node) end
	return nil
end
-- Returns the longest text that has to be in every match, as far as this is easy to find.
local function find_required_text(node)
	--: is(node, Node)
	--: returns(String)
	local longest_text, current_text = "", ""
	for _, one in ipairs(node.discriminator == "row" and node.sequence_nodes or { node }) do
		local fixed_text = get_fixed_text(one)
		if fixed_text then current_text = current_text .. fixed_text else
			current_text = ""
			local inner_text = (one.discriminator == "group" or one.discriminator == "several" and one.min_count > 0) and find_required_text(one.inner_node) or ""
			if #inner_text > #longest_text then longest_text = inner_text end
		end
		if #current_text > #longest_text then longest_text = current_text end
	end
	return longest_text
end

-- Returns a Lua pattern for the bytes that a match can begin with, or nil if it can begin with any byte.
local function create_first_byte_pattern(instructions)
	--: is(instructions, List(Instruction))
	--: returns(Optional(String))
	local is_visited, open_indices, is_possible_byte = {}, { 1 }, {} --: is(is_visited, Set(Number)); is(open_indices, List(Number)); is(is_possible_byte, Set(Number))
	while #open_indices > 0 do
		local index = table.remove(open_indices) or 1
		local instruction = instructions[index]
		if instruction and not is_visited[index] then
			is_visited[index] = true
			local character_set = instruction.character_set
			if instruction.discriminator == "match" or instruction.discriminator == "at" then return nil
			elseif instruction.discriminator == "split" then open_indices[#open_indices + 1], open_indices[#open_indices + 2] = instruction.first_target, instruction.second_target
			elseif instruction.discriminator == "jump" then open_indices[#open_indices + 1] = instruction.first_target
			elseif instruction.discriminator == "save" then open_indices[#open_indices + 1] = index + 1
			elseif character_set then
				for byte = 0, 127 do if contains_code_point(character_set.ranges, byte) ~= character_set.is_negated then is_possible_byte[byte] = true end end
				local can_be_non_ascii = character_set.is_negated
				for _, one in ipairs(character_set.ranges) do can_be_non_ascii = can_be_non_ascii or one.last_code_point >= 128 end
				if can_be_non_ascii then for byte = 128, 255 do is_possible_byte[byte] = true end end
			end
		end
	end
	local pattern_parts, byte_count = {}, 0 --: is(pattern_parts, List(String))
	for byte = 0, 255 do
		if is_possible_byte[byte] then
			byte_count = byte_count + 1
			local character = char(byte)
			pattern_parts[#pattern_parts + 1] = byte == 0 and "%z" or character:find("[%w\128-\255]") and character or "%" .. character
		end
	end
	return byte_count < 200 and "[" .. table.concat(pattern_parts) .. "]" or nil
end

local MAX_TRIED_CHOICES = 1000000

-- Returns nil and an error message if the source isn't a valid expression.
function M.new(source, ignores_case)
	--: is(source, String); is(ignores_case, Boolean)
	--: returns(Optional(RegularExpression), Optional(String))
	local root_node, group_count, error_message = parse(source, ignores_case)
	if error_message then return nil, error_message end
	local instructions = {} --: is(instructions, List(Instruction))
	compile(root_node, instructions)
	if #instructions > MAX_INSTRUCTION_COUNT then return nil, "The pattern is too complex." end
	instructions[#instructions + 1] = { discriminator = "match", character_set = nil, assertion_sign = nil, first_target = 0, second_target = 0 }
	local first_byte_pattern, required_text, instruction_count = create_first_byte_pattern(instructions), find_required_text(root_node), #instructions

	-- By position and instruction in the text that was searched last: the choices that were tried already. They didn't lead to a match, as
	-- a match clears them.
	local is_tried, tried_choice_count, tried_text, done_work = {}, 0, "", 0 --: is(is_tried, Set(Number))
	local function find(text, start_byte, max_work)
		--: is(text, String); is(start_byte, Number); is(max_work, Optional(Number))
		--: returns(Optional(Match), Optional(Number), Number)
		if tried_text ~= text then is_tried, tried_choice_count, tried_text = {}, 0, text end
		local match_start = start_byte + 1
		done_work = 0
		while match_start <= #text + 1 do
			if max_work and done_work > max_work then return nil, match_start - 1, done_work end
			if first_byte_pattern then
				local next_start = text:find(first_byte_pattern, match_start)
				if not next_start then break end
				match_start = next_start
			end
			-- Choices from earlier attempts aren't needed any more, because nothing before the start is read again.
			if tried_choice_count > MAX_TRIED_CHOICES / 2 then is_tried, tried_choice_count = {}, 0 end
			-- The choices that are left to try: the instruction, the position, and how many entries the undo list had there.
			local open_instruction_indices, open_positions, open_undo_counts, open_count = {}, {}, {}, 0 --: is(open_instruction_indices, List(Number)); is(open_positions, List(Number)); is(open_undo_counts, List(Number))
			local saved_positions, undo_slots, undo_values, undo_count = {}, {}, {}, 0 --: is(saved_positions, Map(Number, Number)); is(undo_slots, List(Number)); is(undo_values, List(Number))
			local instruction_index, position, is_attempt_running = 1, match_start, true
			while is_attempt_running do
				local instruction, has_failed = instructions[instruction_index], false
				done_work = done_work + 1
				if not instruction then return nil, nil, done_work end
				local discriminator, character_set = instruction.discriminator, instruction.character_set
				if character_set then
					local code_point, size = read_code_point(text, position)
					if code_point and contains_code_point(character_set.ranges, code_point) ~= character_set.is_negated then instruction_index, position = instruction_index + 1, position + size else has_failed = true end
				elseif discriminator == "split" then
					local choice_key = position * instruction_count + instruction_index
					if is_tried[choice_key] then has_failed = true else
						tried_choice_count = tried_choice_count + 1
						if tried_choice_count > MAX_TRIED_CHOICES then is_attempt_running = false end
						is_tried[choice_key] = true
						open_count = open_count + 1
						open_instruction_indices[open_count], open_positions[open_count], open_undo_counts[open_count] = instruction.second_target, position, undo_count
						instruction_index = instruction.first_target
					end
				elseif discriminator == "jump" then instruction_index = instruction.first_target
				elseif discriminator == "save" then
					undo_count = undo_count + 1
					undo_slots[undo_count], undo_values[undo_count] = instruction.first_target, saved_positions[instruction.first_target] or -1
					saved_positions[instruction.first_target], instruction_index = position, instruction_index + 1
				elseif discriminator == "at" then
					local assertion_sign, is_satisfied = instruction.assertion_sign, false
					if assertion_sign == "^" then is_satisfied = position == 1 or text:byte(position - 1) == 10 or text:byte(position - 1) == 13 and text:byte(position) ~= 10
					elseif assertion_sign == "$" then is_satisfied = position == #text + 1 or text:byte(position) == 13 or text:byte(position) == 10 and text:byte(position - 1) ~= 13
					else is_satisfied = (is_word_character_at(text, position, true) ~= is_word_character_at(text, position, false)) == (assertion_sign == "b") end
					if is_satisfied then instruction_index = instruction_index + 1 else has_failed = true end
				else
					local group_spans = {} --: is(group_spans, Map(Number, Span))
					for i = 1, group_count do
						local group_start, group_end = saved_positions[i * 2] or -1, saved_positions[i * 2 + 1] or -1
						if group_start > 0 and group_end >= group_start then group_spans[i] = { start_byte = group_start - 1, end_byte = group_end - 1 } end
					end
					is_tried, tried_choice_count = {}, 0
					return { start_byte = match_start - 1, end_byte = position - 1, groups = group_spans }, nil, done_work
				end
				if has_failed then
					if open_count == 0 then is_attempt_running = false else
						instruction_index, position = open_instruction_indices[open_count] or 1, open_positions[open_count] or 1
						local kept_undo_count = open_undo_counts[open_count] or 0
						while undo_count > kept_undo_count do
							saved_positions[undo_slots[undo_count] or 0] = undo_values[undo_count]
							undo_count = undo_count - 1
						end
						open_count = open_count - 1
					end
				end
			end
			local _, size = read_code_point(text, match_start)
			match_start = match_start + max(1, size)
		end
		is_tried, tried_choice_count, tried_text = {}, 0, ""
		return nil, nil, done_work
	end
	return { find = find, required_text = required_text ~= "" and required_text or nil, group_count = group_count }, nil
end

return M
