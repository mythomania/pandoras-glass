-- Patterns: the language with holes, read by syntax.lua's read_pattern, and matched against the nodes of its trees.
-- Nothing here names a kind of node or a field: all is done from syntax.children and syntax.written.
--
-- A hole is `$name` for one node or `$$name` for a sequence of nodes of one list; `$_` and `$$_` bind nothing. A hole
-- stands for the largest node that is nothing but the hole: in `{ $$items }` for items, in `local $a` for the name.
-- A hole that stands several times stands for the same text each time, but for whitespace and comments.
--
-- A pattern of several statements is a run of them, in any list of statements: a body, or what an annotation states. One that begins
-- with a hole for a sequence begins where the list does, and one that ends with such a hole ends where the list does.
-- One that is only an annotation is such a run of what it states, and matches in annotations only.
--
-- M.read(text, how?) -> pattern, or nil and a problem { message, from, to }: bytes of the text
--   how: { symbol_of?, is_statement? }. symbol_of(names) -> what the name `names[1]`, or `names[1].names[2]`, and so on, stands for,
--     or nil if it is only a name. is_statement: a call is the statement and not the expression
--   pattern = { text, kind, names, is_sequence, index_of, uses, holes, root, node, sequences, is_run, symbols, kinds, ends }
--     kind: of the node at its root, or nil if it can have several: it is a hole, a symbol or a run. is_run: of statements. is_stated: and only of those in annotations
--     symbols: what symbol_of gave, once for each place. kinds, ends: its tokens, as syntax.lua has them names[index]: its holes as they are written, "$a" or "$$a", in the order in
--     which they first stand. is_sequence[index]. index_of[name]. uses[index]: how often it stands
--     holes: { from, to, index }[] in the order of the text; index 0 for `$_` and `$$_`. node: as syntax.lua read it
--     sequences[node]: true for the nodes of it that are holes for sequences
--     parents[index]: { type, op, field } of what the hole stands in where it first stands, or nil at the root
-- M.match(pattern, node, source, accept?, means?) -> bound, or nil. node: of a tree of `source`. bound[index] is the node of
--   a hole, or for a sequence { list, first, size }: the nodes list[first] to list[first + size - 1]. It is valid until
--   the next call. accept(bound, after) -> whether this way of matching counts: if not, the other ways are tried. after: for a run, the index after its last statement.
--   means(node, symbol) -> whether the node stands for one of pattern.symbols
-- M.each_run(pattern, node, source, accept, means, found): calls found(run, bound) for each run that the lists of statements of this node
--   have. None overlaps the one before it. run = { from, to, list, first, last }. M.has_statements[kind]: whether a node of that kind has such a list
--   M.is_statement_list[field]: whether that is the name of one. M.is_statement[kind]
-- M.match_run(pattern, list, first, source, accept?, means?) -> bound and the index of its last statement, or nil: for the run that begins with list[first]
-- M.text(one, source) -> the text of what a hole is bound to
-- M.cut(pattern, index_of) -> pieces, or nil and the hole that index_of lacks, as in `holes`: the text of the pattern
--   as texts and, for its holes as they are written, index_of[name]
-- M.fill(pieces, bound, source) -> the text with what the holes are bound to
-- M.notes_rest: a function that takes `...` matches a pattern that doesn't say so, too. Then M.has_rest is set to true, and whoever sets notes_rest sets it back
-- M.walk(node, visit): calls visit(node) for the node and all below it, each before those below it
-- M.without_sequences(pattern) -> its node, copied where needed, without the holes for sequences
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local written = syntax.written
local sub = string.sub
local concat = table.concat
local pairs = pairs
local type = type

local M = {}

local HOLE
for kind, name in ipairs(syntax.kind_names) do
	if name == "hole" then
		HOLE = kind
	end
end

-- pattern node: { hole = index, is_sequence, node } or { type, node, fields, kids, scalars, values }.
-- kids[i]: of fields[i]: false when the node has none, a pattern node, or a list { count, is_list = true,
--   fixed_after, sequences_after }: for each place, how many of the later ones are no sequences, and how many are.
local compile
-- What a name, or a field of one, stands for, if it isn't only a name.
local function symbol_at(node, symbol_of)
	local names = {}
	while node.type == "Index" and node.key.type == "String" and not node.safe do
		table.insert(names, 1, node.key.value)
		node = node.object
	end
	if not symbol_of or node.type ~= "Name" or sub(node.name, 1, 1) == "$" then
		return nil
	end
	for _, name in ipairs(names) do
		if sub(name, 1, 1) == "$" then
			return nil
		end
	end
	table.insert(names, 1, node.name)
	return symbol_of(names)
end

function compile(node, holes_at, problems, sequences, symbol_of, symbols)
	local hole = holes_at[node.from]
	if hole and hole.to == node.to then
		sequences[node] = hole.is_sequence or nil
		return { hole = hole.index, is_sequence = hole.is_sequence, node = node }
	end
	local symbol = symbol_at(node, symbol_of)
	if symbol then
		symbols[#symbols + 1] = symbol
		return { symbol = symbol, node = node }
	end
	local fields = children[node.type]
	local kids = {}
	-- How many nodes it has below it, and the last of them.
	local total = 0
	local only
	for index = 1, #fields do
		local value = node[fields[index]]
		if value == nil then
			kids[index] = false
		elseif value.type then
			only = compile(value, holes_at, problems, sequences, symbol_of, symbols)
			kids[index] = only
			total = total + 1
		else
			local list = { count = #value, is_list = true, fixed_after = {}, sequences_after = {} }
			for place = 1, #value do
				only = compile(value[place], holes_at, problems, sequences, symbol_of, symbols)
				list[place] = only
				total = total + 1
			end
			local fixed = 0
			local loose = 0
			for place = #value, 1, -1 do
				list.fixed_after[place] = fixed
				list.sequences_after[place] = loose
				if list[place].is_sequence then
					loose = loose + 1
				else
					fixed = fixed + 1
				end
			end
			kids[index] = list
		end
	end
	if total == 1 and only.hole and only.node.from == node.from and only.node.to == node.to then
		sequences[node] = only.is_sequence or nil
		return { hole = only.hole, is_sequence = only.is_sequence, node = node }
	end
	for index = 1, #fields do
		local kid = kids[index]
		if kid and kid.is_sequence then
			problems[#problems + 1] = {
				message = "a hole for a sequence stands where there is always one node", from = kid.node.from, to = kid.node.to,
			}
		end
	end
	local scalars = written[node.type]
	local values = {}
	for index = 1, #scalars do
		values[index] = node[scalars[index]]
	end
	return { type = node.type, node = node, fields = fields, kids = kids, scalars = scalars, values = values }
end

function M.read(text, how)
	how = how or {}
	local read, problem = syntax.read_pattern(text)
	if not read then
		return nil, { message = problem.message, from = problem.from, to = problem.to }
	end
	local pattern = { text = text, names = {}, is_sequence = {}, index_of = {}, uses = {}, holes = {}, node = read.node, symbols = {}, parents = {},
		kinds = read.kinds, ends = read.ends }
	if how.is_statement and (read.node.type == "Call" or read.node.type == "MethodCall" or read.node.type == "Chain") then
		pattern.node = { type = "CallStatement", from = read.node.from, to = read.node.to, call = read.node }
	end
	-- What an annotation states is found wherever it's stated, also among other things in the same comment.
	if pattern.node.type == "Chunk" and #pattern.node.body == 1 then pattern.is_stated = pattern.node.body[1].type == "Annotation" else pattern.is_stated = pattern.node.type == "Annotation" end
	if pattern.is_stated then
		local annotation = pattern.node.type == "Annotation" and pattern.node or pattern.node.body[1]
		pattern.node = { type = "Chunk", from = annotation.from, to = annotation.to, body = annotation.statements }
	end
	local holes_at = {}
	-- Whether the holes of each name are for sequences.
	local sequence_of = {}
	local kinds = read.kinds
	local ends = read.ends
	for token = 1, #kinds do
		if kinds[token] == HOLE then
			local from = ends[token - 1] + 1
			local to = ends[token]
			local is_sequence = sub(text, from + 1, from + 1) == "$"
			local spelled = sub(text, from, to)
			local name = sub(spelled, is_sequence and 3 or 2)
			local index = 0
			if name ~= "_" then
				if sequence_of[name] == not is_sequence then
					return nil, { message = "'" .. name .. "' is a hole for one node and for a sequence", from = from, to = to }
				end
				sequence_of[name] = is_sequence
				index = pattern.index_of[spelled]
				if not index then
					index = #pattern.names + 1
					pattern.names[index] = spelled
					pattern.is_sequence[index] = is_sequence
					pattern.index_of[spelled] = index
					pattern.uses[index] = 0
				end
				pattern.uses[index] = pattern.uses[index] + 1
			end
			local hole = { from = from, to = to, index = index, is_sequence = is_sequence }
			holes_at[from] = hole
			pattern.holes[#pattern.holes + 1] = hole
		end
	end
	local problems = {}
	pattern.sequences = {}
	pattern.root = compile(pattern.node, holes_at, problems, pattern.sequences, how.symbol_of, pattern.symbols)
	if problems[1] then
		return nil, problems[1]
	end
	pattern.is_run = pattern.root.type == "Chunk"
	pattern.kind = not pattern.is_run and pattern.root.type or nil
	local function add_parents(one, parent)
		if one.hole then
			pattern.parents[one.hole] = pattern.parents[one.hole] or parent
		elseif one.type then
			for index, field in ipairs(one.fields) do
				local kid = one.kids[index]
				for _, inner in ipairs(kid and (kid.is_list and kid or { kid }) or {}) do
					add_parents(inner, { type = one.type, op = one.node.op, field = field })
				end
			end
		end
	end
	add_parents(pattern.root, nil)
	return pattern
end

-- The source of the tree that is being matched, and what says whether a node stands for a symbol.
local source
local means
-- What the holes are bound to, by index, and the lists that this needs, which are used again.
local bound = {}
local slices = {}
-- The lengths of sequences that are not decided by what stands around them, in the order in which the matching comes
-- to them: `chosen` of each, of at most `most`. A run takes the first `planned` as they are and 0 for the others.
local chosen = {}
local most = {}
local planned = 0
local reached = 0

-- Whether two nodes of the source are written the same but for whitespace and comments.
local function is_alike(one, other)
	if one == other or sub(source, one.from, one.to) == sub(source, other.from, other.to) then
		return true
	elseif one.type ~= other.type then
		return false
	end
	local scalars = written[one.type]
	for index = 1, #scalars do
		if one[scalars[index]] ~= other[scalars[index]] then
			return false
		end
	end
	local fields = children[one.type]
	for index = 1, #fields do
		local left = one[fields[index]]
		local right = other[fields[index]]
		if left == nil or right == nil then
			if left ~= right then
				return false
			end
		elseif left.type then
			if not right.type or not is_alike(left, right) then
				return false
			end
		else
			if right.type or #left ~= #right then
				return false
			end
			for place = 1, #left do
				if not is_alike(left[place], right[place]) then
					return false
				end
			end
		end
	end
	return true
end

local function bind_sequence(index, list, first, size)
	if index == 0 then
		return
	end
	local slice = slices[index]
	if not slice then
		slice = {}
		slices[index] = slice
	end
	slice.list = list
	slice.first = first
	slice.size = size
	bound[index] = slice
end

local match_list

local function match_node(pattern, node)
	local hole = pattern.hole
	if hole then
		if hole == 0 then
			return true
		end
		local earlier = bound[hole]
		if earlier then
			return is_alike(earlier, node)
		end
		bound[hole] = node
		return true
	elseif pattern.symbol then
		return means(node, pattern.symbol)
	elseif pattern.type ~= node.type then
		return false
	end
	local scalars = pattern.scalars
	local values = pattern.values
	for index = 1, #scalars do
		if node[scalars[index]] ~= values[index] then
			if scalars[index] ~= "vararg" or values[index] or not M.notes_rest then
				return false
			end
			M.has_rest = true
		end
	end
	local fields = pattern.fields
	local kids = pattern.kids
	for index = 1, #fields do
		local kid = kids[index]
		local value = node[fields[index]]
		if not kid then
			if value ~= nil then
				return false
			end
		elseif value == nil then
			return false
		elseif kid.is_list then
			if value.type or not match_list(kid, value) then
				return false
			end
		elseif not value.type or not match_node(kid, value) then
			return false
		end
	end
	return true
end

-- first?: the list has to match from there, and more can come after it: then it gives the place after the last that matched.
function match_list(patterns, nodes, first)
	local count = patterns.count
	local size = #nodes
	local place = 1
	local at = first or 1
	while place <= count do
		local pattern = patterns[place]
		if pattern.is_sequence then
			local longest = size - at + 1 - patterns.fixed_after[place]
			if longest < 0 then
				return false
			end
			local hole = pattern.hole
			local earlier = hole ~= 0 and bound[hole]
			local length
			if earlier then
				length = earlier.size
				if length > longest then
					return false
				end
				for offset = 0, length - 1 do
					if not is_alike(earlier.list[earlier.first + offset], nodes[at + offset]) then
						return false
					end
				end
			elseif patterns.sequences_after[place] == 0 and (not first or place == count) then
				length = longest
				bind_sequence(hole, nodes, at, length)
			else
				reached = reached + 1
				if reached > planned then
					chosen[reached] = 0
				end
				most[reached] = longest
				length = chosen[reached]
				bind_sequence(hole, nodes, at, length)
			end
			at = at + length
		else
			if at > size or not match_node(pattern, nodes[at]) then
				return false
			end
			at = at + 1
		end
		place = place + 1
	end
	return first and at or at > size
end

-- matches() is called until it finds a way that counts, each time with other lengths of the sequences.
local function search(pattern, text, accept, stands_for, matches, ...)
	source = text
	means = stands_for
	planned = 0
	local holes = #pattern.names
	while true do
		for index = 1, holes do
			bound[index] = nil
		end
		reached = 0
		local found = matches(...)
		if found and (not accept or accept(bound, found)) then
			return bound, found
		end
		local last = reached
		while last > 0 and chosen[last] >= most[last] do
			last = last - 1
		end
		if last == 0 then
			return nil
		end
		chosen[last] = chosen[last] + 1
		planned = last
	end
end

function M.match(pattern, node, text, accept, stands_for)
	-- Most nodes of a kind differ from a pattern at once: nothing is set up for those.
	local root = pattern.root
	if root.type and root.type ~= node.type then
		return nil
	end
	return (search(pattern, text, accept, stands_for, match_node, root, node))
end

function M.match_run(pattern, list, first, text, accept, stands_for)
	local patterns = pattern.root.kids[1]
	local leading = patterns[1]
	if leading.is_sequence and first > 1 or leading.type and leading.type ~= list[first].type then
		return nil
	end
	local found, after = search(pattern, text, accept, stands_for, match_list, patterns, list, first)
	if not found then
		return nil
	end
	return found, after - 1
end

local STATEMENT_LISTS = { body = true, orelse = true, statements = true }
M.is_statement_list = STATEMENT_LISTS
M.is_statement = {}
for kind in ("Local LocalFunction FunctionDecl Assign CompoundAssign CallStatement Do While Repeat If NumericFor GenericFor Return Break Continue Goto Label Annotation"):gmatch("%a+") do
	M.is_statement[kind] = true
end
M.has_statements = {}
for kind, fields in pairs(children) do
	for _, field in ipairs(fields) do
		M.has_statements[kind] = M.has_statements[kind] or STATEMENT_LISTS[field]
	end
end

-- Whether a list of statements in this field can have a run of this pattern
function M.has_runs(pattern, field) return STATEMENT_LISTS[field] and (not pattern.is_stated or field == "statements") or false end

function M.each_run(pattern, node, text, accept, stands_for, found)
	for _, field in ipairs(children[node.type]) do
		local list = M.has_runs(pattern, field) and node[field]
		local first = 1
		while list and first <= #list do
			local bound_now, last = M.match_run(pattern, list, first, text, accept, stands_for)
			if bound_now and last >= first then
				found({ from = list[first].from, to = list[last].to, list = list, first = first, last = last }, bound_now)
				first = last
			end
			first = first + 1
		end
	end
end

function M.text(one, text)
	if one.type then
		return sub(text, one.from, one.to)
	elseif one.size == 0 then
		return ""
	end
	return sub(text, one.list[one.first].from, one.list[one.first + one.size - 1].to)
end

function M.cut(pattern, index_of)
	local pieces = {}
	local after = 1
	local text = pattern.text
	for _, hole in ipairs(pattern.holes) do
		local index = index_of[sub(text, hole.from, hole.to)]
		if not index then
			return nil, hole
		end
		pieces[#pieces + 1] = sub(text, after, hole.from - 1)
		pieces[#pieces + 1] = index
		after = hole.to + 1
	end
	pieces[#pieces + 1] = sub(text, after)
	return pieces
end

function M.fill(pieces, values, text)
	local parts = {}
	for index = 1, #pieces do
		local piece = pieces[index]
		parts[index] = type(piece) == "string" and piece or M.text(values[piece], text)
	end
	return concat(parts)
end

function M.walk(root, visit)
	local stack = { root }
	local top = 1
	while top > 0 do
		local node = stack[top]
		top = top - 1
		visit(node)
		local fields = children[node.type]
		for index = #fields, 1, -1 do
			local value = node[fields[index]]
			if value then
				if value.type then
					top = top + 1
					stack[top] = value
				else
					for place = #value, 1, -1 do
						top = top + 1
						stack[top] = value[place]
					end
				end
			end
		end
	end
end

function M.without_sequences(pattern)
	local sequences = pattern.sequences
	local function copy(node)
		local own = {}
		for name, value in pairs(node) do
			own[name] = value
		end
		local fields = children[node.type]
		for index = 1, #fields do
			local value = node[fields[index]]
			if value and value.type then
				own[fields[index]] = copy(value)
			elseif value then
				local list = {}
				for place = 1, #value do
					if not sequences[value[place]] then
						list[#list + 1] = copy(value[place])
					end
				end
				own[fields[index]] = list
			end
		end
		return own
	end
	return copy(pattern.node)
end

return M
