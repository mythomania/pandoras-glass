-- Reads lua_library.lua, which nobody runs.
--
-- read(source) -> { [index] = declaration }, in the order of the file. declaration: { path, name, type, text, func?, params?, is_type? }
--   is_type: it is a type that every file can name, and `path` its name. parent?: the type that `extends` says of it, a node
--   text: as it is written, with the comment above it
--   path: "string.rep", or "type". name: the node that declares it. type: a node of syntax.lua, as if its type was written as one: a call of `Function` for a function
--   func: the FunctionDecl. params: { name, type, is_rest }[]
local syntax = require("annotated_lua.syntax")

local function path_of(node)
	return node.type == "Index" and path_of(node.object) .. "." .. node.key.value or node.name
end
local function call(node, name, args)
	return { type = "Call", from = node.from, to = node.to, callee = { type = "Name", name = name, from = node.from, to = node.to }, args = args }
end
local function list(node, values)
	local items = {}
	for index, value in ipairs(values) do
		items[index] = { type = "Item", from = value.from, to = value.to, value = value }
	end
	return { type = "Table", from = node.from, to = node.to, items = items }
end

local function calls_in(annotation)
	local calls = {}
	for _, statement in ipairs(annotation and annotation.type == "Annotation" and annotation.statements or {}) do
		calls[#calls + 1] = statement.type == "CallStatement" and statement.call or nil
	end
	return calls
end

local function read_function(node)
	local path = path_of(node.target)
	local said, lines = {}, {}
	for _, one in ipairs(calls_in(node.func.body[1])) do
		if one.callee.name == "is" then
			said[one.args[1].type == "Vararg" and "..." or one.args[1].name] = one.args[2]
		elseif one.callee.name == "returns" then
			lines[#lines + 1] = list(one, one.args)
		end
	end
	local params, types = {}, {}
	for index, id in ipairs(node.func.params) do
		params[index] = { name = id.name, type = said[id.name], is_rest = false }
		types[index] = said[id.name]
	end
	if node.func.vararg then
		params[#params + 1] = { name = "...", type = said["..."], is_rest = true }
		types[#types + 1] = said["..."] and call(said["..."], "Rest", { said["..."] })
	end
	assert(#types == #params and #lines > 0, path .. " in lua_library.lua doesn't say all that it takes and returns")
	return { path = path, name = node.target, func = node, params = params, type = call(node, "Function", { list(node, types), unpack(lines) }) }
end

-- With the lines above it that are only a comment
local function text_of(source, node)
	local NEWLINE, from = 10, node.from
	while source:byte(from - 1) == NEWLINE do
		local line_start = from - 1
		while line_start > 1 and source:byte(line_start - 1) ~= NEWLINE do line_start = line_start - 1 end
		if source:sub(line_start, line_start + 2) ~= "-- " then break end
		from = line_start
	end
	return source:sub(from, node.to)
end

return function(source)
	local declarations = {}
	for _, node in ipairs(assert(syntax.parse(source)).body) do
		if node.type == "FunctionDecl" then
			local declaration = read_function(node)
			declaration.text = text_of(source, node)
			declarations[#declarations + 1] = declaration
		else
			for _, statement in ipairs(node.type == "Annotation" and node.statements or {}) do
				if statement.type == "Assign" then
					local name = statement.targets[1]
					declarations[#declarations + 1] = { path = name.name, name = name, type = statement.values[1], text = text_of(source, node), is_type = true }
				end
			end
			for _, one in ipairs(calls_in(node)) do
				if one.callee.name == "extends" then
					local extended = declarations[#declarations]
					assert(extended.is_type and extended.path == one.args[1].name, "in lua_library.lua, 'extends' belongs behind the declaration of its type")
					extended.parent = one.args[2]
				else
					declarations[#declarations + 1] = { path = path_of(one.args[1]), name = one.args[1], type = one.args[2], text = "--: " .. source:sub(one.from, one.to) }
				end
			end
		end
	end
	return declarations
end
