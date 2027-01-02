-- The first pass over the trees of syntax.lua: every name leads to a declaration, every `require` to a file, and what
-- reaches outside the program is refused in the files inside, where it doesn't exist.
--
-- inside.library?: { path }, that of lua_library.lua
-- checker(data, inside, files) -> check(file, chunk) -> result, errors; resolve(file, name) -> the path of the file that
--   `require(name)` finds in that file, or nil; for a name that begins with "/", the file that `dofile` runs. files: the paths of all files of the codebase.
-- inside: { globals, modules }: the names that exist inside, from lua/sandbox.lua's list_provided_names(). data:
--   provided = { globals, modules }: what LuaJIT provides, by name, and what `require` returns for built-in modules.
--     Each is true, or a table of such names, a library. `inside` has the same form. A global that only it has doesn't
--     exist in the files outside.
--   annotation_names = { [name] = true }: what only annotations may use besides
--   module_roots = { { under, directories... }... }: a file whose path starts with `under` finds its modules in the
--     directories, the first that has it. The first entry that fits counts. All end in "/".
--   unrestricted_files = { [file] = true }: the files that have all that LuaJIT provides, and that no file can require
-- result:
--   declarations = { [Name] = declaration }: the Id that declares it, the FunctionDecl for the `self` of a method, or
--     the name itself, a string, when it was handed in. For a type that an annotation declares, `Song = { ... }` or
--     `Event = OneOf(...)`, it is the Name before the "=", also for that Name itself; and in `function Signal(T) ... end`
--     the Name `Signal`. For an interface, `is_interface(Notifier)`, it is the Id of its local. A capital letter that nothing declares, as in `is(x, T)`, has none: walk.lua says what it is.
--   requires = { file, name, call = Call, level }[]: the files it requires, in source order. level: that of the code that
--     requires it, 0 outside annotations
-- errors: a list of errors of the form in source_file.lua, without their file, in source order. A place is that of the
--   declaration that the message is about.
--
-- A local that is declared with a library as its value (`local bit = require("bit")`) stands for it: only names that
-- it has can be used of it, and it can't be assigned to. What becomes of a library used in any other way is not known.
-- A type is known in all annotations of the file, also before its declaration, where no variable has its name.

local error, ipairs, pairs, sort, type = error, ipairs, pairs, table.sort, type
local gsub, sub = string.gsub, string.sub

-- An entry: { path, inside, is_require, only_inside?, fields? }. inside: whether it exists there.
local function compile(provided, inside)
	local by_table = {}
	local function entry_of(path, value, inner)
		local entry = by_table[value]
		if entry then
			return entry
		end
		entry = { path = path, inside = inner ~= nil, is_require = path == "require" }
		if type(value) == "table" then
			by_table[value] = entry
			entry.fields = {}
			for name, field in pairs(value) do
				entry.fields[name] = entry_of(path .. "." .. name, field, type(inner) == "table" and inner[name] or nil)
			end
		end
		return entry
	end
	local globals, modules = {}, {}
	for name, value in pairs(provided.globals) do
		globals[name] = entry_of(name, value, inside.globals[name])
	end
	for name in pairs(inside.globals) do
		globals[name] = globals[name] or { path = name, inside = true, only_inside = true }
	end
	for name, value in pairs(provided.modules) do
		modules[name] = entry_of(name, value, inside.modules[name])
	end
	return globals, modules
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

local function checker(data, inside, files)
	local globals, builtin_modules = compile(data.provided, inside)
	local annotation_names = data.annotation_names
	for name in pairs(annotation_names) do
		if globals[name] then
			error("'" .. name .. "' is both a name of Lua and one of annotations")
		end
	end
	local below = modules_below(data.module_roots, files)

	-- directories: an entry of module_roots
	local function directories_of(file)
		for _, root in ipairs(data.module_roots) do
			if sub(file, 1, #root[1]) == root[1] then
				return root
			end
		end
		return {}
	end
	local function find_module(directories, name)
		for index = 2, #directories do
			local file = below[directories[index]][name]
			if file then
				return file
			end
		end
		return nil
	end

	-- Of the file being checked: the directories of its modules, and whether it is outside.
	local directories, is_outside
	local declarations, requires, errors
	local level
	-- The variables in scope, outermost first, of all levels. visible[name] is the last one with that name, and
	-- shadowed[i] the one before variable i, or false. libraries[i]: the entry that variable i stands for, or false.
	local count, names, levels, declared, libraries, visible, shadowed
	-- The suffixed expressions around the one being read, outermost first.
	local around, around_count
	-- types[name]: the Name that declares it. unresolved: { node, message, declaration? }[], names in annotations that
	-- are types or errors, which is known at the end of the file. are_values[node]: a Name that `is` says something of, so it
	-- is no type
	local types, unresolved, are_values
	-- For the keys of a table: in which round each was seen last, and as which item. A new round forgets them all without
	-- a table of its own for each that is looked at.
	local round, key_round, key_index

	-- declaration?: the first byte of the declaration of the name that `node` is
	local function report(node, message, declaration)
		errors[#errors + 1] = { from = node.from, to = node.to, message = message, places = declaration and {
			{ from = declaration, to = declaration + #node.name - 1, text = "declared here" } } }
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
		if entry and not (is_outside and entry.only_inside) then
			declarations[node] = name
			return entry
		end
		if level > 0 and annotation_names[name] then
			declarations[node] = name
			return nil
		end
		local hidden = visible[name]
		local message, declaration = "'" .. name .. "' is not declared", nil
		if hidden then
			message = message .. " for " .. (level == 0 and "code" or "annotation level " .. level)
				.. ": only an annotation of level " .. levels[hidden] .. " declares it"
			declaration = declared[hidden].from
		elseif annotation_names[name] then
			message = message .. " for code: only annotations have it"
		end
		if level > 0 then
			unresolved[#unresolved + 1] = { node = node, message = message, declaration = declaration }
		else
			report(node, message, declaration)
		end
		return nil
	end

	-- Refuses a table with a key that is there twice: LuaJIT keeps one of the values, and not always the last. Only for keys that are
	-- written as they are; what a name or a call gives isn't known here.
	local function find_repeated(items)
		local position = 0
		round = round + 1
		for index = 1, #items do
			local item = items[index]
			local key, value = item.key, nil
			if not key then
				position = position + 1
				value = position
			elseif key.type == "String" or key.type == "Number" and not key.suffix then
				value = key.value
			elseif key.type == "True" or key.type == "False" then
				value = key.type == "True"
			elseif key.type == "Unary" and key.op == "-" and key.operand.type == "Number" and not key.operand.suffix then
				value = -key.operand.value
			end
			if value ~= nil then
				if key_round[value] == round then
					local first = items[key_index[value]]
					local shown = key or item
					errors[#errors + 1] = { from = shown.from, to = shown.to, message = "the key '" .. tostring(value) .. "' is in this table twice", places = {
						{ from = (first.key or first).from, to = (first.key or first).to, text = "first here" } } }
				else
					key_round[value], key_index[value] = round, index
				end
			end
		end
	end

	-- The Name of the type that an Assign or a FunctionDecl in an annotation declares, or nil.
	local function type_name(node)
		local name = node.target or node.targets[1]
		local value = node.values and node.values[1]
		if level == 0 or name.type ~= "Name" or node.targets and (#node.targets ~= 1 or #node.values ~= 1
			or value.type ~= "Table" and value.type ~= "Call" and value.type ~= "Name" and value.type ~= "Index") then
			return nil
		end
		local variable = visible[name.name]
		while variable and levels[variable] > level do
			variable = shadowed[variable]
		end
		return not (variable or globals[name.name] or annotation_names[name.name]) and name or nil
	end
	local function declare_type(name)
		if types[name.name] then
			report(name, "the type '" .. name.name .. "' is declared twice", types[name.name].from)
		end
		types[name.name] = types[name.name] or name
		declarations[name] = name
	end

	local function refuse(node, entry)
		report(node, "'" .. entry.path .. "' reaches outside the program: it doesn't exist inside, where a file is "
			.. "handed what it needs")
	end

	-- entry: that of the name `path`, if there is one.
	local function refuse_assignment(node, path, entry)
		if entry and not entry.inside then
			refuse(node, entry)
		else
			report(node, "'" .. path .. "' can't be assigned to: Lua provides it")
		end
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
		if entry and (is_outside or inside.modules[name]) then
			return entry
		elseif entry and not entry.inside then
			refuse(argument, entry)
			return nil
		end
		local file = find_module(directories, name)
		if file and data.unrestricted_files[file] then
			report(argument, "'" .. name .. "' can't be required: " .. file .. " is outside the program")
			return nil
		elseif file then
			requires[#requires + 1] = { file = file, name = name, call = call, level = level }
			return nil
		end
		report(argument, "'" .. name .. "' is not a module that this file can require")
		return nil
	end

	-- The file that a path such as "/lua/linux.lua" names, or nil. No module name begins with a "/".
	local function find_file(own_directories, path)
		local name = path:match("^/lua/(.*)%.lua$")
		local file = name and find_module(own_directories, (gsub(name, "/", ".")))
		return file == path:sub(2) and file or nil
	end
	-- dofile(ROOT .. "/lua/linux.lua") gives what that file returns, as `require` does, if its path ends in a file of ours that is written there. Only in files outside.
	local function read_dofile(call)
		local path = call.args[1]
		while path and path.type == "Binary" do path = path.right end
		local file = #call.args == 1 and path and path.type == "String" and path ~= call.args[1] and find_file(directories, path.value)
		if file then
			requires[#requires + 1] = { file = file, name = path.value, call = call, level = level }
		end
	end

	-- modules.require("web.hash"), where `modules` is a local that has the `require` of the sandbox, gives what `require` does inside. Only in files outside.
	local function read_module(member, call)
		local argument = call and call.type == "Call" and #call.args == 1 and call.args[1]
		if member and member.type == "Index" and member.key.type == "String" and member.key.value == "require" and argument and argument.type == "String" then
			local file = find_module(directories, argument.value)
			if file and not data.unrestricted_files[file] then
				requires[#requires + 1] = { file = file, name = argument.value, call = call, level = level }
			end
		end
	end

	local expression, statements

	local function expressions(list)
		for index = 1, #list do
			expression(list[index])
		end
	end

	-- Checks an expression. Returns the library that is its value, if it is one. is_target: it is an Index that is
	-- assigned to.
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
		if is_outside and not entry and node.type == "Name" and top >= bottom + 2 then
			read_module(around[top], around[top - 1])
		end
		around_count = bottom
		while entry do
			local parent = top > bottom and around[top]
			if entry.is_require then
				if not parent or parent.type ~= "Call" then
					report(node, "'" .. entry.path .. "' can only be called: elsewhere, its argument could not be known")
					return nil
				end
				entry = read_require(parent)
			elseif is_outside and entry == globals.dofile and parent and parent.type == "Call" then
				read_dofile(parent)
				return nil
			elseif not (is_outside or entry.inside) then
				refuse(node, entry)
				return nil
			elseif not entry.fields then
				return nil
			elseif not parent then
				return entry
			elseif parent.type ~= "Index" or parent.key.type ~= "String" then
				return nil
			else
				local field = entry.fields[parent.key.value]
				if is_target and top == bottom + 1 then
					if not is_outside then
						refuse_assignment(parent, entry.path .. "." .. parent.key.value, field)
					end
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
		library_of(node)
	end

	local function target(node)
		if node.type ~= "Name" then
			library_of(node, true)
			return
		end
		local entry = resolve(node)
		local declaration = declarations[node]
		if type(declaration) == "string" then
			if not is_outside then
				refuse_assignment(node, declaration, entry)
			end
		elseif entry then
			report(node, "'" .. node.name .. "' can't be assigned to: it stands for the library '" .. entry.path .. "'",
				declaration.from)
		end
	end

	-- method: the FunctionDecl that gives the function a `self`.
	local function function_body(node, method)
		local variables = count
		if method then
			declare("self", method)
		end
		local params = node.params
		for index = 1, #params do
			declare(params[index].name, params[index])
		end
		statements(node.body)
		close_scope(variables)
	end

	local function block(list)
		local variables = count
		statements(list)
		close_scope(variables)
	end

	local function nothing() end

	local expression_of = {
		Nil = nothing, True = nothing, False = nothing, String = nothing, Number = nothing, Vararg = nothing,
		Name = suffixed, Index = suffixed, Call = suffixed, MethodCall = suffixed, Paren = suffixed, Chain = suffixed,
		Function = function(node)
			function_body(node)
		end,
		Table = function(node)
			local items = node.items
			if #items > 1 then
				find_repeated(items)
			end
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
				if library then
					found = found or {}
					found[index] = library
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
			local name = type_name(node)
			if name then
				declare_type(name)
			else
				target(node.target)
			end
			function_body(node.func, node.method and node)
		end,
		Assign = function(node)
			local targets = node.targets
			local name = type_name(node)
			if name then
				declare_type(name)
			else
				for index = 1, #targets do
					target(targets[index])
				end
			end
			expressions(node.values)
		end,
		CompoundAssign = function(node)
			target(node.target)
			expression(node.value)
		end,
		CallStatement = function(node)
			local name = node.call.callee and node.call.callee.name
			if level > 0 and name and annotation_names[name] then
				-- The word of an annotation, also where a local has the same name.
				declarations[node.call.callee] = name
				expressions(node.call.args)
				-- An interface that is declared as code is a type with the name of its local.
				local target = name == "is_interface" and node.call.args[1]
				-- `is_interface(Repository(T))` names one with type parameters.
				if target and target.type == "Call" then target = target.callee end
				local interface_local = target and target.type == "Name" and declarations[target]
				if type(interface_local) == "table" and interface_local.type == "Id" then
					if types[target.name] then report(target, "the type '" .. target.name .. "' is declared twice", types[target.name].from) end
					types[target.name] = types[target.name] or interface_local
				end
			else
				expression(node.call)
			end
			local first = name and name ~= "extends" and name ~= "returns" and node.call.args[1]
			while first and first.type == "Index" do
				first = first.object
			end
			if first then
				are_values[first] = true
			end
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

	local function check(file, chunk)
		directories = directories_of(file)
		is_outside = data.unrestricted_files[file]
		declarations, requires, errors = {}, {}, {}
		level = 0
		count, names, levels, declared, libraries, visible, shadowed = 0, {}, {}, {}, {}, {}, {}
		around, around_count = {}, 0
		types, unresolved, are_values = {}, {}, {}
		round, key_round, key_index = 0, {}, {}
		statements(chunk.body)
		for _, found in ipairs(unresolved) do
			local type_name = types[found.node.name]
			if type_name then
				declarations[found.node] = type_name
			elseif found.declaration or are_values[found.node] or not found.node.name:find("^%u%d?$") then
				report(found.node, found.message, found.declaration)
			end
		end
		sort(errors, by_position)
		sort(requires, by_call)
		-- lua_library.lua declares what others can't. What is wrong in it, checker.lua finds when it starts.
		local result, found = { declarations = declarations, requires = requires }, inside.library and file == inside.library.path and {} or errors
		declarations, requires, errors, names, declared, libraries, visible, around = nil, nil, nil, nil, nil, nil, nil, nil
		types, unresolved, are_values, key_round, key_index = nil, nil, nil, nil, nil
		return result, found
	end
	return check, function(file, name)
		if name:sub(1, 1) == "/" then
			return data.unrestricted_files[file] and find_file(directories_of(file), name) or nil
		end
		local found = find_module(directories_of(file), name)
		return found and not data.unrestricted_files[found] and found or nil
	end
end

return checker
