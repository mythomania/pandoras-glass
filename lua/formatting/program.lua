-- A program in Lua as lists of numbers: what formatting is handed, by lua/annotated_lua/flat.lua, which says what each means.
local M = {}

--: Grammar = { tokens = List(String), node_kinds = List(String), fields = List(String), keywords = Set(String) }
-- ends has the item 0 too.
--: Program = {
--:     source = String, kinds = List(Number), ends = Map(Number, Number), node_kind = List(Number), node_from = List(Number), node_to = List(Number),
--:     node_parent = List(Number), node_field = List(Number), node_operator = List(Number), node_said = List(String)
--: }
--: Mistake = { message = String, from = Number, to = Number }
-- read(source, with_said)
--: Reader = { grammar = Grammar, read = Function({ String, Boolean }, { Optional(Program), Optional(Mistake) }) }

-- The number of each token by its name.
function M.numbers(grammar)
	--: is(grammar, Grammar)
	local out = {} --: is(out, Map(String, Number))
	for number, name in ipairs(grammar.tokens) do out[name] = number end
	return out
end
--: is_function(M.numbers, { Grammar }, { Map(String, Number) })

return M
