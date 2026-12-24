-- What the walk has to know of a local before it gets there: whether it is assigned later, and in which loops.
--
-- scan(chunk, declarations) -> { locals, assigned, declared_types, later, maps, annotations, functions }
--   declarations: those of check/names.lua
--   locals: { [declaration] = { is_ref, is_late, count } }
--     is_ref: a function inside captures it, and it is assigned after its declaration. Such a local has one type
--     is_late: `local f` without a value, and a function is assigned to it further down in the same block and nowhere else
--     count: of assignments after the declaration; assigned_at: where the first of them is, or nil
--   later: { [declaration] = { [key] = Index } }: the functions that are defined as fields of a local, `function M.f`
--   maps: { [declaration] = Index }: a place where a local's table is assigned with a key that isn't written there, t[k] = v
--   assigned: { [loop] = declaration[] }: the locals from outside of the loop that are assigned in it
--   declared_types: { [Name] = value }: the value of `Song = { ... }` in an annotation, by the Name that declares it
--   annotations: a list of all. functions: { [value] = node }: what it is assigned to, for messages
local children = require("syntax").children
local deep = require("deep")

local LOOPS = { While = true, Repeat = true, NumericFor = true, GenericFor = true }

return function(chunk, declarations)
	local locals, assigned, declared_types, later, maps, annotations, functions = {}, {}, {}, {}, {}, {}, {}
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
		for index = info.loops + 1, #loops do
			local list = assigned[loops[index]]
			if not list[info] then
				list[info] = true
				list[#list + 1] = declarations[name]
			end
		end
	end

	local function assign_index(target)
		target = target.type == "Chain" and target.expr or target
		if target.type == "Index" and target.object.type == "Name" and target.key.type ~= "String"
			and target.key.type ~= "Number" then
			local declaration = declarations[target.object]
			if locals[declaration] then
				maps[declaration] = maps[declaration] or target
			end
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
			for _, target in ipairs(node.targets) do
				if target.type == "Name" then
					assign(target)
				else
					assign_index(target)
					walk(target)
				end
			end
			walk_list(node.values)
			return
		elseif kind == "CompoundAssign" and node.target.type ~= "Name" then
			assign_index(node.target)
		elseif kind == "CompoundAssign" then
			walk(node.target)
			assign(node.target)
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

	for _, info in pairs(locals) do
		info.is_late = info.is_late and info.count == 1
		info.is_ref = info.captured and info.count > 0 and not info.is_late
	end
	return { locals = locals, assigned = assigned, declared_types = declared_types, later = later, maps = maps,
		annotations = annotations, functions = functions }
end
