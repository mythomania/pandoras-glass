-- A style: a value that answers how a place in the code is written, or has no answer there. It is data, so what it leaves open can be told without any code to format.
-- Styles are made of others, and what comes out can be used wherever a simple one can.
--
-- A place is a kind of node and two neighbors in it, each a token or a child, which is called by its field: `Table`, `,`, `items`. The questions about it:
--   gap: what stands between the two: "none", "space", "line", "blank" (`number` empty lines), "keep" (as the author has it, with one empty line at most), "line or blank" (a line, and the author's empty
--     line if there is one), "aligned" (spaces, so that it's below the same place of the rows around it)
--   depth: where a line stands that begins there: "same" as the node, "deeper" (by `number` steps), "column" (below what follows the first such gap of the node)
--   run: asked with a kind, a field and the kind of the child: whether the gaps of the child are decided and indented as if they were the parent's own: "joined", "apart"
-- Any other question is a choice of formatting.spelling, which is asked once for all of the code.
--
-- Conditions are facts about a node, so all gaps that ask the same get the same answer. A node here is one with all that is joined to it. They look at the tree, at decisions further out and at how wide
-- something would be on one line, never at decisions further in: so the time stays linear.
--   fits(width): the node, with what must follow on its line, fits on the rest of the line where it starts
--   first_line_fits(width): it does up to the first line end that is there in any case
--   last_opens(width): everything before its last child fits, and that child up to the first gap that can be a line
--   ends_with(kinds): of this kind is its last child
--   next_fits(width): what comes after this gap fits on the line up to the next gap of the node that can be a line
--   next_is, last_is(kinds): the kind of the child after or before this gap. Comments and separators between don't count
--   next_spans, last_spans(width): that child would take more than one line
--   more_than(number, fields): one of the lists in these fields has more items. more_than(0, "key"): some item has a key
--   has_block(): in a block of the node is another block, at any depth: anything that ends with `end` or `until`
--   only(kinds): nothing but these is in the node
--   inside(kinds): what the node is in
--   in_annotation(): the gap is
--   same_operator(): of run: parent and child have the same one
--   broken_at(where): the author has a line end at the first such gap of the node
--   no, all, any
local M = {}

--: Names = { list = List(String), set = Set(String) }
-- Which places: those that have one of the names in each list that is given.
--: Where = { inside = Optional(Names), after = Optional(Names), before = Optional(Names) }
--: Place = { inside = String, after = String, before = String }
--: Condition = { discriminator = String, number = Number, names = Names, where = Optional(Where), of = List(Condition) }
--: Style = { discriminator = String, choice = String, where = Optional(Where), answer = String, number = Number, condition = Optional(Condition), of = List(Style) }

local ANSWERS = {
	gap = { "none", "space", "line", "blank", "keep", "line or blank", "aligned" },
	depth = { "same", "deeper", "column" },
	run = { "joined", "apart" },
}
--: is(ANSWERS, Map(String, List(String)))
M.ANSWERS = ANSWERS

local function names_of(text)
	--: is(text, String)
	--: returns(Names)
	local list, set = {}, {} --: is(list, List(String)); is(set, Set(String))
	for word in text:gmatch("%S+") do
		list[#list + 1], set[word] = word, true
	end
	return { list = list, set = set }
end

-- at("Table", "{ ,", "items"): "_" stands for any
function M.position_pattern(inside, after, before)
	--: is(inside, String); is(after, String); is(before, String)
	--: returns(Where)
	local where = { inside = nil, after = nil, before = nil } --: is(where, Where)
	if inside ~= "_" then where.inside = names_of(inside) end
	if after ~= "_" then where.after = names_of(after) end
	if before ~= "_" then where.before = names_of(before) end
	return where
end

local function answer(choice, where, text, number)
	--: is(choice, String); is(where, Optional(Where)); is(text, String); is(number, Number)
	--: returns(Style)
	return { discriminator = "answer", choice = choice, where = where, answer = text, number = number, condition = nil, of = {} }
end
local function several(is, of)
	--: is(is, String); is(of, List(Style))
	--: returns(Style)
	return { discriminator = is, choice = "", where = nil, answer = "", number = 0, condition = nil, of = of }
end

function M.gap(where, text)
	--: is(where, Where); is(text, String)
	--: returns(Style)
	return answer("gap", where, text, 1)
end
function M.blank(where, lines)
	--: is(where, Where); is(lines, Number)
	--: returns(Style)
	return answer("gap", where, "blank", lines)
end
function M.depth(where, text)
	--: is(where, Where); is(text, String)
	--: returns(Style)
	return answer("depth", where, text, 1)
end
function M.deeper(where, steps)
	--: is(where, Where); is(steps, Number)
	--: returns(Style)
	return answer("depth", where, "deeper", steps)
end
function M.run(where, text)
	--: is(where, Where); is(text, String)
	--: returns(Style)
	return answer("run", where, text, 0)
end
function M.spelling(choice, text)
	--: is(choice, String); is(text, String)
	--: returns(Style)
	return answer(choice, nil, text, 0)
end
-- The answer of the first one that has any.
function M.first_match(of)
	--: is(of, List(Style))
	--: returns(Style)
	return several("first", of)
end
-- The answer of whichever has one. Two that differ are an error of the style.
function M.together(of)
	--: is(of, List(Style))
	--: returns(Style)
	return several("together", of)
end
-- As first, and says that these belong together: only within one tie may there be a line both before and after what separates two children.
function M.tie(of)
	--: is(of, List(Style))
	--: returns(Style)
	return several("tie", of)
end
function M.when(condition, style)
	--: is(condition, Condition); is(style, Style)
	--: returns(Style)
	return { discriminator = "when", choice = "", where = nil, answer = "", number = 0, condition = condition, of = { style } }
end

local function condition(is, number, names, of)
	--: is(is, String); is(number, Number); is(names, String); is(of, List(Condition))
	--: returns(Condition)
	return { discriminator = is, number = number, names = names_of(names), where = nil, of = of }
end
function M.fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("fits", width, "", {})
end
function M.first_line_fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("first line fits", width, "", {})
end
function M.last_opens(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("last opens", width, "", {})
end
function M.ends_with(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return condition("ends with", 0, kinds, {})
end
function M.next_fits(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("next fits", width, "", {})
end
function M.next_spans(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("next spans", width, "", {})
end
function M.last_spans(width)
	--: is(width, Number)
	--: returns(Condition)
	return condition("last spans", width, "", {})
end
function M.next_is(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return condition("next is", 0, kinds, {})
end
function M.last_is(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return condition("last is", 0, kinds, {})
end
function M.more_than(number, fields)
	--: is(number, Number); is(fields, String)
	--: returns(Condition)
	return condition("more than", number, fields, {})
end
function M.has_block()
	--: returns(Condition)
	return condition("has block", 0, "", {})
end
function M.only(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return condition("only", 0, kinds, {})
end
function M.inside(kinds)
	--: is(kinds, String)
	--: returns(Condition)
	return condition("inside", 0, kinds, {})
end
function M.in_annotation()
	--: returns(Condition)
	return condition("in annotation", 0, "", {})
end
function M.same_operator()
	--: returns(Condition)
	return condition("same operator", 0, "", {})
end
function M.broken_at(where)
	--: is(where, Where)
	--: returns(Condition)
	return { discriminator = "broken at", number = 0, names = names_of(""), where = where, of = {} }
end
function M.no(of)
	--: is(of, Condition)
	--: returns(Condition)
	return condition("no", 0, "", { of })
end
function M.all_of(of)
	--: is(of, List(Condition))
	--: returns(Condition)
	return condition("all", 0, "", of)
end
function M.any_of(of)
	--: is(of, List(Condition))
	--: returns(Condition)
	return condition("any", 0, "", of)
end

local function has(names, name)
	--: is(names, Optional(Names)); is(name, String)
	--: returns(Boolean)
	return names == nil or names.set[name] == true
end
local function covers(where, place)
	--: is(where, Optional(Where)); is(place, Place)
	--: returns(Boolean)
	return where == nil or has(where.inside, place.inside) and has(where.after, place.after) and has(where.before, place.before)
end
M.covers = covers

local function shown_names(names)
	--: is(names, Optional(Names))
	--: returns(String)
	return names and table.concat(names.list, " ") or "_"
end
local function shown_where(where)
	--: is(where, Where)
	--: returns(String)
	return shown_names(where.inside) .. ": " .. shown_names(where.after) .. " | " .. shown_names(where.before)
end

-- A condition as text, the same for equal ones.
local function shown(one)
	--: is(one, Condition)
	--: returns(String)
	local parts = { one.discriminator } --: is(parts, List(String))
	if one.number ~= 0 then parts[#parts + 1] = tostring(one.number) end
	if #one.names.list > 0 then parts[#parts + 1] = shown_names(one.names) end
	if one.where then parts[#parts + 1] = shown_where(one.where) end
	for _, inner in ipairs(one.of) do parts[#parts + 1] = "(" .. shown(inner) .. ")" end
	return table.concat(parts, " ")
end
M.format_condition = shown

-- What a style says at one place: only the answers for it, and none that can't be reached. nil if there is none.
-- numbers: of the ties that were met
--: Said = { discriminator = String, answer = String, number = Number, tie = Number, is_general = Boolean, condition = Optional(Condition), of = List(Said), is_certain = Boolean }
--: Ties = { numbers = Map(Style, Number), count = Number }

local function said(style, choice, place, tie, ties)
	--: is(style, Style); is(choice, String); is(place, Place); is(tie, Number); is(ties, Ties)
	--: returns(Optional(Said))
	if style.discriminator == "answer" then
		local where = style.where
		if style.choice ~= choice or not covers(where, place) then return nil end
		local is_general = where ~= nil and not (where.inside and where.after and where.before)
		return { discriminator = "answer", answer = style.answer, number = style.number, tie = tie, is_general = is_general, condition = nil, of = {}, is_certain = true }
	end
	local own = tie
	if style.discriminator == "tie" then
		if not ties.numbers[style] then
			ties.count = ties.count + 1
			ties.numbers[style] = ties.count
		end
		own = ties.numbers[style] or 0
	end
	local of, is_certain = {}, false --: is(of, List(Said))
	for _, one in ipairs(style.of) do
		local inner = said(one, choice, place, own, ties)
		if inner then
			of[#of + 1] = inner
			is_certain = is_certain or inner.is_certain
			if inner.is_certain and style.discriminator ~= "together" then break end
		end
	end
	local only = of[1]
	if not only then return nil end
	if style.discriminator == "when" then
		return { discriminator = "when", answer = "", number = 0, tie = own, is_general = false, condition = style.condition, of = of, is_certain = false }
	elseif #of == 1 then
		return only
	end
	return { discriminator = style.discriminator == "together" and "together" or "first", answer = "", number = 0, tie = own, is_general = false, condition = nil, of = of, is_certain = is_certain }
end
function M.new_ties()
	--: returns(Ties)
	return { numbers = {}, count = 0 }
end
function M.find_answers(style, choice, place, ties)
	--: is(style, Style); is(choice, String); is(place, Place); is(ties, Ties)
	--: returns(Optional(Said))
	return said(style, choice, place, 0, ties)
end

-- The answers in the order in which they are tried, each with all that must hold for it.
--: Case = { answer = String, number = Number, tie = Number, is_general = Boolean, conditions = List(Condition) }
function M.cases(one)
	--: is(one, Optional(Said))
	--: returns(List(Case))
	local out = {} --: is(out, List(Case))
	local function add(inner, conditions)
		--: is(inner, Said); is(conditions, List(Condition))
		--: returns()
		if inner.discriminator == "answer" then
			out[#out + 1] = { answer = inner.answer, number = inner.number, tie = inner.tie, is_general = inner.is_general, conditions = conditions }
			return
		end
		local own = conditions
		if inner.condition then
			own = {}
			for _, each in ipairs(conditions) do own[#own + 1] = each end
			own[#own + 1] = inner.condition
		end
		for _, each in ipairs(inner.of) do add(each, own) end
	end
	if one then add(one, {}) end
	return out
end

-- What is asked of a style, by its parts ------------------------------------------------------

-- Truth of conditions that aren't made of others, by their text.
--: Truth = Map(String, Boolean)

local function holds(one, truth)
	--: is(one, Condition); is(truth, Truth)
	--: returns(Boolean)
	if one.discriminator == "no" then
		local inner = one.of[1]
		return inner ~= nil and not holds(inner, truth)
	elseif one.discriminator == "all" then
		for _, inner in ipairs(one.of) do
			if not holds(inner, truth) then return false end
		end
		return true
	elseif one.discriminator == "any" then
		for _, inner in ipairs(one.of) do
			if holds(inner, truth) then return true end
		end
		return false
	end
	return truth[shown(one)] or false
end

-- The answer under these conditions, or nil; and if two of a `together` differ, the other one.
local function decide(one, truth)
	--: is(one, Said); is(truth, Truth)
	--: returns(Optional(Said), Optional(Said))
	if one.discriminator == "answer" then return one, nil end
	if one.condition and not holds(one.condition, truth) then return nil, nil end
	local found = nil --: is(found, Optional(Said))
	for _, inner in ipairs(one.of) do
		local own, other = decide(inner, truth)
		if other then return own, other end
		if own then
			if one.discriminator ~= "together" then return own, nil end
			if found and (found.answer ~= own.answer or found.number ~= own.number) then return found, own end
			found = found or own
		end
	end
	return found, nil
end

-- What the kinds of a child can be, by the number of its field: from the grammar.
--: Neighbors = { next = Optional(Set(String)), last = Optional(Set(String)) }

local function is_part(names, of)
	--: is(names, Names); is(of, Names)
	--: returns(Boolean)
	for _, name in ipairs(names.list) do
		if not of.set[name] then return false end
	end
	return true
end
local function is_apart(names, of)
	--: is(names, Names); is(of, Names)
	--: returns(Boolean)
	for _, name in ipairs(names.list) do
		if of.set[name] then return false end
	end
	return true
end

-- The first of these is true wherever a later one is.
local WIDER = { ["first line fits"] = 1, fits = 2 } --: is(WIDER, Map(String, Number))

-- Whether b holds wherever a does
local function implies(a, b)
	--: is(a, Condition); is(b, Condition)
	--: returns(Boolean)
	local x, y = WIDER[a.discriminator], WIDER[b.discriminator]
	if x and y then return y <= x and b.number >= a.number end
	if a.discriminator ~= b.discriminator then return false end
	if a.discriminator == "last opens" or a.discriminator == "next fits" then return b.number >= a.number end
	if a.discriminator == "next spans" or a.discriminator == "last spans" then return b.number <= a.number end
	if a.discriminator == "next is" or a.discriminator == "last is" or a.discriminator == "inside" or a.discriminator == "only" or a.discriminator == "ends with" then return is_part(a.names, b.names) end
	if a.discriminator == "more than" then return b.number <= a.number and is_part(a.names, b.names) end
	return false
end
local function excludes(a, b)
	--: is(a, Condition); is(b, Condition)
	--: returns(Boolean)
	return a.discriminator == b.discriminator and (a.discriminator == "next is" or a.discriminator == "last is" or a.discriminator == "inside" or a.discriminator == "ends with") and is_apart(a.names, b.names)
end

-- More conditions than this at one place aren't gone through.
local MOST = 14

-- Every way in which the conditions of some answers can hold and not hold. each(truth) -> whether to stop. Returns false if there are too many.
local function every_truth(some, neighbors, each)
	--: is(some, List(Said)); is(neighbors, Neighbors); is(each, Function({ Truth }, { Boolean }))
	--: returns(Boolean)
	local atoms, known = {}, {} --: is(atoms, List(Condition)); is(known, Set(String))
	local function collect(one)
		--: is(one, Condition)
		--: returns()
		if one.discriminator == "no" or one.discriminator == "all" or one.discriminator == "any" then
			for _, inner in ipairs(one.of) do collect(inner) end
		elseif not known[shown(one)] then
			known[shown(one)] = true
			atoms[#atoms + 1] = one
		end
	end
	local function through(one)
		--: is(one, Said)
		--: returns()
		if one.condition then collect(one.condition) end
		for _, inner in ipairs(one.of) do through(inner) end
	end
	for _, one in ipairs(some) do through(one) end
	if #atoms > MOST then return false end
	local truth = {} --: is(truth, Truth)
	local chosen = {} --: is(chosen, List(Boolean))
	local function possible(index, value)
		--: is(index, Number); is(value, Boolean)
		--: returns(Boolean)
		local own = atoms[index]
		if not own then return false end
		local kinds = own.discriminator == "next is" and neighbors.next or own.discriminator == "last is" and neighbors.last or nil
		if kinds then
			local is_some, is_other = false, false
			for kind in pairs(kinds) do
				if own.names.set[kind] then is_some = true else is_other = true end
			end
			if value and not is_some or not value and not is_other then return false end
		end
		for before = 1, index - 1 do
			local other, was = atoms[before], chosen[before]
			if other then
				if value and was and (excludes(own, other) or excludes(other, own)) then return false end
				if value and not was and implies(own, other) or was and not value and implies(other, own) then return false end
			end
		end
		return true
	end
	local function go(index)
		--: is(index, Number)
		--: returns(Boolean)
		local own = atoms[index]
		if not own then return each(truth) end
		for _, value in ipairs({ true, false }) do
			if possible(index, value) then
				chosen[index], truth[shown(own)] = value, value
				if go(index + 1) then return true end
			end
		end
		return false
	end
	go(1)
	return true
end

local function told(truth)
	--: is(truth, Truth)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for text in pairs(truth) do parts[#parts + 1] = text end
	table.sort(parts)
	for index, text in ipairs(parts) do parts[index] = (truth[text] and "" or "not ") .. text end
	return table.concat(parts, ", ")
end

-- What is wrong with a style. about: "unanswered", "conflict", "sides" (a line on both sides of what separates two children, from two pieces), "not allowed" (the language doesn't), "unstable" (what the author has decides,
-- and formatting would change that), "unknown" (a name, a choice or an answer that doesn't exist), "too many" (conditions at one place)
--: Fault = { about = String, message = String }

local function is_line(one)
	--: is(one, Optional(Said))
	--: returns(Boolean)
	return one ~= nil and (one.answer == "line" or one.answer == "blank" or one.answer == "line or blank")
end

-- The grammar's side: what formatting.grammar_positions keeps. can_space, can_line: whether the language allows that there. next, last: the kinds that the children there can be
--: Known = { place = Place, can_space = Boolean, can_line = Boolean, next = Optional(Set(String)), last = Optional(Set(String)) }
--: Join = { parent = String, field = String, child = String }
-- names: of kinds, tokens and fields. spellings: the choices with their answers
--: Questions = { places = List(Known), joins = List(Join), names = Set(String), spellings = Map(String, List(String)), blocks = Set(String), is_token = Set(String) }

local function in_place(place)
	--: is(place, Place)
	--: returns(String)
	return "in " .. place.inside .. " between " .. place.after .. " and " .. place.before
end

function M.faults(style, questions)
	--: is(style, Style); is(questions, Questions)
	--: returns(List(Fault))
	local faults = {} --: is(faults, List(Fault))
	local function fault(about, message)
		--: is(about, String); is(message, String)
		--: returns()
		faults[#faults + 1] = { about = about, message = message }
	end
	local ties = M.new_ties()

	-- Names that nothing has can only be mistakes, and would never say so by themselves.
	local seen = {} --: is(seen, Set(String))
	local function check_names(names)
		--: is(names, Optional(Names))
		--: returns()
		for _, name in ipairs(names and names.list or {}) do
			if not questions.names[name] and not seen[name] then
				seen[name] = true
				fault("unknown", "nothing in the language is called " .. name)
			end
		end
	end
	local function check_where(where)
		--: is(where, Where)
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
		for _, inner in ipairs(one.of) do check_condition(inner) end
	end
	local function check(one)
		--: is(one, Style)
		--: returns()
		if one.where then check_where(one.where) end
		if one.condition then check_condition(one.condition) end
		if one.discriminator == "answer" then
			local answers, is_there = ANSWERS[one.choice] or questions.spellings[one.choice], false
			if not answers then
				fault("unknown", "there is no choice " .. one.choice)
			else
				for _, known in ipairs(answers) do is_there = is_there or known == one.answer end
				if not is_there then fault("unknown", one.choice .. " can't be " .. one.answer .. ", only " .. table.concat(answers, ", ")) end
			end
		end
		for _, inner in ipairs(one.of) do check(inner) end
	end
	check(style)
	if #faults > 0 then return faults end

	local function ask(choice, place, name, neighbors, look)
		--: is(choice, String); is(place, Place); is(name, String); is(neighbors, Neighbors); is(look, Optional(Function({ Said }, { Optional(String) })))
		--: returns(Optional(Said))
		local one = M.find_answers(style, choice, place, ties)
		if not one then
			fault("unanswered", choice .. " " .. name)
			return nil
		end
		local is_open, is_double, is_refused = false, false, false
		local went = every_truth({ one }, neighbors, function(truth)
			local own, other = decide(one, truth)
			local when = told(truth)
			when = when ~= "" and ", when " .. when or ""
			if not own and not is_open then
				is_open = true
				fault("unanswered", choice .. " " .. name .. when)
			elseif own and other and not is_double then
				is_double = true
				fault("conflict", choice .. " " .. name .. " is both " .. own.answer .. " and " .. other.answer .. when)
			elseif own and look and not is_refused then
				local why = look(own)
				if why then
					is_refused = true
					fault("not allowed", choice .. " " .. name .. " is " .. own.answer .. when .. ", and " .. why)
				end
			end
			return false
		end)
		if not went then fault("too many", choice .. " " .. name .. " depends on more than " .. MOST .. " conditions") end
		return one
	end

	local gaps = {} --: is(gaps, Map(String, Said))
	for _, known in ipairs(questions.places) do
		local place = known.place
		local neighbors = { next = known.next, last = known.last } --: is(neighbors, Neighbors)
		local gap = nil --: is(gap, Optional(Said))
		if known.can_space then
			gap = ask("gap", place, in_place(place), neighbors, function(own)
				if is_line(own) and not known.can_line then return "the language takes that for something else" end
				return nil
			end)
		end
		if gap then gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before] = gap end
		if known.can_line then ask("depth", place, in_place(place), neighbors, nil) end
	end
	for _, join in ipairs(questions.joins) do
		local own = ask("run", { inside = join.parent, after = join.field, before = join.child }, "of " .. join.child .. " as " .. join.field .. " of " .. join.parent, { next = nil, last = nil }, nil)
		for _, case in ipairs(M.cases(own)) do
			local only = case.conditions[1]
			if only and (#case.conditions > 1 or only.discriminator ~= "same operator" or case.answer ~= "joined") then
				fault("not allowed", "whether " .. join.child .. " as " .. join.field .. " of " .. join.parent .. " is joined to it depends on something, and only same_operator() can join two")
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

	-- What the author has at a gap counts for how wide everything around it is, so it may not depend on widths whether it stays.
	local WIDTHS = { "fits ", "first line fits ", "last opens ", "next fits ", "next spans ", "last spans " } --: is(WIDTHS, List(String))
	local function measures(text)
		--: is(text, String)
		--: returns(Boolean)
		for _, start in ipairs(WIDTHS) do
			if text:sub(1, #start) == start then return true end
		end
		return false
	end
	for _, known in ipairs(questions.places) do
		local place = known.place
		local gap = gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before]
		if gap and #gap.of > 0 then
			-- By all conditions that hold but those about widths.
			local keeps = {} --: is(keeps, Map(String, Boolean))
			every_truth({ gap }, { next = known.next, last = known.last }, function(truth)
				local others = {} --: is(others, Truth)
				for text, is_so in pairs(truth) do
					if not measures(text) then others[text] = is_so end
				end
				local own, now = decide(gap, truth), told(others)
				local is_kept = own ~= nil and own.answer == "keep"
				if keeps[now] ~= nil and keeps[now] ~= is_kept then
					fault("unstable", "gap " .. in_place(place) .. " is what the author has only as long as something fits, so formatting it again could change it again")
					return true
				end
				keeps[now] = is_kept
				return false
			end)
		end
	end

	-- What separates two children: a token between them, of which neither is a block. Two pieces that each put a line on another side of it were not made for each other.
	for _, known in ipairs(questions.places) do
		local place = known.place
		local before = gaps[place.inside .. "\t" .. place.after .. "\t" .. place.before]
		if before and questions.is_token[place.before] and not questions.is_token[place.after] and not questions.blocks[place.after] then
			for _, other in ipairs(questions.places) do
				local beyond = other.place
				local after = beyond.inside == place.inside and beyond.after == place.before and not questions.is_token[beyond.before] and not questions.blocks[beyond.before]
					and gaps[beyond.inside .. "\t" .. beyond.after .. "\t" .. beyond.before]
				if after then
					every_truth({ before, after }, { next = nil, last = nil }, function(truth)
						local one, two = decide(before, truth), decide(after, truth)
						if one and two and is_line(one) and is_line(two) and (one.tie ~= two.tie or one.tie == 0) then
							local when = told(truth)
							fault("sides", in_place(place) .. " and " .. in_place(beyond) .. " are both a line" .. (when ~= "" and ", when " .. when or "") .. ", and the two answers aren't in one tie")
							return true
						end
						return false
					end)
				end
			end
		end
	end

	-- What the author has at a gap may only decide if that gap comes out as it was.
	local asked = {} --: is(asked, Set(String))
	local function check_broken(one)
		--: is(one, Condition)
		--: returns()
		local where = one.where
		if one.discriminator == "broken at" and where and not asked[shown(one)] then
			asked[shown(one)] = true
			local text = shown(one)
			for _, known in ipairs(questions.places) do
				local gap = covers(where, known.place) and gaps[known.place.inside .. "\t" .. known.place.after .. "\t" .. known.place.before]
				if gap then
					every_truth({ gap }, { next = known.next, last = known.last }, function(truth)
						local own = decide(gap, truth)
						if own and own.answer ~= "keep" and is_line(own) ~= (truth[text] or false) then
							fault("unstable", "whether the author has a line " .. in_place(known.place) .. " decides something, but the gap itself is " .. own.answer .. " when " .. told(truth))
							return true
						end
						return false
					end)
				end
			end
		end
		for _, inner in ipairs(one.of) do check_broken(inner) end
	end
	local function through(one)
		--: is(one, Style)
		--: returns()
		if one.condition then check_broken(one.condition) end
		for _, inner in ipairs(one.of) do through(inner) end
	end
	through(style)
	return faults
end

-- Of places that the grammar has only now: what answers there, and whether that is only a rule that names no place in full. As text, one for each.
function M.met_only_generally(style, places)
	--: is(style, Style); is(places, List(Place))
	--: returns(List(String))
	local out, ties = {}, M.new_ties() --: is(out, List(String))
	for _, place in ipairs(places) do
		for _, choice in ipairs({ "gap", "depth" }) do
			local cases = M.cases(M.find_answers(style, choice, place, ties))
			local is_general, answers = #cases > 0, {} --: is(answers, List(String))
			for _, case in ipairs(cases) do
				is_general = is_general and case.is_general
				answers[#answers + 1] = case.answer
			end
			if is_general then out[#out + 1] = choice .. " " .. in_place(place) .. " is answered only by a general rule: " .. table.concat(answers, " or ") end
		end
	end
	return out
end

return M
