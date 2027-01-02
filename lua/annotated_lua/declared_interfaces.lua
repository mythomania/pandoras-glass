-- Reads the interfaces that a file declares as code, "Interfaces" in docs/types.md: a local table at the top level, whose members are functions with a signature and no
-- body, as in lua_library.lua, or empty tables whose type an annotation says.
--
-- declared_interfaces(chunk, declarations) -> { tables, member_statements, annotation_calls, mistakes }
--   declarations: those of names.lua. Gets the ones of the nodes that are made here
--   tables: { [Id] = Table }: for each interface, by the local that holds it, its type as the annotation `Name = { ... }` would have it. The Table begins where the one in
--     the code does, and the keys of its items are those of the code. An Item has `same_as`, the Item of another interface, if it is declared as that: `A.f = B.f`
--   member_statements: { [statement] = true }: the FunctionDecl and Assign that declare the members
--   annotation_calls: { [Call] = true }: those of `is_interface` and `is_interface_field` that are read here
--   mistakes: { node, message, help? }[]
local messages = require("annotated_lua.messages")

-- Calls visit(call, name) for each call that an annotation in a list of statements consists of.
local function each_annotation_call(list, visit)
	for _, node in ipairs(list) do
		if node.type == "Annotation" then
			for _, statement in ipairs(node.statements) do
				local call = statement.type == "CallStatement" and statement.call
				if call and call.callee and call.callee.type == "Name" then visit(call, call.callee.name) end
			end
		end
	end
end

return function(chunk, declarations)
	local found = { tables = {}, member_statements = {}, annotation_calls = {}, mistakes = {} }
	local has_interface = false
	each_annotation_call(chunk.body, function(_, name) has_interface = has_interface or name == "is_interface" end)
	if not has_interface then return found end

	local function report(node, message, help) found.mistakes[#found.mistakes + 1] = { node = node, message = message, help = help } end

	local empty_tables, field_types = {}, {}
	for _, node in ipairs(chunk.body) do
		if node.type == "Local" and #node.names == 1 and #node.values == 1 and node.values[1].type == "Table" and #node.values[1].items == 0 then
			empty_tables[node.names[1]] = node.values[1]
		end
	end
	each_annotation_call(chunk.body, function(call, name)
		if name == "is_interface" then
			found.annotation_calls[call] = true
			local interface_local = #call.args == 1 and call.args[1].type == "Name" and declarations[call.args[1]]
			local literal = interface_local and empty_tables[interface_local]
			if literal then
				found.tables[interface_local] = { type = "Table", from = literal.from, to = literal.to, items = {} }
			else
				report(call, messages.interface_target())
			end
		end
	end)

	-- The interface that a target such as `Notifier.show_notification` is a member of, and its key, a String; or nil
	local function member_of(target)
		local interface_table = target.type == "Index" and target.object.type == "Name" and found.tables[declarations[target.object]]
		return interface_table or nil, interface_table and target.key.type == "String" and target.key or nil
	end
	each_annotation_call(chunk.body, function(call, name)
		if name ~= "is_interface_field" then return end
		found.annotation_calls[call] = true
		local interface_table, key = nil, nil
		if #call.args == 2 then interface_table, key = member_of(call.args[1]) end
		if key then
			field_types[interface_table] = field_types[interface_table] or {}
			field_types[interface_table][key.value] = { call = call, type = call.args[2] }
		else
			report(call, messages.interface_field_target())
		end
	end)

	local function word(node, name, arguments)
		local callee = { type = "Name", name = name, from = node.from, to = node.to }
		declarations[callee] = name
		return { type = "Call", callee = callee, args = arguments, from = node.from, to = node.to }
	end
	local function type_list(node, types)
		local items = {}
		for index, one in ipairs(types) do items[index] = { type = "Item", value = one, from = one.from, to = one.to } end
		return { type = "Table", items = items, from = node.from, to = node.to }
	end
	-- `Function({ ... }, { ... })` for a function without a body, or nil after a mistake
	local function function_type(func, name)
		local signature = func.body[1]
		if #func.body > 1 or signature and signature.type ~= "Annotation" then
			report(signature.type == "Annotation" and func.body[2] or signature, messages.interface_function_body(name))
			return nil
		end
		-- As in any signature, each `is(_, T)` is of the next parameter with that name.
		local parameter_types, result_lists, rest_type = {}, {}, nil
		each_annotation_call(func.body, function(call, call_name)
			if call_name == "returns" then
				result_lists[#result_lists + 1] = type_list(call, call.args)
			elseif call_name == "is" and #call.args == 2 then
				if call.args[1].type == "Vararg" then rest_type = call.args[2] end
				for index, parameter in ipairs(func.params) do
					if call.args[1].type == "Name" and declarations[call.args[1]] and call.args[1].name == parameter.name and not parameter_types[index] then
						parameter_types[index] = call.args[2]
						break
					end
				end
			end
		end)
		local parameter_list, undeclared = {}, {}
		for index, parameter in ipairs(func.params) do
			parameter_list[index] = parameter_types[index]
			if not parameter_types[index] then undeclared[#undeclared + 1] = parameter.name end
		end
		if func.vararg and rest_type then
			parameter_list[#func.params + 1] = word(rest_type, "Rest", { rest_type })
		elseif func.vararg then
			undeclared[#undeclared + 1] = "..."
		end
		if undeclared[1] or not result_lists[1] then
			report(func, (messages.undeclared_function(name, undeclared, not result_lists[1], false)))
			return nil
		end
		return word(func, "Function", { type_list(func, parameter_list), unpack(result_lists) })
	end

	local item_of = {}
	local function add_member(statement, interface_table, key, interface_name)
		found.member_statements[statement] = true
		local name = interface_name .. "." .. key.value
		item_of[interface_table] = item_of[interface_table] or {}
		if item_of[interface_table][key.value] then
			report(key, messages.defined_twice(name))
			return
		end
		local value = statement.values and statement.values[1]
		local stated = field_types[interface_table] and field_types[interface_table][key.value]
		local member_type, same_as
		if statement.func then
			if statement.method then report(statement, messages.interface_method(name)) else member_type = function_type(statement.func, name) end
		elseif value.type == "Table" and #value.items == 0 and stated then
			member_type, stated.is_read = stated.type, true
		else
			local other_table, other_key = member_of(value)
			same_as = other_key and item_of[other_table] and item_of[other_table][other_key.value]
			if same_as then member_type = same_as.value else report(statement, messages.interface_member(name)) end
		end
		if member_type then
			local item = { type = "Item", key = key, value = member_type, named = true, same_as = same_as, from = key.from, to = key.to }
			item_of[interface_table][key.value], interface_table.items[#interface_table.items + 1] = item, item
		end
	end
	for _, statement in ipairs(chunk.body) do
		local target = statement.type == "FunctionDecl" and statement.target or statement.type == "Assign" and #statement.targets == 1 and #statement.values == 1 and statement.targets[1]
		if target then
			local interface_table, key = member_of(target)
			if key then add_member(statement, interface_table, key, target.object.name) end
		end
	end
	for _, types_by_key in pairs(field_types) do
		for _, stated in pairs(types_by_key) do
			if not stated.is_read then report(stated.call, messages.interface_field_target()) end
		end
	end
	table.sort(found.mistakes, function(a, b) return a.node.from < b.node.from end)
	return found
end
