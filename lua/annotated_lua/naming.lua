-- Which name in a source stands for what: where it is made, by the names of names.lua and, for fields, by the types of the checker.
--
-- naming(path, chunk, names, about) -> naming. names: the result of names.lua. about: { facts?, file_of, parts_of(path), still?, library? }. library: { path, places = { ["string.rep"] = { from, to }[] } }:
--   where lua_library.lua declares what every file finds. facts: of facts.lua, of a file that was
--   checked: facts: of facts.lua. file_of: of the checker. parts_of(path) -> the parts of a file that it requires, or nil if it can't be parsed.
--   Without facts, fields are only known of what a file that is required returns
--   about.still: of still_true.lua, if the source was changed since then to one that can't be parsed. Then only what is still true is said, of names that are
--     outside of the changed lines, and with places in this file as they were
--   naming.list() -> all names in it: a list of occurrences, sorted. naming.at(byte) -> the one that has this byte or ends before it, or nil; bytes count from 1
--   occurrence = { from, to, kind, name, node, above, in_annotation, table? }. from, to: bytes, counted from 1, without quotes. above: the node that has it. table: the Table of an Item
--     kind: "local": of a local, a parameter or `self`; "type": of a type; "field"; "file": the text that `require` is called with;
--       "global": of what the file finds there, and of the words of annotations
--   naming.origins(occurrence) -> where it is made: { path, from, to, declaration? }[], more than one if it can be one of several, none if that isn't known.
--     declaration: the Id of a local of this file
--   naming.type(occurrence) -> its type, one of types.lua, or nil. Of a function that is defined there or that a field has, that one. With about.still, it is
--     the declared one, which is only still true if it also was the type at this place
--   naming.parts -> parts: those that others find by their names, as far as the source alone tells:
--     by_from: { [first byte] = part }. part = { from, to, key, is_only, whole_from?, whole_to? }. key: what it is called. is_only: no other part has this
--       key. whole_from, whole_to: of all that an annotation says about it
--     returned: { [name] = part }: the fields of the table that the file returns. types: { [name] = part }: those that others can name
--     records: { [first byte of a Table in an annotation] = { node, parts = { [name] = part } } }. classes: { [name] = { [field] = part[] } }
--     same_members: { [first byte] = part }: for a member of an interface that is declared as that of another one, `A.f = B.f`, the part of that one
local children = require("annotated_lua.syntax").children
local read_interfaces = require("annotated_lua.declared_interfaces")

-- The bytes of a name in a source, without quotes.
local function range_of(node)
	if node.type == "String" and node.to - node.from - 1 == #node.value then
		return node.from + 1, node.to - 1
	end
	return node.from, node.to
end

-- The key of an Index, a MethodCall or an Item, if it is written as a text.
local function key_node(node)
	local key = node.key or node.method
	return type(key) == "table" and key.type == "String" and key or nil
end

local function read_parts(chunk, names)
	local declarations = names.declarations
	local parts = { by_from = {}, returned = {}, types = {}, records = {}, classes = {}, same_members = {} }
	local count = {}
	local function add(node, key)
		local from, to = range_of(node)
		local part = parts.by_from[from]
		if not part then
			part = { from = from, to = to, key = key }
			parts.by_from[from] = part
			count[key] = (count[key] or 0) + 1
		end
		return part
	end
	local last = chunk.body[#chunk.body]
	for index = #chunk.body, 1, -1 do
		if chunk.body[index].type ~= "Annotation" then
			last = chunk.body[index]
			break
		end
	end
	local value = last and last.type == "Return" and #last.values == 1 and last.values[1]
	local returned = value and value.type == "Name" and declarations[value]
	-- twice[table][name]: more than one place makes it, so which one is meant isn't known.
	local tables, own_types = {}, {}
	-- is_class[Id of a local]: C.__index = C. fields_of[Id] = { [name] = String node[] }: `self.x =`, and what setmetatable gets
	local is_class, instance, methods = {}, {}, {}
	local function add_field(into, id, key, kind)
		into[id] = into[id] or {}
		local list = into[id][key.value] or {}
		into[id][key.value], list[#list + 1] = list, { node = key, kind = kind }
	end

	-- name: how the type is called that a Table in an annotation belongs to
	local function read_record(node, name)
		local record = { node = node, parts = {} }
		parts.records[node.from] = record
		for _, item in ipairs(node.items) do
			local key = not item.same_as and key_node(item)
			if key then
				local own = add(key, name .. "." .. key.value)
				own.whole_from, own.whole_to = item.from, item.to
				record.parts[key.value] = record.parts[key.value] or own
			end
		end
	end
	local function read_type(node, name)
		local inner = name
		if node.type == "Table" then
			read_record(node, name)
		end
		for _, field in ipairs(children[node.type]) do
			local child = node[field]
			for _, one in ipairs(child and (child.type and { child } or child) or {}) do
				local key = one.type == "Item" and key_node(one)
				read_type(one, key and name .. "." .. key.value or inner)
			end
		end
	end

	local function define(target)
		local key = target.type == "Index" and key_node(target)
		local object = key and target.object
		local id = object and object.type == "Name" and declarations[object]
		if type(id) ~= "table" then
			return
		elseif id.type == "FunctionDecl" then
			-- `self.x = ` in `function C:f()`
			local class = id.target.object
			local own = class and class.type == "Name" and declarations[class]
			if type(own) == "table" then
				add_field(instance, own, key, "set")
			end
		else
			add_field(methods, id, key, "field")
		end
	end
	-- Those to visit, the last first: a node, or a list of nodes
	local nodes, in_annotation, top = { chunk }, { false }, 1
	while top > 0 do
		local node, is_annotation = nodes[top], in_annotation[top]
		nodes[top] = nil
		top = top - 1
		local kind = node.type
		if kind == "Annotation" then
			is_annotation = true
			for _, statement in ipairs(node.statements) do
				local target = statement.type == "Assign" and statement.targets[1] or statement.type == "FunctionDecl" and statement.target
				if target and target.type == "Name" and declarations[target] == target then
					local own = add(target, ":" .. target.name)
					own.whole_from, own.whole_to = statement.from, statement.to
					parts.types[target.name] = parts.types[target.name] or own
					if statement.type == "Assign" then
						read_type(statement.values[1], target.name)
					else
						read_type(statement.func, target.name)
					end
				end
			end
		elseif is_annotation then
		elseif kind == "Local" then
			for index, id in ipairs(node.names) do
				local own = node.values[index]
				if own and own.type == "Table" then
					tables[id] = own
					own_types[id.name] = own_types[id.name] == nil and id or false
				end
			end
		elseif kind == "FunctionDecl" then
			define(node.target)
		elseif kind == "Assign" then
			for index, target in ipairs(node.targets) do
				local given = node.values[index]
				local key = target.type == "Index" and key_node(target)
				local id = key and target.object.type == "Name" and declarations[target.object]
				if key and key.value == "__index" and given and given.type == "Name" and type(id) == "table" and declarations[given] == id then
					is_class[id] = true
				else
					define(target)
				end
			end
		elseif kind == "Call" and declarations[node.callee] == "setmetatable" and #node.args == 2 and node.args[1].type == "Table" and node.args[2].type == "Name" then
			local id = declarations[node.args[2]]
			for _, item in ipairs(node.args[1].items) do
				if type(id) == "table" and key_node(item) then
					add_field(instance, id, key_node(item), "made")
				end
			end
		end
		for _, field in ipairs(children[kind]) do
			local child = node[field]
			if child and child.type then
				top = top + 1
				nodes[top], in_annotation[top] = child, is_annotation
			else
				for index = 1, child and #child or 0 do
					top = top + 1
					nodes[top], in_annotation[top] = child[index], is_annotation
				end
			end
		end
	end

	local function by_place(list)
		table.sort(list, function(a, b) return a.node.from < b.node.from end)
		return list
	end
	if value and value.type == "Table" then
		for _, item in ipairs(value.items) do
			local key = key_node(item)
			if key then
				local own = add(key, "." .. key.value)
				parts.returned[key.value] = parts.returned[key.value] == nil and own or false
			end
		end
	elseif type(returned) == "table" then
		for _, item in ipairs(tables[returned] and tables[returned].items or {}) do
			local key = key_node(item)
			if key then
				parts.returned[key.value] = add(key, "." .. key.value)
			end
		end
		for name, list in pairs(methods[returned] or {}) do
			parts.returned[name] = parts.returned[name] or add(by_place(list)[1].node, "." .. name)
		end
	end
	local interfaces = read_interfaces(chunk, declarations).tables
	for id, type_node in pairs(interfaces) do
		parts.types[id.name] = add(id, ":" .. id.name)
		read_type(type_node, id.name)
	end
	for _, type_node in pairs(interfaces) do
		for _, item in ipairs(type_node.items) do
			local first_item = item
			while first_item.same_as do first_item = first_item.same_as end
			if first_item ~= item then
				local part = parts.by_from[range_of(first_item.key)]
				parts.records[type_node.from].parts[item.key.value], parts.same_members[range_of(item.key)] = part, part
			end
		end
	end
	for name, id in pairs(own_types) do
		if id then
			local own = add(id, ":" .. name)
			if parts.types[name] == nil then
				parts.types[name] = own
			end
		end
	end
	for id in pairs(is_class) do
		local class = {}
		-- Two classes of one name aren't told apart by it.
		parts.classes[id.name] = parts.classes[id.name] == nil and class or {}
		for name, list in pairs(instance[id] or {}) do
			local found, has_made = {}, false
			for _, one in ipairs(by_place(list)) do
				has_made = has_made or one.kind == "made"
			end
			for _, one in ipairs(list) do
				if one.kind == "made" or not has_made and #found == 0 then
					found[#found + 1] = add(one.node, id.name .. "." .. name)
				end
			end
			class[name] = found
		end
		for name, list in pairs(methods[id] or {}) do
			class[name] = class[name] or { add(by_place(list)[1].node, id.name .. "." .. name) }
		end
	end
	for _, part in pairs(parts.by_from) do
		part.is_only = count[part.key] == 1
	end
	return parts, interfaces
end

-- What a source says by itself, in one walk: list: the occurrences. modules[Id] = path: the locals that stand for a file.
-- functions[Id, or the String of a key] = Function: what is defined under that name; named: the other way. params[Id] = { func, index } of a Function
-- statements: those of all annotations
local function read_tree(chunk, names)
	local declarations = names.declarations
	local list, modules, functions, params, is_required, statements = {}, {}, {}, {}, {}, {}
	for _, one in ipairs(names.requires) do
		is_required[one.call] = one.file
	end
	local nodes, aboves, annotated, tables, top = { chunk }, {}, { false }, {}, 1
	while top > 0 do
		local node, above, in_annotation, whole = nodes[top], aboves[top], annotated[top], tables[top]
		nodes[top], aboves[top], tables[top] = nil, nil, nil
		top = top - 1
		local kind = node.type
		in_annotation = in_annotation or kind == "Annotation"
		local function add(occurrence_kind, name, own, own_above)
			local from, to = range_of(own)
			list[#list + 1] = { from = from, to = to, kind = occurrence_kind, name = name, node = own, above = own_above, in_annotation = in_annotation, table = whole }
		end
		if kind == "Id" then
			add("local", node.name, node, above)
		elseif kind == "Name" then
			local declaration = declarations[node]
			add(type(declaration) ~= "table" and "global" or declaration.type == "Name" and "type" or "local", node.name, node, above)
		elseif kind == "Index" or kind == "MethodCall" or kind == "Item" then
			local key = key_node(node)
			if key then
				add("field", key.value, key, node)
			end
		elseif is_required[node] and node.args[1] and node.args[1].type == "String" then
			add("file", node.args[1].value, node.args[1], node)
		end
		if kind == "Local" and #node.names == #node.values then
			for index, id in ipairs(node.names) do
				modules[id] = is_required[node.values[index]]
			end
		end
		if kind == "Annotation" then
			for _, statement in ipairs(node.statements) do
				statements[#statements + 1] = statement
			end
		elseif not in_annotation then
			if kind == "Local" then
				for index, id in ipairs(node.names) do
					functions[id] = node.values[index] and node.values[index].type == "Function" and node.values[index] or nil
				end
			elseif kind == "LocalFunction" then
				functions[node.name] = node.func
			elseif kind == "FunctionDecl" then
				functions[key_node(node.target) or declarations[node.target] or node] = node.func
			elseif kind == "Assign" and #node.targets == #node.values then
				for index, target in ipairs(node.targets) do
					local key = key_node(target)
					if key and node.values[index].type == "Function" then
						functions[key] = node.values[index]
					end
				end
			elseif kind == "Item" and key_node(node) and node.value.type == "Function" then
				functions[key_node(node)] = node.value
			elseif kind == "Function" then
				local is_method = above and above.type == "FunctionDecl" and above.method
				for index, id in ipairs(node.params) do
					params[id] = { func = node, index = index + (is_method and 1 or 0) }
				end
			end
		end
		for _, field in ipairs(children[kind]) do
			local child = node[field]
			for _, one in ipairs(child and (child.type and { child } or child) or {}) do
				top = top + 1
				nodes[top], aboves[top], annotated[top], tables[top] = one, node, in_annotation, one.type == "Item" and node or nil
			end
		end
	end
	table.sort(list, function(a, b) return a.from < b.from end)
	local named = {}
	for name, func in pairs(functions) do
		named[func] = name
	end
	return { list = list, modules = modules, functions = functions, params = params, is_required = is_required, statements = statements, named = named }
end

return function(path, chunk, names, about)
	local declarations, facts, still = names.declarations, about.facts, about.still
	local naming, interface_tables = {}, nil
	naming.parts, interface_tables = read_parts(chunk, names)
	local tree, by_node
	local function read()
		if not tree then
			tree, by_node = read_tree(chunk, names), {}
			for _, one in ipairs(tree.list) do
				by_node[one.node] = one
			end
			-- What `is_function` or the top of a function says of the fields of a local: stated[Id][name] = type
			tree.stated = {}
			for _, one in ipairs(facts and tree.list or {}) do
				local type = tree.functions[one.node] and facts.signed(tree.functions[one.node])
				local id = type and one.above.type == "Index" and one.above.object.type == "Name" and declarations[one.above.object]
				if id then
					tree.stated[id] = tree.stated[id] or {}
					tree.stated[id][one.name] = type
				end
			end
			for _, statement in ipairs(facts and tree.statements or {}) do
				local of, type = facts.says(statement)
				local key = of and of.type == "Index" and key_node(of)
				local id = key and of.object.type == "Name" and declarations[of.object]
				if id and statement.call.callee.name == "is_function" then
					tree.stated[id] = tree.stated[id] or {}
					tree.stated[id][key.value] = type
				end
			end
		end
		return tree
	end

	function naming.list()
		return read().list
	end
	function naming.at(byte)
		local list = read().list
		local low, high = 1, #list
		while low < high do
			local middle = math.ceil((low + high) / 2)
			if list[middle].from <= byte then
				low = middle
			else
				high = middle - 1
			end
		end
		-- Behind the last byte of a name is still at the name, unless another one begins there.
		for index = low, math.max(1, low - 1), -1 do
			local found = list[index]
			if found and found.from <= byte and byte <= found.to + 1 then
				return found
			end
		end
		return nil
	end

	local function parts_of(other)
		if other == path then
			return naming.parts
		end
		return about.parts_of(other)
	end

	-- Calls visit(table) for each table with fields that a value of this type can be.
	local function each_table(whole, visit)
		local seen, left = {}, { whole }
		while #left > 0 do
			local one = table.remove(left)
			if not seen[one] then
				seen[one] = true
				local kind = one.kind
				if kind == "var" then
					for _, bound in ipairs(#one.lower > 0 and one.lower or one.upper) do
						left[#left + 1] = bound
					end
				elseif kind == "union" then
					for _, member in ipairs(one.members) do
						left[#left + 1] = member
					end
				elseif kind == "poly" then
					left[#left + 1] = one.body
				elseif kind == "table" then
					visit(one.open and one.bound or one)
				end
			end
		end
	end

	-- The entry of a field, and the table that it is in: of an instance, that can be the class.
	local function entry_of(whole, key)
		if whole.fields and whole.fields[key] then
			return whole.fields[key], whole
		elseif whole.class and whole.class.fields[key] then
			return whole.class.fields[key], whole.class
		end
	end

	-- Calls add(path, part) for each place where a field of a table is made, as far as that is known.
	local function each_origin(whole, key, add)
		local entry, owner = entry_of(whole, key)
		if not entry then
			return
		elseif owner.declared then
			local node = (owner.args and owner.constructor and owner.constructor.body or owner).node
			local file = node and about.file_of(node)
			local parts = node and parts_of(file or path)
			local record = parts and parts.records[node.from]
			-- Without a file it is of this one, or of one that was kept whole, as it is in a circle.
			if record and record.parts[key] and (file or record.node == node) then
				add(file or path, record.parts[key])
			end
			return
		end
		local class_name = owner.class and owner.name or owner.class_name
		if class_name then
			-- What a class of this file has, any line of it can change.
			local parts = owner.file and not (still and owner.file == path) and parts_of(owner.file)
			for _, part in ipairs(parts and parts.classes[class_name] and parts.classes[class_name][key] or {}) do
				add(owner.file, part)
			end
			return
		end
		local at = entry.set_at
		local node = at and (at.target_node or at.node)
		local own_key = node and key_node(node)
		local file = own_key and about.file_of(own_key)
		if own_key and own_key.value == key and (file or by_node[own_key] and not still) then
			local from, to = range_of(own_key)
			add(file or path, { from = from, to = to })
		end
	end

	-- After a change that can't be parsed: whether a name of it, a Name or an Id, still leads to the same declaration, which is still what it was.
	local function is_same(node)
		local declaration = declarations[node]
		if node.type == "Id" then
			return still.place_now(node.from) ~= nil
		elseif type(declaration) ~= "table" then
			return false
		elseif declaration.type == "Name" then
			return still.is_same_type(node.name, node.from) and still.place_now(declaration.from) ~= nil
		end
		return still.is_same_name(node.name, node.from) and still.place_now(declaration.from) ~= nil
	end
	-- Whether all types that annotations state are the same, which can name any type of the file.
	local are_same_types
	local function has_same_types()
		if are_same_types == nil then
			are_same_types = still.has_same_annotations
			for _, one in ipairs(naming.list()) do
				-- A local in an annotation is a class or a file whose types are named, unless the annotation is about it.
				local above = one.above
				local is_subject = one.kind == "local" and (above.type == "Call" and above.args[1] == one.node or above.type == "Index" and not tree.modules[declarations[one.node]])
				if one.in_annotation and (one.kind == "type" or one.kind == "local") and not is_subject then
					-- That a local is a class is what the code says, such as `C.__index = C`.
					local is_class = one.kind == "local" and not tree.modules[declarations[one.node]]
					are_same_types = are_same_types and is_same(one.node) and not (is_class and still.has(one.name))
				end
			end
		end
		return are_same_types
	end
	-- What the signature of its function says of a parameter, or nil. is_known?(node): whether what a name leads to counts
	local function stated_param(id, is_known)
		local param = tree.params[id]
		local name = param and tree.named[param.func]
		local func
		if name and name.type == "Id" then
			func = facts.stated(name)
		elseif name and name.type == "String" and by_node[name].above.type == "Index" then
			local object = by_node[name].above.object
			local stated = object.type == "Name" and tree.stated[declarations[object]]
			func = stated and (not is_known or is_known(object)) and stated[name.value]
		end
		func = func and func.kind == "poly" and func.body or func
		return func and func.kind == "function" and func.params[param.index] or nil
	end
	-- What annotations and other files alone say of an expression, whatever the rest of this file does with it, or nil.
	local function sure_type(node)
		if node.type == "Index" then
			local key = key_node(node)
			local id = key and node.object.type == "Name" and declarations[node.object]
			if not key or still.may_assign(key.value) then
				return nil
			elseif tree.stated[id] then
				return is_same(node.object) and has_same_types() and tree.stated[id][key.value] or nil
			end
			local whole = sure_type(node.object)
			local found, count = nil, 0
			if whole then
				each_table(whole, function(one)
					local entry, owner = entry_of(one, key.value)
					local is_sure = entry and (owner.declared or owner.file and owner.file ~= path or tree.modules[id])
					found, count = is_sure and (entry.stated or entry.value or entry.get) or nil, count + 1
				end)
			end
			return count == 1 and found or nil
		elseif node.type ~= "Name" and node.type ~= "Id" or not is_same(node) then
			return nil
		end
		local id = node.type == "Id" and node or declarations[node]
		if id.type ~= "Id" or still.may_assign(id.name) then
			return nil
		elseif tree.modules[id] then
			return node.type == "Name" and facts.type(node) or facts.held(id)[1]
		elseif not has_same_types() then
			return nil
		elseif facts.stated(id) then
			return facts.stated(id)
		end
		return stated_param(id, is_same)
	end
	-- The same at its place, where a test or an assignment before it can say more, or nil if that isn't sure.
	local FIXED = { prim = true, table = true, ["function"] = true, param = true }
	local function sure_type_at(node)
		local found, root = sure_type(node), node
		while root.type == "Index" do
			if still.has(key_node(root).value) then
				return nil
			end
			root = root.object
		end
		local id = root.type == "Id" and root or declarations[root]
		if not found or still.has(root.name) then
			return nil
		end
		return (FIXED[found.kind] or still.is_apart(node.from, id.from)) and found or nil
	end

	-- The tables that a "field" is one of.
	local function each_owner(occurrence, visit)
		local above = occurrence.above
		if not facts or above.type == "Item" and (occurrence.in_annotation or still) then
			return
		end
		local whole
		if above.type == "Item" then
			whole = facts.type(occurrence.table) or facts.wanted(occurrence.table)
		elseif still then
			whole = sure_type(above.object)
		else
			whole = facts.type(above.object)
		end
		if whole then
			each_table(whole, visit)
		end
	end

	function naming.origins(occurrence)
		read()
		local found, seen = {}, {}
		local function add(file, part)
			local file_parts = parts_of(file)
			part = file_parts and file_parts.same_members[part.from] or part
			local key = file .. " " .. part.from
			if not seen[key] then
				seen[key] = true
				found[#found + 1] = { path = file, from = part.from, to = part.to }
			end
		end
		local node, above, kind = occurrence.node, occurrence.above, occurrence.kind
		local function add_of_library(name)
			for _, place in ipairs(about.library and about.library.places[name] or {}) do
				add(about.library.path, place)
			end
		end
		if kind == "global" then
			add_of_library(declarations[node])
		elseif kind == "local" or kind == "type" then
			local declaration = node.type == "Id" and node or declarations[node]
			if still and not is_same(node) then
				return found
			elseif declaration.type == "FunctionDecl" then
				-- `self`: of what the method is for
				declaration = declarations[declaration.target.object]
				if type(declaration) ~= "table" or declaration.type ~= "Id" or still and not still.place_now(declaration.from) then
					return found
				end
				add(path, declaration)
			else
				add(path, declaration)
				found[1].declaration = declaration.type == "Id" and declaration or nil
			end
		elseif kind == "file" then
			add(tree.is_required[above], { from = 1, to = 0 })
		elseif kind == "field" and above.type == "Item" then
			each_owner(occurrence, function(whole)
				if whole.declared then
					each_origin(whole, occurrence.name, add)
				end
			end)
			if #found == 0 and not (still and not occurrence.in_annotation) then
				add(path, occurrence)
			end
		elseif kind == "field" then
			local module = above.object.type == "Name" and tree.modules[declarations[above.object]]
			if module and still and (not is_same(above.object) or still.may_assign(above.object.name)) then
				return found
			elseif module then
				local parts = parts_of(module)
				local part = parts and parts[occurrence.in_annotation and "types" or "returned"][occurrence.name]
				if part then
					add(module, part)
				end
			end
			local global = above.object.type == "Name" and declarations[above.object]
			-- A member of an interface of this file, also where it is declared, as no expression there has a type.
			local interface_table = type(global) == "table" and interface_tables[global]
			local member = interface_table and not (still and not is_same(above.object)) and naming.parts.records[interface_table.from].parts[occurrence.name]
			if member then add(path, member) end
			if type(global) == "string" then
				add_of_library(global .. "." .. occurrence.name)
			end
			if #found == 0 then
				each_owner(occurrence, function(whole)
					if whole.library then
						add_of_library(whole.library .. "." .. occurrence.name)
					else
						each_origin(whole, occurrence.name, add)
					end
				end)
			end
		end
		table.sort(found, function(a, b)
			if a.path ~= b.path then
				return a.path < b.path
			end
			return a.from < b.from
		end)
		return found
	end

	function naming.type(occurrence)
		read()
		if not facts then
			return nil
		end
		local node, kind = occurrence.node, occurrence.kind
		if still then
			if occurrence.in_annotation and kind ~= "local" or kind ~= "local" and kind ~= "field" or kind == "field" and occurrence.above.type ~= "Index" then
				return nil
			end
			return sure_type_at(kind == "field" and occurrence.above or node)
		end
		local function of_function(func)
			return func and facts.function_type(func)
		end
		if kind == "local" and node.type == "Id" then
			local param = tree.params[node]
			local func = param and facts.function_type(param.func)
			return facts.stated(node) or of_function(tree.functions[node]) or stated_param(node) or func and func.params[param.index] or facts.held(node)[1]
		elseif kind == "local" then
			local id = declarations[node]
			-- A function that is defined there has its type once it's checked, wherever it is named.
			return facts.type(node) or id.type == "Id" and (facts.stated(id) or of_function(tree.functions[id])) or nil
		elseif kind == "field" and not occurrence.in_annotation then
			local above = occurrence.above
			if above.type == "Index" and facts.type(above) then
				return facts.type(above)
			end
			local found, count = nil, 0
			each_owner(occurrence, function(whole)
				local entry = entry_of(whole, occurrence.name)
				found, count = entry and (entry.stated or not tree.functions[node] and (entry.value or entry.get)), count + 1
			end)
			return count == 1 and found or of_function(tree.functions[node])
		elseif kind == "global" and not occurrence.in_annotation then
			return facts.type(node)
		end
		return nil
	end

	-- Its Function, for a name that defines one
	function naming.function_of(occurrence)
		return read().functions[occurrence.node]
	end

	return naming
end
