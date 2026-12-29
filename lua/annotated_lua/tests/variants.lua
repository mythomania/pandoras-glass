-- variants(random) -> next. next() -> a program of attacks.lua or known.lua with random changes, or nil if it can't be
-- parsed: each is close to a rule of the checker, so some changes get to its other side.
local syntax = require("annotated_lua.syntax")

local programs = {}
for _, list in ipairs({ require("annotated_lua.tests.attacks"), require("annotated_lua.tests.known") }) do
	for _, case in ipairs(list) do
		programs[#programs + 1] = case[4] == nil and type(case[3]) == "string" and case[3] or nil
	end
end

local STATEMENTS = { Local = true, LocalFunction = true, FunctionDecl = true, Assign = true, CompoundAssign = true, CallStatement = true,
	Do = true, While = true, Repeat = true, If = true, NumericFor = true, GenericFor = true, Return = true, Annotation = true }
local EXPRESSIONS = { Nil = true, True = true, False = true, Name = true, String = true, Number = true, Function = true, Table = true,
	Binary = true, Unary = true, Ternary = true, Paren = true, Index = true, Call = true, MethodCall = true }
local OTHERS = { "nil", "1", '"a"', "{}", "true", "false", "function() end", "function(...) return ... end", "{ 1 }", "{ x = 1 }", "(nil)" }
local AROUND = {
	{ "if true then ", " end" }, { "if not nil then ", " else error('x') end" }, { "for _ = 1, 2 do ", " end" }, { "while true do ", " break end" },
	{ "repeat ", " until true" }, { "do ", " end" }, { "local function later() ", " end later()" }, { "attempt(function() ", " end)" },
	{ "for _, one in ipairs({ 1 }) do ", " end" }, { "if #('a') > 1 then ", " end" }, { "local function never() ", " end" },
}

-- { statements, expressions, types } in a program: lists of { from, to, node }
local function places(source)
	local chunk = syntax.parse(source)
	if not chunk then
		return nil
	end
	local statements, expressions, types = {}, {}, {}
	local function walk(node, in_type)
		for _, field in ipairs(syntax.children[node.type]) do
			local value = node[field]
			for _, one in ipairs(value and (value.type and { value } or value) or {}) do
				local is_type = in_type or node.type == "Annotation"
				if STATEMENTS[one.type] and not in_type then
					statements[#statements + 1] = one
				elseif EXPRESSIONS[one.type] and not (node.type == "Index" and field == "key") and not (node.type == "Item" and field == "key") then
					local list = is_type and types or expressions
					list[#list + 1] = one
				end
				walk(one, is_type)
			end
		end
	end
	walk(chunk, false)
	return statements, expressions, types
end

return function(random)
	local function pick(list)
		return list[random(#list)]
	end

	local function change(source, others)
		local statements, expressions, types = places(source)
		if not statements then
			return source
		end
		local function put(node, text)
			return source:sub(1, node.from - 1) .. text .. source:sub(node.to + 1)
		end
		local function text(node)
			return source:sub(node.from, node.to)
		end
		local what = random(10)
		if what <= 4 and #expressions > 0 then
			local node, other = pick(expressions), pick(expressions)
			return put(node, what <= 2 and text(other) or pick(OTHERS))
		elseif what == 5 and #types > 0 then
			return put(pick(types), random(4) == 1 and "Undeclared" or text(pick(types)))
		elseif #statements == 0 then
			return source
		end
		local index = random(#statements)
		local node = statements[index]
		local own = text(node) .. (node.type == "Annotation" and "\n" or "")
		if what == 6 then
			return put(node, "")
		elseif what == 7 then
			return put(node, own .. " " .. own)
		elseif what == 8 then
			local next_one = statements[index + 1]
			if next_one and next_one.from > node.to then
				return source:sub(1, node.from - 1) .. text(next_one) .. "\n" .. own .. "\n" .. source:sub(next_one.to + 1)
			end
			return source
		elseif what == 9 and node.type ~= "Return" then
			local around = pick(AROUND)
			return put(node, around[1] .. own .. around[2])
		end
		-- A statement of another program.
		local other = places(others)
		local added = other and #other > 0 and pick(other)
		return added and put(node, own .. "\n" .. others:sub(added.from, added.to) .. "\n") or source
	end

	return function()
		local source = pick(programs)
		for _ = 1, random(3) do
			source = change(source, pick(programs))
		end
		return syntax.parse(source) and source or nil
	end
end
