-- All that a value can be, where that is certain. The types of the checker also say what was seen to arrive somewhere, and
-- that can be less than what does: nothing here rests on it. A type counts if somebody wrote it, if it has no variables, or
-- if it is demanded, as the checker lets nothing else arrive there. Otherwise it's asked where the value is from: a local
-- can only be what all of its assignments give, wherever they are, and a function gives what stands behind its returns.
--
-- What isn't proven is compiled in a way that is right for all values, or refused: never as if it couldn't happen.
--
-- proof(c) adds to c, the state of lower.lua:
--   proven(node) -> a list of types, each nil, a prim, literal, function or table; or nil if it could be anything
--   proven_item(node) -> what is found in it with any key
--   proven_result(call, index) -> the same for one of the results of a call
--   proven_type(type) -> the same for a type; and whether at least nil can't be there
--   is_demanded[type]: it only says what somebody wants of it: some of its fields, or some of its results
--   made_by(table_type) -> the Table of this file that makes it, or nil
--   proven_field(table_type, name) -> all that is ever put into a field of a table that is made in this file
--   returned_by(function_type, index) -> what stands behind the returns of a function of this file
--   is_method(object, name) -> whether object.name is a function that has its object as `this`; nil if that isn't proven
--   called_type(call) -> the function type that is called, or nil if that isn't proven
--   given_to(parameter), said[parameter], is_only_called(id): of functions of this file, see there
local shapes = require("annotated_lua.javascript.shapes")
local tree = require("annotated_lua.javascript.tree")
local strip, each = tree.strip, tree.each

local NIL, NUMBER = { kind = "nil" }, { kind = "prim", name = "Number", plain = "Number" }
local STRING, BOOLEAN = { kind = "prim", name = "String", plain = "String" }, { kind = "prim", name = "Boolean", plain = "Boolean" }
local TRUE, FALSE = { kind = "literal", value = true, base = BOOLEAN }, { kind = "literal", value = false, base = BOOLEAN }
-- What functions of the library give, whatever they are given.
local TEXT, COUNT = { STRING }, { NUMBER }
local GIVES = { ["string.find"] = { { NUMBER, NIL }, { NUMBER, NIL } },
	["string.gsub"] = { TEXT, COUNT }, ["string.sub"] = { TEXT }, ["string.format"] = { TEXT }, ["string.rep"] = { TEXT },
	["string.lower"] = { TEXT }, ["string.upper"] = { TEXT }, ["table.concat"] = { TEXT }, tostring = { TEXT }, type = { TEXT }, tonumber = { { NUMBER, NIL } },
	["math.floor"] = { COUNT }, ["math.ceil"] = { COUNT }, ["math.abs"] = { COUNT }, ["math.max"] = { COUNT },
	["math.min"] = { COUNT }, ["math.sqrt"] = { COUNT } }
local PLAIN = { ["nil"] = true, prim = true, literal = true, ["function"] = true, table = true }

local function add(list, more)
	for _, one in ipairs(more) do
		local is_there = false
		for _, other in ipairs(list) do
			is_there = is_there or other == one or one.kind == "nil" and other.kind == "nil"
				or one.kind == "prim" and other.kind == "prim" and one.plain == other.plain
		end
		if not is_there then
			list[#list + 1] = one
		end
	end
end

return function(c)
	local facts = c.facts
	local declarations, locals = facts.declarations, facts.locals
	-- One that a call made says only what that call wants, and one of the library takes functions that give more.
	c.is_demanded = setmetatable({}, { __index = function(_, type)
		-- A copy of a type that no function of a file has can only be of the library.
		return type.kind == "function" and (type.direct or type.is_library or type.copy_of and not type.site) and true or nil
	end })
	-- The types of the tables that are made here, and what is written into tables with a key that isn't a name.
	local made_here, writes, nodes_of = {}, {}, {}
	-- Calls that could be table.insert.
	local inserts = {}
	-- The Table that made a type here. What a function gives is another copy of its type at each call, and knows of more.
	function c.made_by(type)
		while type do
			if made_here[type] then
				return made_here[type]
			end
			type = type.copy_of
		end
	end
	each(facts.chunk.body, function(node)
		if node.type == "Table" and facts.type(node) then
			made_here[facts.type(node)] = node
		elseif node.type == "Function" and facts.function_type(node) then
			nodes_of[facts.function_type(node)] = node
		elseif node.type == "Assign" then
			for index, target in ipairs(node.targets) do
				target = strip(target)
				if target.type == "Index" and strip(target.key).type ~= "String" then
					local at = math.min(index, #node.values)
					writes[#writes + 1] = { object = target.object, value = node.values[at], index = index - at + 1 }
				end
			end
		elseif node.type == "Call" and #node.args > 1 then
			inserts[#inserts + 1] = node
		end
	end)

	local function of_type(type, asked)
		if not type then
			return nil, false
		elseif PLAIN[type.kind] then
			return { type }, type.kind ~= "nil"
		elseif type.kind == "union" then
			local all, is_there = {}, true
			for _, member in ipairs(type.members) do
				local list, not_nil = of_type(member, asked)
				is_there = is_there and not_nil
				if all and list then
					add(all, list)
				else
					all = nil
				end
			end
			return all, is_there
		elseif type.kind == "poly" then
			return of_type(type.body, asked)
		elseif type.kind == "ordered" then
			return type.base and { type.base } or { NUMBER, STRING }, true
		elseif type.kind == "some" then
			return nil, true
		elseif type.kind ~= "var" then
			return nil, false
		end
		asked = asked or {}
		if asked[type] then
			return nil, false
		end
		asked[type] = true
		-- Each demand holds for all that arrives, so the one that says the most counts.
		local best, is_there = nil, false
		for _, bound in ipairs(type.upper) do
			local list, not_nil = of_type(bound, asked)
			local is_whole = made_here[bound] or bound.open or bound.declared or bound.bound or bound.class
				or bound.shape and not bound.copy_of
			if bound.kind == "table" and not is_whole then
				c.is_demanded[bound] = true
			end
			is_there = is_there or not_nil
			if list and (not best or #list < #best) then
				best = list
			end
		end
		if best and is_there then
			local list = {}
			for _, one in ipairs(best) do
				list[#list + 1] = one.kind ~= "nil" and one or nil
			end
			best = list
		end
		return best, is_there
	end
	c.proven_type = of_type

	-- Whether where the value comes from can say more: if it's only known that it has some fields, or is one of several.
	local function is_vague(list)
		return not list or #list > 1 or #list == 1 and c.is_demanded[list[1]] ~= nil
	end
	-- Both are true, so only what is in both can be there. source: found out from where the value comes.
	local function name_of(one)
		return one.kind == "prim" and one.plain or one.kind == "literal" and one.base.name or one.kind
	end
	local function better(list, source)
		if not list or not source then
			return list or source
		end
		local result = {}
		for _, one in ipairs(source) do
			local is_there, narrower = false, {}
			for _, other in ipairs(list) do
				if name_of(one) == name_of(other) then
					is_there = true
					if one.kind == "prim" and other.kind == "literal" or c.is_demanded[one] and not c.is_demanded[other] then
						narrower[#narrower + 1] = other
					end
				end
			end
			add(result, #narrower > 0 and narrower or is_there and { one } or {})
		end
		return result
	end
	-- Of all that is stated of a local, the cases that a test before that place has left. type: what it has there; only what
	-- is stated arrives in that, and what is assigned.
	local function cases_left(source, type)
		local list, any = shapes.members(type or NIL)
		if not source or any or #list == 0 then
			return source
		end
		local is_left, is_known, result = {}, {}, {}
		for _, one in ipairs(source) do
			is_known[one] = true
		end
		for _, one in ipairs(list) do
			if one.kind == "table" and not is_known[one] then
				return source
			end
			is_left[one] = true
		end
		for _, one in ipairs(source) do
			result[#result + 1] = (one.kind ~= "table" or not one.declared or is_left[one]) and one or nil
		end
		return result
	end
	-- Whether all of it is written there, so that nothing else can be found out.
	local function is_ground(type)
		if not type or type.kind == "var" or type.kind == "poly" then
			return false
		end
		for _, member in ipairs(type.kind == "union" and type.members or {}) do
			if not is_ground(member) then
				return false
			end
		end
		return PLAIN[type.kind] or type.kind == "union"
	end

	local function without_nil(list)
		local result = {}
		for _, one in ipairs(list) do
			result[#result + 1] = one.kind ~= "nil" and one or nil
		end
		return result
	end
	-- Of a value on the left of `and` or `or`: what is left if it is nil or false, or if it is something.
	local function part(list, wants_something)
		local result = {}
		for _, one in ipairs(list) do
			local is_boolean = one.kind == "prim" and one.plain == "Boolean"
			local is_nothing = one.kind == "nil" or one.kind == "literal" and one.value == false
			if is_boolean then
				result[#result + 1] = wants_something and TRUE or FALSE
			elseif is_nothing ~= wants_something then
				result[#result + 1] = one
			end
		end
		return result
	end

	-- { [Id] = { value, index }[] }: all that is ever put into a local. index: of a call's results
	local values_of, functions, handed, fields, looped, is_local = {}, {}, {}, {}, {}, {}
	local function put(list, values, index)
		local count = #values
		if index < count or index == count then
			list[#list + 1] = { value = values[index], index = 1 }
		elseif count > 0 and strip(values[count]).type == "Vararg" then
			list.is_open = true
		elseif count > 0 and (strip(values[count]).type == "Call" or strip(values[count]).type == "MethodCall") and values[count].type ~= "Paren" then
			list[#list + 1] = { value = values[count], index = index - count + 1 }
		else
			list[#list + 1] = { index = 1 }
		end
	end
	each(facts.chunk.body, function(node)
		if node.type == "Local" then
			for index, id in ipairs(node.names) do
				values_of[id], is_local[id] = values_of[id] or {}, true
				put(values_of[id], node.values, index)
			end
		elseif node.type == "Assign" then
			for index, target in ipairs(node.targets) do
				target = strip(target)
				local id = target.type == "Name" and declarations[target]
				local key = target.type == "Index" and strip(target.key)
				if type(id) == "table" and values_of[id] then
					put(values_of[id], node.values, index)
				elseif key and key.type == "String" then
					fields[key.value] = fields[key.value] or {}
					put(fields[key.value], node.values, index)
					fields[key.value][#fields[key.value]].object = target.object
				end
			end
		elseif node.type == "CompoundAssign" then
			local target = strip(node.target)
			local id = target.type == "Name" and declarations[target]
			if type(id) == "table" and values_of[id] then
				values_of[id].is_open = true
			end
			local key = target.type == "Index" and strip(target.key)
			if key and key.type == "String" then
				fields[key.value] = fields[key.value] or {}
				fields[key.value].is_open = true
			end
		elseif node.type == "LocalFunction" then
			functions[node.name] = locals[node.name].count == 0 and node.func or nil
		elseif node.type == "FunctionDecl" and strip(node.target).type == "Name" then
			local id = declarations[strip(node.target)]
			if type(id) == "table" and values_of[id] then
				table.insert(values_of[id], { func = node.func })
			end
		elseif node.type == "FunctionDecl" and strip(node.target).type == "Index" and strip(strip(node.target).key).type == "String" then
			local key = strip(strip(node.target).key).value
			fields[key] = fields[key] or {}
			table.insert(fields[key], { func = node.func })
		elseif node.type == "Table" then
			for _, item in ipairs(node.items) do
				local key = item.key and strip(item.key)
				if key and key.type == "String" then
					fields[key.value] = fields[key.value] or {}
					table.insert(fields[key.value], { value = item.value, index = 1, literal = node })
					local given = strip(item.value)
					for at, id in ipairs(given.type == "Function" and given.params or {}) do
						handed[id] = locals[id].count == 0 and { table = node, key = key.value, index = at } or nil
					end
				end
			end
		elseif node.type == "GenericFor" and #node.values == 1 and (strip(node.values[1]).type == "Call" or strip(node.values[1]).type == "MethodCall") then
			for index, id in ipairs(node.vars) do
				looped[id] = locals[id].count == 0 and { call = strip(node.values[1]), index = index } or nil
			end
		elseif node.type == "Call" or node.type == "MethodCall" then
			for index, given in ipairs(node.args) do
				given = strip(given)
				for at, id in ipairs(given.type == "Function" and given.params or {}) do
					handed[id] = locals[id].count == 0 and { call = node, place = index, index = at } or nil
				end
			end
		end
	end)
	-- { [Id] = type }: parameters of functions whose type somebody wrote
	local said = {}
	do
		local made, has_self = {}, {}
		local function name_of_place(target)
			target = strip(target)
			if target.type == "Name" then
				return declarations[target]
			elseif target.type == "Index" and strip(target.key).type == "String" then
				return tree.text(facts.source, target.object) .. "." .. strip(target.key).value
			end
		end
		-- In itself, a function can still be called with something else.
		local function calls_itself(about, func)
			about = strip(about)
			local id, key, found = about.type == "Id" and about or about.type == "Name" and declarations[about], about.type == "Index" and strip(about.key).value, false
			each(func.body, function(one)
				found = found or id and one.type == "Name" and declarations[one] == id
					or key and (one.type == "MethodCall" and one.method.value == key or one.type == "Index" and strip(one.key).value == key)
			end)
			return found
		end
		-- That a function has this type; it may have a `self` that isn't among its parameters. The same goes for what it returns.
		local function has_type(func, type, has_more)
			local wanted
			for _, one in ipairs(type and shapes.members(type) or {}) do
				wanted = one.kind == "function" and one or wanted
			end
			if not wanted then
				return
			end
			for index, id in ipairs(func.params) do
				said[id] = locals[id].count == 0 and wanted.params[index + (has_more and 1 or 0)] or nil
			end
			each(func.body, function(node)
				for index, value in ipairs(node.type == "Return" and node.values or {}) do
					if strip(value).type == "Function" then
						has_type(strip(value), wanted.results[index])
					end
				end
				return node.type ~= "Function"
			end)
		end
		local function has_signature(about, func)
			local type = facts.signed(func)
			if type and not calls_itself(about, func) then
				has_type(func, type, has_self[func])
			end
		end
		each(facts.chunk.body, function(node)
			if node.type == "LocalFunction" then
				made[node.name] = node.func
				has_signature(node.name, node.func)
			elseif node.type == "FunctionDecl" then
				made[name_of_place(node.target) or false] = node.func
				has_self[node.func] = node.method
				has_signature(node.target, node.func)
				-- A method is only ever called on what it belongs to: as a value it's refused.
				local id = node.method and strip(node.target.object).type == "Name" and declarations[strip(node.target.object)]
				-- The Id of its `self` is the function's node.
				said[node] = type(id) == "table" and facts.class(id) or nil
			end
			-- What is put into a local gets what the type of that local says.
			for index, target in ipairs(node.type == "Assign" and node.targets or {}) do
				local id, value = strip(target).type == "Name" and declarations[strip(target)], strip(node.values[index] or target)
				if type(id) == "table" and value.type == "Function" then
					has_type(value, facts.stated(id))
				end
			end
			for _, statement in ipairs(node.type == "Annotation" and node.statements or {}) do
				local about, type = facts.says(statement)
				local func = about and made[name_of_place(about) or false]
				if func and type.kind == "function" and not calls_itself(about, func) then
					has_type(func, type, has_self[func])
				end
			end
		end)
	end
	c.said = said
	-- What the parameters of a local function get, if it is never anything but called.
	local uses, calls = {}, {}
	each(facts.chunk.body, function(node)
		if node.type == "Name" and type(declarations[node]) == "table" then
			uses[declarations[node]] = (uses[declarations[node]] or 0) + 1
		elseif node.type == "Call" and strip(node.callee).type == "Name" then
			local id = declarations[strip(node.callee)]
			if type(id) == "table" then
				calls[id] = calls[id] or {}
				table.insert(calls[id], node)
			end
		end
	end)
	-- Functions that are never anything but called, by that name: all their parameters get is known.
	local only_called = {}
	function c.is_only_called(id)
		return only_called[id] or false
	end
	for id, func in pairs(functions) do
		only_called[id] = calls[id] and #calls[id] == uses[id] and not func.vararg or nil
		if calls[id] and #calls[id] == uses[id] and not func.vararg then
			for index, param in ipairs(func.params) do
				values_of[param] = {}
				for _, call in ipairs(calls[id]) do
					put(values_of[param], call.args, index)
				end
			end
		end
	end
	each(facts.chunk.body, function(node)
		for index, target in ipairs(node.type == "Assign" and node.targets or node.type == "CompoundAssign" and { node.target } or {}) do
			local id = strip(target).type == "Name" and declarations[strip(target)]
			if type(id) == "table" and values_of[id] and not is_local[id] then
				if node.type == "Assign" then
					put(values_of[id], node.values, index)
				else
					values_of[id].is_open = true
				end
			end
		end
	end)
	for id, list in pairs(values_of) do
		local value = is_local[id] and #list == 1 and list[1].value and strip(list[1].value)
		functions[id] = value and value.type == "Function" and value or functions[id]
	end

	local function together(list)
		if list.is_open then
			return nil
		end
		local all = {}
		for _, one in ipairs(list) do
			local found = one.func and { facts.function_type(one.func) } or not one.value and { NIL }
				or one.index == 1 and (strip(one.value).type ~= "Call" and strip(one.value).type ~= "MethodCall") and c.proven(one.value)
				or (strip(one.value).type == "Call" or strip(one.value).type == "MethodCall") and c.proven_result(strip(one.value), one.index)
			if not found then
				all = nil
				break
			end
			add(all, found)
		end
		return all
	end

	-- { [Table] = type }: the instances that a literal in setmetatable makes, and all such types of this file. The literal itself has no type.
	local makes, is_own = {}, {}
	each(facts.chunk.body, function(node)
		if node.type == "Call" and #node.args == 2 and strip(node.args[1]).type == "Table" and strip(node.args[2]).type == "Name" then
			local instances = declarations[strip(node.callee)] == "setmetatable" and facts.class(declarations[strip(node.args[2])])
			if instances then
				makes[strip(node.args[1])], is_own[instances] = instances, true
			end
		end
	end)

	-- What is put into a field of this table, wherever that is. What could be another table's counts, too, if it isn't sure.
	local by_table = {}
	local function put_into(type, key)
		by_table[type] = by_table[type] or {}
		if not by_table[type][key] then
			local list = { is_open = fields[key].is_open }
			by_table[type][key] = list
			for _, one in ipairs(fields[key]) do
				local owner = facts.type(one.object or one.literal or { type = "Nil" })
				local is_other = owner and owner.kind == "table" and owner ~= type and not c.is_demanded[owner]
				if is_other and one.literal then
					local literals = type.literals or type.class and type.class.literals
					is_other = owner.declared or owner.bound or literals ~= nil or type.kind == "table" and type.instances == nil and type.class == nil
					for _, literal in ipairs(literals or {}) do
						is_other = is_other and literal ~= owner
					end
				end
				if not owner and makes[one.literal] and is_own[type] then
					is_other = makes[one.literal] ~= type
				end
				if not is_other then
					list[#list + 1] = one
				end
			end
		end
		return by_table[type][key]
	end

	-- list: what this file puts there. type: that of the place; it also has what other files and functions put there, but
	-- not what a parameter brings.
	local function with_arrived(list, type)
		if list and type then
			local all = {}
			add(all, list)
			for _, one in ipairs((shapes.members(type))) do
				local is_new = PLAIN[one.kind] and not c.is_demanded[one]
				-- A copy of a function that is in the list says less than itself.
				for _, other in ipairs(one.kind == "function" and list or {}) do
					is_new = is_new and not (other.kind == "function" and other.site and other.site == one.site)
				end
				add(all, is_new and { one } or {})
			end
			return all
		end
		return list
	end

	-- What is in a table without a stated type, by keys that aren't names.
	local function items_of(table_type)
		local list = {}
		for _, item in ipairs(made_here[table_type].items) do
			if not item.key then
				list[#list + 1] = { value = item.value, index = 1 }
			elseif strip(item.key).type ~= "String" then
				return nil
			end
		end
		for _, node in ipairs(inserts) do
			if c.called_name(node) == "table.insert" then
				writes[#writes + 1] = { object = node.args[1], value = node.args[3] or node.args[2], index = 1 }
			end
		end
		inserts = {}
		for _, write in ipairs(writes) do
			for _, one in ipairs(c.proven(write.object) or { table_type }) do
				list[#list + 1] = one == table_type and write or nil
			end
		end
		local all = with_arrived(together(list), table_type.index and table_type.index.value.get)
		for key, entry in pairs(table_type.fields) do
			all = type(key) == "number" and with_arrived(all, entry.value or entry.get) or all
		end
		return all
	end

	function c.proven_field(type, key)
		local entry = type.fields[key] or type.class and type.class.fields[key]
		return fields[key] and with_arrived(together(put_into(type, key)), entry and (entry.value or entry.get)) or nil
	end

	-- { from, to }[] by Id: where a local was tested before, so that it's neither nil nor false there. Only for those that
	-- nothing else changes until the end of that place.
	local tested = {}
	local function note(test, is_there, from, to)
		test = strip(test)
		if test.type == "Unary" and test.op == "not" then
			return note(test.operand, not is_there, from, to)
		elseif test.type == "Binary" and test.op == (is_there and "and" or "or") then
			note(test.left, is_there, from, to)
			return note(test.right, is_there, from, to)
		elseif test.type == "Binary" and (test.op == (is_there and "~=" or "==")) and strip(test.right).type == "Nil" then
			test, is_there = strip(test.left), "nil"
		end
		local id = is_there and test.type == "Name" and declarations[test]
		if type(id) == "table" and locals[id] then
			tested[id] = tested[id] or {}
			table.insert(tested[id], { from = from, to = to, is_only_nil = is_there == "nil" })
		end
	end
	local function ends(body)
		local last = body[#body]
		return last and (last.type == "Return" or last.type == "Break"
			or last.type == "CallStatement" and last.call.type == "Call" and c.called_name(last.call) == "error")
	end
	local function look(body)
		for index, node in ipairs(body) do
			if node.type == "If" then
				for at, clause in ipairs(node.clauses) do
					local block = clause.body
					if #block > 0 then
						note(clause.test, true, block[1].from, block[#block].to)
					end
					if at == 1 and #node.clauses == 1 and not node.orelse and ends(block) and body[index + 1] then
						note(clause.test, false, body[index + 1].from, body[#body].to)
					end
				end
			end
		end
	end
	local assigned_at
	local function find_tests()
		assigned_at = {}
		each(facts.chunk.body, function(node)
			if node.body and node.type ~= "Annotation" then look(node.body) end
			if node.orelse then look(node.orelse) end
			for _, clause in ipairs(node.clauses or {}) do look(clause.body) end
			if node.type == "Binary" and (node.op == "and" or node.op == "or") then
				note(node.left, node.op == "and", node.right.from, node.right.to)
			elseif node.type == "Assign" or node.type == "CompoundAssign" then
				for _, target in ipairs(node.targets or { node.target }) do
					local id = strip(target).type == "Name" and declarations[strip(target)]
					if type(id) == "table" then
						assigned_at[id] = assigned_at[id] or {}
						table.insert(assigned_at[id], target.from)
					end
				end
			end
		end)
		look(facts.chunk.body)
	end
	-- Whether a Name is not nil there: "something", or "nil" if it may be false.
	local function was_tested(node)
		if not assigned_at then
			find_tests()
		end
		local id, found = declarations[node], nil
		for _, place in ipairs(tested[id] or {}) do
			if place.from <= node.from and node.to <= place.to then
				-- A function that is made there can run later.
				local is_same = #(assigned_at[id] or {}) == 0 or not c.is_further_in(node.from, place.from)
				for _, at in ipairs(assigned_at[id] or {}) do
					-- In a function further in, which may be called there, or in that place itself
					is_same = is_same and not (place.from <= at and at <= place.to) and not c.is_further_in(at, id.from)
				end
				if is_same then
					found = (not place.is_only_nil or found == "something") and "something" or "nil"
				end
			end
		end
		return found
	end
	c.was_tested = was_tested

	-- What a parameter gets, if all the calls are known; or nil.
	local given_to = {}
	for id in pairs(only_called) do
		for _, param in ipairs(functions[id].params) do
			given_to[param] = values_of[param]
		end
	end
	function c.given_to(id)
		return given_to[id] and together(given_to[id]) or nil
	end
	-- Whether nil is surely among what a local gets.
	function c.gets_nil(id)
		for _, value in ipairs(is_local[id] and values_of[id] or given_to[id] or {}) do
			for _, one in ipairs(together({ value }) or {}) do
				if one.kind == "nil" and (value.value or locals[id].count == 0 or not is_local[id]) then
					return true
				end
			end
		end
		return false
	end

	-- What stands behind the returns of a function.
	local function returned(func, index)
		if not func or func.vararg then
			return nil
		end
		local list = {}
		each(func.body, function(one)
			if one.type == "Return" then
				put(list, one.values, index)
			end
			return one.type ~= "Function"
		end)
		local last = func.body[#func.body]
		if not last or last.type ~= "Return" then
			list[#list + 1] = { index = 1 }
		end
		return together(list)
	end

	local function called(node)
		local list
		if node.type == "MethodCall" then
			for _, one in ipairs(c.proven(node.object) or {}) do
				local entry = one.kind == "table" and (one.fields[node.method.value] or one.class and one.class.fields[node.method.value])
				list = list or entry and of_type(entry.value or entry.get)
			end
		else
			list = c.proven(node.callee)
		end
		-- Calling nil raises an error in both languages.
		list = list and without_nil(list)
		return list and #list == 1 and list[1].kind == "function" and not c.is_demanded[list[1]] and list[1] or nil
	end
	c.called_type = called

	-- { [class] = { [name] = whether it is written with ":" } }: the functions of the classes of this file
	local written
	function c.written_in(class)
		if not written then
			written = {}
			each(facts.chunk.body, function(node)
				local target = node.type == "FunctionDecl" and strip(node.target)
				local id = target and target.type == "Index" and strip(target.object).type == "Name" and declarations[strip(target.object)]
				local instances = type(id) == "table" and facts.class(id)
				if instances then
					written[instances.class] = written[instances.class] or {}
					written[instances.class][strip(target.key).value] = node.method and true or false
				end
			end)
		end
		return written[class] or {}
	end
	-- Whether object can be an instance whose class has a function of that name, which isn't there in JavaScript.
	function c.is_of_class(object, name)
		for _, one in ipairs(c.proven(object) or {}) do
			one = one.bound or one
			local class = one.kind == "table" and not one.fields[name] and one.class
			local home = class and class.file and class.file ~= facts.path and c.proof_of(class.file) or c
			if class and home.written_in(class)[name] == false then
				return true
			end
		end
		return false
	end
	-- Whether object.name is a function that has its object as `this`. All others are plain, as a method is refused as a value.
	function c.is_method(object, name)
		local found
		for _, one in ipairs(without_nil(c.proven(object) or {})) do
			one = one.bound or one
			local entry = one.kind == "table" and (one.fields[name] or one.class and one.class.fields[name])
			if not entry or c.is_demanded[one] then
				return nil
			end
			local class = one.class or one.instances and one
			local home = class and class.file and class.file ~= facts.path and c.proof_of(class.file) or c
			local is_it = entry.is_method or class and home.written_in(class)[name] or false
			if found ~= nil and found ~= is_it then
				return nil
			end
			found = is_it
		end
		return found
	end

	local result_of, new_result
	-- { [call] = { [index] = key } }
	local result_keys = {}
	function c.proven_result(node, index)
		local keys = result_keys[node] or {}
		result_keys[node] = keys
		keys[index] = keys[index] or {}
		return c.ask(keys[index], function() return new_result(node, index) end)
	end
	function new_result(node, index)
		local results = facts.results(node)
		local list
		if index == 1 then
			list = of_type(facts.type(node))
		else
			list = results and of_type(results[index])
		end
		return is_vague(list) and not (index == 1 and is_ground(facts.type(node))) and better(list, result_of(node, index)) or list
	end
	function result_of(node, index)
		-- What is called goes in a circle, so this adds nothing.
		local what = not c.called_name(node) and c.proven(node.type == "MethodCall" and node.object or node.callee)
		if what and #what == 0 then
			return {}
		end
		local func = called(node)
		local list = func and of_type(func.results[index])
		if not is_vague(list) then
			return list
		end
		local callee = node.type == "Call" and strip(node.callee)
		local id = callee and callee.type == "Name" and declarations[callee]
		local name = c.called_name(node)
		if GIVES[name] then
			return GIVES[name][index] or { NIL }
		elseif name == "setmetatable" and index == 1 then
			local class = strip(node.args[2])
			local type = class.type == "Name" and facts.class(declarations[class])
			return type and { type } or nil
		elseif functions[id] then
			return better(list, returned(functions[id], index))
		elseif func and nodes_of[func] then
			return better(list, returned(nodes_of[func], index))
		elseif func and func.site and func.site.file ~= facts.path then
			local other = c.proof_of(func.site.file)
			return better(list, other and other.returned_by(func, index))
		end
		return list
	end
	-- What a function that has this type gives.
	function c.returned_by(type, index)
		return nodes_of[type] and returned(nodes_of[type], index) or nil
	end

	local from_where, prove
	function c.proven(node)
		node = strip(node)
		return c.ask(node, function() return prove(node) end)
	end
	function prove(node)
		node = strip(node)
		local kind = node.type
		if tree.COMPARISONS[node.op] or node.op == "not" then
			return { BOOLEAN }
		elseif kind == "Unary" or kind == "Binary" and node.op ~= "and" and node.op ~= "or" then
			-- Classes with operators are refused, so these have only one meaning.
			return { node.op == ".." and STRING or NUMBER }
		elseif kind == "Call" or kind == "MethodCall" then
			return c.proven_result(node, 1)
		end
		local list = of_type(facts.type(node))
		local id = kind == "Name" and declarations[node]
		if id and (said[id] or is_vague(list) and facts.stated(id)) then
			return better(list, cases_left(from_where(node), facts.type(node)))
		end
		local is_all = is_ground(facts.type(node)) and not (kind == "Name" and looped[declarations[node]])
		return is_vague(list) and not is_all and better(list, from_where(node)) or list
	end
	-- What is found in it. key: a text or a number that is written there, or false.
	local function field_of(object, key)
		local all, objects = {}, c.proven(object)
		-- There is no field of nil: that raises an error in both languages.
		for _, one in ipairs(objects and part(objects, true) or { NIL }) do
			one = one.bound or one
			-- Of a list, no item is known to be another one than the others: what is put in later has a number that isn't.
			local is_item = type(key) == "number" and one.kind == "table" and not one.declared
			local entry = one.kind == "table" and not is_item and not c.is_demanded[one] and (one.fields[key] or one.class and one.class.fields[key])
			local found = entry and of_type(entry.value or entry.get)
			if not entry and one.kind == "table" and one.shape and one.index then
				-- What is read with any key may be missing.
				found = one.shape == "set" and { BOOLEAN } or of_type(one.index.value.get)
				found = found and { NIL, unpack(found) }
			elseif not entry and one.kind == "table" and one.declared and key then
				found = { NIL }
			end
			if is_vague(found) and made_here[one] and type(key) ~= "string" then
				local items = items_of(one)
				found = better(found, items and { NIL, unpack(items) })
			end
			if entry and is_vague(found) and not (one.declared and found) then
				local home = one.file and one.file ~= facts.path and c.proof_of(one.file) or c
				found = better(found, home.proven_field(one, key))
			end
			if not found then
				return nil
			end
			add(all, found)
		end
		return all
	end
	-- What can be in a list, a map or a set, with nil.
	function c.proven_item(node)
		return field_of(node, false)
	end
	function from_where(node, is_untested)
		local kind = node.type
		if kind == "Name" then
			local id = declarations[node]
			if type(id) ~= "table" then
				return nil
			end
			local is_there = not is_untested and was_tested(node)
			if is_there then
				local list = from_where(node, true)
				return list and (is_there == "nil" and without_nil(list) or part(list, true))
			end
			local stated = facts.stated(id) or said[id]
			if stated then
				return of_type(stated)
			elseif values_of[id] then
				return together(values_of[id])
			elseif handed[id] then
				local one, type = handed[id], nil
				if one.call and c.called_name(one.call) == "table.sort" then
					local all = {}
					for _, list in ipairs(c.proven(one.call.args[1]) or { NIL }) do
						list = list.bound or list
						local items = list.kind == "table" and list.index and of_type(list.index.value.get or list.index.value.set)
						if is_vague(items) and made_here[list] then
							items = better(items, items_of(list))
						end
						if not items then
							return nil
						end
						add(all, without_nil(items))
					end
					return all
				elseif one.call then
					local func = called(one.call)
					type = func and func.params[one.place + (one.call.type == "MethodCall" and 1 or 0)]
				else
					for _, wanted in ipairs(of_type(facts.wanted(one.table)) or {}) do
						wanted = wanted.bound or wanted
						local entry = wanted.kind == "table" and wanted.fields[one.key]
						type = entry and (entry.set or entry.get) or type
					end
				end
				local taken = type and part(of_type(type) or {}, true)
				-- What one of the calls gives says nothing about the others.
				return taken and #taken == 1 and taken[1].kind == "function" and not c.is_demanded[taken[1]] and of_type(taken[1].params[one.index]) or nil
			elseif looped[id] then
				local one = looped[id]
				local name = c.called_name(one.call)
				local all = {}
				if name ~= "pairs" and name ~= "ipairs" then
					return name == "string.gmatch" and { STRING } or nil
				elseif name == "ipairs" and one.index == 1 then
					return { NUMBER }
				end
				for _, table_type in ipairs(c.proven(one.call.args[1]) or { NIL }) do
					table_type = table_type.bound or table_type
					local entry = table_type.kind == "table" and table_type.index and (one.index == 1 and table_type.index.key or table_type.index.value)
					local found = entry and of_type(entry.get or entry.set)
					-- There is nothing in {}, so nothing comes from there.
					if one.index == 2 and is_vague(found) and made_here[table_type] then
						found = better(found, items_of(table_type))
					end
					if not found and table_type.kind ~= "nil" then
						return nil
					end
					add(all, without_nil(found or {}))
				end
				return all
			end
		elseif kind == "Index" then
			-- { Number, String } has the fields 1 and 2.
			local key = strip(node.key)
			return field_of(node.object, (key.type == "String" or key.type == "Number") and key.value or false)
		elseif kind == "Binary" then
			-- Whatever a is, a and b or c gives b, if b is something, or c.
			local first = strip(node.left)
			local of_first = node.op == "or" and first.type == "Binary" and first.op == "and" and c.proven(first.right)
			local left, right = of_first or c.proven(node.left), c.proven(node.right)
			if not left or not right then
				return nil
			end
			local all = part(left, node.op == "or")
			add(all, right)
			return all
		end
		return nil
	end
end
