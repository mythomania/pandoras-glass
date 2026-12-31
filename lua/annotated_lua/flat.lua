-- The tree of syntax.lua as lists of numbers, for lua/formatting, which has types and is handed this.
--
-- grammar -> { token_names, node_kind_names, field_names, keywords }: names by the numbers that stand for them below. field_names go on after token_names, so that one number is
--   either a token or a child of a node. keywords: { [name] = true }: what can't be the name of a field after a "."
-- read(source, with_said?) -> a program or nil, and then the mistake of syntax.parse
-- program: { source, token_kind, token_end, node_kind, node_start, node_end, node_parent, node_field, node_operator, node_content }
--   token_kind, token_end: the tokens, as `kinds` and `ends` in syntax.lua. The nodes, each before those in it, in the order of the source; the first is the Chunk, whose parent and field are 0
--   node_operator: the kind of the token that is its `op`, the same for each way to write it, or 0
--   node_content: only with with_said: what a node says besides its children, as a text that is the same exactly if that is
local syntax = require("annotated_lua.syntax")
local children, written, spelled = syntax.children, syntax.written, syntax.spelled

local tokens, node_kinds, fields, keywords = {}, {}, {}, {}
for kind, name in ipairs(syntax.kind_names) do
	tokens[kind] = name
end
-- The kinds of tokens that are words, but "goto", "continue" and "const", which can be names.
for _, name in ipairs(tokens) do
	if name == "name" then
		break
	end
	local chunk = name:find("^%l+$") and syntax.parse("local _ = a." .. name)
	if name:find("^%l+$") and not chunk then
		keywords[name] = true
	end
end
for kind in pairs(children) do
	node_kinds[#node_kinds + 1] = kind
end
table.sort(node_kinds)
local number_of, field_number, fields_of, numbers_of = {}, {}, {}, {}
for number, kind in ipairs(node_kinds) do
	number_of[kind], fields_of[kind], numbers_of[kind] = number, children[kind], {}
	for index, field in ipairs(children[kind]) do
		if not field_number[field] then
			fields[#fields + 1] = field
			field_number[field] = #tokens + #fields
		end
		numbers_of[kind][index] = field_number[field]
	end
end
local operator_number = {}
for kind, name in ipairs(tokens) do
	operator_number[name] = kind
end
local grammar = { token_names = tokens, node_kind_names = node_kinds, field_names = fields, keywords = keywords }

-- A 64-bit integer has more digits than `value` can hold, so its text says which it is.
local function said_by(node, source)
	local parts = {}
	for _, field in ipairs(written[node.type]) do
		local value = node[field]
		if not spelled[field] and value then
			value = type(value) == "number" and ("%.17g"):format(value) or tostring(value)
			parts[#parts + 1] = field .. " " .. #value .. " " .. value
		end
	end
	if node.type == "Number" and node.suffix and node.suffix ~= "i" then
		parts[#parts + 1] = source:sub(node.from, node.to):gsub("_", ""):lower()
	end
	-- `else end` has no children either.
	for _, field in ipairs(children[node.type]) do
		parts[#parts + 1] = node[field] and "+" or "-"
	end
	return table.concat(parts, " ")
end

local function read(source, with_said)
	local chunk, mistake = syntax.parse(source)
	if not chunk then
		return nil, mistake
	end
	local node_kind, node_start, node_end, node_parent, node_field, node_operator, node_content = {}, {}, {}, {}, {}, {}, {}
	-- What is still to be visited, the next last. A run of operators or calls can be deeper than any stack of calls.
	local waiting, parents, own_fields, left, count = { chunk }, { 0 }, { 0 }, 1, 0
	while left > 0 do
		local node, kind = waiting[left], nil
		kind = node.type
		count = count + 1
		node_kind[count], node_start[count], node_end[count] = number_of[kind], node.from, node.to
		node_parent[count], node_field[count] = parents[left], own_fields[left]
		node_operator[count] = node.op and operator_number[node.op] or 0
		if with_said then
			node_content[count] = said_by(node, source)
		end
		left = left - 1
		local names, numbers = fields_of[kind], numbers_of[kind]
		for index = #names, 1, -1 do
			local value = node[names[index]]
			if value then
				if value.type then
					left = left + 1
					waiting[left], parents[left], own_fields[left] = value, count, numbers[index]
				else
					for at = #value, 1, -1 do
						left = left + 1
						waiting[left], parents[left], own_fields[left] = value[at], count, numbers[index]
					end
				end
			end
		end
	end
	return {
		source = source, token_kind = chunk.kinds, token_end = chunk.ends, node_kind = node_kind, node_start = node_start, node_end = node_end,
		node_parent = node_parent, node_field = node_field, node_operator = node_operator, node_content = node_content,
	}
end

return { grammar = grammar, read = read }
