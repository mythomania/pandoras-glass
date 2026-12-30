-- The functions of a file that have a name, with what is written of their types, and what an annotation can name where each of them is.
--
-- signatures(facts, resolve, type_named) -> signatures, unnamed. facts: of facts.lua. resolve(name) -> the path of the file that `require(name)` finds here
--   type_named(path, name?) -> the type that a file declares under a name; without a name, the names of all of them
--   signatures: in the order of the source:
--     { name, func, statement, from, to, params = { { id, name, stated? } }, has_self, whole?, returns?, scope(), calls }
--     name: as an annotation writes it, "M.f" for a method. statement: that the function is the value of. from, to: its bytes
--     stated: the source of the type that an `is` in its body gives the parameter. whole: the annotation that states all of the function
--     returns: the annotation at the top of its body, if that states the results
--     scope() -> as inferred.lua takes it. calls: { [place of a parameter] = the types handed to it, is_all }, of the calls in this file that surely are of it;
--       a parameter that a call leaves out gets NIL there
--       is_all: whether these are all the calls that there can be
--   unnamed: how many functions have no name that an annotation could use: those that are written as an argument, a result or an item
local children = require("annotated_lua.syntax").children
local deep = require("annotated_lua.deep")
local in_order = require("annotated_lua.in_order")

return function(facts, resolve, type_named, NIL)
	local source, declarations = facts.source, facts.declarations
	local found, by_target, unnamed = {}, {}, 0
	-- visible[name] = Id, or false where an annotation can't reach it
	local visible = {}
	local aliases, own_modules, parents = {}, {}, {}

	local function text(node)
		return (source:sub(node.from, node.to):gsub(":", "."))
	end
	-- What a call or a definition is about, the same for both; or nil
	local function key_of(node)
		if node.type == "Name" or node.type == "Id" then
			return declarations[node] or node, nil
		elseif node.type == "Index" and node.object.type == "Name" and node.key.type == "String" then
			return declarations[node.object], node.key.value
		end
	end
	local function said(annotation, name, list)
		for _, statement in ipairs(annotation and annotation.type == "Annotation" and annotation.statements or {}) do
			local call = statement.type == "CallStatement" and statement.call
			local callee = call and call.callee and call.callee.name
			if (callee == "is_function" or callee == "is") and call.args[1] and text(call.args[1]) == name then
				return statement
			end
		end
	end

	local function add(func, name, target, statement, behind, method)
		local one = { name = name, func = func, statement = statement, from = func.from, to = func.to, params = {}, has_self = method ~= nil, calls = {} }
		one.whole = said(func.body[1], name) or said(behind, name)
		for _, first in ipairs(func.body[1] and func.body[1].type == "Annotation" and func.body[1].statements or {}) do
			local call = first.type == "CallStatement" and first.call
			one.returns = one.returns or call and call.callee and call.callee.name == "returns" and func.body[1] or nil
		end
		for index, id in ipairs(func.params) do
			one.params[index] = { id = id, name = id.name }
		end
		for _, inner in ipairs(func.body) do
			for _, stated in ipairs(inner.type == "Annotation" and inner.statements or {}) do
				local call = stated.type == "CallStatement" and stated.call
				for _, param in ipairs(call and call.callee and call.callee.name == "is" and #call.args == 2 and one.params or {}) do
					if call.args[1].type == "Name" and declarations[call.args[1]] == param.id then
						param.stated = source:sub(call.args[2].from, call.args[2].to):gsub("%s*\n%s*%-%-:%s*", " ")
					end
				end
			end
		end
		local are_stated = true
		for _, param in ipairs(one.params) do
			are_stated = are_stated and param.stated ~= nil
		end
		one.whole = one.whole or are_stated and not func.vararg and one.returns or nil
		local names = {}
		for key, id in pairs(visible) do
			names[key] = id
		end
		local known
		function one.scope()
			if known then
				return known
			end
			known = { parents = parents }
			local seen = {}
			local function put(way, type)
				if type and not seen[type] then
					seen[type], known[#known + 1] = true, { name = way, type = type }
				end
			end
			for way, type in in_order(aliases) do
				put(way, type)
			end
			for _, way in ipairs(facts.type_names()) do
				put(way, facts.declared(way))
			end
			for key, id in in_order(names) do
				local path = id and (facts.modules[id] or own_modules[id])
				for _, way in ipairs(path and type_named(path) or {}) do
					put(key .. "." .. way, type_named(path, way))
				end
			end
			return known
		end
		found[#found + 1] = one
		local object, key = key_of(target)
		if object then
			by_target[object] = by_target[object] or {}
			-- One that is set twice isn't surely the one that is called.
			by_target[object][key or object] = by_target[object][key or object] == nil and one or false
		end
		return one
	end

	local walk
	local function walk_list(list)
		local before = visible
		visible = setmetatable({}, { __index = before })
		local own = {}
		for key, id in pairs(before) do
			own[key] = id
		end
		visible = own
		for index, node in ipairs(list) do
			walk(node, list[index + 1])
		end
		visible = before
	end
	local function walk_function(func)
		local before = visible
		visible = {}
		for key, id in pairs(before) do
			visible[key] = id
		end
		for _, id in ipairs(func.params) do
			visible[id.name] = id
		end
		walk_list(func.body)
		visible = before
	end

	walk = deep(function(node, behind)
		local kind = node.type
		if kind == "Annotation" then
			for _, statement in ipairs(node.statements) do
				local call = statement.type == "CallStatement" and statement.call
				if call and call.callee and call.callee.name == "extends" and #call.args == 2 then
					parents[text(call.args[1])] = text(call.args[2])
				end
				if statement.type == "Local" and #statement.names == #statement.values then
					for index, id in ipairs(statement.names) do
						local value = statement.values[index]
						if value.type == "Call" and value.callee.name == "require" and value.args[1] and value.args[1].type == "String" then
							own_modules[id] = resolve(value.args[1].value)
							visible[id.name] = id
						elseif value.type == "Index" and value.object.type == "Name" then
							local module = declarations[value.object]
							local path = facts.modules[module] or own_modules[module]
							aliases[id.name] = path and type_named(path, value.key.value) or nil
						end
					end
				end
			end
			return
		elseif kind == "LocalFunction" then
			add(node.func, node.name.name, node.name, node, behind)
			visible[node.name.name] = node.name
			walk_function(node.func)
			return
		elseif kind == "FunctionDecl" then
			add(node.func, text(node.target), node.target, node, behind, node.method or nil)
			walk_function(node.func)
			return
		elseif (kind == "Local" or kind == "Assign") and #node.values == 1 and node.values[1].type == "Function" and #(node.names or node.targets) == 1 then
			local target = (node.names or node.targets)[1]
			local name = kind == "Local" and target.name or text(target)
			-- A computed key has no name.
			if name:find("^[%w_%.]+$") then
				add(node.values[1], name, target, node, behind)
			else
				unnamed = unnamed + 1
			end
			walk_function(node.values[1])
			if kind == "Local" then
				visible[name] = target
			end
			return
		elseif kind == "Function" then
			unnamed = unnamed + 1
			walk_function(node)
			return
		end
		local outer = visible
		if kind == "NumericFor" or kind == "GenericFor" then
			visible = {}
			for key, id in pairs(outer) do
				visible[key] = id
			end
			for _, id in ipairs(node.vars or { node.var }) do
				visible[id.name] = id
			end
		end
		for _, field in ipairs(children[kind]) do
			local value = node[field]
			if value and value.type then
				walk(value)
			elseif value and (field == "body" or field == "orelse") then
				walk_list(value)
			else
				for _, one in ipairs(value or {}) do
					walk(one)
				end
			end
		end
		visible = outer
		if kind == "Local" then
			for _, id in ipairs(node.names) do
				visible[id.name] = id
			end
		end
	end)
	walk_list(facts.chunk.body)

	local gather
	local called = {}
	local in_annotation = {}
	local note
	note = deep(function(node)
		in_annotation[node] = true
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			for _, one in ipairs(value and (value.type and { value } or value) or {}) do
				note(one)
			end
		end
	end)
	gather = deep(function(node)
		if node.type == "Annotation" then
			note(node)
			return
		elseif node.type == "Call" then
			local object, key = key_of(node.callee)
			local one = object and by_target[object] and by_target[object][key or object]
			called[node.callee] = true
			local last = node.args[#node.args]
			local gives_many = last and (last.type == "Call" or last.type == "MethodCall" or last.type == "Vararg")
			for index = 1, one and #one.params or 0 do
				local argument = node.args[index]
				one.calls[index] = one.calls[index] or {}
				local type = argument and facts.type(argument)
				if argument then
					table.insert(one.calls[index], type or { kind = "var", lower = {}, upper = {}, is_wrong = true })
				elseif not gives_many then
					table.insert(one.calls[index], NIL)
				end
			end
		end
		for _, field in ipairs(children[node.type]) do
			local value = node[field]
			if value and value.type then
				gather(value)
			else
				for _, one in ipairs(value or {}) do
					gather(one)
				end
			end
		end
	end)
	gather(facts.chunk)
	-- A local that is only called is only handed what these calls hand to it. What is in a table can be called from other files.
	local used = {}
	for name, declaration in pairs(declarations) do
		if name.type == "Name" and not called[name] and by_target[declaration] and by_target[declaration][declaration] and not in_annotation[name] then
			used[by_target[declaration][declaration]] = true
		end
	end
	for _, one in ipairs(found) do
		local is_local = one.statement.type == "LocalFunction" or one.statement.type == "Local"
		for _, list in pairs(one.calls) do
			list.is_all = is_local and not used[one]
		end
	end
	return found, unnamed
end
