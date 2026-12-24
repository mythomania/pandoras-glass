-- What the tests know about trees: a check of their ranges, and a printer.
local syntax = require("syntax")
local children, kind_names = syntax.children, syntax.kind_names
local tree = {}

-- Calls visit(node, parent) for every node below `node` in source order.
function tree.each(node, visit)
	for _, field in ipairs(children[node.type]) do
		local value = node[field]
		if value and value.type then
			visit(value, node)
			tree.each(value, visit)
		elseif value then
			for _, item in ipairs(value) do
				visit(item, node)
				tree.each(item, visit)
			end
		end
	end
end

local is_between = {}
for kind, name in ipairs(kind_names) do
	is_between[kind] = name == "annotation_line" or name == "whitespace" or name:find("comment$") ~= nil
		or name == "line_directive" or name == "first_line" or name == "byte_order_mark"
end

-- The text that a node of each type starts and ends with, where it is always the same.
local starts = {
	LocalFunction = { ["local"] = true, const = true }, Local = { ["local"] = true, const = true },
	FunctionDecl = { ["function"] = true }, Do = { ["do"] = true }, While = { ["while"] = true },
	Repeat = { ["repeat"] = true }, If = { ["if"] = true }, Clause = { ["if"] = true, ["elseif"] = true },
	NumericFor = { ["for"] = true }, GenericFor = { ["for"] = true }, Return = { ["return"] = true },
	Break = { ["break"] = true }, Continue = { continue = true }, Goto = { ["goto"] = true },
	Label = { ["::"] = true }, Annotation = { ["--:"] = true }, Nil = { ["nil"] = true }, True = { ["true"] = true },
	False = { ["false"] = true }, Vararg = { ["..."] = true }, Table = { ["{"] = true }, Paren = { ["("] = true },
}
local finishes = {
	LocalFunction = { ["end"] = true }, FunctionDecl = { ["end"] = true }, Do = { ["end"] = true },
	While = { ["end"] = true }, If = { ["end"] = true }, NumericFor = { ["end"] = true },
	GenericFor = { ["end"] = true }, Label = { ["::"] = true }, Table = { ["}"] = true }, Paren = { [")"] = true },
}

-- Checks the tokens and all ranges of a Chunk against its source.
function tree.check(chunk, source)
	local kinds, ends = chunk.kinds, chunk.ends
	assert(#kinds == #ends and ends[0] == 0 and ends[#ends] == #source, "tokens do not cover the source")
	assert(kind_names[kinds[#kinds]] == "end_of_source")
	local first_of, last_of, open = {}, {}, 0
	for index = 1, #kinds do
		local name = kind_names[kinds[index]]
		local from, to = ends[index - 1] + 1, ends[index]
		open = open + (name == "annotation" and 1 or name == "annotation_end" and -1 or 0)
		assert(open >= 0)
		if name == "annotation_end" or name == "end_of_source" then
			assert(to == from - 1)
		else
			assert(to >= from, "empty token")
		end
		if not is_between[kinds[index]] and to >= from then
			first_of[from], last_of[to] = source:sub(from, to), source:sub(from, to)
		end
	end
	assert(open == 0)

	local counts = {}
	local last_child_end, level = {}, { [chunk] = 0 }
	tree.each(chunk, function(node, parent)
		local function check(condition, message)
			if not condition then
				error(("%s %d-%d in %s: %s"):format(node.type, node.from, node.to, parent.type, message), 0)
			end
		end
		counts[node.type] = (counts[node.type] or 0) + 1
		local first, last = first_of[node.from], last_of[node.to]
		check(first and (last or node.type == "Annotation"), "does not start and end with a token")
		check(node.from >= parent.from and node.to <= parent.to, "outside its parent")
		check(node.from > (last_child_end[parent] or 0), "overlaps the node before it")
		last_child_end[parent] = node.to
		level[node] = level[parent] + (node.type == "Annotation" and 1 or 0)
		if node.type == "Annotation" then
			check(node.level == level[node], "wrong level")
		end
		local text = source:sub(node.from, node.to)
		if node.type == "Name" or node.type == "Id" then
			check(text == node.name, "range is not the name")
		elseif node.type == "String" then
			if parent.named and parent.key == node or parent.type == "MethodCall" and parent.method == node then
				check(text == node.value, "range is not the name")
			elseif level[node] == 0 then
				check(assert(loadstring("return " .. text))() == node.value, "wrong value")
			end
		elseif node.type == "Number" then
			local value = assert(loadstring("return " .. text))()
			if node.suffix == "i" then
				check(value.im == node.value, "wrong value")
			else
				-- An LL number from 2^63 on is negative for LuaJIT.
				local unsigned = node.suffix and tonumber(value + 0ULL) or value
				check(unsigned == node.value, "wrong value")
				check((type(value) == "cdata") == (node.suffix ~= nil), "wrong suffix")
			end
		end
		local arrow_value = node.type == "Return" and parent.type == "Function" and parent.arrow
			and node.values[1] and node.from == node.values[1].from
		check(arrow_value or not starts[node.type] or starts[node.type][first], "starts with " .. first)
		check(not finishes[node.type] or finishes[node.type][last], "ends with " .. tostring(last))
	end)
	return counts
end

-- Lua source for a tree, on one line, without annotations and with parentheses around all operators.
-- names?: { [Name or Id] = the name to print instead }
function tree.print(chunk, source, names)
	local expression, block

	local function list(nodes, print)
		local texts = {}
		for index, node in ipairs(nodes) do
			texts[index] = print(node)
		end
		return table.concat(texts, ", ")
	end
	local function name(id)
		return names and names[id] or id.name
	end
	local function parameters(func)
		local names = list(func.params, name)
		return names .. (func.vararg and (names == "" and "..." or ", ...") or "")
	end
	local function body(func)
		return "(" .. parameters(func) .. ") " .. block(func.body) .. " end"
	end
	local function operand(node)
		local text = expression(node)
		local compound = node.type == "Binary" or node.type == "Unary" or node.type == "Ternary"
			or node.type == "Function"
		return compound and "(" .. text .. ")" or text
	end
	local function quoted(value)
		return '"' .. value:gsub(".", function(letter)
			return ("\\%03d"):format(letter:byte())
		end):gsub("\n", "\\010") .. '"'
	end
	local printers = {
		Nil = function() return "nil" end,
		True = function() return "true" end,
		False = function() return "false" end,
		Vararg = function() return "..." end,
		Name = name,
		String = function(node) return quoted(node.value) end,
		Number = function(node)
			if node.suffix then
				return source:sub(node.from, node.to)
			end
			return node.value == math.huge and "1e999" or ("%.17g"):format(node.value)
		end,
		Function = function(node)
			if node.arrow and #node.body == 1 and node.body[1].type == "Return" and #node.body[1].values == 1 then
				return "|" .. parameters(node) .. "| -> " .. operand(node.body[1].values[1])
			end
			return "function" .. body(node)
		end,
		Table = function(node)
			return "{" .. list(node.items, function(item)
				local value = expression(item.value)
				return item.named and item.key.value .. " = " .. value
					or item.key and "[" .. expression(item.key) .. "] = " .. value or value
			end) .. "}"
		end,
		Binary = function(node)
			-- Long runs of ".." and of unary operators would become too deep for LuaJIT with parentheses.
			local right = node.op == ".." and node.right.op == ".." and expression(node.right) or operand(node.right)
			return operand(node.left) .. " " .. node.op .. " " .. right
		end,
		Unary = function(node) 			return node.op .. " " .. (node.operand.type == "Unary" and expression or operand)(node.operand)
		end,
		Ternary = function(node)
			return operand(node.test) .. " ? (" .. expression(node.yes) .. ") : " .. operand(node.no)
		end,
		Paren = function(node) return "(" .. expression(node.expr) .. ")" end,
		Chain = function(node) return expression(node.expr) end,
		Index = function(node)
			local object = expression(node.object)
			if node.named then
				return object .. (node.safe and "?." or ".") .. node.key.value
			end
			return object .. (node.safe and "?." or "") .. "[" .. expression(node.key) .. "]"
		end,
		Call = function(node)
			return expression(node.callee) .. (node.safe and "?." or "") .. "(" .. list(node.args, expression) .. ")"
		end,
		MethodCall = function(node)
			return expression(node.object) .. (node.safe and "?." or "") .. ":" .. node.method.value
				.. (node.safe_method and "?." or "") .. "(" .. list(node.args, expression) .. ")"
		end,

		Local = function(node)
			return (node.const and "const " or "local ") .. list(node.names, name)
				.. (#node.values > 0 and " = " .. list(node.values, expression) or "")
		end,
		LocalFunction = function(node)
			return (node.const and "const" or "local") .. " function " .. name(node.name) .. body(node.func)
		end,
		FunctionDecl = function(node)
			local target = expression(node.target)
			return "function " .. (node.method and target:gsub("%.([^.]*)$", ":%1") or target) .. body(node.func)
		end,
		Assign = function(node) return list(node.targets, expression) .. " = " .. list(node.values, expression) end,
		CompoundAssign = function(node)
			return expression(node.target) .. " " .. node.op .. "= " .. expression(node.value)
		end,
		CallStatement = function(node) return expression(node.call) end,
		Do = function(node) return "do " .. block(node.body) .. " end" end,
		While = function(node) return "while " .. expression(node.test) .. " do " .. block(node.body) .. " end" end,
		Repeat = function(node) return "repeat " .. block(node.body) .. " until " .. expression(node.test) end,
		If = function(node)
			local text = ""
			for index, clause in ipairs(node.clauses) do
				text = text .. (index == 1 and "if " or " elseif ") .. expression(clause.test) .. " then "
					.. block(clause.body)
			end
			return text .. (node.orelse and " else " .. block(node.orelse) or "") .. " end"
		end,
		NumericFor = function(node)
			return "for " .. name(node.var) .. " = " .. expression(node.start) .. ", " .. expression(node.limit)
				.. (node.step and ", " .. expression(node.step) or "") .. " do " .. block(node.body) .. " end"
		end,
		GenericFor = function(node)
			return "for " .. list(node.vars, name) .. " in " .. list(node.values, expression) .. " do "
				.. block(node.body) .. " end"
		end,
		Return = function(node) return "return " .. list(node.values, expression) end,
		Break = function() return "break" end,
		Continue = function() return "continue" end,
		Goto = function(node) return "goto " .. node.label.name end,
		Label = function(node) return "::" .. node.name.name .. "::" end,
	}
	function expression(node)
		return printers[node.type](node)
	end
	function block(statements)
		local texts = {}
		for _, statement in ipairs(statements) do
			if statement.type ~= "Annotation" then
				texts[#texts + 1] = printers[statement.type](statement)
			end
		end
		return table.concat(texts, "; ")
	end
	return block(chunk.body)
end

-- Whether LuaJIT compiles the printed tree to the same bytecode as the source.
function tree.same_code(chunk, source, names)
	-- The space keeps a first name that starts like a byte order mark a name.
	local printed = " " .. tree.print(chunk, source, names)
	local again, message = loadstring(printed, "=printed")
	if not again then
		return false, message, printed
	end
	return string.dump(again, "sd") == string.dump(assert(loadstring(source, "=source")), "sd"), "other bytecode", printed
end

return tree
