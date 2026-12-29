-- Rules of form: each refuses one way of writing something, and says what is written instead. They are records in
-- settings files, which are Lua data: a file returns a list of them.
--
--   { id, refuse, where?, write?, instead? }
--     id: its name, in messages. refuse: a pattern (patterns.lua). where: an expression of the language over the holes
--     of `refuse`, the facts below and the kinds of nodes, each under its name (`kind($x) == Table`): the rule only
--     refuses where it is true. A kind in quotes is a text like any other: nothing finds a mistake in it
--     write: the text to write instead, with the holes of `refuse`. instead: the same in words, where no text does it
--
-- M.facts: what a `where` can call. They know nothing of the language: all they say is read off a node.
-- M.load(paths, outside) -> set, or nil and problems: all that is wrong with the rules, found without reading any
--   source. outside: { read, load_text, limited } of starting.lua
--   set = { rules, by_kind = { [kind of node] = rule[] }, failures }
--     rule = { id, file, refuse = pattern, accept?, pieces?, instead? }
--     failures: { rule, node, message }[]: each `where` that could not be told for a node, added while matching
--   problem = { file, message, source?, from?, to? }: file says where the rule is; from and to are bytes of `source`,
--     the text of the rule that is wrong
-- M.show(problem) -> its text for a terminal
-- M.try(rules, node, source, found): rules: set.by_kind[node.type], which exists. Calls found(rule, node, written)
--   for each that refuses the node; written: what `write` says to write there, or nil
local patterns = require("annotated_lua.form.patterns")
local source_file = require("annotated_lua.source_file")
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local pcall = pcall
local type = type

local M = {}

-- The source that the nodes handed to the facts are of, and the rule and the node that are being tried.
local source
local tried
local tried_node

M.facts = {
	text = function(one)
		return patterns.text(one, source)
	end,
	count = function(sequence)
		return sequence.size
	end,
	kind = function(node)
		return node.type
	end,
	-- Of a literal.
	value = function(node)
		return node.value
	end,
	split = function(text, separator)
		local parts = {}
		local after = 1
		while true do
			local from, to = text:find(separator, after, true)
			if not from then
				parts[#parts + 1] = text:sub(after)
				return parts
			end
			parts[#parts + 1] = text:sub(after, from - 1)
			after = to + 1
		end
	end,
	last = function(list)
		return list[#list]
	end,
	lower = string.lower,
}

local NAME
local HOLE
for kind, name in ipairs(syntax.kind_names) do
	if name == "name" then
		NAME = kind
	elseif name == "hole" then
		HOLE = kind
	end
end

-- What a name in a `where` means.
local names = {}
for name, fact in pairs(M.facts) do
	names[name] = fact
end
for kind in pairs(children) do
	names[kind] = kind
end

-- What the holes are bound to is called this in the function that a `where` becomes: no fact and no kind of node.
local BOUND = "bound"

local FIELDS = { id = "string", refuse = "string", where = "string", write = "string", instead = "string" }

-- The `where` of a rule as a function of what the holes are bound to, or nil and the problems.
local function read_condition(text, refuse, outside, label)
	local problems = {}
	local read, problem = syntax.read_pattern(text)
	if not read then
		return nil, { { file = label, source = text, from = problem.from, to = problem.to, message = problem.message } }
	end
	local kinds = read.kinds
	local ends = read.ends
	local parts = {}
	local after = 1
	for token = 1, #kinds do
		local from = ends[token - 1] + 1
		local to = ends[token]
		local word = text:sub(from, to)
		if kinds[token] == HOLE then
			local index = refuse.index_of[word]
			if not index then
				problems[#problems + 1] = { file = label, source = text, from = from, to = to, message = "'refuse' has no hole " .. word }
			end
			parts[#parts + 1] = text:sub(after, from - 1)
			parts[#parts + 1] = " " .. BOUND .. "[" .. tostring(index) .. "] "
			after = to + 1
		elseif kinds[token] == NAME and names[word] == nil then
			problems[#problems + 1] = {
				file = label, source = text, from = from, to = to, message = "no fact and no kind of node is called '" .. word .. "'",
			}
		end
	end
	if problems[1] then
		return nil, problems
	end
	parts[#parts + 1] = text:sub(after)
	local globals = {}
	for name, value in pairs(names) do
		globals[name] = value
	end
	local told
	local good, message = outside.limited(1000, function()
		told = outside.load_text("return function(" .. BOUND .. ") return (" .. table.concat(parts) .. "\n) end", "where", globals)()
	end)
	if not good then
		return nil, { { file = label, source = text, from = 1, to = #text, message = "cannot be read as an expression: " .. tostring(message) } }
	end
	return told
end

local function load_rule(record, place, outside, problems)
	local function add(problem)
		problem.file = problem.file or place
		problems[#problems + 1] = problem
	end
	if type(record) ~= "table" then
		add({ message = "a rule is a record, and this is a " .. type(record) })
		return nil
	end
	local good = true
	local fields = {}
	for name in pairs(record) do
		fields[#fields + 1] = name
	end
	table.sort(fields, function(a, b)
		return tostring(a) < tostring(b)
	end)
	for _, name in ipairs(fields) do
		if not FIELDS[name] then
			add({ message = "a rule has no '" .. tostring(name) .. "'" })
			good = false
		elseif type(record[name]) ~= FIELDS[name] then
			add({ message = "'" .. name .. "' is a text, and this is a " .. type(record[name]) })
			good = false
		end
	end
	for _, name in ipairs({ "id", "refuse" }) do
		if record[name] == nil then
			add({ message = "'" .. name .. "' is missing" })
			good = false
		end
	end
	if record.write == nil and record.instead == nil then
		add({ message = "neither 'write' nor 'instead' says what to write" })
		good = false
	end
	if not good then
		return nil
	end

	local rule = { id = record.id, file = place, instead = record.instead }
	local refuse, problem = patterns.read(record.refuse)
	if not refuse then
		add({ file = place .. ", refuse", source = record.refuse, from = problem.from, to = problem.to, message = problem.message })
		return nil
	elseif not refuse.kind then
		add({
			file = place .. ", refuse", source = record.refuse, from = 1, to = #record.refuse,
			message = "this is only a hole, which is every node: a rule refuses nodes of one kind",
		})
		return nil
	end
	rule.refuse = refuse
	if record.where then
		local told, wrong = read_condition(record.where, refuse, outside, place .. ", where")
		for _, one in ipairs(wrong or {}) do
			add(one)
		end
		good = told ~= nil
		rule.told = told
	end
	if record.write then
		local write
		write, problem = patterns.read(record.write)
		if not write then
			add({ file = place .. ", write", source = record.write, from = problem.from, to = problem.to, message = problem.message })
			return nil
		end
		local pieces, hole = patterns.cut(write, refuse.index_of)
		if not pieces then
			add({
				file = place .. ", write", source = record.write, from = hole.from, to = hole.to,
				message = "'refuse' has no hole " .. record.write:sub(hole.from, hole.to),
			})
			return nil
		end
		rule.write = write
		rule.pieces = pieces
	end
	return good and rule or nil
end

-- The records of a rule file, or nil.
local function read_file(path, outside, problems)
	local text
	if not outside.limited(1000, function()
		text = outside.read(path)
	end) then
		problems[#problems + 1] = { file = path, message = "cannot be read" }
		return nil
	end
	local chunk, problem = syntax.parse(text)
	if not chunk then
		problems[#problems + 1] = { file = path, source = text, from = problem.from, to = problem.to, message = problem.message }
		return nil
	end
	local records
	-- A rule file is data: it finds no name, and what it does is little.
	local good, message = outside.limited(100000, function()
		records = outside.load_text(text, "rules", {})()
	end)
	if not good then
		problems[#problems + 1] = { file = path, message = "gives no rules: " .. tostring(message) }
		return nil
	elseif type(records) ~= "table" then
		problems[#problems + 1] = { file = path, message = "a rule file returns a list of rules, and this returns a " .. type(records) }
		return nil
	end
	return records
end

function M.try(rules, node, text, found)
	source = text
	for index = 1, #rules do
		local rule = rules[index]
		tried = rule
		tried_node = node
		local bound = patterns.match(rule.refuse, node, text, rule.accept)
		if bound then
			found(rule, node, rule.pieces and patterns.fill(rule.pieces, bound, text) or nil)
		end
	end
end

function M.load(paths, outside)
	local problems = {}
	local set = { rules = {}, by_kind = {}, failures = {} }
	local by_id = {}
	for _, path in ipairs(paths) do
		local records = read_file(path, outside, problems) or {}
		local count = 0
		for _ in pairs(records) do
			count = count + 1
		end
		if count ~= #records then
			problems[#problems + 1] = { file = path, message = "a rule file returns a list of rules, and this has other fields than 1 to " .. #records }
		end
		for index, record in ipairs(records) do
			local place = path .. ", rule " .. index
			if type(record) == "table" and type(record.id) == "string" then
				place = place .. " '" .. record.id .. "'"
			end
			local rule = load_rule(record, place, outside, problems)
			if rule then
				if by_id[rule.id] then
					problems[#problems + 1] = { file = place, message = "this name is taken by " .. by_id[rule.id].file }
				else
					by_id[rule.id] = rule
					set.rules[#set.rules + 1] = rule
					local same = set.by_kind[rule.refuse.kind] or {}
					set.by_kind[rule.refuse.kind] = same
					same[#same + 1] = rule
					local told = rule.told
					rule.accept = told and function(bound)
						local good, result = pcall(told, bound)
						if good and type(result) == "boolean" then
							return result
						end
						set.failures[#set.failures + 1] = {
							rule = tried, node = tried_node,
							message = good and "gives a " .. type(result) .. ", which is neither true nor false" or tostring(result),
						}
						return false
					end
				end
			end
		end
	end
	if problems[1] then
		return nil, problems
	end

	-- What a rule says to write, with nothing for its sequences and its other holes as they are, no rule may refuse.
	-- A `where` that is about a hole of what is written is true of some code and false of other: that refuses nothing.
	for _, rule in ipairs(set.rules) do
		if rule.write then
			local text = rule.write.text
			local function has_hole(one)
				local from = one.from
				local to = one.to
				if not one.type then
					if one.size == 0 then
						return false
					end
					from = one.list[one.first].from
					to = one.list[one.first + one.size - 1].to
				end
				for _, hole in ipairs(rule.write.holes) do
					if hole.from >= from and hole.to <= to then
						return true
					end
				end
				return false
			end
			patterns.walk(patterns.without_sequences(rule.write), function(node)
				for _, other in ipairs(set.by_kind[node.type] or {}) do
					source = text
					tried = other
					tried_node = node
					local refused = patterns.match(other.refuse, node, text, other.accept and function(bound)
						for index = 1, #other.refuse.names do
							if has_hole(bound[index]) then
								return false
							end
						end
						return other.accept(bound)
					end)
					if refused then
						problems[#problems + 1] = {
							file = rule.file .. ", write", source = text, from = node.from, to = node.to,
							message = "this is what '" .. other.id .. "' refuses (" .. other.file .. ")",
						}
					end
				end
			end)
			for _, failure in ipairs(set.failures) do
				problems[#problems + 1] = {
					file = rule.file .. ", write", source = text, from = failure.node.from, to = failure.node.to,
					message = "'where' of '" .. failure.rule.id .. "' cannot be told here: " .. failure.message,
				}
			end
			set.failures = {}
		end
	end
	if problems[1] then
		return nil, problems
	end
	return set
end

function M.show(problem)
	if not problem.source then
		return problem.file .. ": error: " .. problem.message
	end
	return source_file.show(problem, function()
		return problem.source
	end)
end

return M
