-- Which results of a function are lists that nobody else has: it made them, and only filled, read and returned them.
local syntax = require("syntax")

local made_here = {}

local ipairs, type = ipairs, type
-- Those that keep nothing of the list that is their first argument.
local LOOKS = { ipairs = true, pairs = true, next = true, ["table.insert"] = true, ["table.remove"] = true,
	["table.sort"] = true, ["table.concat"] = true }

-- results(func, declarations) -> { [index] = true }. declarations: those of its file. Nothing else has a say in it.
function made_here.results(func, declarations)
	local function looks(callee)
		if callee.type == "Index" and callee.key.type == "String" and callee.object.type == "Name" then
			local object = declarations[callee.object]
			return type(object) == "string" and LOOKS[object .. "." .. callee.key.value]
		end
		local name = callee.type == "Name" and declarations[callee]
		return type(name) == "string" and LOOKS[name]
	end
	local literal, spoiled, returns, id_of = {}, {}, {}, {}
	local scopes = { {} }

	-- place: "looked at", "returned", or anything else, which can keep it
	local visit
	local function visit_all(node, depth)
		for _, field in ipairs(syntax.children[node.type]) do
			local inner = node[field]
			for _, one in ipairs(inner and (inner.type and { inner } or inner) or {}) do
				visit(one, depth)
			end
		end
	end
	local function look_up(name)
		for level = #scopes, 1, -1 do
			if scopes[level][name] then
				return scopes[level][name]
			end
		end
	end
	local function visit_scope(node, depth)
		scopes[#scopes + 1] = {}
		visit_all(node, depth)
		scopes[#scopes] = nil
	end
	local function visit_name(node, depth, place)
		if node.type ~= "Name" then
			return visit(node, depth)
		end
		local id = look_up(node.name)
		id_of[node] = id
		if id and (depth > 0 or not place) then
			spoiled[id] = true
		end
	end
	function visit(node, depth)
		local kind = node.type
		if kind == "Annotation" then
			return
		elseif kind == "Name" then
			visit_name(node, depth)
		elseif kind == "Id" then
			scopes[#scopes][node.name] = node
		elseif kind == "Local" then
			for _, value in ipairs(node.values) do
				visit(value, depth)
			end
			for index, id in ipairs(node.names) do
				scopes[#scopes][id.name] = id
				literal[id] = node.values[index] and node.values[index].type == "Table"
			end
		elseif kind == "Function" then
			visit_scope(node, depth + 1)
		elseif kind == "Index" then
			visit_name(node.object, depth, "looked at")
			visit(node.key, depth)
		elseif kind == "Unary" and node.op == "#" then
			visit_name(node.operand, depth, "looked at")
		elseif kind == "Call" and node.args[1] and looks(node.callee) then
			visit_name(node.args[1], depth, "looked at")
			for index = 2, #node.args do
				visit(node.args[index], depth)
			end
		elseif kind == "Return" and depth == 0 then
			returns[#returns + 1] = node
			for _, value in ipairs(node.values) do
				visit_name(value, depth, "returned")
			end
		elseif kind == "Do" or kind == "While" or kind == "Repeat" or kind == "Clause" or kind == "NumericFor"
			or kind == "GenericFor" or kind == "If" then
			visit_scope(node, depth)
		else
			visit_all(node, depth)
		end
	end
	for _, statement in ipairs(func.body) do
		visit(statement, 0)
	end

	local given = {}
	for place, node in ipairs(returns) do
		local before = given
		given = {}
		local seen = {}
		for index, value in ipairs(node.values) do
			local id = id_of[value]
			local is_new = value.type == "Table" or id and literal[id] and not spoiled[id] and not seen[id]
			given[index] = is_new and (place == 1 or before[index]) or nil
			seen[id or value] = true
		end
	end
	return given
end

return made_here
