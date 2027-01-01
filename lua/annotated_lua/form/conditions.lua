-- Conditions: expressions of the language over the holes of a pattern and a set of facts, as `where` in rules.lua and changes.lua has them.
--
-- M.facts: what every condition can call. They know nothing of the language: all they say is read off a node.
--   text($x), count($$x), kind($x) == Table, value($x): of a literal, split(text, separator), last(list), lower(text)
--   above($x): the node that has it in one of its fields, or nil. A node has the fields that syntax.lua says
-- M.word(name) -> a value that stands for this word and is equal to nothing else. Called, it gives { word, arguments }: how `List(String)` is read, for facts that take types
-- M.kinds: { [kind of node] = word }: what kind() gives and what the name of a kind stands for. So `String` is the kind of a node for kind() and a type for a fact about types
-- M.set_source(source, chunk): the source that the nodes are of which the facts are asked about from now on, and its tree
-- M.read(text, pattern, names, outside, label) -> told, node; or nil and the problems of rules.lua. told(bound) -> the value of the expression. node: the expression
--   names: { [name] = value }: what it finds besides M.facts and the kinds of nodes. pattern: whose holes it can name
--
-- What can't be told is open, and then a condition is still decided if it comes out the same either way:
-- M.ask(key, answers, reason) -> one of `answers`, called by a fact. With more than one, M.decide tries each. Without any it stays open. key: a text, the same for the same question
-- M.decide(body) -> body(), which is true or false; or nil and the reason of the first question that it depends on
--   Any other error of body() goes on
local patterns = require("annotated_lua.form.patterns")
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local error = error
local getmetatable = getmetatable
local pcall = pcall
local type = type

local M = {}

local source
local chunk
-- parents[node], of the whole tree once one was asked for
local parents

function M.set_source(new_source, new_chunk)
	source = new_source
	chunk = new_chunk
	parents = nil
end

local Word = {}
Word.__index = Word
function Word.__call(word, ...)
	return { word = word, arguments = { ... } }
end
function M.word(name)
	return setmetatable({ name = name }, Word)
end
function M.is_word(value)
	return getmetatable(value) == Word
end

M.kinds = {}
for kind in pairs(children) do
	M.kinds[kind] = M.word(kind)
end

local function parent_of(node)
	if not parents then
		parents = {}
		patterns.walk(chunk, function(one)
			local fields = children[one.type]
			for index = 1, #fields do
				local value = one[fields[index]]
				if value and value.type then
					parents[value] = one
				elseif value then
					for place = 1, #value do
						parents[value[place]] = one
					end
				end
			end
		end)
	end
	return parents[node]
end
M.parent_of = parent_of

M.facts = {
	text = function(one)
		return patterns.text(one, source)
	end,
	count = function(sequence)
		return sequence.size
	end,
	kind = function(node)
		return node and M.kinds[node.type]
	end,
	value = function(node)
		return node.value
	end,
	above = function(one)
		return parent_of(one.type and one or one.list[one.first] or error("nothing stands in this hole, so nothing is above it", 0))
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

-- What the holes are bound to is called this in the function that a condition becomes: no fact and no kind of node.
local BOUND = "bound"

function M.read(text, pattern, own_names, outside, label)
	local problems = {}
	local function add(from, to, message)
		problems[#problems + 1] = { file = label, source = text, from = from, to = to, message = message }
	end
	local read, problem = syntax.read_pattern(text)
	if not read then
		add(problem.from, problem.to, problem.message)
		return nil, problems
	elseif children[read.node.type] == children.Chunk then
		add(1, #text, "this has to be an expression")
		return nil, problems
	end
	local globals = {}
	for _, names in ipairs({ M.facts, M.kinds, own_names }) do
		for name, value in pairs(names) do
			globals[name] = value
		end
	end
	local parts = {}
	local after = 1
	patterns.walk(read.node, function(node)
		if node.type == "Name" and node.name:sub(1, 1) ~= "$" and globals[node.name] == nil then
			add(node.from, node.to, "no fact, no kind of node and no module is called '" .. node.name .. "'")
		end
	end)
	for token = 1, #read.kinds do
		local from, to = read.ends[token - 1] + 1, read.ends[token]
		if syntax.kind_names[read.kinds[token]] == "hole" then
			local index = pattern.index_of[text:sub(from, to)]
			if not index then
				add(from, to, "the pattern has no hole " .. text:sub(from, to))
			end
			parts[#parts + 1] = text:sub(after, from - 1)
			parts[#parts + 1] = " " .. BOUND .. "[" .. tostring(index) .. "] "
			after = to + 1
		end
	end
	if problems[1] then
		return nil, problems
	end
	parts[#parts + 1] = text:sub(after)
	local told
	local good, message = outside.limited(1000, function()
		told = outside.load_text("return function(" .. BOUND .. ") return (" .. table.concat(parts) .. "\n) end", "condition", globals)()
	end)
	if not good then
		add(1, #text, "cannot be read as an expression: " .. tostring(message))
		return nil, problems
	end
	return told, read.node
end

-- What M.ask throws when the answer isn't chosen yet
local Open = {}
Open.__index = Open
-- chosen[key]: the answer that M.decide tries now
local chosen = {}

function M.ask(key, answers, reason)
	if #answers == 1 then
		return answers[1]
	elseif chosen[key] then
		return answers[chosen[key]]
	end
	error(setmetatable({ key = key, answers = answers, reason = reason }, Open), 0)
end

-- So many questions that are open at once are tried in all combinations.
local DEEPEST = 6

local function decide(body, depth)
	local good, result = pcall(body)
	if good then
		return result and true or false
	elseif getmetatable(result) ~= Open then
		error(result, 0)
	elseif #result.answers == 0 or depth == DEEPEST then
		return nil, result.reason
	end
	local first
	for index = 1, #result.answers do
		chosen[result.key] = index
		local decided, reason = decide(body, depth + 1)
		chosen[result.key] = nil
		if decided == nil then
			return nil, reason
		elseif index > 1 and decided ~= first then
			return nil, result.reason
		end
		first = decided
	end
	return first
end

function M.decide(body)
	return decide(body, 0)
end

return M
