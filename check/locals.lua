-- What translate.lua has to know about a file before it starts: which locals are captured and assigned, what is a
-- definition, a definition table or a class, and after which statement each definition is placed (docs/types.md,
-- sections "Locals" and "Definitions, modules and classes").
--
-- locals(file) sets in file, which has { chunk, declarations, reader }:
--   locals = { [declaration] = { name, func, captured, assigns, keys, value?, statement? } }
--     func: the Function that declares it, or the Chunk. captured: mentioned in a function inside of that.
--     assigns, keys: the assignments to it and to a constant or computed key of it, { value?, node, sole, key?, list,
--     index }[]. sole: the statement has one target and one value; list and index: where the statement is.
--     value: what a `local` gives it
--   definitions = { [declaration] = function definition }
--     { kind = "function", name, func, method, table?, key?, list, index, node }
--   tables = { [Id] = table }
--     { kind = "table", name, id, class, list, index, order = key[], entries = { [key] = function definition or
--       { kind = "value", name, key, table, node, list, index } }, literals = Table[], fields = key[], field_at, problems }
--     literals, fields: of a class, those handed to setmetatable, and all keys they and the methods give an instance;
--     field_at[key]: the first node that does
--     problems: { node, message }[]
--   placed = { [list] = { [index] = group[] } }: what comes after each statement; group: function definitions that use
--     each other, or one that may use itself
--   facts = { [Annotation] = facts }: see annotations.lua
--   assigned = { [loop] = { [declaration] = true } }: what is assigned in it and declared outside of it
local children = require("syntax").children

local function strip(node)
	while node.type == "Paren" do
		node = node.expr
	end
	return node
end

local function constant_key(node)
	if node.type == "String" or node.type == "Number" and not node.suffix then
		return node.value
	end
	return nil
end

local function locals(file)
	local declarations = file.declarations
	local all, definitions, tables = {}, {}, {}
	local facts, assigned, placed = {}, {}, {}
	local instances = {}
	file.locals, file.definitions, file.tables = all, definitions, tables
	file.facts, file.assigned, file.placed = facts, assigned, placed

	-- Mentions and assignments ------------------------------------------------------------------------------------

	local func, loops = file.chunk, {}
	local statement_list, functions = nil, {}
	local visit

	local function declare(declaration, name)
		all[declaration] = { name = name, func = func, captured = false, assigns = {}, keys = {}, loops = #loops }
		return all[declaration]
	end

	local function visit_all(list)
		for _, node in ipairs(list) do
			visit(node)
		end
	end

	local function visit_function(node, method)
		local outer_func, outer_loops = func, loops
		func, loops = node, {}
		if method then
			declare(method, "self")
		end
		for _, param in ipairs(node.params) do
			declare(param, param.name)
		end
		statement_list(node.body)
		func, loops = outer_func, outer_loops
	end

	local function visit_target(target, value, node, sole, list, index)
		local found = all[declarations[target]]
		if target.type == "Name" then
			if found then
				found.captured = found.captured or found.func ~= func
				found.assigns[#found.assigns + 1] = { value = value, node = node, sole = sole, list = list, index = index }
				for depth = found.loops + 1, found.func == func and #loops or 0 do
					assigned[loops[depth]][declarations[target]] = true
				end
			end
			return
		end
		local expression = strip(target)
		if expression.type == "Index" then
			local object = all[declarations[strip(expression.object)]]
			if object then
				object.keys[#object.keys + 1] = { value = value, node = node, sole = sole and expression.object.type == "Name",
					key = constant_key(expression.key), target = target, list = list, index = index }
			end
		end
		visit(target)
	end

	local function visit_loop(node, vars, body)
		loops[#loops + 1] = node
		assigned[node] = {}
		for _, var in ipairs(vars) do
			declare(var, var.name)
		end
		statement_list(body)
		if node.type == "Repeat" or node.type == "While" then
			visit(node.test)
		end
		loops[#loops] = nil
	end

	local visitors = {
		Annotation = function(node)
			local found = {}
			for _, statement in ipairs(node.statements) do
				if statement.type == "CallStatement" then
					for _, fact in ipairs(file.reader.unfold(statement)) do
						found[#found + 1] = fact
					end
				end
			end
			facts[node] = found
		end,
		Name = function(node)
			local found = all[declarations[node]]
			if found and found.func ~= func then
				found.captured = true
			end
		end,
		Function = function(node)
			visit_function(node)
		end,
		Local = function(node, list, index)
			visit_all(node.values)
			for position, id in ipairs(node.names) do
				local made = declare(id, id.name)
				made.value, made.statement, made.list, made.index = node.values[position], node, list, index
			end
		end,
		LocalFunction = function(node, list, index)
			local made = declare(node.name, node.name.name)
			made.statement, made.list, made.index = node, list, index
			visit_function(node.func)
		end,
		FunctionDecl = function(node, list, index)
			visit_target(node.target, node.func, node, true, list, index)
			visit_function(node.func, node.method and node)
		end,
		Assign = function(node, list, index)
			local sole = #node.targets == 1 and #node.values == 1
			for position, target in ipairs(node.targets) do
				visit_target(target, node.values[position], node, sole, list, index)
			end
			visit_all(node.values)
		end,
		CompoundAssign = function(node, list, index)
			visit_target(node.target, nil, node, false, list, index)
			visit(node.value)
		end,
		Call = function(node)
			visit(node.callee)
			visit_all(node.args)
			if declarations[node.callee] == "setmetatable" and #node.args == 2 and node.args[1].type == "Table" then
				instances[#instances + 1] = node
			end
		end,
		While = function(node)
			visit_loop(node, {}, node.body)
		end,
		Repeat = function(node)
			visit_loop(node, {}, node.body)
		end,
		NumericFor = function(node)
			visit(node.start)
			visit(node.limit)
			if node.step then
				visit(node.step)
			end
			visit_loop(node, { node.var }, node.body)
		end,
		GenericFor = function(node)
			visit_all(node.values)
			visit_loop(node, node.vars, node.body)
		end,
	}

	function visit(node, list, index)
		local visitor = visitors[node.type]
		if visitor then
			visitor(node, list, index)
			return
		end
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			if value and value.type then
				visit(value)
			elseif value and (field == "body" or field == "orelse") then
				statement_list(value)
			elseif value then
				visit_all(value)
			end
		end
	end

	local lists = {}
	function statement_list(list)
		lists[#lists + 1] = list
		for index, node in ipairs(list) do
			visit(node, list, index)
		end
	end
	statement_list(file.chunk.body)

	-- Definition tables and definitions ---------------------------------------------------------------------------

	-- The first statement after `index`, and the facts of the annotations before it.
	local function following(list, index)
		local found = {}
		while list[index + 1] and list[index + 1].type == "Annotation" do
			index = index + 1
			for _, fact in ipairs(facts[list[index]]) do
				found[#found + 1] = fact
			end
		end
		return list[index + 1], found
	end

	-- The type that annotations directly after a statement give to a declaration it declares or assigns.
	function file.written_after(list, index, declaration)
		local _, found = following(list, index)
		for _, fact in ipairs(found) do
			if fact.op == "is" and fact.target.type == "Name" and declarations[fact.target] == declaration then
				return fact.type
			end
		end
		return nil
	end

	-- The types that annotations at the start of a function give to its parameters.
	function file.written_params(body)
		local _, found = following(body, 0)
		local types = {}
		for _, fact in ipairs(found) do
			local declaration = fact.op == "is" and fact.target.type == "Name" and declarations[fact.target]
			if declaration and not types[declaration] then
				types[declaration] = fact.type
			end
		end
		return types
	end

	local function function_definition(name, value, assignment)
		functions[#functions + 1] = { kind = "function", name = name, func = value, list = assignment.list,
			index = assignment.index, node = assignment.node }
		return functions[#functions]
	end

	local function is_table(id, found)
		local value = found.value
		if not value or value.type ~= "Table" or #found.statement.names > 1 or #value.items > 0 or #found.assigns > 0
			or #found.keys == 0
			or file.written_after(found.list, found.index, id) then
			return false
		end
		local seen = {}
		for _, assignment in ipairs(found.keys) do
			local key = assignment.key
			if not assignment.sole or assignment.list ~= found.list or type(key) ~= "string" or seen[key] then
				return false
			end
			seen[key] = true
		end
		return true
	end

	local function make_table(id, found)
		local made = { kind = "table", name = id.name, id = id, list = found.list, index = found.index, order = {},
			entries = {}, literals = {}, fields = {}, field_at = {}, problems = {}, class = false }
		tables[id] = made
		local after = following(found.list, found.index)
		for _, assignment in ipairs(found.keys) do
			local key, value = assignment.key, assignment.value
			local entry
			if key == "__index" and value.type == "Name" and declarations[value] == id then
				if assignment.node == after then
					made.class = true
				else
					made.problems[#made.problems + 1] = { assignment.target, "'" .. id.name
						.. ".__index' has to be set directly after 'local " .. id.name .. " = {}'" }
				end
			elseif key:sub(1, 2) == "__" then
				made.problems[#made.problems + 1] = { assignment.target, "names that start with '__' are refused" }
			else
				if value.type == "Function" then
					entry = function_definition(key, value, assignment)
					entry.method = assignment.node.type == "FunctionDecl" and assignment.node.method
				else
					entry = { kind = "value", name = key, node = value, list = assignment.list, index = assignment.index }
				end
				entry.table, entry.key, entry.target = made, key, assignment.target
				made.entries[key] = entry
				made.order[#made.order + 1] = key
			end
		end
	end

	for id, found in pairs(all) do
		if is_table(id, found) then
			make_table(id, found)
		elseif found.statement and found.statement.type == "LocalFunction" then
			if #found.assigns == 0 then
				definitions[id] = function_definition(found.name, found.statement.func,
					{ list = found.list, index = found.index, node = found.statement })
				definitions[id].id = id
			end
		elseif found.statement and #found.statement.values == 0 and #found.assigns == 1 then
			local assignment = found.assigns[1]
			if assignment.sole and assignment.list == found.list and assignment.value.type == "Function" then
				definitions[id] = function_definition(found.name, assignment.value, assignment)
				definitions[id].id = id
			end
		end
	end

	-- A definition, an entry or a table that an expression names, also through other names for it.
	local function thing(node, depth)
		depth = depth or 0
		if node.type == "Name" then
			local declaration = declarations[node]
			local found = all[declaration]
			if definitions[declaration] or tables[declaration] then
				return definitions[declaration] or tables[declaration]
			elseif found and found.value and #found.assigns == 0 and depth < 100 then
				return thing(found.value, depth + 1)
			end
		elseif node.type == "Index" then
			local object = thing(node.object, depth + 1)
			local entry = object and object.kind == "table" and object.entries[constant_key(node.key)]
			if entry and entry.kind == "value" and depth < 100 then
				return thing(entry.node, depth + 1) or entry
			end
			return entry or nil
		end
		return nil
	end

	for _, call in ipairs(instances) do
		local class = thing(call.args[2])
		if class and class.kind == "table" and class.class then
			class.literals[#class.literals + 1] = call.args[1]
		end
	end
	for _, made in pairs(tables) do
		local seen = {}
		local function add(key, node)
			if key and not seen[key] then
				seen[key] = true
				made.field_at[key] = node
				made.fields[#made.fields + 1] = key
			end
		end
		for _, literal in ipairs(made.class and made.literals or {}) do
			for _, item in ipairs(literal.items) do
				add(item.key and constant_key(item.key), item)
			end
		end
		for _, key in ipairs(made.class and made.order or {}) do
			local entry = made.entries[key]
			for _, assignment in ipairs(entry.method and all[entry.node].keys or {}) do
				add(assignment.key, assignment.target)
			end
		end
		table.sort(made.fields, function(a, b)
			return tostring(a) < tostring(b)
		end)
	end

	-- Placing -----------------------------------------------------------------------------------------------------

	local function uses_of(definition)
		local uses, seen = {}, {}
		local function add(used)
			if not seen[used] then
				seen[used] = true
				uses[#uses + 1] = used
			end
		end
		local function add_all(used)
			for _, key in ipairs(used.order) do
				add(used.entries[key])
			end
		end
		local function walk(node)
			local found = (node.type == "Name" or node.type == "Index") and thing(node)
			if found and found.kind == "table" then
				add_all(found)
				return
			elseif found then
				add(found)
				-- The name it was used by has to exist as well.
				local object = node.type == "Index" and thing(node.object)
				if object and object.kind == "table" then
					add(object.entries[constant_key(node.key)])
				end
				return
			elseif node.type == "Index" and thing(node.object) and constant_key(node.key) then
				return
			elseif node.type == "Annotation" then
				return
			end
			for _, field in ipairs(children[node.type]) do
				local value = node[field]
				if value and value.type then
					walk(value)
				elseif value then
					for position, item in ipairs(value) do
						local id = node.type == "Local" and field == "values" and node.names[position]
						if not (id and #all[id].assigns == 0 and thing(item)) then
							walk(item)
						end
					end
				end
			end
		end
		walk(definition.func)
		return uses
	end

	local uses = {}
	for _, definition in ipairs(functions) do
		uses[definition] = uses_of(definition)
		definition.position = definition.index
	end
	local moved
	repeat
		moved = false
		for _, definition in ipairs(functions) do
			for _, used in ipairs(uses[definition]) do
				local position = used.position or used.index
				if used.list == definition.list and position > definition.position then
					definition.position, moved = position, true
				end
			end
		end
	until not moved

	-- Tarjan's algorithm: a group is found after all groups that it uses.
	table.sort(functions, function(a, b)
		return a.func.from < b.func.from
	end)
	local number, count, low, stack, on_stack = {}, 0, {}, {}, {}
	local function connect(definition)
		count = count + 1
		number[definition], low[definition] = count, count
		stack[#stack + 1], on_stack[definition] = definition, true
		for _, used in ipairs(uses[definition]) do
			if used.kind == "function" and used.list == definition.list and used.position == definition.position then
				if not number[used] then
					connect(used)
					low[definition] = math.min(low[definition], low[used])
				elseif on_stack[used] then
					low[definition] = math.min(low[definition], number[used])
				end
			end
		end
		if low[definition] == number[definition] then
			local group = {}
			repeat
				local member = table.remove(stack)
				on_stack[member] = nil
				group[#group + 1] = member
			until member == definition
			local places = placed[definition.list] or {}
			placed[definition.list] = places
			places[definition.position] = places[definition.position] or {}
			table.insert(places[definition.position], group)
		end
	end
	for _, definition in ipairs(functions) do
		if not number[definition] then
			connect(definition)
		end
	end
end

-- Whether `return` only comes at the end of a file, so that its definitions can be used by who requires it.
local function returns_at_end(chunk)
	local count = 0
	local function walk(node)
		if node.type == "Return" then
			count = count + 1
		elseif node.type ~= "Function" then
			for _, field in ipairs(children[node.type]) do
				local inner = node[field]
				if inner and inner.type then
					walk(inner)
				else
					for _, item in ipairs(inner or {}) do
						walk(item)
					end
				end
			end
		end
	end
	walk(chunk)
	local last = #chunk.body
	while last > 0 and chunk.body[last].type == "Annotation" do
		last = last - 1
	end
	return count == 0 or count == 1 and chunk.body[last].type == "Return"
end

return { analyze = locals, strip = strip, constant_key = constant_key, returns_at_end = returns_at_end }
