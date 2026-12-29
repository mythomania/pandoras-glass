-- Whether what a program states is true when it runs: each `is(x, T)` becomes a call that looks at the value.
--
-- stated(sources) -> instrumented, holds
--   instrumented: the sources, where each such annotation is `__is(x, number);` instead. Lines keep their numbers
--   holds(number, value) -> nil, or what is wrong. Tables are looked at three levels deep. Of a function or an instance of
--     a class it only sees that it is one
local syntax = require("annotated_lua.syntax")
local written = require("annotated_lua.tests.written")

local KINDS = { Number = "number", String = "string", Boolean = "boolean" }
local LEVELS, ITEMS = 3, 30

return function(sources)
	-- declared[file][name]: the node of a type. modules[file][name]: the file that a local stands for
	local declared, modules, types = {}, {}, {}
	for file, source in pairs(sources) do
		declared[file], modules[file] = {}, {}
		for name, other in source:gmatch("local ([%w_]+) = require%(?%s*[\"']([%w_]+)") do
			modules[file][name] = other
		end
		local chunk = syntax.parse(source)
		local function walk(node)
			for _, statement in ipairs(node.type == "Annotation" and node.statements or {}) do
				local target = statement.type == "Assign" and statement.targets[1] or statement.target
				if target and target.type == "Name" then
					declared[file][target.name] = statement.func or statement.values[1]
				end
			end
			for _, field in ipairs(syntax.children[node.type]) do
				local value = node[field]
				for _, item in ipairs(value and (value.type and { value } or value) or {}) do
					walk(item)
				end
			end
		end
		if chunk then
			walk(chunk)
		end
	end

	-- given: { [name of a parameter] = { file, node, given } }, in the declaration of a type that has some
	local holds
	local function table_holds(file, node, value, level, given)
		if type(value) ~= "table" then
			return "a " .. type(value) .. " instead of a table"
		end
		local position = 0
		for _, item in ipairs(node.items) do
			local key = item.key and item.key.value
			if not item.key then
				position = position + 1
				key = position
			end
			local is_method = item.value.type == "Call" and item.value.callee.name == "Method"
			local wrong
			if is_method then
				wrong = type(value[key]) ~= "function" and "no method" or nil
			else
				wrong = holds(file, item.value, value[key], level - 1, given)
			end
			if wrong then
				return "." .. tostring(key) .. ": " .. wrong
			end
		end
	end
	function holds(file, node, value, level, given)
		local arg = given and node.type == "Name" and given[node.name]
		if level == 0 then
			return nil
		elseif arg then
			return holds(arg.file, arg.node, value, level, arg.given)
		elseif node.type == "String" then
			return value ~= node.value and tostring(value) .. " instead of \"" .. node.value .. "\"" or nil
		elseif node.type == "Table" then
			return table_holds(file, node, value, level, given)
		elseif node.type == "Index" then
			local other = node.object.type == "Name" and modules[file][node.object.name]
			local found = other and declared[other] and declared[other][node.key.value]
			if found then
				return holds(other, found, value, level)
			end
			return type(value) ~= "table" and "a " .. type(value) .. " instead of an instance" or nil
		elseif node.type == "Name" then
			local found = declared[file][node.name]
			if found then
				return holds(file, found, value, level)
			end
			if node.name:find("^%u%d?$") and not sources[file]:find("local " .. node.name .. "%f[^%w_]") then
				return nil
			end
			local kind = KINDS[node.name] or "table"
			return type(value) ~= kind and "a " .. type(value) .. " instead of a " .. kind or nil
		end
		local name, args = node.callee.name, node.args
		local other = node.callee.type == "Index" and modules[file][node.callee.object.name] or file
		local declaration = declared[other][name or node.callee.key.value]
		if declaration then
			local own = {}
			for index, param in ipairs(declaration.params) do
				own[param.name] = { file = file, node = args[index], given = given }
			end
			return holds(other, declaration.body[1].values[1], value, level, own)
		elseif name == "Optional" then
			return value ~= nil and holds(file, args[1], value, level, given) or nil
		elseif name == "Function" then
			return type(value) ~= "function" and "a " .. type(value) .. " instead of a function" or nil
		elseif name == "OneOf" then
			local wrong
			for _, one in ipairs(args) do
				wrong = holds(file, one, value, level, given)
				if not wrong then
					return nil
				end
			end
			return wrong
		elseif type(value) ~= "table" then
			return "a " .. type(value) .. " instead of a table"
		end
		local count = 0
		for key, item in pairs(value) do
			count = count + 1
			if count > ITEMS then
				break
			end
			local wrong = name == "List" and type(key) ~= "number" and "the key " .. tostring(key)
				or name ~= "List" and holds(file, args[1], key, level - 1, given)
				or name == "Set" and item ~= true and tostring(item) .. " instead of true"
				or name ~= "Set" and holds(file, args[#args], item, level - 1, given)
			if wrong then
				return "[" .. tostring(key) .. "]: " .. wrong
			end
		end
	end

	local instrumented = {}
	for file, source in pairs(sources) do
		instrumented[file] = source
	end
	local list = written.find(sources)
	-- From the last to the first, so that places stay right.
	local calls, last = {}, nil
	for index = #list, 1, -1 do
		local one, before = list[index], list[index - 1]
		types[#types + 1] = one
		last = last or one
		table.insert(calls, 1, ("__is(%s, %d);"):format(sources[one.file]:sub(one.target.from, one.target.to), #types))
		if not (before and before.file == one.file and before.annotation == one.annotation) then
			-- One that says something else, too, stays as it is.
			if #calls == one.count then
				local source = instrumented[one.file]
				local _, lines = source:sub(one.annotation, last.to):gsub("\n", "")
				instrumented[one.file] = source:sub(1, one.annotation - 1) .. table.concat(calls, " ") .. ("\n"):rep(lines)
					.. source:sub(last.to + 1)
			end
			calls, last = {}, nil
		end
	end
	return instrumented, function(number, value)
		local one = types[number]
		local wrong = holds(one.file, one.type_node, value, LEVELS)
		return wrong and "is(" .. sources[one.file]:sub(one.target.from, one.type_to) .. ") isn't true: " .. wrong or nil
	end
end
