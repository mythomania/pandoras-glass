-- Regular expressions for searching in texts. Finding all matches takes time proportional to the length of the text, for every expression
-- and every text. The factor is at most the number of instructions of the expression, and its square if repetitions that can match nothing
-- are inside of each other.
--
-- A search first tries one choice after another, which is fast for most texts. If that takes more than a fixed number of steps for each
-- byte of the text, a pass from the end of the text to its start does the rest (create_backward_pass).
--
-- Supports, as in JavaScript: . [a-z] [^a-z] \d \D \w \W \s \S \b \B ^ $ | ( ) (?: ) * + ? {2} {2,} {2,5}, each quantifier also with ? for
-- as few as possible, \n \t \r \f \v \0 \x41 \u00e9 \u{e9}, and \ before a sign. ^ and $ match at each line, and . doesn't match line
-- breaks. \w matches all letters and digits, also beyond ASCII. Refuses (?= ), (?! ), (?<= ) and \1 with an error message.
local char, floor, max, min = string.char, math.floor, math.max, math.min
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
-- Returns the first match that begins at start_byte or later and that is accepted, or nil. start_byte has to be the end of the last match
-- or later. max_work: About how many instructions it may run. If it stops because of that, the second result is the offset to continue at.
-- The third result is how many it ran.
--: FindNextMatch = Function({ Number, Number }, { Optional(Match), Optional(Number), Number })
-- search_text(text, accepts_match): Searches a text from prepare_search_text; the offsets are the same in the original.
-- accepts_match(start_byte, end_byte): Returns false for a match to skip. Then the next one can begin at the next character.
-- required_text: A text that is in every match, in lowercase if the expression ignores case. nil if none is known.
--: RegularExpression = { search_text = Function({ String, Function({ Number, Number }, { Boolean }) }, { FindNextMatch }), required_text = Optional(String), group_count = Number }

-- Returns the text in the form that search_text needs. It has the same number of bytes.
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

-- The last long run of continuation bytes, and the byte before it. Only text that isn't valid UTF-8 has any. It's kept so that a run isn't
-- read again for each position in it.
local run_text, run_start, run_end = nil, 0, 0 --: is(run_text, Optional(String))

-- Returns the position of the last byte up to the position that isn't a continuation byte, or 1.
local function find_character_start(text, position)
	--: is(text, String); is(position, Number)
	--: returns(Number)
	local start = position
	while start > 1 and (text:byte(start) or 0) >= 128 and (text:byte(start) or 0) < 192 do
		if start >= run_start and start <= run_end and text == run_text then
			start = run_start
			break
		end
		start = start - 1
	end
	if position - start > 3 and not (start == run_start and position <= run_end and text == run_text) then
		run_text, run_start, run_end = text, start, position
	end
	return start
end

-- Returns whether a letter or digit begins at the position (from 1), or with is_before, ends before it.
local function is_word_character_at(text, position, is_before)
	--: is(text, String); is(position, Number); is(is_before, Boolean)
	--: returns(Boolean)
	if is_before then
		if position <= 1 then return false end
		position = find_character_start(text, position - 1)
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

-- Returns a Lua pattern for the bytes that a match can begin with, and these bytes, or nil if it can begin with any byte or be empty.
local function create_first_byte_pattern(instructions)
	--: is(instructions, List(Instruction))
	--: returns(Optional(String), Optional(Set(Number)))
	local is_visited, open_indices, is_possible_byte = {}, { 1 }, {} --: is(is_visited, Set(Number)); is(open_indices, List(Number)); is(is_possible_byte, Set(Number))
	while #open_indices > 0 do
		local index = table.remove(open_indices) or 1
		local instruction = instructions[index]
		if instruction and not is_visited[index] then
			is_visited[index] = true
			local character_set = instruction.character_set
			if instruction.discriminator == "match" or instruction.discriminator == "at" then return nil, nil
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
	if byte_count >= 200 then return nil, nil end
	return "[" .. table.concat(pattern_parts) .. "]", is_possible_byte
end

-- Returns whether ^, $, \b or \B holds at the position (from 1).
local function is_assertion_satisfied(assertion_sign, text, position)
	--: is(assertion_sign, Optional(String)); is(text, String); is(position, Number)
	--: returns(Boolean)
	if assertion_sign == "^" then return position == 1 or text:byte(position - 1) == 10 or text:byte(position - 1) == 13 and text:byte(position) ~= 10 end
	if assertion_sign == "$" then return position == #text + 1 or text:byte(position) == 13 or text:byte(position) == 10 and text:byte(position - 1) ~= 13 end
	return (is_word_character_at(text, position, true) ~= is_word_character_at(text, position, false)) == (assertion_sign == "b")
end

-- saved_positions: By group_number * 2 for the start, and one more for the end. Positions from 1.
local function get_group_spans(saved_positions, group_count)
	--: is(saved_positions, Map(Number, Number)); is(group_count, Number)
	--: returns(Map(Number, Span))
	local group_spans = {} --: is(group_spans, Map(Number, Span))
	for i = 1, group_count do
		local group_start, group_end = saved_positions[i * 2] or -1, saved_positions[i * 2 + 1] or -1
		if group_start > 0 and group_end >= group_start then group_spans[i] = { start_byte = group_start - 1, end_byte = group_end - 1 } end
	end
	return group_spans
end

-- The backward pass -----------------------------------------------------------
--
-- Without lookaround and backreferences, what follows from an instruction at a position doesn't depend on how it was reached. So one pass
-- from the end of the text to its start computes for each position where the match that begins there ends. This takes time proportional to
-- the length of the text times the number of instructions, whatever the text is.
--
-- Only the results of up to four bytes further on are needed at a position, as no character is longer. The ends of the matches are kept for
-- one block of the text. For the others, the results at their ends are kept, from which a block is computed again when it is needed. So
-- each position is computed at most twice.
local MIN_BLOCK_BYTES, BLOCK_BYTES_PER_INSTRUCTION = 65536, 64
local MAX_CACHED_INDICES = 1000000
-- What an instruction leads to at a position, instead of the position (from 1) where the match ends.
local NO_MATCH, IN_PROGRESS = -1, -2

-- Which instructions match a code point.
--: MatchingInstructions = { instruction_indices = List(Number), is_matching_index = Set(Number) }
-- For the instructions that follow one that matches the character before a position: where the match ends that goes on with them there.
--: PositionResults = { followed_indices = List(Number), match_ends = List(Number) }
-- get_match_end(position, max_work): Returns the position where the match ends that begins at the position (both from 1), or nil. The
-- second result is false if it stopped because of max_work; then call it again. Calls need ascending positions.
-- read_groups(start_position, end_position, max_work): Returns the groups of this match, or nil if it stopped.
-- take_work(): Returns how much work was done since the last call.
--: BackwardPass = { get_match_end = Function({ Number, Number }, { Optional(Number), Boolean }), read_groups = Function({ Number, Number, Number }, { Optional(Map(Number, Span)) }), take_work = Function({}, { Number }) }

-- first_position: Matches that begin before it aren't computed. possible_first_bytes: nil if a match can begin with any byte, or be empty.
local function create_backward_pass(text, instructions, group_count, first_position, possible_first_bytes)
	--: is(text, String); is(instructions, List(Instruction)); is(group_count, Number); is(first_position, Number); is(possible_first_bytes, Optional(Set(Number)))
	--: returns(BackwardPass)
	local block_bytes, done_work = max(MIN_BLOCK_BYTES, BLOCK_BYTES_PER_INSTRUCTION * #instructions), 0

	local matching_by_code_point, cached_index_count = {}, 0 --: is(matching_by_code_point, Map(Number, MatchingInstructions))
	local function get_matching_instructions(code_point)
		--: is(code_point, Number)
		--: returns(MatchingInstructions)
		local cached_matching = matching_by_code_point[code_point]
		if cached_matching then return cached_matching end
		-- Repetitions share their character set.
		local indices, is_matching, is_set_matching = {}, {}, {} --: is(indices, List(Number)); is(is_matching, Set(Number)); is(is_set_matching, Map(CharacterSet, Boolean))
		for index, instruction in ipairs(instructions) do
			local character_set = instruction.character_set
			if character_set then
				local contains = is_set_matching[character_set]
				if contains == nil then
					contains = contains_code_point(character_set.ranges, code_point) ~= character_set.is_negated
					is_set_matching[character_set] = contains
				end
				if contains then indices[#indices + 1], is_matching[index] = index, true end
			end
		end
		if cached_index_count > MAX_CACHED_INDICES then matching_by_code_point, cached_index_count = {}, 0 end
		local matching = { instruction_indices = indices, is_matching_index = is_matching } --: is(matching, MatchingInstructions)
		matching_by_code_point[code_point], cached_index_count = matching, cached_index_count + #indices + 1
		done_work = done_work + #instructions
		return matching
	end

	-- By position % 5 and instruction: where the match ends that goes on with this instruction there. Only the instructions after those that
	-- match the character before the position are up to date. No others are read.
	local rows = { {}, {}, {}, {}, {} } --: is(rows, List(Map(Number, Number)))
	-- By instruction: the result at the position whose number is in computed_at.
	local results, computed_at, position_number = {}, {}, 0 --: is(results, Map(Number, Number)); is(computed_at, Map(Number, Number))
	local open_indices, open_trail_counts, trail, visited_indices = {}, {}, {}, {} --: is(open_indices, List(Number)); is(open_trail_counts, List(Number)); is(trail, List(Number)); is(visited_indices, List(Number))
	-- Returns where the match ends that goes on with first_index at the position, or NO_MATCH. Tries the choices in the same order as an
	-- attempt from the start. matching: For the character at the position. next_row: For the position after it.
	local function compute_match_end(first_index, position, matching, next_row)
		--: is(first_index, Number); is(position, Number); is(matching, Optional(MatchingInstructions)); is(next_row, Map(Number, Number))
		--: returns(Number)
		if computed_at[first_index] == position_number then return results[first_index] or NO_MATCH end
		local index, open_count, trail_count, visited_count, has_cycle = first_index, 0, 0, 0, false
		while true do
			done_work = done_work + 1
			local match_end = nil --: is(match_end, Optional(Number))
			local instruction = instructions[index]
			if computed_at[index] == position_number then
				-- A repetition that matched nothing came back to where it began. This way leads nowhere, as in an attempt from the start.
				match_end = results[index]
				if match_end == IN_PROGRESS then match_end, has_cycle = NO_MATCH, true end
			elseif not instruction then return NO_MATCH
			else
				computed_at[index], results[index] = position_number, IN_PROGRESS
				trail_count, visited_count = trail_count + 1, visited_count + 1
				trail[trail_count], visited_indices[visited_count] = index, index
				local discriminator = instruction.discriminator
				if discriminator == "set" then match_end = matching and matching.is_matching_index[index] and next_row[index + 1] or NO_MATCH
				elseif discriminator == "split" then
					open_count = open_count + 1
					open_indices[open_count], open_trail_counts[open_count] = instruction.second_target, trail_count
					index = instruction.first_target
				elseif discriminator == "jump" then index = instruction.first_target
				elseif discriminator == "save" then index = index + 1
				elseif discriminator == "at" then
					if is_assertion_satisfied(instruction.assertion_sign, text, position) then index = index + 1 else match_end = NO_MATCH end
				else match_end = position end
			end
			if match_end == NO_MATCH then
				local kept_trail_count = open_count > 0 and open_trail_counts[open_count] or 0
				for i = kept_trail_count + 1, trail_count do results[trail[i] or 0] = NO_MATCH end
				if open_count == 0 then return NO_MATCH end
				trail_count, index, open_count = kept_trail_count, open_indices[open_count] or 0, open_count - 1
			elseif match_end then
				if has_cycle then
					-- A way that came back to a choice in progress can lead elsewhere from another instruction, so nothing is kept for others.
					for i = 1, visited_count do computed_at[visited_indices[i] or 0] = 0 end
				else for i = 1, trail_count do results[trail[i] or 0] = match_end end end
				return match_end
			end
		end
	end

	-- Fills the row of the position from those of the next ones. Returns the result for a match that begins there.
	-- kept_results: Gets the row too, or nil.
	local function compute_position(position, kept_results)
		--: is(position, Number); is(kept_results, Optional(PositionResults))
		--: returns(Number)
		position_number, done_work = position_number + 1, done_work + 1
		local code_point, size = read_code_point(text, position)
		local matching, next_row, row = code_point and get_matching_instructions(code_point) or nil, rows[(position + size) % 5 + 1] or {}, rows[position % 5 + 1] or {}
		-- Text that isn't valid UTF-8 can have several characters that end here.
		for previous_size = 1, 4 do
			local previous_position = position - previous_size
			if previous_position >= first_position and previous_position <= #text then
				local previous_code_point, actual_size = read_code_point(text, previous_position)
				if previous_code_point and actual_size == previous_size then
					for _, index in ipairs(get_matching_instructions(previous_code_point).instruction_indices) do
						local match_end = compute_match_end(index + 1, position, matching, next_row)
						row[index + 1] = match_end
						if kept_results then kept_results.followed_indices[#kept_results.followed_indices + 1], kept_results.match_ends[#kept_results.match_ends + 1] = index + 1, match_end end
					end
				end
			end
		end
		if position <= #text + 1 and (not possible_first_bytes or possible_first_bytes[text:byte(position) or -1]) then return compute_match_end(1, position, matching, next_row) end
		return NO_MATCH
	end

	-- Block 0 begins at first_position. results_after_block: For the first four positions after the block.
	local has_block_matches, results_after_block = {}, {} --: is(has_block_matches, Set(Number)); is(results_after_block, Map(Number, List(PositionResults)))
	local is_first_pass, block_index, next_position, match_ends = true, 0, #text + 4, {} --: is(match_ends, Map(Number, Number))
	-- Returns whether the ends of the matches that begin in the block are computed.
	local function compute_block(wanted_block, max_work)
		--: is(wanted_block, Number); is(max_work, Number)
		--: returns(Boolean)
		if not is_first_pass and block_index ~= wanted_block then
			block_index, next_position, match_ends = wanted_block, min(#text + 4, first_position + (wanted_block + 1) * block_bytes - 1), {}
			for i, position_results in ipairs(results_after_block[wanted_block] or {}) do
				local row = {} --: is(row, Map(Number, Number))
				for k, index in ipairs(position_results.followed_indices) do row[index] = position_results.match_ends[k] or NO_MATCH end
				rows[(first_position + (wanted_block + 1) * block_bytes + i - 1) % 5 + 1] = row
			end
			results_after_block[wanted_block] = nil
		end
		local last_position = is_first_pass and first_position or first_position + block_index * block_bytes
		while next_position >= last_position do
			if done_work > max_work then return false end
			local current_block = floor((next_position - first_position) / block_bytes)
			local offset_in_block, kept_results = next_position - first_position - current_block * block_bytes, nil --: is(kept_results, Optional(PositionResults))
			if is_first_pass and current_block > 0 and offset_in_block < 4 then
				kept_results = { followed_indices = {}, match_ends = {} }
				local after_block = results_after_block[current_block - 1] or {}
				after_block[offset_in_block + 1], results_after_block[current_block - 1] = kept_results, after_block
			end
			local match_end = compute_position(next_position, kept_results)
			if is_first_pass and match_end ~= NO_MATCH then has_block_matches[current_block] = true end
			if match_end ~= NO_MATCH and current_block == block_index then match_ends[next_position] = match_end end
			next_position = next_position - 1
		end
		is_first_pass = false
		return true
	end

	-- What the match that read_groups reads is at, or nil.
	local threads, thread_positions, group_position = nil, nil, 0 --: is(threads, Optional(List(Number))); is(thread_positions, Optional(List(Map(Number, Number))))
	local seen_at, thread_step = {}, 0 --: is(seen_at, Map(Number, Number))
	-- Adds what can go on from the instruction at the position, in the order in which an attempt tries it.
	local function add_threads(next_threads, next_positions, first_index, position, first_saved_positions)
		--: is(next_threads, List(Number)); is(next_positions, List(Map(Number, Number))); is(first_index, Number); is(position, Number); is(first_saved_positions, Map(Number, Number))
		--: returns()
		local waiting_indices, waiting_positions = { first_index }, { first_saved_positions } --: is(waiting_indices, List(Number)); is(waiting_positions, List(Map(Number, Number)))
		while #waiting_indices > 0 do
			local index, saved_positions = table.remove(waiting_indices), table.remove(waiting_positions)
			local instruction = index and instructions[index]
			done_work = done_work + 1
			if index and saved_positions and instruction and seen_at[index] ~= thread_step then
				seen_at[index] = thread_step
				local discriminator = instruction.discriminator
				local next_index = nil --: is(next_index, Optional(Number))
				if discriminator == "split" then
					waiting_indices[#waiting_indices + 1], waiting_positions[#waiting_positions + 1] = instruction.second_target, saved_positions
					next_index = instruction.first_target
				elseif discriminator == "jump" then next_index = instruction.first_target
				elseif discriminator == "save" then
					-- Other threads keep the old positions.
					local new_positions = {} --: is(new_positions, Map(Number, Number))
					for slot, saved_position in pairs(saved_positions) do new_positions[slot] = saved_position end
					new_positions[instruction.first_target] = position
					saved_positions, next_index = new_positions, index + 1
				elseif discriminator == "at" then
					if is_assertion_satisfied(instruction.assertion_sign, text, position) then next_index = index + 1 end
				else next_threads[#next_threads + 1], next_positions[#next_positions + 1] = index, saved_positions end
				if next_index then waiting_indices[#waiting_indices + 1], waiting_positions[#waiting_positions + 1] = next_index, saved_positions end
			end
		end
	end
	-- Runs all choices side by side up to the end of the match, which is known. The first one that ends there is the match.
	local function read_groups(start_position, end_position, max_work)
		--: is(start_position, Number); is(end_position, Number); is(max_work, Number)
		--: returns(Optional(Map(Number, Span)))
		if group_count == 0 then return {} end
		local current_threads, current_positions = threads or {}, thread_positions or {} --: is(current_threads, List(Number)); is(current_positions, List(Map(Number, Number)))
		if not threads then
			group_position, thread_step = start_position, thread_step + 1
			add_threads(current_threads, current_positions, 1, start_position, {})
		end
		while group_position < end_position do
			if done_work > max_work then
				threads, thread_positions = current_threads, current_positions
				return nil
			end
			local code_point, size = read_code_point(text, group_position)
			local matching = get_matching_instructions(code_point or -1)
			local next_threads, next_positions = {}, {} --: is(next_threads, List(Number)); is(next_positions, List(Map(Number, Number)))
			group_position, thread_step = group_position + max(1, size), thread_step + 1
			for i, index in ipairs(current_threads) do
				if matching.is_matching_index[index] then add_threads(next_threads, next_positions, index + 1, group_position, current_positions[i] or {}) end
			end
			current_threads, current_positions = next_threads, next_positions
		end
		threads, thread_positions = nil, nil
		for i, index in ipairs(current_threads) do
			local instruction = instructions[index]
			if instruction and instruction.discriminator == "match" then return get_group_spans(current_positions[i] or {}, group_count) end
		end
		error("the match ends elsewhere")
	end

	local function get_match_end(position, max_work)
		--: is(position, Number); is(max_work, Number)
		--: returns(Optional(Number), Boolean)
		if is_first_pass and not compute_block(0, max_work) then return nil, false end
		local wanted_block = floor((position - first_position) / block_bytes)
		if not has_block_matches[wanted_block] then return nil, true end
		if not compute_block(wanted_block, max_work) then return nil, false end
		return match_ends[position], true
	end
	local function take_work()
		--: returns(Number)
		local taken_work = done_work
		done_work = 0
		return taken_work
	end
	return { get_match_end = get_match_end, read_groups = read_groups, take_work = take_work }
end

-- Searching -------------------------------------------------------------------
--
-- When a search goes on with the backward pass: after this many steps for each byte of the text, plus this many for each instruction
-- of the expression, as the pass takes longer for those too. But not before MIN_ATTEMPT_WORK, or when it would have to remember more
-- choices.
local ATTEMPT_WORK_PER_BYTE, ATTEMPT_WORK_PER_INSTRUCTION, MIN_ATTEMPT_WORK, MAX_TRIED_CHOICES = 32, 2, 100000, 1000000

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
	local first_byte_pattern, possible_first_bytes = create_first_byte_pattern(instructions)
	local required_text, instruction_count = find_required_text(root_node), #instructions

	local function search_text(text, accepts_match)
		--: is(text, String); is(accepts_match, Function({ Number, Number }, { Boolean }))
		--: returns(FindNextMatch)
		-- By position and instruction: the choices that were tried already. They didn't lead to a match, as a match clears them.
		local is_tried, tried_choice_count, remaining_attempt_work = {}, 0, max(MIN_ATTEMPT_WORK, (ATTEMPT_WORK_PER_BYTE + ATTEMPT_WORK_PER_INSTRUCTION * instruction_count) * #text) --: is(is_tried, Set(Number))
		local backward_pass = nil --: is(backward_pass, Optional(BackwardPass))

		-- Returns the end of the match that begins at the position, or nil, and its groups. The third result is false if the attempt took too
		-- much, so that it isn't known.
		local function attempt_match(match_start)
			--: is(match_start, Number)
			--: returns(Optional(Number), Map(Number, Span), Boolean)
			-- Choices from earlier attempts aren't needed any more, because nothing before the start is read again.
			if tried_choice_count > MAX_TRIED_CHOICES / 2 then is_tried, tried_choice_count = {}, 0 end
			-- The choices that are left to try: the instruction, the position, and how many entries the undo list had there.
			local open_instruction_indices, open_positions, open_undo_counts, open_count = {}, {}, {}, 0 --: is(open_instruction_indices, List(Number)); is(open_positions, List(Number)); is(open_undo_counts, List(Number))
			local saved_positions, undo_slots, undo_values, undo_count = {}, {}, {}, 0 --: is(saved_positions, Map(Number, Number)); is(undo_slots, List(Number)); is(undo_values, List(Number))
			local instruction_index, position = 1, match_start
			while true do
				local instruction, has_failed = instructions[instruction_index], false
				remaining_attempt_work = remaining_attempt_work - 1
				if not instruction then return nil, {}, true end
				local discriminator, character_set = instruction.discriminator, instruction.character_set
				if character_set then
					local code_point, size = read_code_point(text, position)
					if code_point and contains_code_point(character_set.ranges, code_point) ~= character_set.is_negated then instruction_index, position = instruction_index + 1, position + size else has_failed = true end
				elseif discriminator == "split" then
					local choice_key = position * instruction_count + instruction_index
					if is_tried[choice_key] then has_failed = true else
						tried_choice_count = tried_choice_count + 1
						if tried_choice_count > MAX_TRIED_CHOICES or remaining_attempt_work < 0 then return nil, {}, false end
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
					if is_assertion_satisfied(instruction.assertion_sign, text, position) then instruction_index = instruction_index + 1 else has_failed = true end
				else
					is_tried, tried_choice_count = {}, 0
					return position, get_group_spans(saved_positions, group_count), true
				end
				if has_failed then
					if open_count == 0 then return nil, {}, true end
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

		return function(start_byte, max_work)
			--: is(start_byte, Number); is(max_work, Number)
			--: returns(Optional(Match), Optional(Number), Number)
			local match_start, done_work = start_byte + 1, 0
			while match_start <= #text + 1 do
				if done_work > max_work then return nil, match_start - 1, done_work end
				if first_byte_pattern then
					local next_start = text:find(first_byte_pattern, match_start)
					if not next_start then break end
					match_start = next_start
				end
				done_work = done_work + 1
				local running_pass = backward_pass
				if not running_pass then
					local work_before = remaining_attempt_work
					local match_end, groups, is_known = attempt_match(match_start)
					done_work = done_work + work_before - remaining_attempt_work
					if match_end and accepts_match(match_start - 1, match_end - 1) then return { start_byte = match_start - 1, end_byte = match_end - 1, groups = groups }, nil, done_work end
					if not is_known or remaining_attempt_work < 0 then
						is_tried = {}
						running_pass = create_backward_pass(text, instructions, group_count, match_start, possible_first_bytes)
						backward_pass = running_pass
					end
				end
				if running_pass then
					-- At least 1, so that each call gets further.
					local remaining_work = max(1, max_work - done_work)
					local match_end, is_finished = running_pass.get_match_end(match_start, remaining_work)
					local groups = nil --: is(groups, Optional(Map(Number, Span)))
					if match_end and accepts_match(match_start - 1, match_end - 1) then
						groups = running_pass.read_groups(match_start, match_end, remaining_work)
						is_finished = groups ~= nil
					end
					done_work = done_work + running_pass.take_work()
					if not is_finished then return nil, match_start - 1, done_work end
					if match_end and groups then return { start_byte = match_start - 1, end_byte = match_end - 1, groups = groups }, nil, done_work end
				end
				local _, size = read_code_point(text, match_start)
				match_start = match_start + max(1, size)
			end
			return nil, nil, done_work
		end
	end
	return { search_text = search_text, required_text = required_text ~= "" and required_text or nil, group_count = group_count }, nil
end

return M
