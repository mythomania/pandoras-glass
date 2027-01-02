-- A style: data that answers how each position in the code is written. As it is data, find_faults can list what it leaves open without any
-- code to format. Styles are made of other styles.
--
-- A position is a kind of node and two neighbors in it, each a token or the field of a child: `Table`, `,`, `items`. The questions about
-- it:
--   gap: What is between the two: "none", "space", "line", "blank" (`number` empty lines), "keep" (as the author has it, with at most one
--     empty line), "line or blank" (a line break, and the author's empty line if there is one), "aligned" (spaces, so that it's below the
--     same position of the rows around it).
--   depth: The indentation of a line that begins there: "same" as the node, "deeper" (by `number` steps), "column" (below what follows the
--     first such gap of the node).
--   run: Asked with a kind, a field and the kind of the child: whether the gaps of the child are decided and indented as if they were the
--     parent's own: "joined", "apart".
-- Any other question is a choice of formatting.spelling, which is asked once for all of the code.
--
-- Conditions are facts about a node, so all gaps that ask the same get the same answer. The node includes everything that is joined to it.
-- They depend on the tree, on decisions further out and on how wide something would be on one line, but never on decisions further in, so
-- formatting takes linear time.
--   fits(width): The node, with what must follow on its line, fits on the rest of the line where it starts.
--   first_line_fits(width): The same up to the first line break that is there in any case.
--   last_opens(width): Everything before the last child fits, and that child up to its first gap that can be a line break.
--   ends_with(kinds): The last child is of one of these kinds.
--   next_fits(width): What comes after this gap fits on the line, up to the next gap of the node that can be a line break.
--   next_is, last_is(kinds): The kind of the child after or before this gap, not counting comments and separators in between.
--   next_spans, last_spans(width): That child would take more than one line.
--   more_than(number, fields): One of the lists in these fields has more items than this. more_than(0, "key"): Some item has a key.
--   has_block(): A block of the node contains another block at any depth. A block is anything that ends with `end` or `until`.
--   only(kinds): The node contains nothing but these.
--   inside(kinds): The node is in one of these.
--   in_annotation(): The gap is in an annotation.
--   same_operator(): For run: parent and child have the same operator.
--   broken_at(where): The author has a line break at the first such gap of the node.
--   no, all, any: Combine conditions.
local M = {}

--: NameSet = { name_list = List(String), has_name = Set(String) }
-- Matches the positions that have one of the names in each of these sets. nil matches everything.
--: PositionPattern = { inside = Optional(NameSet), after = Optional(NameSet), before = Optional(NameSet) }
--: GrammarPosition = { inside = String, after = String, before = String }
--: Condition = { discriminator = String, number = Number, names = NameSet, where = Optional(PositionPattern), inner_conditions = List(Condition) }
--: Style = { discriminator = String, choice = String, where = Optional(PositionPattern), answer = String, number = Number, condition = Optional(Condition), inner_styles = List(Style) }

local ANSWERS = {
	gap = { "none", "space", "line", "blank", "keep", "line or blank", "aligned" },
	depth = { "same", "deeper", "column" },
	run = { "joined", "apart" },
}
--: is(ANSWERS, Map(String, List(String)))
M.ANSWERS = ANSWERS

local function create_name_set(text)
	--: is(text, String)
	--: returns(NameSet)
	local list, set = {}, {} --: is(list, List(String)); is(set, Set(String))
	for word in text:gmatch("%S+") do
		list[#list + 1], set[word] = word, true
	end
	return { name_list = list, has_name = set }
end

-- Each argument is a list of names, separated by spaces, such as "{ ,". "_" stands for any.
function M.position_pattern(inside, after, before)
	--: is(inside, String); is(after, String); is(before, String)
	--: returns(PositionPattern)
	local where = { inside = nil, after = nil, before = nil } --: is(where, PositionPattern)
	if inside ~= "_" then where.inside = create_name_set(inside) end
	if after ~= "_" then where.after = create_name_set(after) end
	if before ~= "_" then where.before = create_name_set(before) end
	return where
end

local function create_answer(choice, position_pattern, answer_text, number)
	--: is(choice, String); is(position_pattern, Optional(PositionPattern)); is(answer_text, String); is(number, Number)
	--: returns(Style)
	return { discriminator = "answer", choice = choice, where = position_pattern, answer = answer_text, number = number, condition = nil, inner_styles = {} }
end
local function combine_styles(discriminator, styles)
	--: is(discriminator, String); is(styles, List(Style))
	--: returns(Style)
	return { discriminator = discriminator, choice = "", where = nil, answer = "", number = 0, condition = nil, inner_styles = styles }
end

function M.gap(where, text)
	--: is(where, PositionPattern); is(text, String)
	--: returns(Style)
	return create_answer("gap", where, text, 1)
end
function M.blank(where, lines)
	--: is(where, PositionPattern); is(lines, Number)
	--: returns(Style)
	return create_answer("gap", where, "blank", lines)
end
function M.depth(where, text)
	--: is(where, PositionPattern); is(text, String)
	--: returns(Style)
	return create_answer("depth", where, text, 1)
end
function M.deeper(where, steps)
	--: is(where, PositionPattern); is(steps, Number)
	--: returns(Style)
	return create_answer("depth", where, "deeper", steps)
end
function M.run(where, text)
	--: is(where, PositionPattern); is(text, String)
	--: returns(Style)
	return create_answer("run", where, text, 0)
end
function M.spelling(choice, text)
	--: is(choice, String); is(text, String)
	--: returns(Style)
	return create_answer(choice, nil, text, 0)
end
-- Gives the answer of the first style that has one.
function M.first_match(of)
	--: is(of, List(Style))
	--: returns(Style)
	return combine_styles("first", of)
end
-- Gives the answer of any of the styles that has one. If two answers differ, the style has a fault.
function M.together(of)
	--: is(of, List(Style))
	--: returns(Style)
	return combine_styles("together", of)
end
-- Like first_match, and declares that these styles belong together: only within one tie may there be line breaks both before and after what
-- separates two children.
function M.tie(of)
	--: is(of, List(Style))
	--: returns(Style)
	return combine_styles("tie", of)
end
function M.when(condition, style)
	--: is(condition, Condition); is(style, Style)
	--: returns(Style)
	return { discriminator = "when", choice = "", where = nil, answer = "", number = 0, condition = condition, inner_styles = { style } }
end

local function create_condition(discriminator, number, names, conditions)
	--: is(discriminator, String); is(number, Number); is(names, String); is(conditions, List(Condition))
	--: returns(Condition)
	return { discriminator = discriminator, number = number, names = create_name_set(names), where = nil, inner_conditions = conditions }
end
function M.fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("fits", width, "", {})
end
function M.first_line_fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("first line fits", width, "", {})
end
function M.last_opens(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("last opens", width, "", {})
end
function M.ends_with(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return create_condition("ends with", 0, kinds, {})
end
function M.next_fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("next fits", width, "", {})
end
function M.next_spans(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("next spans", width, "", {})
end
function M.last_spans(width)
	--: is(width, Number)
	--: returns(Condition)
	return create_condition("last spans", width, "", {})
end
function M.next_is(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return create_condition("next is", 0, kinds, {})
end
function M.last_is(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return create_condition("last is", 0, kinds, {})
end
function M.more_than(number, fields)
	--: is(number, Number); is(fields, String)
	--: returns(Condition)
	return create_condition("more than", number, fields, {})
end
function M.has_block()
	--: returns(Condition)
	return create_condition("has block", 0, "", {})
end
function M.only(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return create_condition("only", 0, kinds, {})
end
function M.inside(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return create_condition("inside", 0, kinds, {})
end
function M.in_annotation()
	--: returns(Condition)
	return create_condition("in annotation", 0, "", {})
end
function M.same_operator()
	--: returns(Condition)
	return create_condition("same operator", 0, "", {})
end
function M.broken_at(where)
	--: is(where, PositionPattern)
	--: returns(Condition)
	return { discriminator = "broken at", number = 0, names = create_name_set(""), where = where, inner_conditions = {} }
end
function M.not_(of)
	--: is(of, Condition)
	--: returns(Condition)
	return create_condition("no", 0, "", { of })
end
function M.all_of(of)
	--: is(of, List(Condition))
	--: returns(Condition)
	return create_condition("all", 0, "", of)
end
function M.any_of(of)
	--: is(of, List(Condition))
	--: returns(Condition)
	return create_condition("any", 0, "", of)
end

local function includes_name(names, name)
	--: is(names, Optional(NameSet)); is(name, String)
	--: returns(Boolean)
	return names == nil or names.has_name[name] == true
end
local function does_pattern_match(position_pattern, position)
	--: is(position_pattern, Optional(PositionPattern)); is(position, GrammarPosition)
	--: returns(Boolean)
	return position_pattern == nil or includes_name(position_pattern.inside, position.inside) and includes_name(position_pattern.after, position.after) and includes_name(position_pattern.before, position.before)
end
M.does_pattern_match = does_pattern_match

local function format_names(names)
	--: is(names, Optional(NameSet))
	--: returns(String)
	return names and table.concat(names.name_list, " ") or "_"
end
local function format_pattern(where)
	--: is(where, PositionPattern)
	--: returns(String)
	return format_names(where.inside) .. ": " .. format_names(where.after) .. " | " .. format_names(where.before)
end

-- Returns the same text for equal conditions.
local function format_condition(condition_to_format)
	--: is(condition_to_format, Condition)
	--: returns(String)
	local parts = { condition_to_format.discriminator } --: is(parts, List(String))
	if condition_to_format.number ~= 0 then parts[#parts + 1] = tostring(condition_to_format.number) end
	if #condition_to_format.names.name_list > 0 then parts[#parts + 1] = format_names(condition_to_format.names) end
	if condition_to_format.where then parts[#parts + 1] = format_pattern(condition_to_format.where) end
	for _, inner in ipairs(condition_to_format.inner_conditions) do parts[#parts + 1] = "(" .. format_condition(inner) .. ")" end
	return table.concat(parts, " ")
end
M.format_condition = format_condition

-- What a style answers at one position, without what doesn't apply or can't be reached there. nil if it has no answer.
-- TieNumbers numbers the ties that were found so far.
--: PositionAnswers = { discriminator = String, answer = String, number = Number, tie = Number, is_general = Boolean, condition = Optional(Condition), alternatives = List(PositionAnswers), is_certain = Boolean }
--: TieNumbers = { number_by_style = Map(Style, Number), count = Number }

local function find_answers(style, choice, position, tie, ties)
	--: is(style, Style); is(choice, String); is(position, GrammarPosition); is(tie, Number); is(ties, TieNumbers)
	--: returns(Optional(PositionAnswers))
	if style.discriminator == "answer" then
		local where = style.where
		if style.choice ~= choice or not does_pattern_match(where, position) then return nil end
		local is_general = where ~= nil and not (where.inside and where.after and where.before)
		return { discriminator = "answer", answer = style.answer, number = style.number, tie = tie, is_general = is_general, condition = nil, alternatives = {}, is_certain = true }
	end
	local tie_number = tie
	if style.discriminator == "tie" then
		if not ties.number_by_style[style] then
			ties.count = ties.count + 1
			ties.number_by_style[style] = ties.count
		end
		tie_number = ties.number_by_style[style] or 0
	end
	local of, is_certain = {}, false --: is(of, List(PositionAnswers))
	for _, one in ipairs(style.inner_styles) do
		local inner = find_answers(one, choice, position, tie_number, ties)
		if inner then
			of[#of + 1] = inner
			is_certain = is_certain or inner.is_certain
			if inner.is_certain and style.discriminator ~= "together" then break end
		end
	end
	local only = of[1]
	if not only then return nil end
	if style.discriminator == "when" then
		return { discriminator = "when", answer = "", number = 0, tie = tie_number, is_general = false, condition = style.condition, alternatives = of, is_certain = false }
	elseif #of == 1 then
		return only
	end
	return { discriminator = style.discriminator == "together" and "together" or "first", answer = "", number = 0, tie = tie_number, is_general = false, condition = nil, alternatives = of, is_certain = is_certain }
end
function M.create_tie_numbers()
	--: returns(TieNumbers)
	return { number_by_style = {}, count = 0 }
end
function M.find_answers(style, choice, position, ties)
	--: is(style, Style); is(choice, String); is(position, GrammarPosition); is(ties, TieNumbers)
	--: returns(Optional(PositionAnswers))
	return find_answers(style, choice, position, 0, ties)
end

-- Returns the answers in the order in which they are tried, each with all conditions that it needs.
--: AnswerCase = { answer = String, number = Number, tie = Number, is_general = Boolean, conditions = List(Condition) }
function M.list_answer_cases(answers)
	--: is(answers, Optional(PositionAnswers))
	--: returns(List(AnswerCase))
	local cases = {} --: is(cases, List(AnswerCase))
	local function add(inner, conditions)
		--: is(inner, PositionAnswers); is(conditions, List(Condition))
		--: returns()
		if inner.discriminator == "answer" then
			cases[#cases + 1] = { answer = inner.answer, number = inner.number, tie = inner.tie, is_general = inner.is_general, conditions = conditions }
			return
		end
		local case_conditions = conditions
		if inner.condition then
			case_conditions = {}
			for _, each in ipairs(conditions) do case_conditions[#case_conditions + 1] = each end
			case_conditions[#case_conditions + 1] = inner.condition
		end
		for _, each in ipairs(inner.alternatives) do add(each, case_conditions) end
	end
	if answers then add(answers, {}) end
	return cases
end

-- What is asked of a style, by its parts ------------------------------------------------------

-- Whether each condition that isn't made of others holds, by its text.
--: ConditionValues = Map(String, Boolean)

local function does_condition_hold(condition_to_check, condition_values)
	--: is(condition_to_check, Condition); is(condition_values, ConditionValues)
	--: returns(Boolean)
	if condition_to_check.discriminator == "no" then
		local inner = condition_to_check.inner_conditions[1]
		return inner ~= nil and not does_condition_hold(inner, condition_values)
	elseif condition_to_check.discriminator == "all" then
		for _, inner in ipairs(condition_to_check.inner_conditions) do
			if not does_condition_hold(inner, condition_values) then return false end
		end
		return true
	elseif condition_to_check.discriminator == "any" then
		for _, inner in ipairs(condition_to_check.inner_conditions) do
			if does_condition_hold(inner, condition_values) then return true end
		end
		return false
	end
	return condition_values[format_condition(condition_to_check)] or false
end

-- Returns the answer under these conditions, or nil, and the other answer if two of a `together` differ.
local function decide(answers, condition_values)
	--: is(answers, PositionAnswers); is(condition_values, ConditionValues)
	--: returns(Optional(PositionAnswers), Optional(PositionAnswers))
	if answers.discriminator == "answer" then return answers, nil end
	if answers.condition and not does_condition_hold(answers.condition, condition_values) then return nil, nil end
	local first_answer = nil --: is(first_answer, Optional(PositionAnswers))
	for _, inner in ipairs(answers.alternatives) do
		local decided_answer, conflicting_answer = decide(inner, condition_values)
		if conflicting_answer then return decided_answer, conflicting_answer end
		if decided_answer then
			if answers.discriminator ~= "together" then return decided_answer, nil end
			if first_answer and (first_answer.answer ~= decided_answer.answer or first_answer.number ~= decided_answer.number) then return first_answer, decided_answer end
			first_answer = first_answer or decided_answer
		end
	end
	return first_answer, nil
end

-- The kinds that the children around a gap can have according to the grammar.
--: NeighborKinds = { next = Optional(Set(String)), last = Optional(Set(String)) }

local function is_subset(names, superset)
	--: is(names, NameSet); is(superset, NameSet)
	--: returns(Boolean)
	for _, name in ipairs(names.name_list) do
		if not superset.has_name[name] then return false end
	end
	return true
end
local function is_disjoint(names, other_names)
	--: is(names, NameSet); is(other_names, NameSet)
	--: returns(Boolean)
	for _, name in ipairs(names.name_list) do
		if other_names.has_name[name] then return false end
	end
	return true
end

-- A condition holds wherever one with a higher rank and the same width does.
local WIDTH_CONDITION_RANK = { ["first line fits"] = 1, fits = 2 } --: is(WIDTH_CONDITION_RANK, Map(String, Number))

-- Returns whether b holds wherever a does.
local function implies(a, b)
	--: is(a, Condition); is(b, Condition)
	--: returns(Boolean)
	local rank, other_rank = WIDTH_CONDITION_RANK[a.discriminator], WIDTH_CONDITION_RANK[b.discriminator]
	if rank and other_rank then return other_rank <= rank and b.number >= a.number end
	if a.discriminator ~= b.discriminator then return false end
	if a.discriminator == "last opens" or a.discriminator == "next fits" then return b.number >= a.number end
	if a.discriminator == "next spans" or a.discriminator == "last spans" then return b.number <= a.number end
	if a.discriminator == "next is" or a.discriminator == "last is" or a.discriminator == "inside" or a.discriminator == "only" or a.discriminator == "ends with" then return is_subset(a.names, b.names) end
	if a.discriminator == "more than" then return b.number <= a.number and is_subset(a.names, b.names) end
	return false
end
local function excludes(a, b)
	--: is(a, Condition); is(b, Condition)
	--: returns(Boolean)
	return a.discriminator == b.discriminator and (a.discriminator == "next is" or a.discriminator == "last is" or a.discriminator == "inside" or a.discriminator == "ends with") and is_disjoint(a.names, b.names)
end

-- With more conditions than this at one position, their combinations are not tried.
local MAX_BASIC_CONDITIONS = 14

-- Calls the callback for each combination of the conditions being true or false, until it returns true. Returns false if there are too
-- many.
local function for_each_condition_values(answer_list, neighbors, callback)
	--: is(answer_list, List(PositionAnswers)); is(neighbors, NeighborKinds); is(callback, Function({ ConditionValues }, { Boolean }))
	--: returns(Boolean)
	local basic_conditions, is_collected = {}, {} --: is(basic_conditions, List(Condition)); is(is_collected, Set(String))
	local function collect(one)
		--: is(one, Condition)
		--: returns()
		if one.discriminator == "no" or one.discriminator == "all" or one.discriminator == "any" then
			for _, inner in ipairs(one.inner_conditions) do collect(inner) end
		elseif not is_collected[format_condition(one)] then
			is_collected[format_condition(one)] = true
			basic_conditions[#basic_conditions + 1] = one
		end
	end
	local function collect_from_answers(one)
		--: is(one, PositionAnswers)
		--: returns()
		if one.condition then collect(one.condition) end
		for _, inner in ipairs(one.alternatives) do collect_from_answers(inner) end
	end
	for _, one in ipairs(answer_list) do collect_from_answers(one) end
	if #basic_conditions > MAX_BASIC_CONDITIONS then return false end
	local truth = {} --: is(truth, ConditionValues)
	local chosen = {} --: is(chosen, List(Boolean))
	local function is_possible(index, value)
		--: is(index, Number); is(value, Boolean)
		--: returns(Boolean)
		local current_condition = basic_conditions[index]
		if not current_condition then return false end
		local kinds = current_condition.discriminator == "next is" and neighbors.next or current_condition.discriminator == "last is" and neighbors.last or nil
		if kinds then
			local can_be_listed, can_be_unlisted = false, false
			for kind in pairs(kinds) do
				if current_condition.names.has_name[kind] then can_be_listed = true else can_be_unlisted = true end
			end
			if value and not can_be_listed or not value and not can_be_unlisted then return false end
		end
		for before = 1, index - 1 do
			local other, was = basic_conditions[before], chosen[before]
			if other then
				if value and was and (excludes(current_condition, other) or excludes(other, current_condition)) then return false end
				if value and not was and implies(current_condition, other) or was and not value and implies(other, current_condition) then return false end
			end
		end
		return true
	end
	local function assign_values(index)
		--: is(index, Number)
		--: returns(Boolean)
		local current_condition = basic_conditions[index]
		if not current_condition then return callback(truth) end
		for _, value in ipairs({ true, false }) do
			if is_possible(index, value) then
				chosen[index], truth[format_condition(current_condition)] = value, value
				if assign_values(index + 1) then return true end
			end
		end
		return false
	end
	assign_values(1)
	return true
end

local function format_condition_values(condition_values)
	--: is(condition_values, ConditionValues)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for text in pairs(condition_values) do parts[#parts + 1] = text end
	table.sort(parts)
	for index, text in ipairs(parts) do parts[index] = (condition_values[text] and "" or "not ") .. text end
	return table.concat(parts, ", ")
end

-- fault_kind:
--   "unanswered": A question has no answer.
--   "conflict": Two styles of a `together` differ.
--   "sides": There are line breaks on both sides of what separates two children, from styles that aren't in one tie.
--   "not allowed": The language doesn't allow the answer there.
--   "unstable": The answer depends on what the author wrote, and formatting would change that.
--   "unknown": A name, a choice or an answer doesn't exist.
--   "too many": There are too many conditions at one position to try.
--: StyleFault = { fault_kind = String, message = String }

local function is_line(one)
	--: is(one, Optional(PositionAnswers))
	--: returns(Boolean)
	return one ~= nil and (one.answer == "line" or one.answer == "blank" or one.answer == "line or blank")
end

-- What formatting.grammar_positions knows of a gap. can_space, can_line: Whether the language allows a space or a line break there. next,
-- last: The kinds that the children after and before it can have.
--: GapPosition = { position = GrammarPosition, can_space = Boolean, can_line = Boolean, next = Optional(Set(String)), last = Optional(Set(String)) }
--: ChildPosition = { parent = String, field = String, child = String }
-- is_grammar_name has node kinds, tokens and fields. spellings has the answers by the choice.
--: StyleQuestions = { places = List(GapPosition), child_positions = List(ChildPosition), is_grammar_name = Set(String), spellings = Map(String, List(String)), is_block_field = Set(String), is_token = Set(String) }

local function describe_position(position)
	--: is(position, GrammarPosition)
	--: returns(String)
	return "in " .. position.inside .. " between " .. position.after .. " and " .. position.before
end

function M.find_faults(style, questions)
	--: is(style, Style); is(questions, StyleQuestions)
	--: returns(List(StyleFault))
	local faults = {} --: is(faults, List(StyleFault))
	local function add_fault(fault_kind, message)
		--: is(fault_kind, String); is(message, String)
		--: returns()
		faults[#faults + 1] = { fault_kind = fault_kind, message = message }
	end
	local ties = M.create_tie_numbers()

	-- A name that doesn't exist matches nothing, so it has to be reported.
	local seen = {} --: is(seen, Set(String))
	local function check_names(names)
		--: is(names, Optional(NameSet))
		--: returns()
		for _, name in ipairs(names and names.name_list or {}) do
			if not questions.is_grammar_name[name] and not seen[name] then
				seen[name] = true
				add_fault("unknown", "nothing in the language is called " .. name)
			end
		end
	end
	local function check_where(where)
		--: is(where, PositionPattern)
		--: returns()
		check_names(where.inside)
		check_names(where.after)
		check_names(where.before)
	end
	local function check_condition(one)
		--: is(one, Condition)
		--: returns()
		check_names(one.names)
		if one.where then check_where(one.where) end
		for _, inner in ipairs(one.inner_conditions) do check_condition(inner) end
	end
	local function check(one)
		--: is(one, Style)
		--: returns()
		if one.where then check_where(one.where) end
		if one.condition then check_condition(one.condition) end
		if one.discriminator == "answer" then
			local answers, is_there = ANSWERS[one.choice] or questions.spellings[one.choice], false
			if not answers then
				add_fault("unknown", "there is no choice " .. one.choice)
			else
				for _, known in ipairs(answers) do is_there = is_there or known == one.answer end
				if not is_there then add_fault("unknown", one.choice .. " can't be " .. one.answer .. ", only " .. table.concat(answers, ", ")) end
			end
		end
		for _, inner in ipairs(one.inner_styles) do check(inner) end
	end
	check(style)
	if #faults > 0 then return faults end

	local function ask(choice, position, position_description, neighbors, find_refusal)
		--: is(choice, String); is(position, GrammarPosition); is(position_description, String); is(neighbors, NeighborKinds); is(find_refusal, Optional(Function({ PositionAnswers }, { Optional(String) })))
		--: returns(Optional(PositionAnswers))
		local one = M.find_answers(style, choice, position, ties)
		if not one then
			add_fault("unanswered", choice .. " " .. position_description)
			return nil
		end
		local is_open, is_double, is_refused = false, false, false
		local went = for_each_condition_values({ one }, neighbors, function(truth)
			local decided_answer, conflicting_answer = decide(one, truth)
			local condition_text = format_condition_values(truth)
			condition_text = condition_text ~= "" and ", when " .. condition_text or ""
			if not decided_answer and not is_open then
				is_open = true
				add_fault("unanswered", choice .. " " .. position_description .. condition_text)
			elseif decided_answer and conflicting_answer and not is_double then
				is_double = true
				add_fault("conflict", choice .. " " .. position_description .. " is both " .. decided_answer.answer .. " and " .. conflicting_answer.answer .. condition_text)
			elseif decided_answer and find_refusal and not is_refused then
				local refusal = find_refusal(decided_answer)
				if refusal then
					is_refused = true
					add_fault("not allowed", choice .. " " .. position_description .. " is " .. decided_answer.answer .. condition_text .. ", and " .. refusal)
				end
			end
			return false
		end)
		if not went then add_fault("too many", choice .. " " .. position_description .. " depends on more than " .. MAX_BASIC_CONDITIONS .. " conditions") end
		return one
	end

	local gaps = {} --: is(gaps, Map(String, PositionAnswers))
	-- By the text of a condition: the kinds of nodes where a gap or a depth depends on it.
	local node_kinds_by_condition = {} --: is(node_kinds_by_condition, Map(String, Set(String)))
	local function record_used_conditions(answers, kind)
		--: is(answers, Optional(PositionAnswers)); is(kind, String)
		--: returns()
		for _, case in ipairs(M.list_answer_cases(answers)) do
			for _, used_condition in ipairs(case.conditions) do
				local function record(one)
					--: is(one, Condition)
					--: returns()
					local text = format_condition(one)
					local kinds = node_kinds_by_condition[text] or {}
					kinds[kind], node_kinds_by_condition[text] = true, kinds
					for _, inner in ipairs(one.inner_conditions) do record(inner) end
				end
				record(used_condition)
			end
		end
	end
	for _, known in ipairs(questions.places) do
		local place = known.position
		local neighbors = { next = known.next, last = known.last } --: is(neighbors, NeighborKinds)
		local gap = nil --: is(gap, Optional(PositionAnswers))
		if known.can_space then
			gap = ask("gap", place, describe_position(place), neighbors, function(own)
				if is_line(own) and not known.can_line then return "the language takes that for something else" end
				return nil
			end)
		end
		if gap then gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before] = gap end
		record_used_conditions(gap, place.inside)
		if known.can_line then record_used_conditions(ask("depth", place, describe_position(place), neighbors, nil), place.inside) end
	end
	-- By kind: the kinds whose nodes can be joined to one of it, or one of it to them. A condition is about all nodes that are joined.
	local joinable_kinds_by_kind = {} --: is(joinable_kinds_by_kind, Map(String, Set(String)))
	local function record_joinable_kinds(kind, other)
		--: is(kind, String); is(other, String)
		--: returns()
		local kinds = joinable_kinds_by_kind[kind] or {}
		kinds[other], joinable_kinds_by_kind[kind] = true, kinds
	end
	for _, join in ipairs(questions.child_positions) do
		local own = ask("run", { inside = join.parent, after = join.field, before = join.child }, "of " .. join.child .. " as " .. join.field .. " of " .. join.parent, { next = nil, last = nil }, nil)
		for _, case in ipairs(M.list_answer_cases(own)) do
			if case.answer == "joined" then
				record_joinable_kinds(join.parent, join.child)
				record_joinable_kinds(join.child, join.parent)
			end
			local only = case.conditions[1]
			if only and (#case.conditions > 1 or only.discriminator ~= "same operator" or case.answer ~= "joined") then
				add_fault("not allowed", "whether " .. join.child .. " as " .. join.field .. " of " .. join.parent .. " is joined to it depends on something, and only same_operator() can join two")
				break
			end
		end
	end
	local choices = {} --: is(choices, List(String))
	for choice in pairs(questions.spellings) do choices[#choices + 1] = choice end
	table.sort(choices)
	for _, choice in ipairs(choices) do
		ask(choice, { inside = "", after = "", before = "" }, "of the spelling", { next = nil, last = nil }, nil)
	end

	-- A gap that is kept adds to the width of everything around it, so whether it is kept must not depend on widths.
	local WIDTHS = { "fits ", "first line fits ", "last opens ", "next fits ", "next spans ", "last spans " } --: is(WIDTHS, List(String))
	local function is_width_condition(text)
		--: is(text, String)
		--: returns(Boolean)
		for _, start in ipairs(WIDTHS) do
			if text:sub(1, #start) == start then return true end
		end
		return false
	end
	for _, known in ipairs(questions.places) do
		local place = known.position
		local gap = gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before]
		if gap and #gap.alternatives > 0 then
			-- By the conditions that hold, without those about widths.
			local keeps = {} --: is(keeps, Map(String, Boolean))
			for_each_condition_values({ gap }, { next = known.next, last = known.last }, function(truth)
				local others = {} --: is(others, ConditionValues)
				for text, is_so in pairs(truth) do
					if not is_width_condition(text) then others[text] = is_so end
				end
				local decided_answer, other_condition_text = decide(gap, truth), format_condition_values(others)
				local is_kept = decided_answer ~= nil and decided_answer.answer == "keep"
				if keeps[other_condition_text] ~= nil and keeps[other_condition_text] ~= is_kept then
					add_fault("unstable", "gap " .. describe_position(place) .. " is what the author has only as long as something fits, so formatting it again could change it again")
					return true
				end
				keeps[other_condition_text] = is_kept
				return false
			end)
		end
	end

	-- Looks for tokens between two children, neither of which is a block, with a line break on each side from styles that aren't in one
	-- tie.
	for _, known in ipairs(questions.places) do
		local place = known.position
		local before = gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before]
		if before and questions.is_token[place.before] and not questions.is_token[place.after] and not questions.is_block_field[place.after] then
			for _, other in ipairs(questions.places) do
				local next_position = other.position
				local after = next_position.inside == place.inside and next_position.after == place.before and not questions.is_token[next_position.before] and not questions.is_block_field[next_position.before]
					and gaps[next_position.inside .. "\t" .. next_position.after .. "\t" .. next_position.before]
				if after then
					for_each_condition_values({ before, after }, { next = nil, last = nil }, function(truth)
						local one, two = decide(before, truth), decide(after, truth)
						if one and two and is_line(one) and is_line(two) and (one.tie ~= two.tie or one.tie == 0) then
							local when = format_condition_values(truth)
							add_fault("sides", describe_position(place) .. " and " .. describe_position(next_position) .. " are both a line" .. (when ~= "" and ", when " .. when or "") .. ", and the two answers aren't in one tie")
							return true
						end
						return false
					end)
				end
			end
		end
	end

	-- Returns whether something in a node of this kind, or in one that can be joined to it, depends on the condition.
	local function is_condition_used_in(kind, condition_text)
		--: is(kind, String); is(condition_text, String)
		--: returns(Boolean)
		local kinds, reached, is_reached = node_kinds_by_condition[condition_text] or {}, { kind }, { [kind] = true } --: is(reached, List(String)); is(is_reached, Set(String))
		for _, one in ipairs(reached) do
			if kinds[one] then return true end
			for other in pairs(joinable_kinds_by_kind[one] or {}) do
				if not is_reached[other] then reached[#reached + 1], is_reached[other] = other, true end
			end
		end
		return false
	end

	-- A condition may only depend on the author's line break at a gap if formatting keeps that gap as it was.
	local asked = {} --: is(asked, Set(String))
	local function check_broken(one)
		--: is(one, Condition)
		--: returns()
		local where = one.where
		if one.discriminator == "broken at" and where and not asked[format_condition(one)] then
			asked[format_condition(one)] = true
			local text = format_condition(one)
			for _, known in ipairs(questions.places) do
				local gap = does_pattern_match(where, known.position) and gaps[known.position.inside .. "\t" .. known.position.after .. "\t" .. known.position.before]
				if gap then
					for_each_condition_values({ gap }, { next = known.next, last = known.last }, function(truth)
						local own = decide(gap, truth)
						-- An answer that doesn't depend on the line break is the same with and without one.
						local depends_on_removed_line_break = truth[text] == nil and is_condition_used_in(known.position.inside, text) or truth[text] ~= nil and own ~= nil and is_line(own) ~= truth[text]
						if own and own.answer ~= "keep" and depends_on_removed_line_break then
							local condition_text = format_condition_values(truth)
							add_fault("unstable", "whether the author has a line " .. describe_position(known.position) .. " decides something, but the gap itself is " .. own.answer .. (condition_text ~= "" and " when " .. condition_text or ""))
							return true
						end
						return false
					end)
				end
			end
		end
		for _, inner in ipairs(one.inner_conditions) do check_broken(inner) end
	end
	local function check_styles(one)
		--: is(one, Style)
		--: returns()
		if one.condition then check_broken(one.condition) end
		for _, inner in ipairs(one.inner_styles) do check_styles(inner) end
	end
	check_styles(style)
	return faults
end

-- Describes for each position the answer of the style, and whether it only comes from a rule that doesn't name the position in full. For
-- positions that are new in the grammar.
function M.describe_general_answers(style, positions)
	--: is(style, Style); is(positions, List(GrammarPosition))
	--: returns(List(String))
	local descriptions, ties = {}, M.create_tie_numbers() --: is(descriptions, List(String))
	for _, place in ipairs(positions) do
		for _, choice in ipairs({ "gap", "depth" }) do
			local cases = M.list_answer_cases(M.find_answers(style, choice, place, ties))
			local is_general, answers = #cases > 0, {} --: is(answers, List(String))
			for _, case in ipairs(cases) do
				is_general = is_general and case.is_general
				answers[#answers + 1] = case.answer
			end
			if is_general then descriptions[#descriptions + 1] = choice .. " " .. describe_position(place) .. " is answered only by a general rule: " .. table.concat(answers, " or ") end
		end
	end
	return descriptions
end

return M
