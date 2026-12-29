-- How programs in Lua are built, by the parser of our own typechecker (lua/annotated_lua/syntax.lua), which knows what LuaJIT allows.
--
--   lua_syntax.reader(tools, parser) -> a syntax.SyntaxReader. parser: lua/annotated_lua/parser.lua
--
-- It stops at the first mistake. A comment of ours that begins with "--:" is a node with what is said in it; other comments are found by their tokens.
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

--: local Node = syntax.Node
-- What the parser gives: lua/annotated_lua/parser.lua says more.
--: Parsed = { type = String, from = Number, to = Number, name = Optional(String), nodes = List(Parsed) }
--: Mistake = { message = String, from = Number, to = Number }
--: Token = { kind = String, from = Number, to = Number }
--: Parser = { read = Function({ String }, { Optional(Parsed), Optional(Mistake), List(Token) }) }

local KINDS = { Chunk = "file", LocalFunction = "function", FunctionDecl = "function", Function = "function", Local = "variable", Call = "call", MethodCall = "call", Name = "name", Id = "name", String = "text", Number = "number", Annotation = "comment", If = "condition", Ternary = "condition", While = "loop", Repeat = "loop", NumericFor = "loop", GenericFor = "loop", Return = "result", Do = "block" }
--: is(KINDS, Map(String, syntax.What))

function M.reader(tools, parser)
	--: is(tools, results.Tools); is(parser, Parser)
	return { language_name = "Lua", read = function(text, told)
		--: is(text, String); is(told, results.Told(syntax.Syntax))
		local parsed, mistake, tokens = parser.read(text)
		local top = { what = "file", called = "Chunk", from_byte = 0, to_byte = #text, name = nil, is_wrong = mistake ~= nil, nodes = {} }
		--: is(top, Node)
		local problems = {}
		--: is(problems, List(syntax.Problem))
		if mistake then problems[1] = { from_byte = mistake.from - 1, to_byte = mistake.to, message = mistake.message } end
		local function add(node, into)
			--: is(node, Parsed); is(into, List(Node))
			local kind = KINDS[node.type] or "other"
			local own = { what = kind, called = node.type, from_byte = node.from - 1, to_byte = node.to, name = node.name, is_wrong = false, nodes = {} }
			--: is(own, Node)
			into[#into + 1] = own
			for _, one in ipairs(node.nodes) do add(one, own.nodes) end
		end
		--: is_function(add, { Parsed, List(Node) }, {})
		if parsed then
			for _, one in ipairs(parsed.nodes) do add(one, top.nodes) end
			for _, token in ipairs(tokens) do
				-- Into the innermost node that it's in, among those beside it.
				local path = syntax.at(top, token.from - 1)
				local above = path[#path] or top
				local at = 1
				while at <= #above.nodes and (above.nodes[at] or above).from_byte < token.from do at = at + 1 end
				local own = { what = "comment", called = token.kind, from_byte = token.from - 1, to_byte = token.to, name = nil, is_wrong = false, nodes = {} }
				--: is(own, Node)
				if above.what ~= "comment" then table.insert(above.nodes, at, own) end
			end
		end
		local all = { tree = top, problems = problems } --: is(all, syntax.Syntax)
		return results.later(tools, told, results.done(all))
	end }
end
--: is_function(M.reader, { results.Tools, Parser }, { syntax.SyntaxReader })

return M
