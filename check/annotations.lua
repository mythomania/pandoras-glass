-- What the annotations of a file say, by section 4 of docs/types.md: shorthands are unfolded, and types are read.
--
-- annotations(file, report) -> reader. file: { path, chunk, declarations, requires = { [Call] = file }, tables }, where
-- `tables` = { [Id] = table } are the definition tables and classes that locals.lua found, each with its `type`; it
-- can be set after the call. Of a file that is required only `named` is read, see seal.lua. report(node, message)
--   reader.unfold(statement) -> facts: what a call in an annotation says, a list of
--     { op = "is", target = node, type = written } and { op = "extends", from = written, to = written }
--   reader.read(written) -> the type of core.lua that it means, or nothing after an error, which is reported once. A
--     record and its parts have `at`, { file, from, to }: where they are declared
--   reader.declared: the types that the file declares, { name, target = Name, type? }[], after read_declared()
-- written: { node, given?, inside? }: an expression, what the parameters around it stand for, { [Id] = written }, and
--   the shorthands and names that it is a part of, { [Id] = true }.
local core = require("core")

local UNFOLDINGS = 10000
-- How many types may be in each other, and how many shorthands: more would be too much for LuaJIT's stack, and for its
-- limit on tables that are the `__index` of each other.
local DEEPEST, DEEPEST_SHORTHANDS = 400, 80

local constructors = { Optional = 1, Map = 2, List = 1, Function = 2, Method = 2, OneOf = true, Distinct = 1, Given = 1 }
local plain = { Number = core.number, String = core.string, Boolean = core.boolean }

-- The type that another file declares with that name, or nothing and why.
local function find_in(file, name)
	local found
	for _, one in ipairs(file.named or {}) do
		if one.name == name and found then
			return nil, "that file has several types named '" .. name .. "'"
		elseif one.name == name then
			found = one.type
		end
	end
	return found, "that file has no type '" .. name .. "'"
end

local function annotations(file, report)
	local declarations = file.declarations
	local reader = { declared = {} }
	local values = {}      -- [Id]: the expression that a local is declared with
	local shorthands = {}  -- [Id]: the Function that it names
	local declared = {}    -- [Name]: its entry in reader.declared
	local reported = {}

	local function wrong(node, message)
		if not reported[node] then
			reported[node] = true
			report(node, message)
		end
		return nil
	end

	local function is_inlined(statements)
		for _, statement in ipairs(statements) do
			if statement.type == "Annotation" and is_inlined(statement.statements) then
				return true
			elseif statement.type == "CallStatement" and statement.call.type == "Call" then
				local callee = statement.call.callee
				if declarations[callee] == "inline_for_typechecking" then
					return true
				end
			end
		end
		return false
	end

	-- Everything that is declared, wherever it is.
	local children = require("syntax").children
	local function collect(node, in_annotation)
		if node.type == "Local" then
			for index, id in ipairs(node.names) do
				values[id] = node.values[index]
			end
		elseif node.type == "LocalFunction" then
			if in_annotation or is_inlined(node.func.body) then
				shorthands[node.name] = node.func
			end
		elseif node.type == "Assign" and in_annotation then
			local target = node.targets[1]
			if declarations[target] == target then
				declared[target] = { name = target.name, target = target, value = node.values[1] }
				reader.declared[#reader.declared + 1] = declared[target]
			end
		elseif node.type == "Annotation" then
			in_annotation = true
		end
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			if value and value.type then
				collect(value, in_annotation)
			elseif value then
				for _, item in ipairs(value) do
					collect(item, in_annotation)
				end
			end
		end
	end
	collect(file.chunk, false)

	-- Shorthands --------------------------------------------------------------------------------------------------

	-- The shorthand or the string that a call in an annotation names.
	local function callee_of(call)
		local callee = call.callee
		if call.type ~= "Call" or callee.type ~= "Name" then
			return wrong(call, "what is called in an annotation has to be the name of a type or of a shorthand")
		end
		local declaration = declarations[callee]
		if type(declaration) == "string" then
			return declaration
		elseif shorthands[declaration] then
			return shorthands[declaration], declaration
		end
		return wrong(callee, "'" .. callee.name .. "' is no type and no shorthand")
	end

	local budget
	-- What the parameters of a shorthand stand for in a call, and what its body is inside of.
	local function enter(call, func, id, given, inside)
		if inside[id] then
			return wrong(call, "'" .. id.name .. "' is defined by itself")
		end
		budget = budget - 1
		if budget < 0 then
			return wrong(call, "this unfolds to more than " .. UNFOLDINGS .. " calls")
		elseif #call.args ~= #func.params then
			return wrong(call, "'" .. id.name .. "' takes " .. #func.params .. " arguments, not " .. #call.args)
		end
		local level = (inside.level or 0) + 1
		if level > DEEPEST_SHORTHANDS then
			return wrong(call, "more than " .. DEEPEST_SHORTHANDS .. " shorthands are in each other here")
		end
		local inner, now_inside = {}, setmetatable({ [id] = true, level = level }, { __index = inside })
		for index, param in ipairs(func.params) do
			inner[param] = { node = call.args[index], given = given, inside = inside }
		end
		return inner, now_inside
	end

	-- A parameter of a shorthand, replaced by what it stands for.
	local function follow(written)
		while written.node.type == "Name" and written.given and written.given[declarations[written.node]] do
			written = written.given[declarations[written.node]]
		end
		return written
	end

	local function unfold(call, given, inside, facts)
		local callee, id = callee_of(call)
		if not callee then
			return
		end
		local args = {}
		for index, arg in ipairs(call.args) do
			args[index] = follow({ node = arg, given = given, inside = inside })
		end
		if callee == "is" then
			if #args ~= 2 then
				wrong(call, "'is' takes a name and a type")
			else
				facts[#facts + 1] = { op = "is", target = args[1].node, type = args[2], node = call }
			end
		elseif callee == "is_function" then
			if #args ~= 3 then
				wrong(call, "'is_function' takes a name, a list of arguments and a list of results")
			else
				facts[#facts + 1] = { op = "is", target = args[1].node, node = call,
					type = { node = call, params = args[2], results = args[3] } }
			end
		elseif callee == "extends" then
			if #args ~= 2 then
				wrong(call, "'extends' takes two types")
			else
				facts[#facts + 1] = { op = "extends", from = args[1], to = args[2], node = call }
			end
		elseif callee == "inline_for_typechecking" then
			return
		elseif type(callee) == "string" then
			wrong(call, "'" .. callee .. "' says nothing by itself")
		else
			local inner, now_inside = enter(call, callee, id, given, inside)
			if not inner then
				return
			end
			local function each(statements)
				for _, statement in ipairs(statements) do
					if statement.type == "Annotation" then
						each(statement.statements)
					elseif statement.type == "CallStatement" then
						unfold(statement.call, inner, now_inside, facts)
					else
						wrong(statement, "a shorthand that is used as a statement can only consist of calls")
					end
				end
			end
			each(callee.body)
		end
	end

	function reader.unfold(statement)
		budget = UNFOLDINGS
		local facts = {}
		unfold(statement.call, nil, {}, facts)
		return facts
	end

	-- Types -------------------------------------------------------------------------------------------------------

	local function place_of(node)
		return { file = file.path, from = node.from, to = node.to }
	end

	local read
	-- Each OneOf that was read and whose tags weren't checked yet, since its cases may not be read yet.
	local unchecked = {}

	local function check_tags()
		for _, one in ipairs(unchecked) do
			local has_tag = false
			for _, key in ipairs(one.type.cases[1] and one.type.cases[1].keys or {}) do
				has_tag = has_tag or core.is_tag(one.type, key)
			end
			if not has_tag and #one.type.cases > 1 then
				wrong(one.node, core.show(one.type) .. " has no tag: a field that is a different string literal in each case")
			end
		end
		unchecked = {}
	end

	-- given?: gets [index] = true for each that is a Given
	local function read_list(written, given)
		written = follow(written)
		if written.node.type ~= "Table" then
			return wrong(written.node, "expected a list of types: { A, B }")
		end
		local types = {}
		for index, item in ipairs(written.node.items) do
			if item.key then
				return wrong(item, "expected a list of types: { A, B }")
			end
			local node = item.value
			local is_given = given and node.type == "Call" and declarations[node.callee] == "Given" and #node.args == 1
			types[index] = read({ node = is_given and node.args[1] or node, given = written.given, inside = written.inside })
			if not types[index] then
				return nil
			elseif is_given and types[index].kind ~= "Map" then
				return wrong(node, "only a List or Map can be Given")
			end
			if given then
				given[index] = is_given or nil
			end
		end
		return types
	end

	local function read_plain(written, what)
		local found = read(written)
		if found and found.kind == "Optional" then
			return wrong(written.node, what .. " can't be an Optional")
		end
		return found
	end

	local function construct(name, call, args)
		local wanted = constructors[name]
		if not wanted then
			return wrong(call, "'" .. name .. "' is no type")
		elseif name == "Method" then
			return wrong(call, "a Method can only be an entry of a declared record")
		elseif name == "Given" then
			return wrong(call, "'Given' can only be around a whole parameter or result of a Method")
		elseif name == "Distinct" then
			return wrong(call, "'Distinct' isn't decided yet")
		elseif wanted ~= true and #args ~= wanted then
			return wrong(call, "'" .. name .. "' takes " .. wanted .. " arguments, not " .. #args)
		elseif name == "Optional" then
			local of = read_plain(args[1], "what is in an Optional")
			return of and core.optional(of)
		elseif name == "List" then
			local value = read_plain(args[1], "a value of a Map")
			return value and core.map(core.number, value)
		elseif name == "Map" then
			local key, value = read_plain(args[1], "a key"), read_plain(args[2], "a value of a Map")
			return key and value and core.map(key, value) or nil
		elseif name == "Function" then
			local params, results = read_list(args[1]), read_list(args[2])
			return params and results and core.func(params, results) or nil
		end
	end

	local function read_one_of(call, args, made)
		for _, arg in ipairs(args) do
			local case = read(arg)
			if not case then
				return nil
			end
			for _, inner in ipairs(case.kind == "OneOf" and case.cases or { case }) do
				if inner.kind ~= "Named" then
					return wrong(arg.node, "a case of a OneOf has to be a declared record")
				elseif not core.has_case(made, inner) then
					made.cases[#made.cases + 1] = inner
				end
			end
		end
		if #made.cases < 2 then
			return wrong(call, "a OneOf needs at least two cases")
		end
		unchecked[#unchecked + 1] = { node = call, type = made }
		return made
	end

	local function read_record(entry)
		local named = core.named(entry.name)
		entry.type, named.at = named, place_of(entry.target)
		local position = 0
		for _, item in ipairs(entry.value.items) do
			local key
			if not item.key then
				position = position + 1
				key = position
			elseif item.key.type == "String" or item.key.type == "Number" and not item.key.suffix then
				key = item.key.value
			end
			local value, part = item.value, nil
			if key == nil then
				wrong(item, "the key of a field has to be a constant")
			elseif named.parts[key] then
				wrong(item, "'" .. key .. "' comes twice")
			elseif type(key) == "string" and key:sub(1, 2) == "__" then
				wrong(item, "names that start with '__' are refused")
			elseif value.type == "String" then
				part = { how = "tag", value = value.value }
			elseif value.type == "Call" and declarations[value.callee] == "Method" and #value.args == 2 then
				local given = { params = {}, results = {} }
				local params = read_list({ node = value.args[1] }, given.params)
				local results = read_list({ node = value.args[2] }, given.results)
				part = params and results and { how = "method", type = core.func(params, results), given = given }
			else
				local found = read({ node = value })
				part = found and { how = "field", type = found }
			end
			if part then
				part.at = place_of(item)
				core.set_part(named, key, part)
			end
		end
		return named
	end

	local function read_declared(entry, node)
		if entry.type then
			return entry.type
		elseif entry.reading then
			return wrong(node, "'" .. entry.name .. "' is defined by itself")
		end
		entry.reading = true
		local value = entry.value
		if value.type == "Table" then
			read_record(entry)
		elseif value.type == "Call" and declarations[value.callee] == "OneOf" then
			local args = {}
			for index, arg in ipairs(value.args) do
				args[index] = { node = arg }
			end
			-- Set before its cases are read: they may mention it.
			entry.type = core.one_of({})
			entry.type = read_one_of(value, args, entry.type)
		else
			entry.type = read({ node = value })
		end
		entry.reading = nil
		return entry.type
	end

	-- The file that a local stands for, when it is declared as `require("name")`.
	local function module_of(node)
		local value = node.type == "Name" and values[declarations[node]] or node
		return value and value.type == "Call" and file.requires[value]
	end

	local depth = 0
	local read_type

	function read(written)
		if depth > DEEPEST then
			return wrong(written.node, "more than " .. DEEPEST .. " types are in each other here")
		end
		depth = depth + 1
		local found = read_type(written)
		depth = depth - 1
		return found
	end

	function read_type(written)
		written = follow(written)
		local node, inside = written.node, written.inside or {}
		if written.params then
			local params, results = read_list(written.params), read_list(written.results)
			return params and results and core.func(params, results) or nil
		elseif node.type == "Paren" then
			return read({ node = node.expr, given = written.given, inside = inside })
		elseif node.type == "Call" then
			local callee, id = callee_of(node)
			if not callee then
				return nil
			end
			if type(callee) == "string" then
				local args = {}
				for index, arg in ipairs(node.args) do
					args[index] = { node = arg, given = written.given, inside = inside }
				end
				if callee == "OneOf" then
					return read_one_of(node, args, core.one_of({}))
				end
				return construct(callee, node, args)
			end
			local inner, now_inside = enter(node, callee, id, written.given, inside)
			local value
			for _, statement in ipairs(inner and callee.body or {}) do
				if statement.type == "Return" and #statement.values == 1 then
					value = statement.values[1]
				elseif statement.type ~= "Annotation" then
					return wrong(node, "'" .. id.name .. "' has to be a single 'return' to be used as a type")
				end
			end
			if inner and not value then
				return wrong(node, "'" .. id.name .. "' gives no type")
			end
			return inner and read({ node = value, given = inner, inside = now_inside })
		elseif node.type == "Name" then
			local declaration = declarations[node]
			if not declaration then
				return nil
			elseif type(declaration) == "string" then
				return plain[declaration] or wrong(node, "'" .. declaration .. "' is no type")
			elseif declared[declaration] then
				return read_declared(declared[declaration], node)
			elseif file.tables[declaration] then
				return file.tables[declaration].type
			elseif values[declaration] and not inside[declaration] then
				return read({ node = values[declaration],
					inside = setmetatable({ [declaration] = true }, { __index = inside }) })
			end
			return wrong(node, "'" .. node.name .. "' is no type")
		elseif node.type == "Index" and node.key.type == "String" then
			local module = module_of(node.object)
			if module then
				local found, why = find_in(module, node.key.value)
				return found or wrong(node, why)
			end
		elseif node.type == "Table" then
			return wrong(node, "a record has to be declared with a name: `Name = { ... }`")
		end
		return wrong(node, "this is no type")
	end

	function reader.read(written)
		budget = UNFOLDINGS
		local found = read(written)
		check_tags()
		return found
	end

	function reader.read_declared()
		budget = UNFOLDINGS
		for _, entry in ipairs(reader.declared) do
			read_declared(entry, entry.target)
		end
		check_tags()
	end

	return reader
end

return annotations
