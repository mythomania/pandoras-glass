-- What one file says about handing something down: what is in reach at a place, how a function is called and by whom, and what its uses are. carry.lua goes from file to file with it.
--
-- handing(meaning, world) -> M. All answers are data with bytes of the source, no nodes. file: one that meaning has open.
--   list = { open, items = { from, to }[], needs_parentheses?, brace? }: what stands between commas. brace: the byte of the "{" around it. open: the byte where something before all items goes. needs_parentheses: `f "text"`
-- M.in_reach(file, at, thing, gone) -> { text } if there is one way to get the thing at this byte; or { reason } if there are several. Else { taker, reason? }:
--   taker: the function that has to be handed it, by its first byte. reason: why no function can be
--   thing: of carry.lua. gone: { ["path:Type.field"] = true }: the fields that the change does away with, so they are no source. text: an expression, as parts: each a text or { module = name }
-- M.is_taken(file, func_from, at, name) -> the byte of what already has this name there, in a function that is to have a parameter of this name; or nil
-- M.function_at(file, from) -> { name, from, to, params = list, param_names, has_rest, is_method, signature?, body_from, is_typed, record?, reach }, or { reason }
--   signature: { from, statements = { from, to, name? }[] }: what the annotation at the top of its body says. name: of the parameter that it is about
--   record: { param, index, type_name, type_from, type_to, fields = list, field_names = { [name] = true }, names, extends = { path, name }[], others }: the parameter whose declared type only has what this function is handed
--     others: { [first byte of a parameter] = { func_from, index } }: other functions that take the same type
--   reach: how others get at the function, see M.uses
-- M.sees(file, at, name, id_from) -> whether this name is this local there
-- M.comments(file, info) -> the bytes before the parameters where a comment of the file names the function with them, as `name(first, second)`. info: of M.function_at
-- M.locals_in(file, from, to) -> { id, field?, at }[]: the locals of the code between these bytes, by their first byte. field: the one that is read of it there
-- M.local_at(file, at, name) -> the first byte of the local that this name is there, or nil
-- M.about_local(file, id) -> { name, uses = { at, field? }[], said, func_from?, index?, statement? }. uses: where code reads it. field: if only that is read of it. said: how often annotations name it
--   func_from, index: of a parameter. statement: { from, to, index, names = list, values = list, has_call }: of `local one, other = first, second` with a value for each. has_call: in its value
-- M.texts_with(file, names) -> { from, to }[]: the texts that have one of these names of a module in them, other than where it is required
-- M.uses(file, reach) -> use[]. reach: { id = first byte of a local, name } | { names = names of a symbol of meaning.lua, path }
--   use = { from, to, kind, reason? }. reason: of one that only may be meant, or of a value
--     kind "call": with call = { at, args = list, arguments, is_method }. arguments[i]: { from, to, literal?, param?, has_call, is_multiple }. has_call: whether something runs there
--       literal: { at, to, items = list, names, has_calls, is_shared } of the table that is written there or that a local has that is never another one. param: { func_from, index, is_same_type(name) }
--     "reach": it gets another name, with reach. "value": it is handed on as a value. Uses that need nothing aren't in the list
local conditions = require("annotated_lua.form.conditions")
local in_order = require("annotated_lua.in_order")
local patterns = require("annotated_lua.form.patterns")
local syntax = require("annotated_lua.syntax")
local children = syntax.children
local parent_of = conditions.parent_of

return function(meaning, world)
	local M = {}

	local function token_after(file, at)
		local ends = file.chunk.ends
		local low, high = 1, #file.chunk.kinds
		while low < high do
			local middle = math.floor((low + high) / 2)
			if ends[middle] >= at then high = middle else low = middle + 1 end
		end
		return low
	end
	-- The byte after the first "(" from here on
	local function after_parenthesis(file, at)
		local ends = file.chunk.ends
		for token = token_after(file, at), #file.chunk.kinds do
			if file.source:sub(ends[token - 1] + 1, ends[token]) == "(" then return ends[token] + 1 end
		end
		return nil
	end
	local function starts_with_parenthesis(file, at)
		local ends = file.chunk.ends
		for token = token_after(file, at), #file.chunk.kinds do
			local text = file.source:sub(ends[token - 1] + 1, ends[token])
			if text == "(" then return true end
			if not text:find("^%s*$") and text:sub(1, 2) ~= "--" then return false end
		end
		return false
	end
	local function list_of(nodes, open)
		local items = {}
		for index, one in ipairs(nodes) do items[index] = { from = one.from, to = one.to } end
		return { open = items[1] and items[1].from or open, items = items }
	end

	-- The nodes that have this byte, from the outside to the inside
	local function nodes_at(file, at)
		local list, node = { file.chunk }, file.chunk
		while node do
			local inner
			for _, field in ipairs(children[node.type]) do
				local value = node[field]
				for _, one in ipairs(value and (value.type and { value } or value) or {}) do
					if one.from <= at and at <= one.to and one.type ~= "Annotation" then inner = inner or one end
				end
			end
			list[#list + 1], node = inner, inner
		end
		return list
	end
	local function function_node(file, from)
		for _, node in ipairs(nodes_at(file, from)) do
			if node.type == "Function" and node.from == from then return node end
		end
		return nil
	end

	-- The byte after which the statements of a node stand
	local function start_of_statements(file, node)
		if node.type == "Function" then
			if node.arrow then return node.body[1].from - 1 end
			local last = node.params[#node.params]
			return (file.source:find(")", last and last.to + 1 or after_parenthesis(file, node.from), true))
		end
		local before = node.type == "If" and node.clauses[#node.clauses] or (node.type == "While" or node.type == "Clause") and node.test or node.type == "NumericFor" and (node.step or node.limit)
			or node.type == "GenericFor" and node.values[#node.values]
		return before and before.to or node.from - 1
	end

	-- visible: { id, depth }[], the last one of a name is the one that it means. later: what is only declared further down. functions: those around, from the outside. depth: how many of them are around it
	local function scope_at(file, at)
		local nodes = nodes_at(file, at)
		local visible, later, functions = {}, {}, {}
		local function add(list, id) list[#list + 1] = { id = id, depth = #functions } end
		for index, node in ipairs(nodes) do
			local inner = nodes[index + 1]
			for _, field in ipairs(children[node.type]) do
				local list, place = patterns.is_statement_list[field] and node[field], nil
				if list and (inner and inner.from > start_of_statements(file, node) or not inner and at > start_of_statements(file, node)) then
					place = #list + 1
					for each = #list, 1, -1 do if list[each].to >= at then place = each end end
				end
				if place then
					if node.type == "Function" then
						functions[#functions + 1] = node
						for _, id in ipairs(node.params) do add(visible, id) end
					elseif node.type == "NumericFor" then add(visible, node.var)
					elseif node.type == "GenericFor" then
						for _, id in ipairs(node.vars) do add(visible, id) end
					end
					for each, statement in ipairs(list) do
						if statement.type == "Local" then
							for _, id in ipairs(statement ~= inner and statement.names or {}) do add(each < place and visible or later, id) end
						elseif statement.type == "LocalFunction" and (each < place or statement == inner) then add(visible, statement.name) end
					end
				end
			end
		end
		return visible, later, functions
	end
	local function of_name(visible)
		local by_name = {}
		for _, one in ipairs(visible) do by_name[one.id.name] = one end
		return by_name
	end

	M.has_field = meaning.has_field
	local function is_yes(ask)
		return conditions.decide(function() return ask() and true or false end) == true
	end
	-- The names of the fields of this value that have the thing
	local function fields_with(node, thing, gone)
		local names = {}
		conditions.decide(function()
			names = meaning.fields_of_type(node, thing.wanted())
			return true
		end)
		local own = {}
		for name, declared in names:gmatch("([^|]*)|([^ ]*) ") do
			if (thing.is_named_type or thing.is_name[name]) and not gone[declared] then own[#own + 1] = name end
		end
		return own
	end

	function M.in_reach(file, at, thing, gone)
		local visible, later, functions = scope_at(file, at)
		local by_name = of_name(visible)
		local seen = {}
		for index = #visible, 1, -1 do
			local one = visible[index]
			if by_name[one.id.name] == one then seen[#seen + 1] = one.id end
		end
		for _, source in ipairs(thing.available) do
			local found = {}
			for _, id in ipairs(source.hole and seen or { false }) do
				if is_yes(function() return source.where({ id or nil }) end) then found[#found + 1] = source.parts(id and id.name) end
			end
			if #found == 1 then return { text = found[1] } end
			if #found > 1 then return { reason = "several things there fit " .. source.text } end
		end
		-- By its type: a local, or else a field of one
		local function is_thing(id)
			return not file.modules[id] and (thing.is_named_type or thing.is_name[id.name]) and is_yes(function() return meaning.facts.is(id, thing.wanted()) end)
		end
		local locals, fields = {}, {}
		for _, id in ipairs(seen) do
			if is_thing(id) then locals[#locals + 1] = id.name end
		end
		local function best_of(found, own_name)
			if #found < 2 then return found[1] end
			for _, name in ipairs(thing.names) do
				local only, count = nil, 0
				for _, one in ipairs(found) do if own_name(one) == name then only, count = one, count + 1 end end
				if count == 1 then return only end
			end
			return nil
		end
		local best = best_of(locals, function(one) return one end)
		if best then return { text = { best } } end
		table.sort(locals)
		if locals[1] then return { reason = ("both '%s' and '%s' are one there"):format(locals[1], locals[2]) } end
		if file.is_typed then
			for _, id in ipairs(seen) do
				if not file.modules[id] then
					for _, name in ipairs(fields_with(id, thing, gone)) do fields[#fields + 1] = id.name .. "." .. name end
				end
			end
			for index = #functions, 1, -1 do
				local parent = parent_of(functions[index])
				if parent.type == "FunctionDecl" and parent.method then
					local own
					patterns.walk(functions[index], function(node) if node.type == "Name" and file.names.declarations[node] == parent then own = own or node end end)
					for _, name in ipairs(own and fields_with(own, thing, gone) or {}) do fields[#fields + 1] = "self." .. name end
					break
				end
			end
		end
		best = best_of(fields, function(one) return one:match("[^.]*$") end)
		if best then return { text = { best } } end
		table.sort(fields)
		if fields[1] then return { reason = ("both '%s' and '%s' are one there"):format(fields[1], fields[2]) } end

		for _, one in ipairs(later) do
			if is_thing(one.id) then
				local taker = functions[one.depth + 1]
				if taker then return { taker = taker.from } end
				return { reason = ("'%s' is only made further down"):format(one.id.name) }
			end
		end
		if functions[1] then return { taker = functions[1].from } end
		return { reason = "it's needed while the file is loaded, outside of any function" }
	end

	function M.is_taken(file, func_from, at, name)
		local func = function_node(file, func_from)
		for _, id in ipairs(func.params) do if id.name == name then return id.from end end
		if at then
			local visible, _, functions = scope_at(file, at)
			local own = of_name(visible)[name]
			for depth, one in ipairs(functions) do
				if one == func and own and own.depth >= depth then return own.id.from end
			end
		end
		local taken
		patterns.walk(func, function(node)
			if node.type == "Name" and node.name == name then
				local declaration = file.names.declarations[node]
				if type(declaration) ~= "table" or declaration.from < func.from or declaration.from > func.to then taken = taken or node.from end
			end
		end)
		return taken
	end

	-- Whether this name is this local there
	function M.sees(file, at, name, id_from)
		local own = of_name((scope_at(file, at)))[name]
		return own ~= nil and own.id.from == id_from
	end

	-- All nodes that can name this: a Name, or an Index or MethodCall with it as its key
	local function named(file, name)
		if not file.by_name then
			file.by_name = {}
			patterns.walk(file.chunk, function(node)
				local own = (node.type == "Index" or node.type == "MethodCall") and (node.key or node.method) or node.type == "Name" and node
				local text = own and (own.name or own.type == "String" and own.value)
				if text then
					file.by_name[text] = file.by_name[text] or {}
					table.insert(file.by_name[text], node)
				end
			end)
		end
		return file.by_name[name] or {}
	end

	-- What ever is assigned to a local: the values, or false for one that isn't a single known value
	local function values_of(file, id)
		if not file.assigned then
			file.assigned = {}
			local function add(one, value)
				file.assigned[one] = file.assigned[one] or {}
				table.insert(file.assigned[one], value or false)
			end
			local function assign(target, value)
				local declared = target.type == "Name" and file.names.declarations[target]
				if type(declared) == "table" then add(declared, value) end
			end
			patterns.walk(file.chunk, function(node)
				if node.type == "Local" then
					for index, own in ipairs(node.names) do
						if node.values[index] or #node.values > 0 then add(own, index <= #node.values and node.values[index]) end
					end
				elseif node.type == "LocalFunction" then add(node.name, node.func)
				elseif node.type == "FunctionDecl" then assign(node.target, node.func)
				elseif node.type == "Assign" then
					for index, target in ipairs(node.targets) do assign(target, node.values[index]) end
				elseif node.type == "CompoundAssign" then assign(node.target, false) end
			end)
		end
		return file.assigned[id] or {}
	end

	local function key_of(node) return node.type == "Index" and node.key.type == "String" and node.key or nil end
	local function start_of(key) return key.to - key.from - 1 == #key.value and key.from + 1 or key.from end

	-- How others get at what this field gets
	local function reach_of_key(file, key)
		local promise = ""
		conditions.decide(function()
			promise = meaning.promised_by(key)
			return true
		end)
		if promise ~= "" then return { reason = "it is what " .. promise .. " promises, which others can have as well" } end
		local part = file.own.by_from[start_of(key)]
		if not part then return { reason = "it is in a table whose uses can't be followed" } end
		local names = {}
		for name in part.key:gmatch("[^.]+") do names[#names + 1] = name end
		local count = 0
		local symbol = meaning.symbol(file.path, names)
		for _, node in ipairs(named(file, key.value)) do
			local parent = key_of(node) and parent_of(node)
			local is_target = parent and parent.type == "FunctionDecl"
			for _, target in ipairs(parent and parent.type == "Assign" and parent.targets or {}) do is_target = is_target or target == node end
			if is_target and is_yes(function() return meaning.stands_for(node, symbol) end) then count = count + 1 end
		end
		if count > 1 then return { reason = "'" .. part.key .. "' gets more than one value" } end
		return { path = file.path, names = names }
	end
	local function reach_of_local(file, id)
		if #values_of(file, id) > 1 then return { reason = "'" .. id.name .. "' gets more than one value" } end
		return { id = id.from, name = id.name }
	end
	-- How others get at what stands at this place, or nil if the place isn't one where something gets a name
	local function reach_of_value(file, node)
		local parent = parent_of(node)
		if parent.type == "LocalFunction" then return reach_of_local(file, parent.name), parent.name.name end
		local target
		if parent.type == "FunctionDecl" then target = parent.target
		elseif parent.type == "Local" or parent.type == "Assign" then
			for index, one in ipairs(parent.values) do if one == node then target = (parent.names or parent.targets)[index] end end
		elseif parent.type == "Item" and parent.key and parent.key.type == "String" and parent.value == node then
			return reach_of_key(file, parent.key), parent.key.value
		elseif parent.type == "Return" and parent_of(parent) == file.chunk and #parent.values == 1 then
			return { path = file.path, names = {} }, file.path:match("([^/]*)%.lua$")
		end
		if not target then return nil end
		if target.type == "Id" then return reach_of_local(file, target), target.name end
		if target.type == "Name" then
			local id = file.names.declarations[target]
			if type(id) ~= "table" then return { reason = "it is a global" }, target.name end
			return reach_of_local(file, id), target.name
		end
		if key_of(target) then return reach_of_key(file, key_of(target)), key_of(target).value end
		return { reason = "it is in a table whose uses can't be followed" }, "a function"
	end

	local function annotation_statements(func)
		local first = func.body[1]
		return first and first.type == "Annotation" and first.statements or {}
	end
	-- is(x, T): x and T, if it is that
	local function read_is(statement)
		local call = statement.type == "CallStatement" and statement.call
		if call and call.type == "Call" and call.callee.type == "Name" and call.callee.name == "is" and #call.args == 2 then return call.args[1], call.args[2] end
		return nil
	end
	local function param_of(file, id)
		if not file.params then
			file.params = {}
			patterns.walk(file.chunk, function(node)
				if node.type ~= "Function" then return end
				local parent = parent_of(node)
				for index, own in ipairs(node.params) do file.params[own] = { func_from = node.from, index = index, func = node, is_method = parent and parent.type == "FunctionDecl" and parent.method } end
			end)
		end
		return file.params[id]
	end

	-- The parameter that only brings what the function is handed: its type is a record that nothing but such parameters and their literals have
	local function record_of(file, func)
		for index, id in ipairs(func.params) do
			for _, statement in ipairs(annotation_statements(func)) do
				local of, type_node = read_is(statement)
				local declared = of and file.names.declarations[of] == id and type_node.type == "Name" and file.names.declarations[type_node]
				local stated = type(declared) == "table" and declared.type == "Name" and parent_of(declared)
				local whole = stated and stated.type == "Assign" and stated.values[1]
				if whole and whole.type == "Table" and whole.items[1] and #values_of(file, id) == 0 then
					local record = { param = id.name, param_from = id.from, index = index, type_name = declared.name, type_from = stated.from, type_to = stated.to, fields = list_of(whole.items, whole.from + 1), field_names = {}, others = {} }
					record.fields.brace, record.names, record.extends = whole.from, {}, {}
					for _, item in ipairs(whole.items) do
						if not item.key or item.key.type ~= "String" then return nil end
						record.field_names[item.key.value] = true
						record.names[#record.names + 1] = item.key.value
					end
					local is_own = true
					local function look_at(node)
						if node.type ~= "Name" or node == declared or file.names.declarations[node] ~= declared then return end
						local call = parent_of(node)
						local name = call.type == "Call" and call.callee.type == "Name" and call.callee.name
						local subject = name == "is" and call.args[2] == node and file.names.declarations[call.args[1]]
						if name == "extends" and call.args[1] == node then
							local other_type = call.args[2]
							local module = other_type and other_type.type == "Index" and other_type.object.type == "Name" and file.modules[file.names.declarations[other_type.object]]
							local other_name = module and other_type.key.value or other_type and other_type.type == "Name" and other_type.name
							record.extends[#record.extends + 1] = other_name and { path = module or file.path, name = other_name } or { path = file.path, name = "" }
							return
						end
						local other = type(subject) == "table" and param_of(file, subject)
						if other and subject ~= id then record.others[subject.from] = { func_from = other.func_from, index = other.index }
						elseif subject ~= id and not (type(subject) == "table" and values_of(file, subject)[1] and values_of(file, subject)[1].type == "Table") then is_own = false end
					end
					for _, node in ipairs(named(file, declared.name)) do look_at(node) end
					if is_own then return record end
				end
			end
		end
		return nil
	end

	function M.function_at(file, from)
		local func = function_node(file, from)
		local reach, name = reach_of_value(file, func)
		if not reach then
			local parent = parent_of(func)
			local call = parent.type == "Call" and parent.callee ~= func and parent or parent.type == "MethodCall" and parent
			return { reason = "the function is handed on where it's written" .. (call and ", to '" .. file.source:sub((call.callee or call.object).from, (call.method or call.callee).to):gsub("%s+", " "):sub(1, 40) .. "'" or "") }
		end
		if func.arrow then return { reason = "'" .. name .. "' is written with '->', which has no place for the type of a parameter" } end
		local parent = parent_of(func)
		local open = after_parenthesis(file, func.from)
		local found = { name = name, from = func.from, to = func.to, params = list_of(func.params, open), param_names = {}, has_rest = func.vararg, is_typed = file.is_typed, reach = reach,
			is_method = parent.type == "FunctionDecl" and parent.method or false, body_from = func.body[1] and func.body[1].from }
		for index, id in ipairs(func.params) do found.param_names[index] = id.name end
		found.header_to = file.source:find(")", func.params[1] and func.params[#func.params].to + 1 or open, true)
		local statements = annotation_statements(func)
		if statements[1] then
			found.signature = { from = statements[1].from, statements = {} }
			for index, statement in ipairs(statements) do
				local of = read_is(statement)
				found.signature.statements[index] = { from = statement.from, to = statement.to, name = of and of.type == "Name" and of.name }
			end
		end
		found.record = file.is_typed and record_of(file, func) or nil
		return found
	end

	-- The bytes before the parameters where a comment of the file names them as the function does: `name(first, second)`
	function M.comments(file, info)
		local found, called = {}, info.name .. "(" .. table.concat(info.param_names, ", ") .. (info.has_rest and (info.param_names[1] and ", ..." or "...") or "") .. ")"
		local ends, kinds = file.chunk.ends, file.chunk.kinds
		for token = 1, #kinds do
			local kind = syntax.kind_names[kinds[token]]
			local from, to = nil, ends[token - 1]
			while kind == "comment" or kind == "long_comment" do
				from, to = file.source:find(called, to + 1, true)
				if not from or to > ends[token] then break end
				if not file.source:find("^[%w_]", from - 1) then found[#found + 1] = from + #info.name + 1 end
			end
		end
		return found
	end

	local function has_call(node)
		local found = false
		local function visit(one)
			-- What is in a function doesn't run with it.
			if found or one.type == "Function" then return end
			found = one.type == "Call" or one.type == "MethodCall"
			for _, field in ipairs(children[one.type]) do
				local value = one[field]
				for _, inner in ipairs(value and (value.type and { value } or value) or {}) do visit(inner) end
			end
		end
		visit(node)
		return found
	end
	local function argument_of(file, node)
		local own = { from = node.from, to = node.to, has_call = has_call(node), is_multiple = node.type == "Call" or node.type == "MethodCall" or node.type == "Chain" or node.type == "Vararg" }
		local whole, is_shared = node, false
		if node.type == "Name" and type(file.names.declarations[node]) == "table" then
			local id = file.names.declarations[node]
			local values = values_of(file, id)
			whole = #values == 1 and values[1] or nil
			is_shared = id.type ~= "Id" or #M.about_local(file, id.from).uses > 1
			local param = id.type == "Id" and param_of(file, id)
			if param and not values[1] then
				own.param = { func_from = param.func_from, index = param.index, id = id.from }
			end
		end
		if whole and whole.type == "Table" then
			own.literal = { at = whole.from, items = list_of(whole.items, whole.from + 1), names = {}, to = whole.to, has_calls = {}, is_shared = is_shared }
			own.literal.items.brace = whole.from
			for index, item in ipairs(whole.items) do
				own.literal.names[index], own.literal.has_calls[index] = item.key and item.key.type == "String" and item.key.value or false, has_call(item.value)
			end
		end
		return own
	end

	local function in_annotation(node)
		while node do
			if node.type == "Annotation" then return true end
			node = parent_of(node)
		end
		return false
	end
	local function field_of(node)
		local parent = parent_of(node)
		return parent.type == "Index" and parent.object == node and parent.key.type == "String" and parent.key.value or parent.type == "MethodCall" and parent.object == node and parent.method.value or nil
	end
	function M.locals_in(file, from, to)
		local found = {}
		patterns.walk(file.chunk, function(node)
			if node.type ~= "Name" or node.from < from or node.to > to then return end
			local id = file.names.declarations[node]
			if type(id) == "table" and id.type == "Id" and not in_annotation(node) then found[#found + 1] = { id = id.from, field = field_of(node), at = node.from } end
		end)
		return found
	end
	function M.local_at(file, at, name)
		local own = of_name((scope_at(file, at)))[name]
		return own and own.id.from
	end
	function M.about_local(file, id_from)
		file.about = file.about or {}
		if file.about[id_from] then return file.about[id_from] end
		local found = { uses = {}, said = 0 }
		file.about[id_from] = found
		patterns.walk(file.chunk, function(node)
			if node.type == "Name" then
				local id = file.names.declarations[node]
				if type(id) == "table" and id.from == id_from and in_annotation(node) then found.said = found.said + 1
				elseif type(id) == "table" and id.from == id_from then
					local field, parent = field_of(node), parent_of(node)
					local above = parent and parent_of(parent)
					-- A field that is set isn't only read.
					local is_set = above and (above.type == "Assign" or above.type == "FunctionDecl" or above.type == "CompoundAssign") and (above.target == parent or above.targets ~= nil and above.values ~= nil and parent.to < (above.values[1] or parent).from)
					found.uses[#found.uses + 1] = { at = node.from, field = not is_set and field or nil }
				end
			elseif node.type == "Id" and node.from == id_from then
				local parent = parent_of(node)
				found.name = node.name
				local param = param_of(file, node)
				if param then found.func_from, found.index = param.func_from, param.index
				elseif parent.type == "Local" and #parent.names == #parent.values then
					for index, one in ipairs(parent.names) do
						if one == node then found.statement = { from = parent.from, to = parent.to, index = index, names = list_of(parent.names), values = list_of(parent.values), has_call = has_call(parent.values[index]) } end
					end
				end
			end
		end)
		return found
	end

	function M.texts_with(file, names)
		local found = {}
		patterns.walk(file.chunk, function(node)
			local parent = node.type == "String" and parent_of(node)
			if not parent or parent.type == "Call" and parent.callee.type == "Name" and parent.callee.name == "require" then return end
			for _, name in ipairs(names) do
				if (" " .. node.value .. " "):find("%f[%w_.]" .. name:gsub("%p", "%%%0") .. "%f[^%w_.]") then
					found[#found + 1] = { from = node.from, to = node.to }
					return
				end
			end
		end)
		return found
	end

	-- What a use of a function is, for the node that names it; nil if it needs nothing
	local function use_of(file, node)
		local parent = parent_of(node)
		while parent and parent.type == "Paren" do node, parent = parent, parent_of(parent) end
		local use = { from = node.from, to = node.to, kind = "value" }
		local is_call = node.type == "MethodCall" or parent.type == "Call" and parent.callee == node
		if is_call then
			local call = node.type == "MethodCall" and node or parent
			local after = (call.method or call.callee).to + 1
			use.kind = "call"
			use.call = { at = call.from, is_method = node.type == "MethodCall", args = list_of(call.args, after_parenthesis(file, after)), arguments = {} }
			if not starts_with_parenthesis(file, after) then use.call.args.needs_parentheses = true end
			for index, one in ipairs(call.args) do use.call.arguments[index] = argument_of(file, one) end
			return use
		end
		local around = parent
		while around do
			if around.type == "Annotation" then
				-- As a module whose type is named, or in what is said of it
				if parent.type == "Index" or parent.type == "Local" then return nil end
				local name = parent.type == "Call" and parent.callee.type == "Name" and parent.callee.name
				if name ~= "is" and name ~= "is_function" then return nil end
				use.reason = "its type is declared apart from it, as " .. file.source:sub(parent.from, parent.to):gsub("%s+", " "):sub(1, 60)
				return use
			end
			around = around.type ~= "Chunk" and parent_of(around) or nil
		end
		if parent.type == "Index" and parent.object == node or parent.type == "MethodCall" and parent.object == node then return nil end
		if (parent.type == "Assign" or parent.type == "FunctionDecl") and parent.values == nil then return nil end
		for _, target in ipairs(parent.type == "Assign" and parent.targets or {}) do if target == node then return nil end end
		if parent.type == "Binary" and (parent.op == "==" or parent.op == "~=" or parent.op == "and" and parent.left == node) or parent.type == "Unary" and parent.op == "not"
			or parent.type == "Clause" or parent.type == "Ternary" and parent.test == node then return nil end
		local reach = reach_of_value(file, node)
		if reach then
			if reach.reason then use.reason = reach.reason else use.kind, use.reach = "reach", reach end
			return use
		end
		local call = parent.type == "Call" and parent or parent.type == "MethodCall" and parent
		use.reason = "it is handed on as a value" .. (call and " to '" .. file.source:sub((call.callee or call.object).from, (call.method or call.callee).to):gsub("%s+", " "):sub(1, 40) .. "'" or "")
		return use
	end

	function M.uses(file, reach)
		local uses = {}
		local function add(node, why)
			local use = use_of(file, node)
			if not use then return end
			if why then use.kind, use.reason = "perhaps", why end
			uses[#uses + 1] = use
		end
		if reach.id then
			for _, node in ipairs(named(file, reach.name)) do
				local id = node.type == "Name" and file.names.declarations[node]
				if type(id) == "table" and id.from == reach.id then add(node) end
			end
			return uses
		end
		local symbol = meaning.symbol(reach.path, reach.names)
		local names = meaning.names_of(symbol)
		for name in in_order(names) do
			for _, node in ipairs(named(file, name)) do
				local does, why = conditions.decide(function() return meaning.stands_for(node, symbol) end)
				if does == nil and conditions.decide(function() return meaning.may_be_function(node) end) == false then does = false end
				if does ~= false then add(node, does == nil and why or nil) end
			end
		end
		if #reach.names == 0 then
			for _, one in ipairs(file.names.requires) do
				if one.file == reach.path and one.level == 0 then
					local parent = parent_of(one.call)
					-- As the value of a local, its uses are those of the local.
					local is_named = false
					if parent.type == "Local" then
						for index, value in ipairs(parent.values) do is_named = is_named or value == one.call and file.modules[parent.names[index]] ~= nil end
					end
					if not is_named then add(one.call) end
				end
			end
		end
		return uses
	end

	return M
end
