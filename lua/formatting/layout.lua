-- What stands between the tokens of a program, as a style has it: the edits that make it so.
--
--   layout.compile(style, grammar, listed, looks) -> lay_out. listed: of formatting.places. looks: how lines are made, from formatting.spelling
--   lay_out(program) -> edits, problems. problems: places that the style has no answer for or that aren't listed; then the edits are worth nothing
--
-- A text that is formatted is its tokens and what stands between them. That depends only on the tree, on the comments and on the gaps that are answered with "keep", which come out as they were; so formatting
-- what comes out changes nothing.
--
-- It takes four passes over the tokens, and none calls itself, so nothing can be nested too deep for it:
--   1. which node each gap belongs to, and between which of its children it is
--   2. what each gap is as long as everything fits, and so how wide everything is on one line and where a line ends in any case
--   3. what each gap is, with the column where it begins. Outer nodes come first: their conditions are told where they start, and only ask about widths from pass 2
--   4. the text of each gap
local edits = require("text.source_edits")
local programs = require("formatting.program")
local styles = require("formatting.style")

local M = {}

-- unit: one step of indentation. annotation_unit: in an annotation, after its marker. tab_width: how wide a tab counts. separator: after the last item of a table: "keep", "none", "always" or "on lines", and which: mark.
-- parts_notes: there is a ";" between two statements of an annotation exactly if they are on one line
--: Looks = { unit = String, annotation_unit = String, tab_width = Number, line_end = String, separator = String, mark = String, parts_notes = Boolean }

-- How many line ends a gap has is its code less 1, from LINE on.
local NONE, SPACE, LINE, BLANK = 0, 1, 2, 3
-- Answers that need more than the place.
local KEEP, KEPT_LINE, ALIGNED, DEPENDS = -1, -2, -3, -4
local COLUMN = -1

-- Pairs of bytes that would be another token, or a comment, if they touched. Two bytes of words are told apart from these.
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

local function columns_of(text, tab_width)
	return #text:gsub("\t", (" "):rep(tab_width)):gsub("[\128-\191]", "")
end
--: is_function(columns_of, { String, Number }, { Number })

-- Whether a condition holds at a gap. is_flat: in pass 2, which asks what would be if everything fitted
--: Test = Function({ Number, Boolean }, { Boolean })
--: Compiled = { code = Number, tests = List(Test) }

function M.compile(style, grammar, listed, looks)
	--: is(style, styles.Style); is(grammar, programs.Grammar); is(listed, Map(String, String)); is(looks, Looks)
	local tokens, kinds_of_nodes, fields = grammar.tokens, grammar.node_kinds, grammar.fields
	local ELEMENTS = #tokens + #fields + 1
	local token_of = programs.numbers(grammar)
	local function number_of(name) return token_of[name] or 0 end
	--: is_function(number_of, { String }, { Number })
	local WHITESPACE, MARKER, ANNOTATION, CLOSED = number_of("whitespace"), number_of("annotation_line"), number_of("annotation"), number_of("annotation_end")
	local COMMENT, LONG_COMMENT, END = number_of("comment"), number_of("long_comment"), number_of("end_of_source")
	local DIRECTIVE, FIRST_LINE, BYTE_ORDER_MARK = number_of("line_directive"), number_of("first_line"), number_of("byte_order_mark")
	local COMMA, SEMICOLON, BRACE = number_of(","), number_of(";"), number_of("}")
	local BLOCK_END, UNTIL = number_of("end"), number_of("until")
	local IS_BLOCK = {} --: is(IS_BLOCK, Set(Number))
	for number, name in ipairs(fields) do
		if name == "body" or name == "orelse" or name == "statements" then IS_BLOCK[#tokens + number] = true end
	end
	local SPANS = { [LONG_COMMENT] = true, [number_of("string")] = true, [number_of("long_string")] = true } --: is(SPANS, Set(Number))
	local ANNOTATION_NODE, TABLE_NODE = 0, 0
	for number, name in ipairs(kinds_of_nodes) do
		if name == "Annotation" then ANNOTATION_NODE = number elseif name == "Table" then TABLE_NODE = number end
	end
	local function element(number)
		--: is(number, Number)
		return tokens[number] or fields[number - #tokens] or ""
	end
	--: is_function(element, { Number }, { String })
	local unit_width, note_width = columns_of(looks.unit, looks.tab_width), columns_of(looks.annotation_unit, looks.tab_width)
	local ties = styles.new_ties()

	-- The program that is being formatted. Each list has an item for each token that is kept, or for each node; they stay between programs, so that their memory does.
	local source, kinds, ends = "", {}, {} --: is(kinds, List(Number)); is(ends, Map(Number, Number))
	local node_kind, node_from, node_to, node_parent, node_field, node_operator = {}, {}, {}, {}, {}, {}
	--: is(node_kind, List(Number)); is(node_from, List(Number)); is(node_to, List(Number)); is(node_parent, List(Number)); is(node_field, List(Number)); is(node_operator, List(Number))
	-- Of tokens: which it is; the place of the gap before it, the node that has the gap, and the children around it, or 0; the level of annotations; the token before the first gap after the last item of a table,
	-- as the "}" that ends that table, or 0
	local token, place, owner, after_node, before_node, level, closer = {}, {}, {}, {}, {}, {}, {}
	--: is(token, List(Number)); is(place, List(Number)); is(owner, List(Number)); is(after_node, List(Number)); is(before_node, List(Number)); is(level, List(Number)); is(closer, List(Number))
	-- Of nodes: the one it is joined to at the outermost, its first and last token, its last child that isn't joined to it
	local root, first, last, last_child = {}, {}, {}, {}
	--: is(root, List(Number)); is(first, List(Number)); is(last, List(Number)); is(last_child, List(Number))
	-- Of nodes: the nearest one that has it in a block, as the root of that, or 0
	local holder = {} --: is(holder, List(Number))
	-- Of tokens: what the gap before it is; how wide it is, up to its first line end if it has some; the sum of these with the gaps; how wide its last line is, or -1 if it has only one;
	-- the last token on the line that starts with it, if everything fits; the next gap, from this one on, that can be a line; the next one of the same node
	local code, width, sum, tail_width, line_last, can_break, next_same = {}, {}, {}, {}, {}, {}, {}
	--: is(code, List(Number)); is(width, List(Number)); is(sum, Map(Number, Number)); is(tail_width, List(Number)); is(line_last, List(Number)); is(can_break, List(Number)); is(next_same, List(Number))
	local count = 0

	-- Conditions that aren't made of others, each once. facts[n]: by the node, whether it holds, for those that are told where a node starts or before.
	--: Atom = { condition = styles.Condition, number = Number }
	local atoms, atom_of, facts = {}, {}, {} --: is(atoms, List(Atom)); is(atom_of, Map(String, Number)); is(facts, List(List(Boolean)))
	local width_atoms, only_atoms, broken_atoms, inside_atoms, block_atoms = {}, {}, {}, {}, {}
	--: is(width_atoms, List(Atom)); is(only_atoms, List(Atom)); is(broken_atoms, List(Atom)); is(inside_atoms, List(Atom)); is(block_atoms, List(Atom))
	local counted = {} --: is(counted, Map(Number, List(Atom)))
	local codes = {} --: is(codes, Map(Number, Number))
	local gap_cases = {} --: is(gap_cases, Map(Number, List(Compiled)))
	local is_breakable, hangs = {}, {} --: is(is_breakable, Set(Number)); is(hangs, Set(Number))
	local problems, is_told = {}, {} --: is(problems, List(String)); is(is_told, Set(String))
	local function problem(text)
		--: is(text, String)
		if not is_told[text] then
			is_told[text] = true
			problems[#problems + 1] = text
		end
	end
	-- Where pass 3 is: the token, and the column where it begins.
	local at_token, at_column = 0, 0
	local evaluate

	-- Whether what follows the token `from` on its line fits, too, after `column` columns: up to the first gap that is a line, or can be. A comment or an annotation behind may be as long as it likes.
	local function rest_fits(from, column, most)
		--: is(from, Number); is(column, Number); is(most, Number)
		for i = from + 1, count do
			local kind = kinds[token[i] or 0]
			if kind == COMMENT or kind == LONG_COMMENT or kind == ANNOTATION or kind == CLOSED or kind == END then return true end
			local own = code[i] or 0
			if own == DEPENDS then
				if hangs[place[i] or 0] or (first[root[owner[i] or 0] or 0] or 0) > at_token then return true end
				own = evaluate(i, false)
			end
			local table_end = closer[i] or 0
			if table_end > 0 and looks.separator ~= "keep" and (looks.separator == "always" or looks.separator == "on lines" and own >= LINE) then column = column + 1 end
			if own >= LINE then return column <= most end
			column = column + own + (width[i] or 0)
			if column > most then return false end
			if (tail_width[i] or -1) >= 0 then return true end
		end
		return true
	end
	--: is_function(rest_fits, { Number, Number, Number }, { Boolean })
	-- How wide the tokens from..to are on one line.
	local function wide(from, to) return (sum[to] or 0) - (sum[from] or 0) + (width[from] or 0) end
	--: is_function(wide, { Number, Number }, { Number })
	-- Whether from..to has no line end in any case.
	local function is_one_line(from, to)
		local own = line_last[from] or 0
		return own > to or own == to and (tail_width[to] or -1) < 0
	end
	--: is_function(is_one_line, { Number, Number }, { Boolean })

	-- For a node that starts at at_token.
	local function tell_width(condition, node)
		--: is(condition, styles.Condition); is(node, Number)
		local most, from, to = condition.number, first[node] or 0, last[node] or 0
		if condition.is == "fits" then
			local column = at_column + wide(from, to)
			return is_one_line(from, to) and column <= most and rest_fits(to, column, most)
		elseif condition.is == "first line fits" then
			local stop = line_last[from] or 0
			if stop >= to and is_one_line(from, to) then
				local column = at_column + wide(from, to)
				return column <= most and rest_fits(to, column, most)
			end
			return at_column + wide(from, stop) <= most
		end
		local child = last_child[node] or 0
		local start = first[child] or 0
		if child == 0 then return false end
		local gap = can_break[start + 1] or 0
		local stop = line_last[from] or 0
		if gap > 0 and gap <= (last[child] or 0) and stop >= gap - 1 then return at_column + wide(from, gap - 1) <= most end
		-- A text of several lines.
		return stop >= start and stop <= to and (tail_width[stop] or -1) >= 0 and at_column + wide(from, stop) <= most
	end
	--: is_function(tell_width, { styles.Condition, Number }, { Boolean })

	local function next_fits(i, most)
		--: is(i, Number); is(most, Number)
		local column, stop = at_column + 1, next_same[i] or 0
		while stop > 0 and (code[stop] or 0) >= 0 and (code[stop] or 0) < LINE do stop = next_same[stop] or 0 end
		local to = stop > 0 and stop - 1 or last[root[owner[i] or 0] or 0] or 0
		local own = line_last[i] or 0
		if own < to or own == to and (tail_width[own] or -1) >= 0 then return column + wide(i, own) <= most end
		column = column + wide(i, to)
		return column <= most and (stop > 0 or rest_fits(to, column, most))
	end
	--: is_function(next_fits, { Number, Number }, { Boolean })
	local step_width = 0
	local function spans(node, most)
		--: is(node, Number); is(most, Number)
		if node == 0 then return false end
		local from, to = first[node] or 0, last[node] or 0
		return not is_one_line(from, to) or step_width + wide(from, to) > most
	end
	--: is_function(spans, { Number, Number }, { Boolean })
	local function kind_in(names, node)
		--: is(names, styles.Names); is(node, Number)
		return names.set[kinds_of_nodes[node_kind[node] or 0] or ""] == true
	end
	--: is_function(kind_in, { styles.Names, Number }, { Boolean })

	local function test_of(condition)
		--: is(condition, styles.Condition)
		local is = condition.is
		if is == "no" or is == "all" or is == "any" then
			local inner = {} --: is(inner, List(Test))
			for _, one in ipairs(condition.of) do inner[#inner + 1] = test_of(one) end
			local stops_at = is ~= "all"
			-- "no" has one, and "any" of one is that one.
			return function(i, is_flat)
				for _, one in ipairs(inner) do
					if one(i, is_flat) == stops_at then return is == "any" end
				end
				return is ~= "any"
			end
		end
		local text = styles.shown(condition)
		local number = atom_of[text]
		if not number then
			number = #atoms + 1
			local atom = { condition = condition, number = number } --: is(atom, Atom)
			atoms[number], facts[number], atom_of[text] = atom, {}, number
			if is == "fits" or is == "first line fits" or is == "last opens" then width_atoms[#width_atoms + 1] = atom
			elseif is == "has block" then block_atoms[#block_atoms + 1] = atom
			elseif is == "only" then only_atoms[#only_atoms + 1] = atom
			elseif is == "broken at" then broken_atoms[#broken_atoms + 1] = atom
			elseif is == "inside" then inside_atoms[#inside_atoms + 1] = atom
			elseif is == "more than" then
				for field_index, field in ipairs(fields) do
					if condition.names.set[field] then
						local own = counted[#tokens + field_index] or {}
						own[#own + 1], counted[#tokens + field_index] = atom, own
					end
				end
			end
		end
		local own_facts, most, names = facts[number] or {}, condition.number, condition.names
		if is == "fits" or is == "first line fits" or is == "last opens" then
			return function(i, is_flat) return is_flat or own_facts[root[owner[i] or 0] or 0] or false end
		elseif is == "next fits" then
			return function(i, is_flat) return is_flat or next_fits(i, most) end
		elseif is == "next spans" then
			return function(i, is_flat) return not is_flat and spans(before_node[i] or 0, most) end
		elseif is == "last spans" then
			return function(i, is_flat) return not is_flat and spans(after_node[i] or 0, most) end
		elseif is == "next is" then
			return function(i) return kind_in(names, before_node[i] or 0) end
		elseif is == "in annotation" then
			return function(i) return (level[i] or 0) > 0 end
		elseif is == "ends with" then
			return function(i) return kind_in(names, last_child[root[owner[i] or 0] or 0] or 0) end
		elseif is == "last is" then
			return function(i) return kind_in(names, after_node[i] or 0) end
		end
		return function(i) return own_facts[root[owner[i] or 0] or 0] or false end
	end
	--: is_function(test_of, { styles.Condition }, { Test })

	local ANSWERED = { none = NONE, space = SPACE, line = LINE, keep = KEEP, ["line or blank"] = KEPT_LINE, aligned = ALIGNED } --: is(ANSWERED, Map(String, Number))
	local STANDS = { same = 0, column = COLUMN } --: is(STANDS, Map(String, Number))

	local function place_of(number)
		--: is(number, Number)
		local right = number % ELEMENTS
		local left = (number - right) / ELEMENTS % ELEMENTS
		return { inside = kinds_of_nodes[((number - right) / ELEMENTS - left) / ELEMENTS] or "", after = element(left), before = element(right) }
	end
	--: is_function(place_of, { Number }, { styles.Place })
	local function named(at) return "in " .. at.inside .. " between " .. at.after .. " and " .. at.before end
	--: is_function(named, { styles.Place }, { String })

	-- The cases of a place, up to the first that always applies.
	local function compiled(choice, at, code_of)
		--: is(choice, String); is(at, styles.Place); is(code_of, Function({ styles.Case }, { Number }))
		local out = {} --: is(out, List(Compiled))
		for _, case in ipairs(styles.cases(styles.said(style, choice, at, ties))) do
			local tests = {} --: is(tests, List(Test))
			for _, one in ipairs(case.conditions) do tests[#tests + 1] = test_of(one) end
			out[#out + 1] = { code = code_of(case), tests = tests }
			if #tests == 0 then break end
		end
		return out
	end
	--: is_function(compiled, { String, styles.Place, Function({ styles.Case }, { Number }) }, { List(Compiled) })
	-- The code of the first case that holds, or nil.
	local function chosen(cases, i, is_flat)
		--: is(cases, List(Compiled)); is(i, Number); is(is_flat, Boolean)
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
	--: is_function(chosen, { List(Compiled), Number, Boolean }, { Optional(Number) })

	-- Where the language allows nothing between the two, as in `+=`, whose parts are tokens of their own.
	local is_tight = {} --: is(is_tight, Set(Number))
	local function gap_code(number)
		--: is(number, Number)
		local at = place_of(number)
		local allowed = listed[at.inside .. "\t" .. at.after .. "\t" .. at.before]
		if allowed == "none" or at.before == "annotation_end" then
			codes[number], is_tight[number] = NONE, true
			return NONE
		elseif not allowed and at.after ~= "comment" and at.after ~= "long_comment" and at.before ~= "comment" and at.before ~= "long_comment" then
			problem("the grammar has a place that isn't in lua/formatting/listed_places.lua: " .. named(at) .. ". See lua/annotated_lua/places.lua")
		end
		local cases = compiled("gap", at, function(case) return case.answer == "blank" and BLANK + case.number - 1 or ANSWERED[case.answer] or KEEP end)
		local only, own = cases[1], DEPENDS
		if not only then
			problem("nothing says what stands " .. named(at))
			own = KEEP
		elseif #only.tests == 0 then
			own = only.code
		else
			gap_cases[number] = cases
			for _, case in ipairs(cases) do
				if case.code >= LINE or case.code == KEPT_LINE then is_breakable[number] = true end
			end
			for _, case in ipairs(styles.cases(styles.said(style, "gap", at, ties))) do
				for _, condition in ipairs(case.conditions) do
					local text = styles.shown(condition)
					if text:find("next fits", 1, true) or text:find("spans", 1, true) then hangs[number] = true end
				end
			end
		end
		codes[number] = own
		return own
	end
	--: is_function(gap_code, { Number }, { Number })

	local depths, depth_cases = {}, {} --: is(depths, Map(Number, Number)); is(depth_cases, Map(Number, List(Compiled)))
	local function depth_code(number)
		--: is(number, Number)
		local at = place_of(number)
		local cases = compiled("depth", at, function(case) return STANDS[case.answer] or case.number end)
		local only, own = cases[1], DEPENDS
		if not only then
			own = DEPENDS - 1
		elseif #only.tests == 0 then
			own = only.code
		else
			depth_cases[number] = cases
		end
		depths[number] = own
		return own
	end
	--: is_function(depth_code, { Number }, { Number })

	-- By parent, field and child: 0 apart, 1 joined, 2 only with the same operator.
	local joins = {} --: is(joins, Map(Number, Number))
	local function join_code(number, parent, field, child)
		--: is(number, Number); is(parent, Number); is(field, Number); is(child, Number)
		local at = { inside = kinds_of_nodes[parent] or "", after = element(field), before = kinds_of_nodes[child] or "" } --: is(at, styles.Place)
		local own = nil --: is(own, Optional(Number))
		for _, case in ipairs(styles.cases(styles.said(style, "run", at, ties))) do
			local is_joined = case.answer == "joined"
			local only = case.conditions[1]
			if not only then
				own = is_joined and 1 or own or 0
				break
			elseif #case.conditions == 1 and only.is == "same operator" and is_joined and not own then
				own = 2
			else
				problem("whether " .. at.before .. " is joined to " .. at.inside .. " can only depend on same_operator()")
			end
		end
		if not own then problem("nothing says whether " .. at.before .. " as " .. at.after .. " of " .. at.inside .. " is joined to it") end
		joins[number] = own or 0
		return own or 0
	end
	--: is_function(join_code, { Number, Number, Number, Number }, { Number })

	local function slice(i) return (ends[token[i - 1] or 0] or 0) + 1, ends[(token[i] or 0) - 1] or 0 end
	--: is_function(slice, { Number }, { Number, Number })
	-- How many line ends the author has before a token.
	local function lines_before(i)
		--: is(i, Number)
		local from, to = slice(i)
		local found, lines = source:find("\n", from, true), 0
		while found and found <= to do
			lines = lines + 1
			found = source:find("\n", found + 1, true)
		end
		return lines
	end
	--: is_function(lines_before, { Number }, { Number })

	-- What the tokens around a gap leave of its answer.
	local function settle(i, own)
		--: is(i, Number); is(own, Number)
		if own == KEEP then
			local lines = lines_before(i)
			local from, to = slice(i)
			own = lines > 1 and BLANK or lines == 1 and LINE or from > to and NONE or SPACE
		elseif own == KEPT_LINE then
			own = lines_before(i) > 1 and BLANK or LINE
		elseif own == ALIGNED then
			own = SPACE
		end
		local before, kind = kinds[token[i - 1] or 0] or 0, kinds[token[i] or 0] or 0
		if kind == CLOSED or before == BYTE_ORDER_MARK then return NONE end
		if kind == END then return own >= LINE and LINE or before == COMMENT and own or NONE end
		local is_noted = (level[i] or 0) > 0
		if before == CLOSED and kind == ANNOTATION then
			-- On the next line it would go on with the one before.
			return BLANK
		elseif before == COMMENT or before == CLOSED or before == FIRST_LINE or before == DIRECTIVE or kind == DIRECTIVE then
			if own < LINE then own = LINE end
		end
		-- An empty line would end the annotation.
		if is_noted and own > LINE then own = LINE end
		if own == NONE and not is_tight[place[i] or 0] then
			local one, other = source:byte(ends[token[i - 1] or 0] or 0) or 0, source:byte((ends[(token[i] or 0) - 1] or 0) + 1) or 0
			if IS_WORD[one] and IS_WORD[other] or FUSED[one * 256 + other] then own = SPACE end
		end
		return own
	end
	--: is_function(settle, { Number, Number }, { Number })

	function evaluate(i, is_flat)
		--: is(i, Number); is(is_flat, Boolean)
		local own = chosen(gap_cases[place[i] or 0] or {}, i, is_flat)
		if not own then
			problem("nothing says what stands " .. named(place_of(place[i] or 0)) .. " under some conditions")
			own = KEEP
		end
		return settle(i, own)
	end
	--: is_function(evaluate, { Number, Boolean }, { Number })

	-- Pass 1. The nodes come before those in them, so the open ones are a stack.
	local open, seen_element, seen_child, run_field, run_count = {}, {}, {}, {}, {}
	--: is(open, List(Number)); is(seen_element, List(Number)); is(seen_child, List(Number)); is(run_field, List(Number)); is(run_count, List(Number))
	-- Where the last item of the open tables ends, by the level in the stack.
	local item_end = {} --: is(item_end, List(Number))
	local function find_places()
		local depth, next_node, nodes, noted = 0, 1, #node_kind, 0
		local drops = looks.separator ~= "keep"
		count = 0
		for t = 1, #kinds do
			local kind = kinds[t] or 0
			local is_dropped = false
			if drops and (kind == COMMA or kind == SEMICOLON) then
				local following = t + 1
				while true do
					local other = kinds[following]
					if other == WHITESPACE or other == MARKER or other == COMMENT or other == LONG_COMMENT then following = following + 1 else break end
				end
				is_dropped = kinds[following] == BRACE
			end
			if kind == SEMICOLON and noted > 0 and looks.parts_notes then
				local above, from = depth, (ends[t - 1] or 0) + 1
				while above > 1 and (node_to[open[above] or 0] or 0) < from do above = above - 1 end
				is_dropped = is_dropped or node_kind[open[above] or 0] == ANNOTATION_NODE
			end
			if kind ~= WHITESPACE and kind ~= MARKER and not is_dropped then
				local from = (ends[t - 1] or 0) + 1
				if kind == CLOSED then
					while node_kind[open[depth] or 0] ~= ANNOTATION_NODE do
						last[open[depth] or 0] = count
						depth = depth - 1
					end
				else
					while depth > 1 and (node_to[open[depth] or 0] or 0) < from do
						last[open[depth] or 0] = count
						if node_kind[open[depth - 1] or 0] == TABLE_NODE then item_end[depth - 1] = count end
						depth = depth - 1
					end
				end
				count = count + 1
				local i = count
				local own = open[depth] or 0
				local left = seen_element[depth] or 0
				token[i], owner[i], level[i], closer[i] = t, own, noted, 0
				after_node[i], before_node[i] = seen_child[depth] or 0, 0
				local right = kind
				if kind ~= CLOSED and kind ~= END and kind ~= COMMENT and kind ~= LONG_COMMENT and node_from[next_node] == from or next_node == 1 then
					local is_first = true
					while next_node <= nodes and (node_from[next_node] == from or next_node == 1) do
						local node = next_node
						next_node = next_node + 1
						local parent, field, own_kind = node_parent[node] or 0, node_field[node] or 0, node_kind[node] or 0
						if is_first and depth > 0 then
							right, before_node[i] = field, node
							is_first = false
						end
						if depth > 0 then seen_element[depth], seen_child[depth] = field, node end
						depth = depth + 1
						open[depth], seen_element[depth], seen_child[depth], item_end[depth] = node, 0, 0, 0
						first[node], root[node], last_child[node], run_field[node], run_count[node] = i, node, 0, 0, 0
						holder[node] = parent > 0 and (IS_BLOCK[field] and root[parent] or holder[parent]) or 0
						for a = 1, #atoms do
							local own_facts = facts[a]
							if own_facts then own_facts[node] = false end
						end
						for _, atom in ipairs(only_atoms) do
							local own_facts = facts[atom.number]
							if own_facts then own_facts[node] = true end
						end
						for _, atom in ipairs(inside_atoms) do
							local own_facts = facts[atom.number]
							if own_facts then own_facts[node] = kind_in(atom.condition.names, parent) end
						end
						if parent > 0 then
							local number = ((node_kind[parent] or 0) * ELEMENTS + field) * ELEMENTS + own_kind
							local how = joins[number] or join_code(number, node_kind[parent] or 0, field, own_kind)
							local above = root[parent] or 0
							if how == 1 or how == 2 and node_operator[node] == node_operator[parent] then
								root[node] = above
							else
								last_child[above] = node
								for _, atom in ipairs(only_atoms) do
									local own_facts = facts[atom.number]
									if own_facts and not kind_in(atom.condition.names, node) then own_facts[above] = false end
								end
							end
							local wanted = counted[field]
							if wanted then
								if run_field[parent] ~= field then run_field[parent], run_count[parent] = field, 0 end
								local held = (run_count[parent] or 0) + 1
								run_count[parent] = held
								for _, atom in ipairs(wanted) do
									local own_facts = facts[atom.number]
									if own_facts and held > atom.condition.number then own_facts[above] = true end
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
						local own_facts, around = facts[atom.number], holder[own] or 0
						-- Where it's known, it's known further out, too: so each node is told once.
						while own_facts and around > 0 and not own_facts[around] do
							own_facts[around] = true
							around = holder[around] or 0
						end
					end
				end
				place[i] = ((node_kind[own] or 0) * ELEMENTS + left) * ELEMENTS + right
				if kind == ANNOTATION then
					noted = noted + 1
				elseif kind == CLOSED then
					noted = noted - 1
					last[open[depth] or 0] = i
					depth = depth - 1
				elseif kind == BRACE and drops and node_kind[own] == TABLE_NODE and (item_end[depth] or 0) > 0 then
					closer[(item_end[depth] or 0) + 1] = i
				end
			end
		end
		while depth > 0 do
			last[open[depth] or 0] = count
			depth = depth - 1
		end
	end

	-- Whether the gap is between two statements of an annotation.
	local function parts_note(i)
		--: is(i, Number)
		if not looks.parts_notes or (level[i] or 0) == 0 or node_kind[owner[i] or 0] ~= ANNOTATION_NODE then return false end
		local kind = kinds[token[i] or 0]
		return (after_node[i] or 0) > 0 and (before_node[i] or 0) > 0 and kind ~= COMMENT and kind ~= LONG_COMMENT
	end
	--: is_function(parts_note, { Number }, { Boolean })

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
			local own_facts, where = facts[atom.number] or {}, atom.condition.where
			for i = count, 2, -1 do
				if where and styles.covers(where, place_of(place[i] or 0)) then own_facts[root[owner[i] or 0] or 0] = lines_before(i) > 0 end
			end
		end
		sum[0] = 0
		local before = 0
		for i = 1, count do
			local t = token[i] or 0
			local kind = kinds[t] or 0
			local from, to = (ends[t - 1] or 0) + 1, ends[t] or 0
			local own, tail = to - from + 1, -1
			if SPANS[kind] and own > 1 then
				local stop = source:find("\n", from, true)
				if stop and stop <= to then
					local text = source:sub(from, to)
					own, tail = columns_of(source:sub(from, stop - 1), looks.tab_width), columns_of(text:match("[^\n]*$") or "", looks.tab_width)
				end
			elseif kind == FIRST_LINE or kind == DIRECTIVE or kind == BYTE_ORDER_MARK then
				own = 0
			end
			if has_wide and tail < 0 and own > 1 and source:sub(from, to):find("[\128-\255]") then own = columns_of(source:sub(from, to), looks.tab_width) end
			width[i], tail_width[i] = own, tail
			local gap = NONE
			if i > 1 then
				local number = place[i] or 0
				gap = codes[number] or gap_code(number)
				if gap == DEPENDS then
					code[i] = DEPENDS
					gap = evaluate(i, true)
				else
					gap = settle(i, gap)
					code[i] = gap
				end
			end
			before = before + own + (gap == SPACE and (parts_note(i) and 2 or 1) or 0)
			sum[i] = before
			-- For now, whether a line begins here in any case.
			line_last[i] = gap >= LINE and 1 or 0
		end
		local stop, breakable = count, count + 1
		can_break[count + 1] = breakable
		for i = count, 1, -1 do
			local begins = line_last[i] == 1
			if (tail_width[i] or -1) >= 0 then stop = i end
			line_last[i] = stop
			if begins then stop = i - 1 end
			if begins or code[i] == DEPENDS and is_breakable[place[i] or 0] then breakable = i end
			can_break[i] = breakable
		end
	end

	-- Pass 3. A line stands so many steps after the start of the line, or after the column of a token, if that isn't 0.
	local base_steps, base_token, is_open, anchor = {}, {}, {}, {} --: is(base_steps, List(Number)); is(base_token, List(Number)); is(is_open, List(Boolean)); is(anchor, List(Number))
	local steps, steps_from, column, line = {}, {}, {}, {} --: is(steps, List(Number)); is(steps_from, List(Number)); is(column, List(Number)); is(line, List(Number))
	-- Of the outermost annotation that is open: where its line stands.
	local note_steps, note_token = {}, {} --: is(note_steps, List(Number)); is(note_token, List(Number))
	local rows = {} --: is(rows, List(Number))
	local function decide()
		local next_node, nodes, lines, noted_steps, noted_token = 1, #node_kind, 1, 0, 0
		at_column = 0
		for i = 1, count do
			local own, here, here_token = NONE, 0, 0
			local t = token[i] or 0
			at_token = i
			if i > 1 then
				local node, number = root[owner[i] or 0] or 0, place[i] or 0
				local stands = depths[number] or depth_code(number)
				if stands == DEPENDS then stands = chosen(depth_cases[number] or {}, i, false) or DEPENDS - 1 end
				here, here_token = base_steps[node] or 0, base_token[node] or 0
				step_width = (here_token > 0 and column[here_token] or 0) + (here + (stands > 0 and stands or 0)) * unit_width
				own = code[i] or 0
				if own == DEPENDS then
					own = evaluate(i, false)
					code[i] = own
				end
				if own >= LINE then
					if stands < COLUMN then
						problem("nothing says where a line stands that begins " .. named(place_of(number)))
						stands = 0
					end
					if stands ~= 0 then is_open[node] = true end
				end
				if stands == 0 then
					is_open[node] = false
				elseif stands == COLUMN then
					if (anchor[node] or 0) == 0 then
						anchor[node] = i
						if own >= LINE then here = here + 1 end
					elseif is_open[node] then
						here, here_token = 0, anchor[node] or 0
					end
				elseif is_open[node] and stands > 0 then
					here = here + stands
				end
				if codes[number] == ALIGNED or gap_cases[number] and own == SPACE and chosen(gap_cases[number] or {}, i, false) == ALIGNED then rows[#rows + 1] = i end
			end
			local noted = level[i] or 0
			if own >= LINE then
				lines = lines + own - 1
				if noted > 0 then
					at_column = (noted_token > 0 and column[noted_token] or 0) + noted_steps * unit_width + 4 * noted + (here - noted_steps) * note_width
				else
					at_column = (here_token > 0 and column[here_token] or 0) + here * unit_width
				end
			else
				at_column = at_column + own
			end
			steps[i], steps_from[i], column[i], line[i] = here, here_token, at_column, lines
			if kinds[t] == ANNOTATION and noted == 0 then noted_steps, noted_token = here, here_token end
			note_steps[i], note_token[i] = noted_steps, noted_token
			while next_node <= nodes and first[next_node] == i do
				if root[next_node] == next_node then
					base_steps[next_node], base_token[next_node], is_open[next_node], anchor[next_node] = here, here_token, false, 0
					for _, atom in ipairs(width_atoms) do
						local own_facts = facts[atom.number]
						if own_facts then own_facts[next_node] = tell_width(atom.condition, next_node) end
					end
				end
				next_node = next_node + 1
			end
			if (tail_width[i] or -1) >= 0 then
				at_column = tail_width[i] or 0
				local from, to = (ends[t - 1] or 0) + 1, ends[t] or 0
				local _, more = source:sub(from, to):gsub("\n", "")
				lines = lines + more
			else
				at_column = at_column + (width[i] or 0)
			end
		end
	end

	-- Aligned gaps: rows are neighbors on consecutive lines, each of which begins with its own node. Of several gaps in a row, those on the left are done first.
	local padding, rank = {}, {} --: is(padding, Map(Number, Number)); is(rank, Map(Number, Number))
	-- Before the same thing in the same kind of node: `a =` and `["b"] =`.
	local function is_alike(one, other)
		--: is(one, Number); is(other, Number)
		if one == other then return true end
		local a, b = place_of(one), place_of(other)
		return a.inside == b.inside and a.before == b.before
	end
	local function align()
		local most = 1
		for index, i in ipairs(rows) do
			local before = rows[index - 1]
			rank[i] = before and line[before] == line[i] and (rank[before] or 1) + 1 or 1
			most = math.max(most, rank[i] or 1)
		end
		for round = 1, most do
			local group, widest = {}, 0 --: is(group, List(Number))
			local places = {} --: is(places, List(Number))
			local function close()
				for index, i in ipairs(group) do padding[i] = widest - (places[index] or 0) end
				group, places, widest = {}, {}, 0
			end
			-- How far those on the left have moved the row's gap with this index.
			local function shift(at)
				--: is(at, Number)
				local moved, index = 0, at - 1
				while index >= 1 and line[rows[index] or 0] == line[rows[at] or 0] do
					moved, index = moved + (padding[rows[index] or 0] or 0), index - 1
				end
				return moved
			end
			--: is_function(shift, { Number }, { Number })
			for at, i in ipairs(rows) do
				if rank[i] == round then
					local node = owner[i] or 0
					local start = first[node] or 0
					local begins = start == 1 or (code[start] or 0) >= LINE
					local before = group[#group]
					local is_next = before and is_alike(place[before] or 0, place[i] or 0) and node_parent[owner[before] or 0] == node_parent[node] and line[i] == (line[before] or 0) + 1
					if not is_next then close() end
					if begins and line[start] == line[i] then
						local own = (column[i] or 0) + (round > 1 and shift(at) or 0)
						group[#group + 1], places[#places + 1] = i, own
						widest = math.max(widest, own)
					end
				end
			end
			close()
		end
	end

	-- Pass 4.
	local indentations = {} --: is(indentations, Map(Number, String))
	local markers = "--:"
	local function spaces(number) return (" "):rep(number) end
	--: is_function(spaces, { Number }, { String })
	local function write()
		local out = {} --: is(out, List(edits.Edit))
		-- What a line that begins with the token would have before it, for tokens that others stand below.
		local stands_at = {} --: is(stands_at, Map(Number, String))
		local wanted = {} --: is(wanted, Set(Number))
		for i = 1, count do
			local from = steps_from[i] or 0
			if from > 0 then wanted[from] = true end
		end
		local has_columns = next(wanted) ~= nil or #rows > 0
		local indentation, now = "", 0
		local function indented(number, from)
			--: is(number, Number); is(from, Number)
			if from > 0 then return (stands_at[from] or "") .. looks.unit:rep(number) end
			local known = indentations[number]
			if not known then
				known = looks.unit:rep(number)
				indentations[number] = known
			end
			return known
		end
		--: is_function(indented, { Number, Number }, { String })
		local marker_gap = ""
		for i = 1, count do
			local t = token[i] or 0
			local kind, own = kinds[t] or 0, i > 1 and code[i] or NONE
			local from, to = slice(i)
			local text = ""
			if own == SPACE then
				text = (parts_note(i) and "; " or " ") .. spaces(padding[i] or 0)
			elseif own >= LINE then
				local noted = level[i] or 0
				if kind == END then
					text = looks.line_end
				elseif kind == DIRECTIVE then
					text = looks.line_end:rep(own - 1)
				elseif noted > 0 then
					local start = looks.line_end .. indented(note_steps[i] or 0, note_token[i] or 0)
					text = (start .. markers:rep(noted)):rep(own - 2) .. start .. (markers .. marker_gap):rep(noted) .. looks.annotation_unit:rep((steps[i] or 0) - (note_steps[i] or 0))
				else
					indentation = indented(steps[i] or 0, steps_from[i] or 0)
					text = looks.line_end:rep(own - 1) .. indentation
				end
				-- The bytes of a first line and of a directive have their line end.
				local before = kinds[token[i - 1] or 0]
				if (before == FIRST_LINE or before == DIRECTIVE) and source:sub(from - 1, from - 1) == "\n" then text = text:sub(#looks.line_end + 1) end
			end
			if has_columns then
				if own >= LINE then now = columns_of(text:match("[^\n]*$") or "", looks.tab_width) else now = now + #text end
				if wanted[i] then stands_at[i] = indentation .. spaces(now - columns_of(indentation, looks.tab_width)) end
				if (tail_width[i] or -1) >= 0 then now = tail_width[i] or 0 else now = now + (width[i] or 0) end
			end
			local closing = closer[i] or 0
			if closing > 0 and (looks.separator == "always" or looks.separator == "on lines" and (code[closing] or 0) >= LINE) then text = looks.mark .. text end
			if to - from + 1 ~= #text or #text > 0 and source:sub(from, to) ~= text then out[#out + 1] = { from_byte = from - 1, to_byte = to, replacement = text } end
			if kinds[token[i - 1] or 0] == ANNOTATION and i > 1 then marker_gap = own == SPACE and " " or "" end
		end
		return out
	end
	--: is_function(write, {}, { List(edits.Edit) })

	return function(program)
		--: is(program, programs.Program)
		source, kinds, ends = program.source, program.kinds, program.ends
		node_kind, node_from, node_to = program.node_kind, program.node_from, program.node_to
		node_parent, node_field, node_operator = program.node_parent, program.node_field, program.node_operator
		-- What is wrong with an answer is told where it is worked out, so once more for each program.
		if #problems > 0 then codes, depths, joins = {}, {}, {} end
		problems, is_told, rows, padding, rank = {}, {}, {}, {}, {}
		-- The first program that shows a place adds the conditions that it depends on, which pass 1 has to know.
		local known = -1
		while known ~= #atoms do
			known = #atoms
			find_places()
			measure()
		end
		decide()
		align()
		return write(), problems
	end
end
--: is_function(M.compile, { styles.Style, programs.Grammar, Map(String, String), Looks }, { Function({ programs.Program }, { List(edits.Edit), List(String) }) })

return M
