-- Functions with `...`: they are generic in how many values there are and in their types. So `...` has a Parameter for
-- any number of types, see core.lua, and so has what `call` gives in the function that a wrapper takes.
local core = require("core")
local syntax = require("syntax")

local ipairs, type = ipairs, type
local any_number = {}

function any_number.is(found)
	return found.kind == "Parameter" and found.needs == "any"
end

-- of(known, func) -> takes, gives: the Parameters of a function with `...`. known: { [Function] = both }, those of its
-- file
function any_number.of(known, func)
	if not known[func] then
		local takes, gives = core.parameter("..."), core.parameter("what 'call' gives")
		takes.needs, gives.needs = "any", "any"
		known[func] = { takes = takes, gives = gives }
	end
	return known[func].takes, known[func].gives
end

-- Calls visit(node, parent, is_last) for each `...` of a function. is_last: whether it is the last in a list of the parent
local function each_rest(parent, visit)
	for _, field in ipairs(syntax.children[parent.type]) do
		local inner = parent[field]
		local list = type(inner) == "table" and (inner.type and { inner } or inner) or {}
		for index, one in ipairs(list) do
			if one.type == "Vararg" then
				visit(one, parent, inner == list and index == #list)
			elseif one.type ~= "Function" then
				each_rest(one, visit)
			end
		end
	end
end

-- The functions of the library that take a whole `...`.
local TAKES = { texts = true, finally = true }

-- Whether some `return` of a function hands on its `...`, and whether it does anything else with it than handing it on
-- whole. declarations: those of its file
function any_number.uses(func, declarations)
	local is_returned, is_used = false, false
	each_rest(func, function(_, parent, is_last)
		local callee = parent.type == "Call" and parent.callee
		callee = callee and callee.type == "Index" and callee.object or callee
		local name = callee and callee.type == "Name" and declarations[callee]
		if parent.type == "Return" and is_last then
			is_returned = true
		elseif not is_last or not callee and parent.type ~= "MethodCall" or type(name) == "string" and not TAKES[name] then
			is_used = true
		end
	end)
	return is_returned, is_used
end

return any_number
