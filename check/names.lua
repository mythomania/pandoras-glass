-- The first pass over the trees of syntax.lua: every name leads to a declaration, every `require` to a file, and what
-- gives access to anything outside the program is refused unless it is granted.
--
-- checker(data, files) -> check(file, chunk) -> result, errors. files: the paths of all files of the codebase. data:
--   provided = { globals, modules }: what Lua provides, by name, and what `require` returns for built-in modules.
--     Each is true: free to use; false: gives access, and needs a grant; "require": the function that loads modules;
--     or a table of such names, a library. `...` outside of all functions is looked up as the global "...".
--   annotation_names = { [name] = true }: what only annotations may use besides
--   module_roots = { { under, directories... }... }: a file whose path starts with `under` finds its modules in the
--     directories, the first that has it. The first entry that fits counts. All end in "/".
--   grants = { [file] = { path... } }: a path is a name (`print`), a name of a library (`os.getenv`), or a library
--     or built-in module as a whole (`ffi`)
-- result:
--   declarations = { [Name] = declaration }: the Id that declares it, the FunctionDecl for the `self` of a method, or
--     the name itself, a string, when it was handed in with `data`
--   requires = { file, call = Call, level }[]: the files it requires, in source order. level: that of the code that
--     requires it, 0 outside annotations
-- errors: a list of { from, to, message, declared? } in source order. declared: the first byte of the declaration that
--   the message is about.
--
-- A library that is not granted as a whole can only be used by the literal names in it. A local that is declared with
-- one as its value (`local bit = require("bit")`) stands for it, and can't be assigned to.

local error, ipairs, pairs, sort, type = error, ipairs, pairs, table.sort, type
local gsub, sub = string.gsub, string.sub

-- An entry: { path, parent?, free, is_require, fields?, usable }. usable: a library with a free name in it.
local function compile(provided)
	local by_path, by_table = {}, {}
	local function entry_of(path, value, parent)
		local entry = by_table[value] or not parent and by_path[path]
		if entry then
			return entry
		end
		entry = { path = path, parent = parent, free = value == true, is_require = value == "require", usable = false }
		by_path[path] = entry
		if type(value) == "table" then
			by_table[value] = entry
			entry.fields = {}
			for name, field in pairs(value) do
				local child = entry_of(path .. "." .. name, field, entry)
				entry.fields[name] = child
				entry.usable = entry.usable or child.free or child.usable
			end
		end
		return entry
	end
	local globals, modules = {}, {}
	for name, value in pairs(provided.globals) do
		globals[name] = entry_of(name, value)
	end
	for name, value in pairs(provided.modules) do
		modules[name] = entry_of(name, value)
	end
	return globals, modules, by_path
end

-- The module names of the files below each directory in use: { [directory] = { [name] = file } }.
local function modules_below(module_roots, files)
	local below = {}
	for _, root in ipairs(module_roots) do
		for index = 2, #root do
			below[root[index]] = below[root[index]] or {}
		end
	end
	for directory, modules in pairs(below) do
		for _, file in ipairs(files) do
			if sub(file, 1, #directory) == directory and sub(file, -4) == ".lua" then
				local name = sub(file, #directory + 1, -5)
				-- `require` turns every "." into "/", so it finds no file with one in its name.
				if not name:find(".", 1, true) then
					modules[gsub(name, "/", ".")] = file
				end
			end
		end
	end
	return below
end

local function checker(data, files)
	local globals, builtin_modules, by_path = compile(data.provided)
	local annotation_names = data.annotation_names
	for name in pairs(annotation_names) do
		if globals[name] then
			error("'" .. name .. "' is both a name of Lua and one of annotations")
		end
	end
	local below = modules_below(data.module_roots, files)

	-- Of the file being checked: the directories of its modules, and its grants. reachable: the libraries of which
	-- something is granted.
	local directories, granted, reachable
	local declarations, requires, errors
	local level, in_function
	-- The variables in scope, outermost first, of all levels. visible[name] is the last one with that name, and
	-- shadowed[i] the one before variable i, or false. libraries[i]: the entry that variable i stands for, or false.
	local count, names, levels, declared, libraries, visible, shadowed
	-- The suffixed expressions around the one being read, outermost first.
	local around, around_count

	local function report(node, message, declaration)
		errors[#errors + 1] = { from = node.from, to = node.to, message = message, declared = declaration }
	end

	local function declare(name, declaration, library)
		count = count + 1
		names[count], levels[count], declared[count] = name, level, declaration
		libraries[count] = library or false
		shadowed[count] = visible[name] or false
		visible[name] = count
	end

	local function close_scope(variables)
		for variable = count, variables + 1, -1 do
			visible[names[variable]] = shadowed[variable]
		end
		count = variables
	end

	-- Resolves a Name. Returns the entry it stands for, if any.
	local function resolve(node)
		local name = node.name
		local variable = visible[name]
		while variable and levels[variable] > level do
			variable = shadowed[variable]
		end
		if variable then
			declarations[node] = declared[variable]
			return libraries[variable] or nil
		end
		local entry = globals[name]
		if entry then
			declarations[node] = name
			return entry
		end
		if level > 0 and annotation_names[name] then
			declarations[node] = name
			return nil
		end
		local hidden = visible[name]
		if hidden then
			report(node, "'" .. name .. "' is not declared for " .. (level == 0 and "code" or "annotation level " .. level)
				.. ": only an annotation of level " .. levels[hidden] .. " declares it", declared[hidden].from)
		elseif annotation_names[name] then
			report(node, "'" .. name .. "' is not declared for code: only annotations have it")
		else
			report(node, "'" .. name .. "' is not declared")
		end
		return nil
	end

	local function refuse(node, entry)
		report(node, "'" .. entry.path .. "' gives access to what is outside the program, and is not granted to this file")
	end

	-- entry: that of the name `path`, if there is one.
	local function refuse_assignment(node, path, entry)
		if entry and not (entry.free or entry.fields or entry.is_require) then
			refuse(node, entry)
		else
			report(node, "'" .. path .. "' can't be assigned to: it would change for all files")
		end
	end

	local function refuse_as_value(node, entry)
		report(node, "the library '" .. entry.path .. "' is not granted as a whole: it can only be used by the literal "
			.. "names in it, or be the value of a local declaration")
	end

	-- The entry of a built-in module that a call of `require` returns.
	local function read_require(call)
		local argument = call.args[1]
		if #call.args ~= 1 or argument.type ~= "String" then
			report(call, "the argument of 'require' must be one literal string")
			return nil
		end
		local name = argument.value
		local entry = builtin_modules[name]
		if entry then
			return entry
		end
		for index = 2, #directories do
			local file = below[directories[index]][name]
			if file then
				requires[#requires + 1] = { file = file, call = call, level = level }
				return nil
			end
		end
		report(argument, "'" .. name .. "' is not a module that this file can require")
		return nil
	end

	local expression, statements

	local function expressions(list)
		for index = 1, #list do
			expression(list[index])
		end
	end

	-- Checks an expression. Returns the library that is its value, if it is one that isn't granted as a whole: the
	-- caller must refuse it or keep track of it. is_target: it is an Index that is assigned to.
	local function library_of(node, is_target)
		-- Runs of suffixes can be longer than the stack is deep, so they are followed down and up without recursion.
		local bottom = around_count
		while true do
			local kind = node.type
			if kind == "Paren" or kind == "Chain" then
				node = node.expr
			else
				local inner
				if kind == "Index" then
					if not node.named then
						expression(node.key)
					end
					inner = node.object
				elseif kind == "Call" then
					expressions(node.args)
					inner = node.callee
				elseif kind == "MethodCall" then
					expressions(node.args)
					inner = node.object
				else
					break
				end
				around_count = around_count + 1
				around[around_count] = node
				node = inner
			end
		end

		local entry
		if node.type == "Name" then
			entry = resolve(node)
		else
			expression(node)
		end
		local top = around_count
		around_count = bottom
		while entry do
			local parent = top > bottom and around[top]
			if entry.is_require then
				if not parent or parent.type ~= "Call" then
					report(node, "'" .. entry.path .. "' can only be called: elsewhere, its argument could not be known")
					return nil
				end
				entry = read_require(parent)
			elseif granted[entry] or entry.free then
				return nil
			elseif not entry.fields then
				refuse(node, entry)
				return nil
			elseif not parent then
				if entry.usable or reachable[entry] then
					return entry
				end
				refuse(node, entry)
				return nil
			elseif parent.type ~= "Index" or parent.key.type ~= "String" then
				refuse_as_value(node, entry)
				return nil
			else
				local field = entry.fields[parent.key.value]
				if is_target and top == bottom + 1 and not granted[field] then
					refuse_assignment(parent, entry.path .. "." .. parent.key.value, field)
					return nil
				elseif not field then
					report(parent, "'" .. entry.path .. "' has no '" .. parent.key.value .. "'")
					return nil
				end
				entry = field
			end
			node, top = parent, top - 1
		end
		return nil
	end

	local function suffixed(node)
		local library = library_of(node)
		if library then
			refuse_as_value(node, library)
		end
	end

	local function target(node)
		if node.type ~= "Name" then
			library_of(node, true)
			return
		end
		local entry = resolve(node)
		local declaration = declarations[node]
		if type(declaration) == "string" then
			if not granted[entry] then
				refuse_assignment(node, declaration, entry)
			end
		elseif entry then
			report(node, "'" .. node.name .. "' can't be assigned to: it stands for the library '" .. entry.path .. "'",
				declaration.from)
		end
	end

	-- method: the FunctionDecl that gives the function a `self`.
	local function function_body(node, method)
		local variables, outer = count, in_function
		in_function = true
		if method then
			declare("self", method)
		end
		local params = node.params
		for index = 1, #params do
			declare(params[index].name, params[index])
		end
		statements(node.body)
		close_scope(variables)
		in_function = outer
	end

	local function block(list)
		local variables = count
		statements(list)
		close_scope(variables)
	end

	local function nothing() end

	local expression_of = {
		Nil = nothing, True = nothing, False = nothing, String = nothing, Number = nothing,
		Name = suffixed, Index = suffixed, Call = suffixed, MethodCall = suffixed, Paren = suffixed, Chain = suffixed,
		Vararg = function(node)
			if not in_function then
				local entry = globals["..."]
				if not entry then
					report(node, "'...' is not declared")
				elseif not entry.free and not granted[entry] then
					refuse(node, entry)
				end
			end
		end,
		Function = function(node)
			function_body(node)
		end,
		Table = function(node)
			local items = node.items
			for index = 1, #items do
				local item = items[index]
				if item.key and not item.named then
					expression(item.key)
				end
				expression(item.value)
			end
		end,
		Binary = function(node)
			-- The left side can be nested deeper than the stack.
			repeat
				expression(node.right)
				node = node.left
			until node.type ~= "Binary"
			expression(node)
		end,
		Unary = function(node)
			expression(node.operand)
		end,
		Ternary = function(node)
			expression(node.test)
			expression(node.yes)
			expression(node.no)
		end,
	}

	function expression(node)
		return expression_of[node.type](node)
	end

	local statement_of = {
		Break = nothing, Continue = nothing, Goto = nothing, Label = nothing,
		Local = function(node)
			local ids, values = node.names, node.values
			local found
			for index = 1, #values do
				local library = library_of(values[index])
				if library and index <= #ids then
					found = found or {}
					found[index] = library
				elseif library then
					refuse_as_value(values[index], library)
				end
			end
			for index = 1, #ids do
				declare(ids[index].name, ids[index], found and found[index])
			end
		end,
		LocalFunction = function(node)
			declare(node.name.name, node.name)
			function_body(node.func)
		end,
		FunctionDecl = function(node)
			target(node.target)
			function_body(node.func, node.method and node)
		end,
		Assign = function(node)
			local targets = node.targets
			for index = 1, #targets do
				target(targets[index])
			end
			expressions(node.values)
		end,
		CompoundAssign = function(node)
			target(node.target)
			expression(node.value)
		end,
		CallStatement = function(node)
			expression(node.call)
		end,
		Do = function(node)
			block(node.body)
		end,
		While = function(node)
			expression(node.test)
			block(node.body)
		end,
		Repeat = function(node)
			local variables = count
			statements(node.body)
			expression(node.test)
			close_scope(variables)
		end,
		If = function(node)
			local clauses = node.clauses
			for index = 1, #clauses do
				expression(clauses[index].test)
				block(clauses[index].body)
			end
			if node.orelse then
				block(node.orelse)
			end
		end,
		NumericFor = function(node)
			expression(node.start)
			expression(node.limit)
			if node.step then
				expression(node.step)
			end
			local variables = count
			declare(node.var.name, node.var)
			statements(node.body)
			close_scope(variables)
		end,
		GenericFor = function(node)
			expressions(node.values)
			local variables, vars = count, node.vars
			for index = 1, #vars do
				declare(vars[index].name, vars[index])
			end
			statements(node.body)
			close_scope(variables)
		end,
		Return = function(node)
			expressions(node.values)
		end,
	}

	-- Annotations can be nested to any depth, so they are read without recursion: `outside` is where to go on after
	-- the current one.
	function statements(list)
		local index, outside = 0, nil
		while true do
			index = index + 1
			local node = list[index]
			if not node then
				if not outside then
					return
				end
				list, index, outside = outside.list, outside.index, outside.outside
				level = level - 1
			elseif node.type == "Annotation" then
				outside = { list = list, index = index, outside = outside }
				list, index = node.statements, 0
				level = level + 1
			else
				statement_of[node.type](node)
			end
		end
	end

	local function by_position(a, b)
		return a.from < b.from or a.from == b.from and a.to < b.to
	end
	local function by_call(a, b)
		return a.call.from < b.call.from
	end

	return function(file, chunk)
		directories = {}
		for _, root in ipairs(data.module_roots) do
			if sub(file, 1, #root[1]) == root[1] then
				directories = root
				break
			end
		end
		granted, reachable = {}, {}
		for _, path in ipairs(data.grants[file] or {}) do
			local entry = by_path[path]
			if not entry or entry.is_require then
				error("'" .. path .. "' can't be granted to " .. file)
			end
			granted[entry] = true
			while entry.parent do
				entry = entry.parent
				reachable[entry] = true
			end
		end
		declarations, requires, errors = {}, {}, {}
		level, in_function = 0, false
		count, names, levels, declared, libraries, visible, shadowed = 0, {}, {}, {}, {}, {}, {}
		around, around_count = {}, 0
		statements(chunk.body)
		sort(errors, by_position)
		sort(requires, by_call)
		local result, found = { declarations = declarations, requires = requires }, errors
		declarations, requires, errors, names, declared, libraries, visible, around = nil, nil, nil, nil, nil, nil, nil, nil
		return result, found
	end
end

return checker
