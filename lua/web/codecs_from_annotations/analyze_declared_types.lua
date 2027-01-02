-- Reads the types of a module for the generators in this folder: the interfaces that it declares as code ("Interfaces" in docs/types.md), with
-- their table of results.InterfaceFunctionEffects, and its data types, which are annotations.
--
-- A member of an interface has one of these forms:
--   { ResultCallback(T) } or { value, ResultCallback(T) } -> { Operation }
--   { EventListener(T) } -> { Operation }
--   { value } -> { Boolean }, for a comparison
--   any other function with at most one parameter and one result
local declared_interfaces = require("annotated_lua.declared_interfaces")

local M = {}

-- results.ContentWriter(T), written out, as an interface has no type parameters. Each use of it becomes a type of its own.
local CONTENT_WRITER = "{ write = Function({ results.Content(String), results.ResultCallback(results.NoValue) }, { results.Operation }), finish = Function({ results.ResultCallback(T) }, { results.Operation }), cancel = Function({ results.ResultCallback(results.NoValue) }, { results.Operation }) }"

-- The marks of a function, by the field of results.InterfaceFunctionEffects that says the same.
local MARKS_BY_EFFECT = { changes_nothing_observable = "ReadOnly", always_returns_same_result = "ImmutableResult", is_safe_to_repeat = "Idempotent", destroys_irrecoverably = "Destructive" }

-- Returns the name of the generic type or function type that a node uses, such as "results.ResultCallback", and the nodes of its arguments.
-- Returns nil for other nodes. aliases: The definitions of the type names that are local to the file, by name.
local function call_of(node, aliases)
	if node.type ~= "Call" then return nil end
	local callee = node.callee
	if callee.type == "Name" and aliases[callee.name] then callee = aliases[callee.name] end
	if callee.type == "Name" then return callee.name, node.args end
	return callee.object.name .. "." .. callee.key.value, node.args
end

-- Returns the type without results.Key, which is stored in `marks` of the node that it marks: { Key = true }
local function unmarked(node)
	if node.type == "Table" then for _, item in ipairs(node.items) do item.value = unmarked(item.value) end
	elseif node.type == "Call" then
		for index, argument in ipairs(node.args) do node.args[index] = unmarked(argument) end
		local callee = node.callee
		if callee.type == "Index" and callee.object.name == "results" and callee.key.value == "Key" then
			local inner = node.args[1]
			inner.marks = inner.marks or {}
			inner.marks.Key = true
			return inner
		end
	end
	return node
end

-- Calls visit(statement) for each statement of the annotations at the top level.
local function each_annotation_statement(chunk, visit)
	for _, node in ipairs(chunk.body) do
		if node.type == "Annotation" then
			for _, statement in ipairs(node.statements) do visit(statement) end
		end
	end
end

-- Returns the items of the tables that are annotated as Map(InterfaceMember, results.InterfaceFunctionEffects).
local function effect_items(source, chunk)
	local targets, items = {}, {}
	each_annotation_statement(chunk, function(statement)
		local call = statement.type == "CallStatement" and statement.call
		if call and call.callee.name == "is" and source:sub(call.args[2].from, call.args[2].to) == "Map(InterfaceMember, results.InterfaceFunctionEffects)" then
			targets[source:sub(call.args[1].from, call.args[1].to)] = true
		end
	end)
	for _, statement in ipairs(chunk.body) do
		local target = statement.type == "Assign" and statement.targets[1] or statement.type == "Local" and statement.names[1]
		if target and targets[source:sub(target.from, target.to)] then
			for _, item in ipairs(statement.values[1].items) do items[#items + 1] = item end
		end
	end
	return items
end

-- Puts the effects of the functions of the interfaces into `marks` of their function types, such as { ReadOnly = true }.
-- interfaces: by the name of the local that holds each. aliases: as for call_of.
local function mark_functions(source, chunk, interfaces, aliases)
	for _, item in ipairs(effect_items(source, chunk)) do
		local interface_name, member_name = item.key.object.name, item.key.key.value
		local member
		for _, one in ipairs(interfaces[interface_name].items) do if one.key.value == member_name then member = one end end
		while member.same_as do member = member.same_as end
		local function_type = member.value
		if call_of(function_type, aliases) == "Optional" then function_type = function_type.args[1] end
		local marks = {}
		for _, effect in ipairs(item.value.items) do marks[MARKS_BY_EFFECT[effect.key.value]] = true end
		if marks.ImmutableResult then marks.ReadOnly = true end
		if marks.ReadOnly and marks.Destructive then error(interface_name .. "." .. member_name .. " changes nothing and destroys", 0) end
		function_type.marks = marks
	end
end

-- Returns what a module declares, and in `others` the same for the modules whose types its types use, by the name of the local that has
-- the module. seen: The results so far, by module name.
local function declared(parse, name, read, seen)
	if seen[name] then return seen[name] end
	local source = read(name)
	local chunk = assert(parse(source))
	local types, aliases, order, extended, others, required = {}, {}, {}, {}, {}, {}
	seen[name] = { name = name, short = name:match("[^.]*$"), source = source, types = types, aliases = aliases, order = order, extended = extended, others = others }

	-- declared_interfaces identifies variables by their declaration. Only locals at the top level matter here, so the name is enough.
	local locals = {}
	for _, statement in ipairs(chunk.body) do
		if statement.type == "Local" then
			for index, local_name in ipairs(statement.names) do
				locals[local_name.name] = local_name
				local value = statement.values[index]
				if value and value.type == "Call" and value.callee.name == "require" and value.args[1].value ~= "results" then required[local_name.name] = value.args[1].value end
			end
		end
	end
	local declarations = setmetatable({}, { __index = function(_, node) return node.name and (locals[node.name] or node.name) end })
	local found = declared_interfaces(chunk, declarations)
	if found.mistakes[1] then error(name .. ": " .. found.mistakes[1].message, 0) end

	-- In the order of the source, which is the order of the generated code.
	local declarations_in_order, interfaces = {}, {}
	for local_name, interface_table in pairs(found.tables) do
		interfaces[local_name.name] = interface_table
		declarations_in_order[#declarations_in_order + 1] = { name = local_name.name, node = interface_table, from = interface_table.from }
	end
	each_annotation_statement(chunk, function(statement)
		if statement.type == "Local" then aliases[statement.names[1].name] = statement.values[1]
		elseif statement.type == "Assign" and statement.targets[1].type == "Name" then
			local value = statement.values[1]
			if value.type == "Call" and value.callee.type == "Index" and value.callee.object.name == "results" and value.callee.key.value == "ContentWriter" then
				value = assert(parse("--: W = " .. CONTENT_WRITER:gsub("%(T%)", function() return "(" .. source:sub(value.args[1].from, value.args[1].to) .. ")" end) .. "\n")).body[1].statements[1].values[1]
			end
			declarations_in_order[#declarations_in_order + 1] = { name = statement.targets[1].name, node = value, from = statement.targets[1].from }
		elseif statement.type == "CallStatement" and statement.call.callee.name == "extends" and statement.call.args[1].type == "Name" and statement.call.args[2].type == "Name" then
			local extending_name = statement.call.args[1].name
			extended[extending_name] = extended[extending_name] or {}
			table.insert(extended[extending_name], statement.call.args[2].name)
		end
	end)
	table.sort(declarations_in_order, function(left, right) return left.from < right.from end)
	mark_functions(source, chunk, interfaces, aliases)
	for _, declaration in ipairs(declarations_in_order) do
		types[declaration.name] = unmarked(declaration.node)
		order[#order + 1] = declaration.name
	end

	-- Adds the modules whose types the declared types use. Those that are only used in extends() or by the file's own functions don't matter,
	-- because no value of the types contains them.
	local function look(node)
		if node.type == "Name" then if aliases[node.name] then look(aliases[node.name]) end
		elseif node.type == "Index" then
			local local_name = node.object.name
			if required[local_name] and not others[local_name] then others[local_name] = declared(parse, required[local_name], read, seen) end
		elseif node.type == "Table" then for _, item in ipairs(node.items) do look(item.value) end
		elseif node.type == "Call" then
			look(node.callee)
			for _, argument in ipairs(node.args) do look(argument) end
		end
	end
	for _, type_name in ipairs(order) do look(types[type_name]) end
	return seen[name]
end

-- Returns what the generators need to know about the types of a module: the functions below, and
--   types, declared: From `declared`.
--   by_field: by_field[type name][field name] describes a function of a type.
--     way: "called": calls back with a Result. "listed": calls back with a ListPage. "followed": reports events. "answered": returns a
--       value. "begun": returns nothing. "compared": a comparison, which only has the field `takes`, the type of its parameter.
--     field: The name of the field.
--     given, gives: The types of the parameter and of the result, nil if there is none.
local function analyzed(module_declarations)
	if module_declarations.analysis then return module_declarations.analysis end
	local types, aliases, source, name = module_declarations.types, module_declarations.aliases, module_declarations.source, module_declarations.name
	local self = { types = types, declared = module_declarations, by_field = {} }
	module_declarations.analysis = self
	local function fail(node, what) error(("%s: %s can't be encoded yet: %s"):format(name, what, source:sub(node.from, node.to)), 0) end
	local function named(node) return node.type == "Name" and aliases[node.name] or node end
	-- If the type is declared in another module, returns the analysis of that and the name of the type there.
	local function other_of(node)
		node = named(node)
		local other = node.type == "Index" and node.object.type == "Name" and module_declarations.others[node.object.name]
		if not other then return nil end
		if not other.types[node.key.value] then fail(node, "this type") end
		return analyzed(other), node.key.value
	end
	-- Returns the name of a type of results.lua, such as "Content" for results.Content(String) or "NoValue" for results.NoValue, or nil for
	-- other types.
	local function of_results(node)
		node = named(node)
		if node.type == "Call" then
			local called, arguments = call_of(node, aliases)
			local special = called == "results.Content" and "Content" or called == "results.Confidential" and "Confidential" or nil
			if not special then return nil end
			local content_type = named(arguments[1])
			if not (content_type.type == "Name" and content_type.name == "String") then fail(node, "this content") end
			return special
		end
		return node.type == "Index" and node.object.name == "results" and node.key.value or nil
	end
	-- Returns the function type in Function(...) or Optional(Function(...)), and whether it is optional. Returns nil for other types.
	local function function_of(node)
		if node.type ~= "Call" then return nil end
		local called, arguments = call_of(node, aliases)
		if called == "Function" then return node, false end
		if called == "Optional" and arguments[1].type == "Call" and call_of(arguments[1], aliases) == "Function" then return arguments[1], true end
		return nil
	end
	-- Returns whether a type is an object, which means a table with functions.
	local function is_thing(node)
		if node.type ~= "Table" then return false end
		for _, item in ipairs(node.items) do if function_of(item.value) then return true end end
		return false
	end
	self.fail, self.named, self.other_of, self.of_results, self.function_of, self.is_thing = fail, named, other_of, of_results, function_of, is_thing
	function self.call_of(node) return call_of(node, aliases) end

	local function describe(field, node)
		local _, arguments = call_of(node, aliases)
		if arguments[3] then fail(node, "a function with several ways to return") end
		local parameters = arguments[1].items
		local last, result = #parameters > 0 and parameters[#parameters].value or nil, arguments[2].items[1]
		local ends_with = last and call_of(last, aliases)
		local gives_boolean = result and result.value.type == "Name" and result.value.name == "Boolean"
		if #parameters <= 1 and ends_with ~= "results.ResultCallback" and ends_with ~= "results.EventListener" and not (last and gives_boolean) then
			if #arguments[2].items > 1 then fail(node, "this function") end
			return { field = field, given = last, gives = result and result.value or nil, way = result and "answered" or "begun" }
		end
		if #parameters == 1 and gives_boolean then return { way = "compared", takes = last } end
		local called, inner = call_of(last, aliases)
		local method = { field = field, given = #parameters == 2 and parameters[1].value or nil }
		if called == "results.EventListener" and #parameters == 1 then method.way, method.gives = "followed", inner[1]
		elseif called ~= "results.ResultCallback" or #parameters > 2 then fail(node, "this function")
		else
			local part, part_arguments = call_of(inner[1], aliases)
			if part == "results.ListPage" then method.way, method.gives = "listed", part_arguments[1] else method.way, method.gives = "called", inner[1] end
		end
		return method
	end
	for _, type_name in ipairs(module_declarations.order) do
		self.by_field[type_name] = {}
		if is_thing(types[type_name]) then
			for _, item in ipairs(types[type_name].items) do
				local function_type = function_of(item.value)
				if function_type then self.by_field[type_name][item.key.value] = describe(item.key.value, function_type) end
			end
		end
	end
	return self
end

-- parse: that of lua/annotated_lua/syntax.lua. module_name: such as "folders.folder". read_module(module_name): the text of that module, and of each
-- module whose types it uses.
function M.analyze_module_types(parse, module_name, read_module) return analyzed(declared(parse, module_name, read_module, {})) end

-- Returns a text that differs whenever the types of a module, or of those it uses, differ.
function M.serialize_analyzed_types(analysis)
	local parts, visited_names = {}, {}
	local function add(text) parts[#parts + 1] = text end
	local function add_node(node)
		add(node.type)
		for mark in pairs({ Key = true, ReadOnly = true, ImmutableResult = true, Idempotent = true, Destructive = true }) do
			if node.marks and node.marks[mark] then add(mark) end
		end
		if node.type == "Name" then add(node.name)
		elseif node.type == "String" then add(node.value)
		elseif node.type == "Index" then add(node.object.name .. "." .. node.key.value)
		elseif node.type == "Table" then
			add("{")
			for _, item in ipairs(node.items) do
				if item.key then add(item.key.value) end
				add_node(item.value)
			end
			add("}")
		elseif node.type == "Call" then
			add_node(node.callee)
			add("(")
			for _, argument in ipairs(node.args) do add_node(argument) end
			add(")")
		end
	end
	local function add_module(module_declarations)
		if visited_names[module_declarations.name] then return end
		visited_names[module_declarations.name] = true
		add(module_declarations.name)
		local alias_names = {}
		for alias_name in pairs(module_declarations.aliases) do alias_names[#alias_names + 1] = alias_name end
		table.sort(alias_names)
		for _, alias_name in ipairs(alias_names) do
			add(alias_name)
			add_node(module_declarations.aliases[alias_name])
		end
		for _, type_name in ipairs(module_declarations.order) do
			add(type_name)
			add_node(module_declarations.types[type_name])
			for _, extended_name in ipairs(module_declarations.extended[type_name] or {}) do add(extended_name) end
		end
		local used_modules = {}
		for _, used_module in pairs(module_declarations.others) do used_modules[#used_modules + 1] = used_module end
		table.sort(used_modules, function(left, right) return left.name < right.name end)
		for _, used_module in ipairs(used_modules) do add_module(used_module) end
	end
	add_module(analysis.declared)
	return table.concat(parts, "\n")
end

return M
