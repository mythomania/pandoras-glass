-- The syntax tree of a Lua file as lists of numbers, as lua/annotated_lua/flat.lua makes it. Its header describes the fields.
local M = {}

--: Grammar = { token_names = List(String), node_kind_names = List(String), field_names = List(String), keywords = Set(String) }
-- token_end: Also has the item 0, which is 0.
--: FlatSyntaxTree = {
--:     source = String, token_kind = List(Number), token_end = Map(Number, Number), node_kind = List(Number), node_start = List(Number), node_end = List(Number),
--:     node_parent = List(Number), node_field = List(Number), node_operator = List(Number), node_content = List(String)
--: }
--: SyntaxError = { message = String }
-- read(source, with_node_content): Returns the tree, or nil and the syntax error. Without with_node_content, node_content is empty.
--: SyntaxTreeReader = { grammar = Grammar, read = Function({ String, Boolean }, { Optional(FlatSyntaxTree), Optional(SyntaxError) }) }

-- Returns the numbers of the tokens by their names.
function M.token_kinds_by_name(grammar)
	--: is(grammar, Grammar)
	--: returns(Map(String, Number))
	local token_kinds = {} --: is(token_kinds, Map(String, Number))
	for number, name in ipairs(grammar.token_names) do token_kinds[name] = number end
	return token_kinds
end

return M
