-- What the walk has to know of a local before it gets there: whether it is assigned later, and in which loops.
--
-- scan(chunk, declarations) -> { locals, assigned, handed, made, declared_types, interfaces, later, annotations, functions }
--   declarations: those of lua/annotated_lua/names.lua
--   locals: { [declaration] = { is_ref, is_late, count, value } }
--     value: the expression that it's declared with, or nil
--     is_ref: a function inside captures it, and it is assigned after its declaration. Such a local has one type
--     is_late: `local f` without a value, and a function is assigned to it further down in the same block and nowhere else
--     is_assigned_inside: a function inside assigns it
--     count: of assignments after the declaration; assigned_at: where the first of them is, or nil
--   later: { [declaration] = { [key] = Index } }: the functions that are defined as fields of a local, `function M.f`
--   assigned: { [loop] = declaration[] }: the locals from outside of the loop that are assigned in it
--   handed: { from, to, at }[]: the declarations of a local and of one that gets its value, as in `to = other or from`. at: where the
--     statement begins; in the order of the source
--   made: the declarations of locals that get a value that is or may be a table written there, once for each time
--   declared_types: { [Name] = value }: the value of `Song = { ... }` in an annotation, by the Name that declares it, and
--     the FunctionDecl of `function Signal(T) return ... end`; and the type of each interface, by the Id of its local: a
--     Table, or a FunctionDecl if it has type parameters
--   interfaces: of declared_interfaces.lua
--   annotations: a list of all. functions: { [value] = node }: what it is assigned to, for messages
local children = require("annotated_lua.syntax").children
local read_interfaces = require("annotated_lua.declared_interfaces")
local deep = require("annotated_lua.deep")

local LOOPS = { While = true, Repeat = true, NumericFor = true, GenericFor = true }

return function(chunk, declarations)
	local locals, assigned, handed, made, declared_types, later, annotations, functions = {}, {}, {}, {}, {}, {}, {}, {}
	local depth, loops, block = 1, {}, nil

	local function declare(id)
		locals[id] = { depth = depth, captured = false, count = 0, loops = #loops }
	end

	local function assign(name)
		local info = locals[declarations[name]]
		if not info then
			return
		end
		info.count = info.count + 1
		info.assigned_at = info.assigned_at or name.from
		info.captured = info.captured or depth > info.depth
		info.is_assigned_inside = info.is_assigned_inside or depth > info.depth
		for index = info.loops + 1, #loops do
			local list = assigned[loops[index]]
			if not list[info] then
				list[info] = true
				list[#list + 1] = declarations[name]
			end
		end
	end

	-- What a local gets, if that is or may be what another local has, or a table
	local function hand(to, value, at)
		local kind = value and value.type
		if kind == "Name" then
			if locals[to] and locals[declarations[value]] then
				handed[#handed + 1] = { from = declarations[value], to = to, at = at }
			end
		elseif kind == "Table" and locals[to] then
			made[#made + 1] = to
		elseif kind == "Paren" or kind == "Chain" then
			hand(to, value.expr, at)
		elseif kind == "Binary" then
			if value.op ~= "and" then
				hand(to, value.left, at)
			end
			hand(to, value.right, at)
		elseif kind == "Ternary" then
			hand(to, value.yes, at)
			hand(to, value.no, at)
		elseif kind == "Call" and value.callee.type == "Name" and declarations[value.callee] == "setmetatable" then
			hand(to, value.args[1], at)
		end
	end

	-- target = function
	local function define(target)
		local info = target.type == "Name" and locals[declarations[target]]
		if info then
			info.is_late = info.home == block
		elseif target.type == "Index" and target.object.type == "Name" and target.key.type == "String" then
			local declaration = declarations[target.object]
			if locals[declaration] then
				later[declaration] = later[declaration] or {}
				later[declaration][target.key.value] = later[declaration][target.key.value] or target
			end
		end
	end

	local walk

	local function walk_list(list)
		local outer = block
		block = list
		for index = 1, #list do
			walk(list[index])
		end
		block = outer
	end

	local function walk_function(func, self)
		depth = depth + 1
		if self then
			declare(self)
		end
		for index = 1, #func.params do
			declare(func.params[index])
		end
		-- A loop around the function isn't one that its own locals are in, but the outer ones still are.
		walk_list(func.body)
		depth = depth - 1
	end

	local function walk_annotation(node)
		annotations[#annotations + 1] = node
		for _, statement in ipairs(node.statements) do
			if statement.type == "Assign" and declarations[statement.targets[1]] == statement.targets[1] then
				declared_types[statement.targets[1]] = statement.values[1]
			elseif statement.type == "FunctionDecl" and declarations[statement.target] == statement.target then
				declared_types[statement.target] = statement
			elseif statement.type == "Annotation" then
				walk_annotation(statement)
			end
		end
	end

	walk = deep(function(node)
		local kind = node.type
		if kind == "Annotation" then
			walk_annotation(node)
			return
		elseif kind == "Name" then
			local info = locals[declarations[node]]
			if info and depth > info.depth then
				info.captured = true
			end
			return
		elseif kind == "Function" then
			walk_function(node)
			return
		elseif kind == "Local" then
			functions[node.values[1] or node] = node.names[1]
			walk_list(node.values)
			for index = 1, #node.names do
				declare(node.names[index])
				locals[node.names[index]].value = node.values[index]
				hand(node.names[index], node.values[index], node.from)
				locals[node.names[index]].home = #node.values == 0 and block or nil
			end
			return
		elseif kind == "LocalFunction" then
			declare(node.name)
			functions[node.func] = node.name
			walk_function(node.func)
			return
		elseif kind == "FunctionDecl" then
			define(node.target)
			functions[node.func] = node.target
			if node.target.type == "Name" then
				assign(node.target)
			else
				walk(node.target)
			end
			walk_function(node.func, node.method and node)
			return
		elseif kind == "Assign" then
			if #node.targets == 1 and #node.values == 1 and node.values[1].type == "Function" then
				define(node.targets[1])
			end
			functions[node.values[1]] = node.targets[1]
			for index, target in ipairs(node.targets) do
				if target.type == "Name" then
					assign(target)
					hand(declarations[target], node.values[index], node.from)
				else
					walk(target)
				end
			end
			walk_list(node.values)
			return
		elseif kind == "CompoundAssign" and node.target.type == "Name" then
			walk(node.target)
			assign(node.target)
			hand(declarations[node.target], node.value, node.from)
		end
		if LOOPS[kind] then
			assigned[node] = {}
			loops[#loops + 1] = node
			for _, id in ipairs(node.vars or { node.var }) do
				declare(id)
			end
		end
		for _, field in ipairs(children[kind]) do
			local value = node[field]
			if value and value.type then
				walk(value)
			elseif value then
				walk_list(value)
			end
		end
		if LOOPS[kind] then
			loops[#loops] = nil
		end
	end)
	walk(chunk)
	local interfaces = read_interfaces(chunk, declarations)
	for interface_local, type_node in pairs(interfaces.tables) do declared_types[interface_local] = interfaces.generic_interface_declarations[interface_local] or type_node end

	for _, info in pairs(locals) do
		info.is_late = info.is_late and info.count == 1
		info.is_ref = info.captured and info.count > 0 and not info.is_late
	end
	return { locals = locals, assigned = assigned, handed = handed, made = made, declared_types = declared_types, interfaces = interfaces, later = later,
		annotations = annotations, functions = functions }
end
