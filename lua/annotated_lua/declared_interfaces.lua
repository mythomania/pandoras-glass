-- Reads the interfaces that a file declares as code, "Interfaces" in docs/types.md: a local table at the top level, whose members are functions with a signature and no
-- body, as in lua_library.lua, or empty tables whose type an annotation says. One with type parameters, `is_interface(Repository(T))`, is the type with parameters that
-- `function Repository(T) return { ... } end` declares, see generics.lua.
--
-- declared_interfaces(chunk, declarations) -> { tables, generic_interface_declarations, member_statements, annotation_calls, mistakes }
--   declarations: those of names.lua. Gets the ones of the nodes that are made here, and of each name in the members' types that is a type parameter, the Id of that
--   tables: { [Id] = Table }: for each interface, by the local that holds it, its type as the annotation `Name = { ... }` would have it. The Table begins where the one in
--     the code does, and the keys of its items are those of the code. An Item has `same_as`, the Item of another interface, if it is declared as that: `A.f = B.f`
--   generic_interface_declarations: { [Id] = FunctionDecl }: of those with type parameters, what declares them, as the annotation `function Name(T) return { ... } end` would. It returns
--     the Table in `tables`
--   member_statements: { [statement] = true }: the FunctionDecl and Assign that declare the members
--   annotation_calls: { [Call] = true }: those of `is_interface` and `is_interface_field` that are read here
--   mistakes: { node, message, help? }[]
local children = require("annotated_lua.syntax").children
local deep = require("annotated_lua.deep")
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
	local found = { tables = {}, generic_interface_declarations = {}, member_statements = {}, annotation_calls = {}, mistakes = {} }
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
	-- type_parameters_by_interface[Id of an interface]: the Ids of its type parameters, if it has some
	local type_parameters_by_interface = {}
	local function declare_type_parameters(interface_local, empty_table, type_parameter_nodes)
		local parameters, is_there = {}, {}
		for index, type_parameter_node in ipairs(type_parameter_nodes) do
			if type_parameter_node.type ~= "Name" or not type_parameter_node.name:find("^%u%d?$") or declarations[type_parameter_node] then
				report(type_parameter_node, messages.invalid_interface_type_parameter())
				return
			elseif is_there[type_parameter_node.name] then
				report(type_parameter_node, messages.parameter_twice(type_parameter_node.name))
				return
			end
			is_there[type_parameter_node.name] = true
			parameters[index] = { type = "Id", name = type_parameter_node.name, from = type_parameter_node.from, to = type_parameter_node.to }
		end
		for index, type_parameter_node in ipairs(type_parameter_nodes) do declarations[type_parameter_node] = parameters[index] end
		type_parameters_by_interface[interface_local] = parameters
		local returned = { type = "Return", values = { found.tables[interface_local] }, from = empty_table.from, to = empty_table.to }
		local func = { type = "Function", params = parameters, body = { returned }, from = empty_table.from, to = empty_table.to }
		found.generic_interface_declarations[interface_local] = { type = "FunctionDecl", target = interface_local, func = func, from = empty_table.from, to = empty_table.to }
	end
	-- The local of an interface that `Notifier` or `Repository(T)` names, and what is in the parentheses; or nil
	local function named_interface_and_type_arguments(node)
		local is_applied = node.type == "Call" and node.callee.type == "Name" and #node.args > 0
		local name = is_applied and node.callee or node
		local interface_local = name.type == "Name" and declarations[name]
		if interface_local then return interface_local, is_applied and node.args or {} end
	end
	each_annotation_call(chunk.body, function(call, name)
		if name == "is_interface" then
			found.annotation_calls[call] = true
			local interface_local, type_arguments = nil, nil
			if #call.args == 1 then interface_local, type_arguments = named_interface_and_type_arguments(call.args[1]) end
			local empty_table = interface_local and empty_tables[interface_local]
			if empty_table then
				found.tables[interface_local] = { type = "Table", from = empty_table.from, to = empty_table.to, items = {} }
				if #type_arguments > 0 then declare_type_parameters(interface_local, empty_table, type_arguments) end
			else
				report(call, messages.interface_target())
			end
		end
	end)
	-- extends_annotations_by_interface[Id of an interface]: { extended_interface, own_type_parameter_names, type_arguments }[]: what `extends(Name(own_type_parameter_names...), Extended(type_arguments...))` says
	local extends_annotations_by_interface = {}
	each_annotation_call(chunk.body, function(call, name)
		if name ~= "extends" or #call.args ~= 2 then return end
		local extending_interface, own_type_parameter_names = named_interface_and_type_arguments(call.args[1])
		local extended_interface, type_arguments = named_interface_and_type_arguments(call.args[2])
		if extending_interface and extended_interface and found.tables[extending_interface] and found.tables[extended_interface] then
			extends_annotations_by_interface[extending_interface] = extends_annotations_by_interface[extending_interface] or {}
			table.insert(extends_annotations_by_interface[extending_interface], { extended_interface = extended_interface, own_type_parameter_names = own_type_parameter_names, type_arguments = type_arguments })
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

	-- Names in a member's type that are parameters of its interface stand for those.
	local bind_names_to_type_parameters
	bind_names_to_type_parameters = deep(function(node, interface_local)
		if node.type == "Name" then
			for _, parameter in ipairs(type_parameters_by_interface[interface_local]) do
				if node.name == parameter.name then
					if declarations[node] and declarations[node] ~= parameter then
						report(node, messages.interface_type_parameter_also_declared(node.name, interface_local.name))
					end
					declarations[node] = parameter
				end
			end
			return
		end
		for _, field in ipairs(children[node.type]) do
			local child = node[field]
			for _, one in ipairs(child and (child.type and { child } or child) or {}) do bind_names_to_type_parameters(one, interface_local) end
		end
	end)

	-- A copy of a type, with replacement(name) in place of each Name for which that gives a node.
	local function copy_type_node_replacing_names(root, replacement)
		-- A replacement can be in a type several times, and then in what replaces it ancestor_type_arguments down, so each node is copied once.
		local copies = {}
		local copy_of
		copy_of = deep(function(node)
			if copies[node] then return copies[node] end
			if node.type == "Name" then
				local other = replacement(node)
				if other then return other end
			end
			local copy = {}
			copies[node] = copy
			for key, value in pairs(node) do copy[key] = value end
			declarations[copy] = declarations[node]
			for _, field in ipairs(children[node.type]) do
				local child = node[field]
				if child and child.type then
					copy[field] = copy_of(child)
				elseif child then
					local list = {}
					for index, one in ipairs(child) do list[index] = copy_of(one) end
					copy[field] = list
				end
			end
			return copy
		end)
		return copy_of(root)
	end

	-- What the type parameters of `ancestor_interface` are for `interface_local`, written with the type parameters of that one: as `extends` says, directly or over others. Or nil
	local function type_arguments_for_extended_interface(interface_local, ancestor_interface, seen)
		seen[interface_local] = true
		for _, extends_annotation in ipairs(extends_annotations_by_interface[interface_local] or {}) do
			-- `extends` can call them other letters than `is_interface` does.
			local own_parameter_by_letter = {}
			for index, letter in ipairs(extends_annotation.own_type_parameter_names) do
				local parameter = (type_parameters_by_interface[interface_local] or {})[index]
				if parameter and letter.type == "Name" then own_parameter_by_letter[letter.name] = parameter end
			end
			local type_arguments = {}
			for index, argument in ipairs(extends_annotation.type_arguments) do
				type_arguments[index] = copy_type_node_replacing_names(argument, function(node)
					local parameter = not declarations[node] and own_parameter_by_letter[node.name]
					if not parameter then return nil end
					local name = { type = "Name", name = parameter.name, from = node.from, to = node.to }
					declarations[name] = parameter
					return name
				end)
			end
			local intermediate_interface = extends_annotation.extended_interface
			if intermediate_interface == ancestor_interface then return type_arguments end
			local ancestor_type_arguments = not seen[intermediate_interface] and type_arguments_for_extended_interface(intermediate_interface, ancestor_interface, seen)
			if ancestor_type_arguments then
				local type_argument_by_parameter = {}
				for index, parameter in ipairs(type_parameters_by_interface[intermediate_interface] or {}) do type_argument_by_parameter[parameter] = type_arguments[index] end
				for index, argument in ipairs(ancestor_type_arguments) do
					ancestor_type_arguments[index] = copy_type_node_replacing_names(argument, function(node) return type_argument_by_parameter[declarations[node]] end)
				end
				return ancestor_type_arguments
			end
		end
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
			if not same_as then
				report(statement, messages.interface_member(name))
			else
				local other_local = declarations[value.object]
				if not type_parameters_by_interface[other_local] or other_local == declarations[statement.targets[1].object] then
					member_type = same_as.value
				else
					local type_arguments = type_arguments_for_extended_interface(declarations[statement.targets[1].object], other_local, {})
					if type_arguments and #type_arguments == #type_parameters_by_interface[other_local] then
						local type_argument_by_parameter = {}
						for index, parameter in ipairs(type_parameters_by_interface[other_local]) do type_argument_by_parameter[parameter] = type_arguments[index] end
						member_type = copy_type_node_replacing_names(same_as.value, function(node) return type_argument_by_parameter[declarations[node]] end)
					else
						report(statement, messages.interface_member_needs_extends(name, interface_name, other_local.name))
					end
				end
			end
		end
		local interface_local = declarations[(statement.func and statement.target or statement.targets[1]).object]
		if member_type and not same_as and type_parameters_by_interface[interface_local] then bind_names_to_type_parameters(member_type, interface_local) end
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
