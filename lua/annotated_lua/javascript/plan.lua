-- What the parts of a file become: exports, classes and their constructors, private methods. It depends on that file alone, so
-- whoever requires it knows how its things are called, whether it is compiled along or not.
--
-- plan(facts, refuse) -> plan
--   refuse(node, message, help)
--   module: the Id of the table that the file returns; or value: the node of what else it returns
--   exports: { [name] = { kind = "function" or "value" or "same", node, id? } }. same: of a local, or of a class
--   classes: { [Id] = class }. class = { id, name, methods = node[], sites = Call[], maker? }
--   maker = { func, node, literal, at, variable? }: the function that only makes an object of the class. at: the statement with
--     the literal; variable: the local that holds the object after it
--   makers: { [name] = class } of exports, maker_of: { [Id] = class } of locals
--   private: { [Id] = class }: functions that take `self` and are only ever called: `local function go(self, index)`
--   done: { [statement] = true }: those that are part of something else
--   uses: { [Id] = Name[] }: where each local is read
--   interface_member_symbol_keys: { [Id] = { [member name] = text } }: for each local that holds an interface declared as code (docs/types.md, "Interfaces"), the key of
--     the symbol that stands for each member in JavaScript. A member that is declared as that of another interface, `B.f = A.f`, has the key of that one
--   interface_member_statements: { [statement] = true }: those that declare the members; they are in `done`, too
--   exported_interfaces: { [name] = Id }: the fields of what the file returns that are interfaces. JavaScript has no export for them
local paths = require("annotated_lua.javascript.paths")
local read_interfaces = require("annotated_lua.declared_interfaces")
local shapes = require("annotated_lua.javascript.shapes")
local tree = require("annotated_lua.javascript.tree")
local strip, each = tree.strip, tree.each

-- M.a, M.b = 1, 2 as two statements. That's the same: both are only set here, so neither value can read the other field.
local function split(body)
	for index = #body, 1, -1 do
		local node = body[index]
		local count = node.type == "Assign" and #node.values == #node.targets and #node.targets or 1
		local is_good = count > 1
		for _, target in ipairs(node.targets or {}) do
			is_good = is_good and target.type == "Index" and target.object.type == "Name" and strip(target.key).type == "String"
		end
		if is_good then
			table.remove(body, index)
			for at = count, 1, -1 do
				table.insert(body, index, { type = "Assign", targets = { node.targets[at] }, values = { node.values[at] },
					from = at == 1 and node.from or node.to, to = node.to })
			end
		end
	end
end

return function(facts, refuse)
	local declarations, body = facts.declarations, facts.chunk.body
	split(body)
	local plan = { exports = {}, classes = {}, makers = {}, maker_of = {}, private = {}, done = {}, uses = {},
		interface_member_symbol_keys = {}, interface_member_statements = {}, exported_interfaces = {} }

	local interfaces = read_interfaces(facts.chunk, declarations)
	for id in pairs(interfaces.tables) do plan.interface_member_symbol_keys[id] = {} end
	local lua_module_name = paths.output(facts.path):gsub("%.js$", ""):gsub("/", ".")
	for _, node in ipairs(body) do
		if interfaces.member_statements[node] then
			local target = node.type == "FunctionDecl" and node.target or node.targets[1]
			local name = target.key.value
			local value = node.values and strip(node.values[1])
			local original_interface_member_keys = value and value.type == "Index" and plan.interface_member_symbol_keys[declarations[value.object]]
			plan.interface_member_symbol_keys[declarations[target.object]][name] = original_interface_member_keys and original_interface_member_keys[strip(value.key).value]
				or lua_module_name .. "." .. target.object.name .. "." .. name
			plan.interface_member_statements[node], plan.done[node] = true, true
		end
	end

	local called = {}
	each(body, function(node)
		if node.type == "Name" and type(declarations[node]) == "table" then
			local list = plan.uses[declarations[node]] or {}
			plan.uses[declarations[node]] = list
			list[#list + 1] = node
		elseif node.type == "Call" then
			called[strip(node.callee)] = node
		end
	end)

	local last
	for _, node in ipairs(body) do
		last = node.type ~= "Annotation" and node or last
	end
	if last and last.type == "Return" and #last.values == 1 then
		local value = strip(last.values[1])
		if value.type == "Name" and plan.interface_member_symbol_keys[declarations[value]] then
			refuse(value, "interface_used_as_value")
		elseif value.type == "Name" and type(declarations[value]) == "table" and not facts.modules[declarations[value]] then
			plan.module = declarations[value]
			for _, node in ipairs(body) do
				if node.type == "LocalFunction" and node.name == plan.module then
					refuse(value, "module_function")
				end
			end
		elseif value.type == "Table" or value.type == "Function" or value.type == "Call" then
			plan.value = value
			for _, item in ipairs(value.type == "Table" and value.items or {}) do
				local given = strip(item.value)
				local id = given.type == "Name" and declarations[given]
				if item.key and strip(item.key).type == "String" and plan.interface_member_symbol_keys[id] then
					plan.exported_interfaces[strip(item.key).value] = id
				end
			end
		else
			refuse(value, "module_result")
		end
		plan.done[last] = true
	elseif last then
		refuse(last, "module_result")
	end

	for _, node in ipairs(body) do
		local target = node.type == "Assign" and #node.targets == 1 and node.targets[1]
		if target and target.type == "Index" and target.object.type == "Name" and target.key.value == "__index" then
			local id = declarations[target.object]
			plan.classes[id] = { id = id, name = id.name, methods = {}, sites = {} }
			plan.done[node] = true
		end
	end
	each(body, function(node)
		if node.type == "Call" and declarations[strip(node.callee)] == "setmetatable" and node.args[2] then
			local class = plan.classes[declarations[strip(node.args[2])]]
			if class then
				class.sites[#class.sites + 1] = node
			end
		end
	end)

	-- Their fields are what is assigned to them, so they have to begin empty.
	for _, node in ipairs(body) do
		for index, id in ipairs(node.type == "Local" and node.names or {}) do
			local value = (id == plan.module or plan.classes[id]) and node.values[index]
			if value and not (strip(value).type == "Table" and #strip(value).items == 0) then
				refuse(value, "begun_filled", id.name)
			end
		end
	end

	-- A returned class is the module and the class.
	local returned = plan.classes[plan.module]
	for _, node in ipairs(body) do
		local target = node.type == "FunctionDecl" and node.target or node.type == "Assign" and #node.targets == 1 and node.targets[1]
		if target and target.type == "Index" and target.object.type == "Name" and not plan.done[node] then
			local object, name = declarations[target.object], target.key.value
			local class = plan.classes[object]
			if class and node.type == "FunctionDecl" then
				class.methods[#class.methods + 1] = node
				plan.done[node] = true
			elseif class then
				refuse(node, "class_field", name)
				plan.done[node] = true
			elseif object == plan.module then
				local value = node.type == "Assign" and strip(node.values[1])
				local id = value and value.type == "Name" and declarations[value]
				if plan.exports[name] or plan.exported_interfaces[name] then
					refuse(target, "module_field")
				end
				if plan.interface_member_symbol_keys[id] then
					plan.exported_interfaces[name] = id
					plan.done[node] = true
				elseif type(id) == "table" then
					plan.exports[name] = { kind = "same", node = node, id = id }
					plan.done[node] = true
				else
					plan.exports[name] = { kind = value and "value" or "function", node = node }
				end
			end
		end
	end

	-- A function whose only `return` is the last statement, and gives a new object.
	local function maker(func, node)
		local returns, final = 0, nil
		each(func.body, function(one)
			if one.type == "Return" then
				returns, final = returns + 1, one
			end
			return one.type ~= "Function"
		end)
		local at, value = func.body[#func.body], nil
		while at and at.type == "Annotation" do
			at = func.body[#func.body - 1]
		end
		if returns ~= 1 or at ~= final or #final.values ~= 1 then
			return nil
		end
		value = strip(final.values[1])
		local variable
		if value.type == "Name" then
			for _, one in ipairs(func.body) do
				if one.type == "Local" and #one.names == 1 and one.names[1] == declarations[value] and #one.values == 1 then
					variable, at, value = one.names[1], one, strip(one.values[1])
				end
			end
		end
		for _, class in pairs(plan.classes) do
			if #class.sites == 1 and class.sites[1] == value and strip(value.args[1]).type == "Table" then
				class.maker = { func = func, node = node, at = at, final = final, variable = variable, literal = strip(value.args[1]) }
				return class
			end
		end
	end
	for _, node in ipairs(body) do
		if node.type == "FunctionDecl" and not plan.done[node] and node.target.type == "Index" and declarations[node.target.object] == plan.module then
			local class = maker(node.func, node)
			plan.makers[node.target.key.value] = class
			plan.done[node] = class ~= nil or nil
		elseif node.type == "LocalFunction" then
			local class = maker(node.func, node)
			plan.maker_of[node.name] = class
			plan.done[node] = class ~= nil or nil
		end
	end
	for name, export in pairs(plan.exports) do
		if export.kind == "same" and plan.maker_of[export.id] then
			plan.makers[name] = plan.maker_of[export.id]
		end
	end
	if returned then
		-- function C.new() of a file that returns C.
		for index = #returned.methods, 1, -1 do
			local node = returned.methods[index]
			if not node.method and maker(node.func, node) then
				plan.makers[node.target.key.value] = returned
				table.remove(returned.methods, index)
			end
		end
	end

	-- Private methods can only be called inside of the class.
	local candidates = {}
	for _, node in ipairs(body) do
		local first = node.type == "LocalFunction" and not plan.done[node] and node.func.params[1]
		local type = first and first.name == "self" and facts.stated(first)
		for id, class in pairs(plan.classes) do
			for _, member in ipairs(type and shapes.members(type) or {}) do
				if member == facts.class(id) then
					candidates[node] = class
				end
			end
		end
	end
	local function is_inside(class, place)
		for _, func in ipairs({ class.maker and class.maker.func or nil }) do
			if func.from <= place.from and place.to <= func.to then
				return true
			end
		end
		for _, node in ipairs(class.methods) do
			if node.from <= place.from and place.to <= node.to then
				return true
			end
		end
		for node, other in pairs(candidates) do
			if other == class and node.from <= place.from and place.to <= node.to then
				return true
			end
		end
		return false
	end
	local is_done
	repeat
		is_done = true
		for node, class in pairs(candidates) do
			for _, use in ipairs(plan.uses[node.name] or {}) do
				if not called[use] or not is_inside(class, use) then
					candidates[node], is_done = nil, false
					break
				end
			end
			if not is_done then
				break
			end
		end
	until is_done
	for node, class in pairs(candidates) do
		plan.private[node.name] = class
		class.methods[#class.methods + 1] = node
		plan.done[node] = true
	end
	for _, class in pairs(plan.classes) do
		table.sort(class.methods, function(a, b) return a.from < b.from end)
		-- What it is exported as.
		local same = plan.exports[class.name]
		class.exported = (not same or same.id == class.id) and class.name or class.name .. "Class"
	end
	return plan
end
