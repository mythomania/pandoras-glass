-- Mistakes to plant in the checker, made by rule from its own source, so that they aren't only those that somebody
-- thought of. mistakes(source, file) -> list of { line, what, from, to, text }: `text` in place of the bytes from..to
local syntax = require("annotated_lua.syntax")
local read_declared = require("annotated_lua.declared_library")

-- What decides something, each with what it is worth to swap: the two sides of a demand.
local SWAPPED = { constrain = true, extends = true, hand = true }
local OPPOSITE = { ["=="] = "~=", ["~="] = "==", ["<"] = "<=", ["<="] = "<", [">"] = ">=", [">="] = ">" }
local TYPES = {
	{ "Optional(%b())", function(inner) return inner:sub(2, -2) end, "without Optional" },
	{ "Rest(%b())", function(inner) return inner:sub(2, -2) end, "without Rest" },
	{ "%f[%w]Number%f[%W]", "String", "String for Number" },
	{ "%f[%w]String%f[%W]", "Number", "Number for String" },
	{ "%f[%w]Top%f[%W]", "Number", "Number for Top" },
	{ "%f[%w]Ordered%f[%W]", "Top", "Top for Ordered" },
	{ "%f[%w]Items%f[%W]", "Reads", "Reads for Items" },
	{ "%f[%w]List%f[%W]", "Items", "Items for List" },
	{ "%f[%w]V%f[%W]", "K", "K for V" },
	{ "%f[%w]U%f[%W]", "T", "T for U" },
	{ "%f[%w]([TKV])%f[%W]", function(letter) return "Optional(" .. letter .. ")" end, "Optional of a letter" },
}

return function(source, file)
	local list = {}
	local function add(node, what, text, from, to)
		from, to = from or node.from, to or node.to
		local _, breaks = source:sub(1, from - 1):gsub("\n", "")
		local _, inside = source:sub(from, to):gsub("\n", "")
		-- Later lines keep their numbers, and generated text can't join a word before or after it.
		list[#list + 1] = { line = breaks + 1, what = what, from = from, to = to, text = " " .. text .. ("\n"):rep(inside) .. " " }
	end
	local function text(node)
		return source:sub(node.from, node.to)
	end
	local function name_of(node)
		return node.type == "Name" and node.name or node.type == "Index" and node.key.value or nil
	end
	local function condition(node)
		if node.type ~= "True" and node.type ~= "False" then
			add(node, "always: " .. text(node), "true")
			add(node, "never: " .. text(node), "false")
		end
	end

	local walk
	local visit = {
		Clause = function(node) condition(node.test) end,
		Ternary = function(node) condition(node.test) end,
		While = function(node)
			if node.test.type ~= "True" then
				add(node.test, "never: while " .. text(node.test), "false")
			end
		end,
		Binary = function(node)
			if node.op == "and" or node.op == "or" then
				add(node, "only the left of: " .. text(node), "(" .. text(node.left) .. ")")
				add(node, "only the right of: " .. text(node), "(" .. text(node.right) .. ")")
			elseif OPPOSITE[node.op] then
				add(node, OPPOSITE[node.op] .. " for " .. node.op .. ": " .. text(node), "((" .. text(node.left) .. ") " .. OPPOSITE[node.op]
					.. " (" .. text(node.right) .. "))")
			elseif (node.op == "+" or node.op == "-") and node.right.type == "Number" and node.right.value == 1 then
				add(node, "one less or more: " .. text(node), "(" .. text(node.left) .. ")")
			end
		end,
		Call = function(node)
			local name = name_of(node.callee)
			if SWAPPED[name] and #node.args >= 2 then
				add(node, "swapped: " .. text(node), text(node.args[2]) .. ", " .. text(node.args[1]), node.args[1].from, node.args[2].to)
			elseif name == "optional" and node.args[1] then
				add(node, "not marked as possibly nil: " .. text(node), "(" .. text(node.args[1]) .. ")")
			end
		end,
		CallStatement = function(node)
			if node.call.callee == nil or name_of(node.call.callee) ~= "error" then
				add(node, "left out: " .. text(node), "do end")
			end
		end,
		Assign = function(node)
			add(node, "left out: " .. text(node), "do end")
		end,
		CompoundAssign = function(node)
			add(node, "left out: " .. text(node), "do end")
		end,
		Return = function(node)
			if node.values[1] and node.values[1].type ~= "Function" and node.values[1].type ~= "Nil" then
				add(node, "returns nothing: " .. text(node), "return")
			end
		end,
		Item = function(node)
			if node.key and file == "library.lua" and node.key.type == "String" then
				if node.value.type == "Table" and #node.value.items > 0 and node.value.items[1].key then
					for _, fact in ipairs(node.value.items) do
						add(fact, "a fact left out: " .. node.key.value .. " " .. text(fact), "_ = nil")
					end
				end
			end
		end,
	}
	local function change_type(path, node)
		local shown = text(node)
		for _, rule in ipairs(TYPES) do
			local from = 1
			while true do
				local first, last, inner = shown:find(rule[1], from)
				if not first then
					break
				end
				local made = type(rule[2]) == "string" and rule[2] or rule[2](inner)
				-- Once more is no more.
				if rule[3] ~= "Optional of a letter" or shown:sub(first - 9, first - 1) ~= "Optional(" then
					add(node, rule[3] .. " at " .. first .. ": " .. path .. " " .. shown, made, node.from + first - 1, node.from + last - 1)
				end
				from = first + 1
			end
		end
	end
	if file == "lua_library.lua" then
		for _, one in ipairs(read_declared(source)) do
			for _, param in ipairs(one.params or {}) do
				change_type(one.path, param.type)
			end
			for index = 2, one.func and #one.type.args or 0 do
				for _, item in ipairs(one.type.args[index].items) do
					change_type(one.path, item.value)
				end
			end
			if not one.func then
				change_type(one.path, one.type)
			end
		end
		return list
	end
	function walk(node)
		if visit[node.type] then
			visit[node.type](node)
		end
		for _, field in ipairs(syntax.children[node.type]) do
			local value = node[field]
			for _, one in ipairs(value and (value.type and { value } or value) or {}) do
				walk(one)
			end
		end
	end
	walk(assert(syntax.parse(source)))
	return list
end
