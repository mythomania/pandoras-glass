-- Computes the edits that put a style's spaces and line breaks between the tokens of a program.
--
-- The result depends only on the tree, on the comments and on the gaps that are answered with "keep", which stay as they were. So
-- formatting it again changes nothing.
--
-- There are four passes over the tokens. None is recursive, so no nesting is too deep.
--   1. find_positions: The node that each gap belongs to, and the children that it is between.
--   2. measure: What each gap is if everything fits, and from that how wide everything is on one line and where a line ends in any case.
--   3. decide_gaps: What each gap is, and the column where it begins. Outer nodes come first: their conditions are evaluated where they
--      start, and depend only on widths from pass 2.
--   4. list_gap_edits: The text of each gap.
local edits = require("text.source_edits")
local programs = require("formatting.flat_syntax_tree")
local styles = require("formatting.style")

local M = {}

-- indentation_unit: One step of indentation. annotation_indentation_unit: The same within an annotation, after its marker. last_separator:
-- Whether separator_mark is after the last item of a table: "keep", "none", "always" or "on lines". has_semicolons_within_annotation_lines:
-- Two statements of an annotation have a ";" between them exactly if they are on one line.
--: LayoutOptions = { indentation_unit = String, annotation_indentation_unit = String, tab_width = Number, line_end = String, last_separator = String, separator_mark = String, has_semicolons_within_annotation_lines = Boolean }

-- Codes of gaps. From LINE on, a gap has one line break less than its code.
local NONE, SPACE, LINE, BLANK = 0, 1, 2, 3
-- Answers that depend on more than the position.
local KEEP, KEPT_LINE, ALIGNED, DEPENDS = -1, -2, -3, -4
local COLUMN = -1

-- Pairs of bytes that would become another token or a comment without a space between them. IS_WORD does the same for the bytes of words.
local FUSED = {} --: is(FUSED, Set(Number))
for pair in ("-- .. [[ [= == ~= << <= >> >= && || != ?? ?. -> :: ~> += -= *= /= %= &= |="):gmatch("%S+") do
	local one, other = pair:byte(1, 2)
	if one and other then FUSED[one * 256 + other] = true end
end
for digit = 48, 57 do
	FUSED[46 * 256 + digit], FUSED[digit * 256 + 46] = true, true
end
local IS_WORD = {} --: is(IS_WORD, Set(Number))
for value = 0, 255 do
	if value >= 128 or string.char(value):find("[%w_]") then IS_WORD[value] = true end
end

local function count_columns(text, tab_width)
	--: is(text, String); is(tab_width, Number)
	--: returns(Number)
	return #text:gsub("\t", (" "):rep(tab_width)):gsub("[\128-\191]", "")
end

-- Takes the index of a gap and is_flat, and returns whether the condition holds there. is_flat: In pass 2, which assumes that everything
-- fits.
--: ConditionTest = Function({ Number, Boolean }, { Boolean })
--: CompiledCase = { code = Number, tests = List(ConditionTest) }

-- allowed_gaps: From formatting.grammar_positions.
-- Returns a function that returns the edits for a syntax tree, and the problems: positions that the style has no answer for or that are not
-- listed. If there are any, the edits can't be used.
function M.compile_layout(style, grammar, allowed_gaps, options)
	--: is(style, styles.Style); is(grammar, programs.Grammar); is(allowed_gaps, Map(String, String)); is(options, LayoutOptions)
	--: returns(Function({ programs.FlatSyntaxTree }, { List(edits.Edit), List(String) }))
	local token_names, node_kind_names, field_names = grammar.token_names, grammar.node_kind_names, grammar.field_names
	local ELEMENT_COUNT = #token_names + #field_names + 1
	local token_kinds_by_name = programs.token_kinds_by_name(grammar)
	local function get_token_kind(name)
		--: is(name, String)
		--: returns(Number)
		return token_kinds_by_name[name] or 0
	end
	local WHITESPACE, MARKER, ANNOTATION, CLOSED = get_token_kind("whitespace"), get_token_kind("annotation_line"), get_token_kind("annotation"), get_token_kind("annotation_end")
	local COMMENT, LONG_COMMENT, END = get_token_kind("comment"), get_token_kind("long_comment"), get_token_kind("end_of_source")
	local DIRECTIVE, FIRST_LINE, BYTE_ORDER_MARK = get_token_kind("line_directive"), get_token_kind("first_line"), get_token_kind("byte_order_mark")
	local COMMA, SEMICOLON, BRACE = get_token_kind(","), get_token_kind(";"), get_token_kind("}")
	local BLOCK_END, UNTIL = get_token_kind("end"), get_token_kind("until")
	local IS_BLOCK = {} --: is(IS_BLOCK, Set(Number))
	for number, name in ipairs(field_names) do
		if name == "body" or name == "orelse" or name == "statements" then IS_BLOCK[#token_names + number] = true end
	end
	local SPANS = { [LONG_COMMENT] = true, [get_token_kind("string")] = true, [get_token_kind("long_string")] = true } --: is(SPANS, Set(Number))
	local ANNOTATION_NODE, TABLE_NODE = 0, 0
	for number, name in ipairs(node_kind_names) do
		if name == "Annotation" then ANNOTATION_NODE = number elseif name == "Table" then TABLE_NODE = number end
	end
	local function get_element_name(element_number)
		--: is(element_number, Number)
		--: returns(String)
		return token_names[element_number] or field_names[element_number - #token_names] or ""
	end
	local indentation_width, annotation_indentation_width = count_columns(options.indentation_unit, options.tab_width), count_columns(options.annotation_indentation_unit, options.tab_width)
	local ties = styles.create_tie_numbers()

	-- The state of the current program. The lists have an item for each token that is kept, or for each node. They are reused for the next
	-- program, so that their memory is, too.
	local source, kinds, ends = "", {}, {} --: is(kinds, List(Number)); is(ends, Map(Number, Number))
	local node_kind, node_from, node_to, node_parent, node_field, node_operator = {}, {}, {}, {}, {}, {}
	--: is(node_kind, List(Number)); is(node_from, List(Number)); is(node_to, List(Number)); is(node_parent, List(Number)); is(node_field, List(Number)); is(node_operator, List(Number))
	-- By token: its index in the source, the position of the gap before it, the node that has the gap, the children around the gap or 0,
	-- and the nesting of annotations. closer: At the token that follows the last item of a table, the "}" of that table. 0 at all others.
	local token, place, owner, after_node, before_node, level, closer = {}, {}, {}, {}, {}, {}, {}
	--: is(token, List(Number)); is(place, List(Number)); is(owner, List(Number)); is(after_node, List(Number)); is(before_node, List(Number)); is(level, List(Number)); is(closer, List(Number))
	-- By node: the outermost node that it is joined to, its first and last token, and its last child that isn't joined to it.
	local root, first, last, last_child = {}, {}, {}, {}
	--: is(root, List(Number)); is(first, List(Number)); is(last, List(Number)); is(last_child, List(Number))
	-- By node: the nearest node that has it in a block, as the root of that node, or 0.
	local holder = {} --: is(holder, List(Number))
	-- By token: the code of the gap before it, its width up to its first line break, the sum of the widths and gaps so far, the width of
	-- its last line or -1 if it has only one, the last token on the line that starts with it if everything fits, the next gap from this one
	-- on that can be a line break, and the next gap of the same node.
	local code, width, sum, tail_width, line_last, can_break, next_same = {}, {}, {}, {}, {}, {}, {}
	--: is(code, List(Number)); is(width, List(Number)); is(sum, Map(Number, Number)); is(tail_width, List(Number)); is(line_last, List(Number)); is(can_break, List(Number)); is(next_same, List(Number))
	local count = 0

	-- Each condition that isn't made of others, once. facts: By condition_number and node, for conditions that are known when a node
	-- starts.
	--: BasicCondition = { condition = styles.Condition, condition_number = Number }
	local atoms, atom_of, facts = {}, {}, {} --: is(atoms, List(BasicCondition)); is(atom_of, Map(String, Number)); is(facts, List(List(Boolean)))
	local width_atoms, only_atoms, broken_atoms, inside_atoms, block_atoms = {}, {}, {}, {}, {}
	--: is(width_atoms, List(BasicCondition)); is(only_atoms, List(BasicCondition)); is(broken_atoms, List(BasicCondition)); is(inside_atoms, List(BasicCondition)); is(block_atoms, List(BasicCondition))
	local counted = {} --: is(counted, Map(Number, List(BasicCondition)))
	local codes = {} --: is(codes, Map(Number, Number))
	local gap_cases = {} --: is(gap_cases, Map(Number, List(CompiledCase)))
	local is_breakable, hangs = {}, {} --: is(is_breakable, Set(Number)); is(hangs, Set(Number))
	local problems, is_told = {}, {} --: is(problems, List(String)); is(is_told, Set(String))
	local function add_problem(text)
		--: is(text, String)
		--: returns()
		if not is_told[text] then
			is_told[text] = true
			problems[#problems + 1] = text
		end
	end
	-- The token that pass 3 is at, and the column where it begins.
	local at_token, at_column = 0, 0
	local evaluate_gap

	-- Returns whether what follows last_token on its line fits as well, from `column` on: up to the first gap that is or can be a line
	-- break. A comment or an annotation at the end of the line may have any length.
	local function does_line_end_fit(last_token, column, max_width)
		--: is(last_token, Number); is(column, Number); is(max_width, Number)
		--: returns(Boolean)
		for i = last_token + 1, count do
			local kind = kinds[token[i] or 0]
			if kind == COMMENT or kind == LONG_COMMENT or kind == ANNOTATION or kind == CLOSED or kind == END then return true end
			local gap = code[i] or 0
			if gap == DEPENDS then
				if hangs[place[i] or 0] or (first[root[owner[i] or 0] or 0] or 0) > at_token then return true end
				gap = evaluate_gap(i, false)
			end
			local table_end = closer[i] or 0
			if table_end > 0 and options.last_separator ~= "keep" and (options.last_separator == "always" or options.last_separator == "on lines" and gap >= LINE) then column = column + 1 end
			if gap >= LINE then return column <= max_width end
			column = column + gap + (width[i] or 0)
			if column > max_width then return false end
			if (tail_width[i] or -1) >= 0 then return true end
		end
		return true
	end
	-- Returns the width of the tokens on one line.
	local function get_width(first_token, last_token)
		--: is(first_token, Number); is(last_token, Number)
		--: returns(Number)
		return (sum[last_token] or 0) - (sum[first_token] or 0) + (width[first_token] or 0)
	end
	-- Returns whether the tokens have no line break that is there in any case.
	local function is_on_one_line(first_token, last_token)
		--: is(first_token, Number); is(last_token, Number)
		--: returns(Boolean)
		local line_end_token = line_last[first_token] or 0
		return line_end_token > last_token or line_end_token == last_token and (tail_width[last_token] or -1) < 0
	end

	-- The node has to start at at_token.
	local function evaluate_width_condition(condition, node)
		--: is(condition, styles.Condition); is(node, Number)
		--: returns(Boolean)
		local max_width, first_token, last_token = condition.number, first[node] or 0, last[node] or 0
		if condition.discriminator == "fits" then
			local column = at_column + get_width(first_token, last_token)
			return is_on_one_line(first_token, last_token) and column <= max_width and does_line_end_fit(last_token, column, max_width)
		elseif condition.discriminator == "first line fits" then
			local line_end_token = line_last[first_token] or 0
			if line_end_token >= last_token and is_on_one_line(first_token, last_token) then
				local column = at_column + get_width(first_token, last_token)
				return column <= max_width and does_line_end_fit(last_token, column, max_width)
			end
			return at_column + get_width(first_token, line_end_token) <= max_width
		end
		local child = last_child[node] or 0
		local child_start = first[child] or 0
		if child == 0 then return false end
		local gap = can_break[child_start + 1] or 0
		local line_end_token = line_last[first_token] or 0
		if gap > 0 and gap <= (last[child] or 0) and line_end_token >= gap - 1 then return at_column + get_width(first_token, gap - 1) <= max_width end
		-- The child is a token of several lines, such as a long string.
		return line_end_token >= child_start and line_end_token <= last_token and (tail_width[line_end_token] or -1) >= 0 and at_column + get_width(first_token, line_end_token) <= max_width
	end

	local function does_next_part_fit(i, max_width)
		--: is(i, Number); is(max_width, Number)
		--: returns(Boolean)
		local column, stop = at_column + 1, next_same[i] or 0
		while stop > 0 and (code[stop] or 0) >= 0 and (code[stop] or 0) < LINE do stop = next_same[stop] or 0 end
		local last_token = stop > 0 and stop - 1 or last[root[owner[i] or 0] or 0] or 0
		local line_end_token = line_last[i] or 0
		if line_end_token < last_token or line_end_token == last_token and (tail_width[line_end_token] or -1) >= 0 then return column + get_width(i, line_end_token) <= max_width end
		column = column + get_width(i, last_token)
		return column <= max_width and (stop > 0 or does_line_end_fit(last_token, column, max_width))
	end
	local step_width = 0
	local function needs_several_lines(node, max_width)
		--: is(node, Number); is(max_width, Number)
		--: returns(Boolean)
		if node == 0 then return false end
		local first_token, last_token = first[node] or 0, last[node] or 0
		return not is_on_one_line(first_token, last_token) or step_width + get_width(first_token, last_token) > max_width
	end
	local function is_node_of_kinds(names, node)
		--: is(names, styles.NameSet); is(node, Number)
		--: returns(Boolean)
		return names.has_name[node_kind_names[node_kind[node] or 0] or ""] == true
	end

	local function create_test(condition)
		--: is(condition, styles.Condition)
		--: returns(ConditionTest)
		local condition_kind = condition.discriminator
		if condition_kind == "no" or condition_kind == "all" or condition_kind == "any" then
			local inner = {} --: is(inner, List(ConditionTest))
			for _, one in ipairs(condition.inner_conditions) do inner[#inner + 1] = create_test(one) end
			local stops_at = condition_kind ~= "all"
			-- "no" has one inner condition.
			return function(i, is_flat)
				for _, one in ipairs(inner) do
					if one(i, is_flat) == stops_at then return condition_kind == "any" end
				end
				return condition_kind ~= "any"
			end
		end
		local text = styles.format_condition(condition)
		local number = atom_of[text]
		if not number then
			number = #atoms + 1
			local atom = { condition = condition, condition_number = number } --: is(atom, BasicCondition)
			atoms[number], facts[number], atom_of[text] = atom, {}, number
			if condition_kind == "fits" or condition_kind == "first line fits" or condition_kind == "last opens" then width_atoms[#width_atoms + 1] = atom
			elseif condition_kind == "has block" then block_atoms[#block_atoms + 1] = atom
			elseif condition_kind == "only" then only_atoms[#only_atoms + 1] = atom
			elseif condition_kind == "broken at" then broken_atoms[#broken_atoms + 1] = atom
			elseif condition_kind == "inside" then inside_atoms[#inside_atoms + 1] = atom
			elseif condition_kind == "more than" then
				for field_index, field in ipairs(field_names) do
					if condition.names.has_name[field] then
						local field_conditions = counted[#token_names + field_index] or {}
						field_conditions[#field_conditions + 1], counted[#token_names + field_index] = atom, field_conditions
					end
				end
			end
		end
		local result_by_node, max_width, names = facts[number] or {}, condition.number, condition.names
		if condition_kind == "fits" or condition_kind == "first line fits" or condition_kind == "last opens" then
			return function(i, is_flat) return is_flat or result_by_node[root[owner[i] or 0] or 0] or false end
		elseif condition_kind == "next fits" then
			return function(i, is_flat) return is_flat or does_next_part_fit(i, max_width) end
		elseif condition_kind == "next spans" then
			return function(i, is_flat) return not is_flat and needs_several_lines(before_node[i] or 0, max_width) end
		elseif condition_kind == "last spans" then
			return function(i, is_flat) return not is_flat and needs_several_lines(after_node[i] or 0, max_width) end
		elseif condition_kind == "next is" then
			return function(i) return is_node_of_kinds(names, before_node[i] or 0) end
		elseif condition_kind == "in annotation" then
			return function(i) return (level[i] or 0) > 0 end
		elseif condition_kind == "ends with" then
			return function(i) return is_node_of_kinds(names, last_child[root[owner[i] or 0] or 0] or 0) end
		elseif condition_kind == "last is" then
			return function(i) return is_node_of_kinds(names, after_node[i] or 0) end
		end
		return function(i) return result_by_node[root[owner[i] or 0] or 0] or false end
	end

	local ANSWERED = { none = NONE, space = SPACE, line = LINE, keep = KEEP, ["line or blank"] = KEPT_LINE, aligned = ALIGNED } --: is(ANSWERED, Map(String, Number))
	local STANDS = { same = 0, column = COLUMN } --: is(STANDS, Map(String, Number))

	local function get_position(number)
		--: is(number, Number)
		--: returns(styles.GrammarPosition)
		local element_after = number % ELEMENT_COUNT
		local element_before = (number - element_after) / ELEMENT_COUNT % ELEMENT_COUNT
		return { inside = node_kind_names[((number - element_after) / ELEMENT_COUNT - element_before) / ELEMENT_COUNT] or "", after = get_element_name(element_before), before = get_element_name(element_after) }
	end
	local function describe_position(position)
		--: is(position, styles.GrammarPosition)
		--: returns(String)
		return "in " .. position.inside .. " between " .. position.after .. " and " .. position.before
	end

	-- Returns the cases of a position, up to the first that always applies.
	local function compile_cases(choice, position, get_code)
		--: is(choice, String); is(position, styles.GrammarPosition); is(get_code, Function({ styles.AnswerCase }, { Number }))
		--: returns(List(CompiledCase))
		local compiled_cases = {} --: is(compiled_cases, List(CompiledCase))
		for _, case in ipairs(styles.list_answer_cases(styles.find_answers(style, choice, position, ties))) do
			local tests = {} --: is(tests, List(ConditionTest))
			for _, one in ipairs(case.conditions) do tests[#tests + 1] = create_test(one) end
			compiled_cases[#compiled_cases + 1] = { code = get_code(case), tests = tests }
			if #tests == 0 then break end
		end
		return compiled_cases
	end
	-- Returns the code of the first case whose conditions hold, or nil.
	local function find_code(cases, i, is_flat)
		--: is(cases, List(CompiledCase)); is(i, Number); is(is_flat, Boolean)
		--: returns(Optional(Number))
		for _, case in ipairs(cases) do
			local is_so = true
			for _, test in ipairs(case.tests) do
				if not test(i, is_flat) then
					is_so = false
					break
				end
			end
			if is_so then return case.code end
		end
		return nil
	end

	-- The positions where the language allows nothing between the two, as in `+=`, whose parts are separate tokens.
	local is_tight = {} --: is(is_tight, Set(Number))
	local function compile_gap(position_number)
		--: is(position_number, Number)
		--: returns(Number)
		local position = get_position(position_number)
		local allowed_gap = allowed_gaps[position.inside .. "\t" .. position.after .. "\t" .. position.before]
		if allowed_gap == "none" or position.before == "annotation_end" then
			codes[position_number], is_tight[position_number] = NONE, true
			return NONE
		elseif not allowed_gap and position.after ~= "comment" and position.after ~= "long_comment" and position.before ~= "comment" and position.before ~= "long_comment" then
			add_problem("the grammar has a place that isn't in lua/formatting/grammar_position_list.lua: " .. describe_position(position) .. ". See lua/annotated_lua/places.lua")
		end
		local cases = compile_cases("gap", position, function(case) return case.answer == "blank" and BLANK + case.number - 1 or ANSWERED[case.answer] or KEEP end)
		local first_case, gap = cases[1], DEPENDS
		if not first_case then
			add_problem("nothing says what stands " .. describe_position(position))
			gap = KEEP
		elseif #first_case.tests == 0 then
			gap = first_case.code
		else
			gap_cases[position_number] = cases
			for _, case in ipairs(cases) do
				if case.code >= LINE or case.code == KEPT_LINE then is_breakable[position_number] = true end
			end
			for _, case in ipairs(styles.list_answer_cases(styles.find_answers(style, "gap", position, ties))) do
				for _, condition in ipairs(case.conditions) do
					local text = styles.format_condition(condition)
					if text:find("next fits", 1, true) or text:find("spans", 1, true) then hangs[position_number] = true end
				end
			end
		end
		codes[position_number] = gap
		return gap
	end

	local depths, depth_cases = {}, {} --: is(depths, Map(Number, Number)); is(depth_cases, Map(Number, List(CompiledCase)))
	local function compile_depth(position_number)
		--: is(position_number, Number)
		--: returns(Number)
		local position = get_position(position_number)
		local cases = compile_cases("depth", position, function(case) return STANDS[case.answer] or case.number end)
		local first_case, depth = cases[1], DEPENDS
		if not first_case then
			depth = DEPENDS - 1
		elseif #first_case.tests == 0 then
			depth = first_case.code
		else
			depth_cases[position_number] = cases
		end
		depths[position_number] = depth
		return depth
	end

	-- By parent, field and child: 0 = apart, 1 = joined, 2 = joined if both have the same operator.
	local joins = {} --: is(joins, Map(Number, Number))
	local function compile_join(number, parent, field, child)
		--: is(number, Number); is(parent, Number); is(field, Number); is(child, Number)
		--: returns(Number)
		local position = { inside = node_kind_names[parent] or "", after = get_element_name(field), before = node_kind_names[child] or "" } --: is(position, styles.GrammarPosition)
		local join = nil --: is(join, Optional(Number))
		for _, case in ipairs(styles.list_answer_cases(styles.find_answers(style, "run", position, ties))) do
			local is_joined = case.answer == "joined"
			local first_condition = case.conditions[1]
			if not first_condition then
				join = is_joined and 1 or join or 0
				break
			elseif #case.conditions == 1 and first_condition.discriminator == "same operator" and is_joined and not join then
				join = 2
			else
				add_problem("whether " .. position.before .. " is joined to " .. position.inside .. " can only depend on same_operator()")
			end
		end
		if not join then add_problem("nothing says whether " .. position.before .. " as " .. position.after .. " of " .. position.inside .. " is joined to it") end
		joins[number] = join or 0
		return join or 0
	end

	local function get_gap_range(i)
		--: is(i, Number)
		--: returns(Number, Number)
		return (ends[token[i - 1] or 0] or 0) + 1, ends[(token[i] or 0) - 1] or 0
	end
	-- Returns the number of line breaks before a token in the source.
	local function count_source_line_breaks(i)
		--: is(i, Number)
		--: returns(Number)
		local from, to = get_gap_range(i)
		local line_break, line_break_count = source:find("\n", from, true), 0
		while line_break and line_break <= to do
			line_break_count = line_break_count + 1
			line_break = source:find("\n", line_break + 1, true)
		end
		return line_break_count
	end

	-- Returns what is possible of an answer between the tokens around the gap.
	local function resolve_gap(i, gap)
		--: is(i, Number); is(gap, Number)
		--: returns(Number)
		if gap == KEEP then
			local line_break_count = count_source_line_breaks(i)
			local from, to = get_gap_range(i)
			gap = line_break_count > 1 and BLANK or line_break_count == 1 and LINE or from > to and NONE or SPACE
		elseif gap == KEPT_LINE then
			gap = count_source_line_breaks(i) > 1 and BLANK or LINE
		elseif gap == ALIGNED then
			gap = SPACE
		end
		local kind_before, kind = kinds[token[i - 1] or 0] or 0, kinds[token[i] or 0] or 0
		if kind == CLOSED or kind_before == BYTE_ORDER_MARK then return NONE end
		if kind == END then return gap >= LINE and LINE or kind_before == COMMENT and gap or NONE end
		local is_in_annotation = (level[i] or 0) > 0
		if kind_before == CLOSED and kind == ANNOTATION then
			-- On the next line, the annotation would continue the one before.
			return BLANK
		elseif kind_before == COMMENT or kind_before == CLOSED or kind_before == FIRST_LINE or kind_before == DIRECTIVE or kind == DIRECTIVE then
			if gap < LINE then gap = LINE end
		end
		-- An empty line would end the annotation.
		if is_in_annotation and gap > LINE then gap = LINE end
		if gap == NONE and not is_tight[place[i] or 0] then
			local one, other = source:byte(ends[token[i - 1] or 0] or 0) or 0, source:byte((ends[(token[i] or 0) - 1] or 0) + 1) or 0
			if IS_WORD[one] and IS_WORD[other] or FUSED[one * 256 + other] then gap = SPACE end
		end
		return gap
	end

	function evaluate_gap(i, is_flat)
		--: is(i, Number); is(is_flat, Boolean)
		--: returns(Number)
		local gap = find_code(gap_cases[place[i] or 0] or {}, i, is_flat)
		if not gap then
			add_problem("nothing says what stands " .. describe_position(get_position(place[i] or 0)) .. " under some conditions")
			gap = KEEP
		end
		return resolve_gap(i, gap)
	end

	-- Pass 1. Parents come before their children, so the open nodes are a stack.
	local open, seen_element, seen_child, run_field, run_count = {}, {}, {}, {}, {}
	--: is(open, List(Number)); is(seen_element, List(Number)); is(seen_child, List(Number)); is(run_field, List(Number)); is(run_count, List(Number))
	-- The end of the last item of each open table, by the depth in the stack.
	local item_end = {} --: is(item_end, List(Number))
	local function find_positions()
		local depth, next_node, nodes, annotation_level = 0, 1, #node_kind, 0
		local drops_separators = options.last_separator ~= "keep"
		count = 0
		for token_index = 1, #kinds do
			local kind = kinds[token_index] or 0
			local is_dropped = false
			if drops_separators and (kind == COMMA or kind == SEMICOLON) then
				local next_token = token_index + 1
				while true do
					local next_kind = kinds[next_token]
					if next_kind == WHITESPACE or next_kind == MARKER or next_kind == COMMENT or next_kind == LONG_COMMENT then next_token = next_token + 1 else break end
				end
				is_dropped = kinds[next_token] == BRACE
			end
			if kind == SEMICOLON and annotation_level > 0 and options.has_semicolons_within_annotation_lines then
				local above, from = depth, (ends[token_index - 1] or 0) + 1
				while above > 1 and (node_to[open[above] or 0] or 0) < from do above = above - 1 end
				is_dropped = is_dropped or node_kind[open[above] or 0] == ANNOTATION_NODE
			end
			if kind ~= WHITESPACE and kind ~= MARKER and not is_dropped then
				local start_byte = (ends[token_index - 1] or 0) + 1
				if kind == CLOSED then
					while node_kind[open[depth] or 0] ~= ANNOTATION_NODE do
						last[open[depth] or 0] = count
						depth = depth - 1
					end
				else
					while depth > 1 and (node_to[open[depth] or 0] or 0) < start_byte do
						last[open[depth] or 0] = count
						if node_kind[open[depth - 1] or 0] == TABLE_NODE then item_end[depth - 1] = count end
						depth = depth - 1
					end
				end
				count = count + 1
				local i = count
				local owner_node = open[depth] or 0
				local element_before = seen_element[depth] or 0
				token[i], owner[i], level[i], closer[i] = token_index, owner_node, annotation_level, 0
				after_node[i], before_node[i] = seen_child[depth] or 0, 0
				local element_after = kind
				if kind ~= CLOSED and kind ~= END and kind ~= COMMENT and kind ~= LONG_COMMENT and node_from[next_node] == start_byte or next_node == 1 then
					local is_first = true
					while next_node <= nodes and (node_from[next_node] == start_byte or next_node == 1) do
						local node = next_node
						next_node = next_node + 1
						local parent, field, child_kind = node_parent[node] or 0, node_field[node] or 0, node_kind[node] or 0
						if is_first and depth > 0 then
							element_after, before_node[i] = field, node
							is_first = false
						end
						if depth > 0 then seen_element[depth], seen_child[depth] = field, node end
						depth = depth + 1
						open[depth], seen_element[depth], seen_child[depth], item_end[depth] = node, 0, 0, 0
						first[node], root[node], last_child[node], run_field[node], run_count[node] = i, node, 0, 0, 0
						holder[node] = parent > 0 and (IS_BLOCK[field] and root[parent] or holder[parent]) or 0
						for a = 1, #atoms do
							local result_by_node = facts[a]
							if result_by_node then result_by_node[node] = false end
						end
						for _, atom in ipairs(only_atoms) do
							local result_by_node = facts[atom.condition_number]
							if result_by_node then result_by_node[node] = true end
						end
						for _, atom in ipairs(inside_atoms) do
							local result_by_node = facts[atom.condition_number]
							if result_by_node then result_by_node[node] = is_node_of_kinds(atom.condition.names, parent) end
						end
						if parent > 0 then
							local number = ((node_kind[parent] or 0) * ELEMENT_COUNT + field) * ELEMENT_COUNT + child_kind
							local join = joins[number] or compile_join(number, node_kind[parent] or 0, field, child_kind)
							local parent_root = root[parent] or 0
							if join == 1 or join == 2 and node_operator[node] == node_operator[parent] then
								root[node] = parent_root
							else
								last_child[parent_root] = node
								for _, atom in ipairs(only_atoms) do
									local result_by_node = facts[atom.condition_number]
									if result_by_node and not is_node_of_kinds(atom.condition.names, node) then result_by_node[parent_root] = false end
								end
							end
							local field_conditions = counted[field]
							if field_conditions then
								if run_field[parent] ~= field then run_field[parent], run_count[parent] = field, 0 end
								local item_count = (run_count[parent] or 0) + 1
								run_count[parent] = item_count
								for _, atom in ipairs(field_conditions) do
									local result_by_node = facts[atom.condition_number]
									if result_by_node and item_count > atom.condition.number then result_by_node[parent_root] = true end
								end
							end
						end
					end
					seen_element[depth] = kind
				else
					seen_element[depth] = kind
					if kind ~= COMMENT and kind ~= LONG_COMMENT and kind ~= COMMA and kind ~= SEMICOLON then seen_child[depth] = 0 end
				end
				if kind == BLOCK_END or kind == UNTIL then
					for _, atom in ipairs(block_atoms) do
						local result_by_node, enclosing_node = facts[atom.condition_number], holder[owner_node] or 0
						-- What is known for a node is known for those around it, so each is set only once.
						while result_by_node and enclosing_node > 0 and not result_by_node[enclosing_node] do
							result_by_node[enclosing_node] = true
							enclosing_node = holder[enclosing_node] or 0
						end
					end
				end
				place[i] = ((node_kind[owner_node] or 0) * ELEMENT_COUNT + element_before) * ELEMENT_COUNT + element_after
				if kind == ANNOTATION then
					annotation_level = annotation_level + 1
				elseif kind == CLOSED then
					annotation_level = annotation_level - 1
					last[open[depth] or 0] = i
					depth = depth - 1
				elseif kind == BRACE and drops_separators and node_kind[owner_node] == TABLE_NODE and (item_end[depth] or 0) > 0 then
					closer[(item_end[depth] or 0) + 1] = i
				end
			end
		end
		while depth > 0 do
			last[open[depth] or 0] = count
			depth = depth - 1
		end
	end

	-- Returns whether the gap is between two statements of an annotation that need a ";".
	local function is_between_annotation_statements(i)
		--: is(i, Number)
		--: returns(Boolean)
		if not options.has_semicolons_within_annotation_lines or (level[i] or 0) == 0 or node_kind[owner[i] or 0] ~= ANNOTATION_NODE then return false end
		local kind = kinds[token[i] or 0]
		return (after_node[i] or 0) > 0 and (before_node[i] or 0) > 0 and kind ~= COMMENT and kind ~= LONG_COMMENT
	end

	-- Pass 2.
	local latest = {} --: is(latest, List(Number))
	local function measure()
		local has_wide = source:find("[\128-\255]") ~= nil
		for node = 1, #node_kind do latest[node] = 0 end
		-- Backward, so that a comment finds the child that comes after it.
		for i = count, 2, -1 do
			local own = root[owner[i] or 0] or 0
			next_same[i] = latest[own] or 0
			latest[own] = i
			local kind = kinds[token[i] or 0]
			if (kind == COMMENT or kind == LONG_COMMENT) and (next_same[i] or 0) > 0 and owner[next_same[i] or 0] == owner[i] then before_node[i] = before_node[next_same[i] or 0] or 0 end
		end
		for _, atom in ipairs(broken_atoms) do
			local own_facts, where = facts[atom.condition_number] or {}, atom.condition.where
			for i = count, 2, -1 do
				if where and styles.does_pattern_match(where, get_position(place[i] or 0)) then own_facts[root[owner[i] or 0] or 0] = count_source_line_breaks(i) > 0 end
			end
		end
		sum[0] = 0
		local before = 0
		for i = 1, count do
			local token_index = token[i] or 0
			local kind = kinds[token_index] or 0
			local from, to = (ends[token_index - 1] or 0) + 1, ends[token_index] or 0
			local own, tail = to - from + 1, -1
			if SPANS[kind] and own > 1 then
				local stop = source:find("\n", from, true)
				if stop and stop <= to then
					local text = source:sub(from, to)
					own, tail = count_columns(source:sub(from, stop - 1), options.tab_width), count_columns(text:match("[^\n]*$") or "", options.tab_width)
				end
			elseif kind == FIRST_LINE or kind == DIRECTIVE or kind == BYTE_ORDER_MARK then
				own = 0
			end
			if has_wide and tail < 0 and own > 1 and source:sub(from, to):find("[\128-\255]") then own = count_columns(source:sub(from, to), options.tab_width) end
			width[i], tail_width[i] = own, tail
			local gap = NONE
			if i > 1 then
				local number = place[i] or 0
				gap = codes[number] or compile_gap(number)
				-- Not when pass 3 asks for it: pass 1 has to know its conditions.
				if not depths[number] then compile_depth(number) end
				if gap == DEPENDS then
					code[i] = DEPENDS
					gap = evaluate_gap(i, true)
				else
					gap = resolve_gap(i, gap)
					code[i] = gap
				end
			end
			before = before + own + (gap == SPACE and (is_between_annotation_statements(i) and 2 or 1) or 0)
			sum[i] = before
			-- Until the loop below, this is whether a line begins here in any case.
			line_last[i] = gap >= LINE and 1 or 0
		end
		local line_end_token, next_breakable_gap = count, count + 1
		can_break[count + 1] = next_breakable_gap
		for i = count, 1, -1 do
			local begins_line = line_last[i] == 1
			if (tail_width[i] or -1) >= 0 then line_end_token = i end
			line_last[i] = line_end_token
			if begins_line then line_end_token = i - 1 end
			if begins_line or code[i] == DEPENDS and is_breakable[place[i] or 0] then next_breakable_gap = i end
			can_break[i] = next_breakable_gap
		end
	end

	-- Pass 3. The lines of a node are indented by base_steps from the left edge, or from the column of base_token if that is not 0. steps and
	-- steps_from are the same for a token.
	local base_steps, base_token, is_open, anchor = {}, {}, {}, {} --: is(base_steps, List(Number)); is(base_token, List(Number)); is(is_open, List(Boolean)); is(anchor, List(Number))
	local steps, steps_from, column, line = {}, {}, {}, {} --: is(steps, List(Number)); is(steps_from, List(Number)); is(column, List(Number)); is(line, List(Number))
	-- The indentation of the line with the outermost open annotation.
	local note_steps, note_token = {}, {} --: is(note_steps, List(Number)); is(note_token, List(Number))
	local rows = {} --: is(rows, List(Number))
	local function decide_gaps()
		local next_node, nodes, lines, noted_steps, noted_token = 1, #node_kind, 1, 0, 0
		at_column = 0
		for i = 1, count do
			local gap, line_steps, line_base_token = NONE, 0, 0
			local t = token[i] or 0
			at_token = i
			if i > 1 then
				local node, number = root[owner[i] or 0] or 0, place[i] or 0
				local depth = depths[number] or DEPENDS - 1
				if depth == DEPENDS then depth = find_code(depth_cases[number] or {}, i, false) or DEPENDS - 1 end
				line_steps, line_base_token = base_steps[node] or 0, base_token[node] or 0
				step_width = (line_base_token > 0 and column[line_base_token] or 0) + (line_steps + (depth > 0 and depth or 0)) * indentation_width
				gap = code[i] or 0
				if gap == DEPENDS then
					gap = evaluate_gap(i, false)
					code[i] = gap
				end
				if gap >= LINE then
					if depth < COLUMN then
						add_problem("nothing says where a line stands that begins " .. describe_position(get_position(number)))
						depth = 0
					end
					if depth ~= 0 then is_open[node] = true end
				end
				if depth == 0 then
					is_open[node] = false
				elseif depth == COLUMN then
					if (anchor[node] or 0) == 0 then
						anchor[node] = i
						if gap >= LINE then line_steps = line_steps + 1 end
					elseif is_open[node] then
						line_steps, line_base_token = 0, anchor[node] or 0
					end
				elseif is_open[node] and depth > 0 then
					line_steps = line_steps + depth
				end
				if codes[number] == ALIGNED or gap_cases[number] and gap == SPACE and find_code(gap_cases[number] or {}, i, false) == ALIGNED then rows[#rows + 1] = i end
			end
			local noted = level[i] or 0
			if gap >= LINE then
				lines = lines + gap - 1
				if noted > 0 then
					at_column = (noted_token > 0 and column[noted_token] or 0) + noted_steps * indentation_width + 4 * noted + (line_steps - noted_steps) * annotation_indentation_width
				else
					at_column = (line_base_token > 0 and column[line_base_token] or 0) + line_steps * indentation_width
				end
			else
				at_column = at_column + gap
			end
			steps[i], steps_from[i], column[i], line[i] = line_steps, line_base_token, at_column, lines
			if kinds[t] == ANNOTATION and noted == 0 then noted_steps, noted_token = line_steps, line_base_token end
			note_steps[i], note_token[i] = noted_steps, noted_token
			while next_node <= nodes and first[next_node] == i do
				if root[next_node] == next_node then
					base_steps[next_node], base_token[next_node], is_open[next_node], anchor[next_node] = line_steps, line_base_token, false, 0
					for _, basic_condition in ipairs(width_atoms) do
						local result_by_node = facts[basic_condition.condition_number]
						if result_by_node then result_by_node[next_node] = evaluate_width_condition(basic_condition.condition, next_node) end
					end
				end
				next_node = next_node + 1
			end
			if (tail_width[i] or -1) >= 0 then
				at_column = tail_width[i] or 0
				local from, to = (ends[t - 1] or 0) + 1, ends[t] or 0
				local _, line_break_count = source:sub(from, to):gsub("\n", "")
				lines = lines + line_break_count
			else
				at_column = at_column + (width[i] or 0)
			end
		end
	end

	-- Aligns gaps. Rows are neighbors on consecutive lines, each beginning with its own node. Of several gaps in a row, the leftmost is
	-- aligned first.
	local padding, rank = {}, {} --: is(padding, Map(Number, Number)); is(rank, Map(Number, Number))
	-- Returns whether both are before the same thing in the same kind of node, such as in `a =` and `["b"] =`.
	local function is_alignable(one, other)
		--: is(one, Number); is(other, Number)
		--: returns(Boolean)
		if one == other then return true end
		local a, b = get_position(one), get_position(other)
		return a.inside == b.inside and a.before == b.before
	end
	local function align_rows()
		local round_count = 1
		for index, i in ipairs(rows) do
			local before = rows[index - 1]
			rank[i] = before and line[before] == line[i] and (rank[before] or 1) + 1 or 1
			round_count = math.max(round_count, rank[i] or 1)
		end
		for round = 1, round_count do
			local group, widest = {}, 0 --: is(group, List(Number))
			local places = {} --: is(places, List(Number))
			local function pad_group()
				for index, i in ipairs(group) do padding[i] = widest - (places[index] or 0) end
				group, places, widest = {}, {}, 0
			end
			-- Returns how far the gaps to the left have moved this gap of the row.
			local function get_earlier_padding(at)
				--: is(at, Number)
				--: returns(Number)
				local padding_sum, index = 0, at - 1
				while index >= 1 and line[rows[index] or 0] == line[rows[at] or 0] do
					padding_sum, index = padding_sum + (padding[rows[index] or 0] or 0), index - 1
				end
				return padding_sum
			end
			for at, i in ipairs(rows) do
				if rank[i] == round then
					local node = owner[i] or 0
					local start = first[node] or 0
					local begins = start == 1 or (code[start] or 0) >= LINE
					local before = group[#group]
					local is_next = before and is_alignable(place[before] or 0, place[i] or 0) and node_parent[owner[before] or 0] == node_parent[node] and line[i] == (line[before] or 0) + 1
					if not is_next then pad_group() end
					if begins and line[start] == line[i] then
						local own = (column[i] or 0) + (round > 1 and get_earlier_padding(at) or 0)
						group[#group + 1], places[#places + 1] = i, own
						widest = math.max(widest, own)
					end
				end
			end
			pad_group()
		end
	end

	-- Pass 4.
	local indentations = {} --: is(indentations, Map(Number, String))
	local ANNOTATION_MARKER = "--:"
	local function spaces(number)
		--: is(number, Number)
		--: returns(String)
		return (" "):rep(number)
	end
	local function list_gap_edits()
		--: returns(List(edits.Edit))
		local gap_edits = {} --: is(gap_edits, List(edits.Edit))
		-- By the tokens that other lines are indented from: the indentation of a line that would begin with the token.
		local stands_at = {} --: is(stands_at, Map(Number, String))
		local wanted = {} --: is(wanted, Set(Number))
		for i = 1, count do
			local from = steps_from[i] or 0
			if from > 0 then wanted[from] = true end
		end
		local has_columns = next(wanted) ~= nil or #rows > 0
		local indentation, current_column = "", 0
		local function indented(number, from)
			--: is(number, Number); is(from, Number)
			--: returns(String)
			if from > 0 then return (stands_at[from] or "") .. options.indentation_unit:rep(number) end
			local known = indentations[number]
			if not known then
				known = options.indentation_unit:rep(number)
				indentations[number] = known
			end
			return known
		end
		local space_after_marker = ""
		for i = 1, count do
			local token_index = token[i] or 0
			local kind, own = kinds[token_index] or 0, i > 1 and code[i] or NONE
			local from, to = get_gap_range(i)
			local text = ""
			if own == SPACE then
				text = (is_between_annotation_statements(i) and "; " or " ") .. spaces(padding[i] or 0)
			elseif own >= LINE then
				local annotation_level = level[i] or 0
				if kind == END then
					text = options.line_end
				elseif kind == DIRECTIVE then
					text = options.line_end:rep(own - 1)
				elseif annotation_level > 0 then
					local start = options.line_end .. indented(note_steps[i] or 0, note_token[i] or 0)
					text = (start .. ANNOTATION_MARKER:rep(annotation_level)):rep(own - 2) .. start .. (ANNOTATION_MARKER .. space_after_marker):rep(annotation_level) .. options.annotation_indentation_unit:rep((steps[i] or 0) - (note_steps[i] or 0))
				else
					indentation = indented(steps[i] or 0, steps_from[i] or 0)
					text = options.line_end:rep(own - 1) .. indentation
				end
				-- The tokens of a first line and of a directive include their line end.
				local before = kinds[token[i - 1] or 0]
				if (before == FIRST_LINE or before == DIRECTIVE) and source:sub(from - 1, from - 1) == "\n" then text = text:sub(#options.line_end + 1) end
			end
			if has_columns then
				if own >= LINE then current_column = count_columns(text:match("[^\n]*$") or "", options.tab_width) else current_column = current_column + #text end
				if wanted[i] then stands_at[i] = indentation .. spaces(current_column - count_columns(indentation, options.tab_width)) end
				if (tail_width[i] or -1) >= 0 then current_column = tail_width[i] or 0 else current_column = current_column + (width[i] or 0) end
			end
			local closing_token = closer[i] or 0
			if closing_token > 0 and (options.last_separator == "always" or options.last_separator == "on lines" and (code[closing_token] or 0) >= LINE) then text = options.separator_mark .. text end
			if to - from + 1 ~= #text or #text > 0 and source:sub(from, to) ~= text then gap_edits[#gap_edits + 1] = { from_byte = from - 1, to_byte = to, replacement = text } end
			if kinds[token[i - 1] or 0] == ANNOTATION and i > 1 then space_after_marker = own == SPACE and " " or "" end
		end
		return gap_edits
	end

	return function(tree)
		--: is(tree, programs.FlatSyntaxTree)
		source, kinds, ends = tree.source, tree.token_kind, tree.token_end
		node_kind, node_from, node_to = tree.node_kind, tree.node_start, tree.node_end
		node_parent, node_field, node_operator = tree.node_parent, tree.node_field, tree.node_operator
		-- Problems are only found while an answer is computed, so the answers have to be computed again for each program that has problems.
		if #problems > 0 then codes, depths, joins = {}, {}, {} end
		problems, is_told, rows, padding, rank = {}, {}, {}, {}, {}
		-- The first program with a position adds the conditions of that position, which pass 1 has to know. So the passes are repeated
		-- until none is new.
		local previous_condition_count = -1
		while previous_condition_count ~= #atoms do
			previous_condition_count = #atoms
			find_positions()
			measure()
		end
		decide_gaps()
		align_rows()
		return list_gap_edits(), problems
	end
end

return M
