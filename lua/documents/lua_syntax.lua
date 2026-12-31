-- Reads the syntax of Lua with the parser of the type checker (lua/annotated_lua/parser.lua), which knows the syntax of LuaJIT and stops at
-- the first error.
local results = require("results")
local syntax = require("documents.syntax")

local M = {}

--: local Node = syntax.SyntaxNode
-- These are the parser's own types. `from` is 1-based, `to` is inclusive.
--: ParsedNode = { type = String, from = Number, to = Number, name = Optional(String), nodes = List(ParsedNode) }
--: ParseError = { message = String, from = Number, to = Number }
--: LuaToken = { kind = String, from = Number, to = Number }
--: LuaParser = { read = Function({ String }, { Optional(ParsedNode), Optional(ParseError), List(LuaToken) }) }

local NODE_TYPE_BY_PARSER_TYPE = { Chunk = "file", LocalFunction = "function", FunctionDecl = "function", Function = "function", Local = "variable", Call = "call", MethodCall = "call", Name = "name", Id = "name", String = "text", Number = "number", Annotation = "comment", If = "condition", Ternary = "condition", While = "loop", Repeat = "loop", NumericFor = "loop", GenericFor = "loop", Return = "result", Do = "block" }
--: is(NODE_TYPE_BY_PARSER_TYPE, Map(String, syntax.SyntaxNodeType))

function M.create_reader(event_loop, parser)
	--: is(event_loop, results.EventLoop); is(parser, LuaParser)
	--: returns(syntax.SyntaxReader)
	return { language_name = "Lua", parse = function(text, callback)
		--: is(text, String); is(callback, results.ResultCallback(syntax.SyntaxTree))
		local parsed_file, parse_error, tokens = parser.read(text)
		local root_node = { node_type = "file", grammar_name = "Chunk", start_byte = 0, end_byte = #text, name = nil, has_error = parse_error ~= nil, child_nodes = {} }
		--: is(root_node, Node)
		local syntax_errors = {}
		--: is(syntax_errors, List(syntax.MarkupSyntaxError))
		if parse_error then syntax_errors[1] = { start_byte = parse_error.from - 1, end_byte = parse_error.to, message = parse_error.message } end
		local function add_node(node, sibling_nodes)
			--: is(node, ParsedNode); is(sibling_nodes, List(Node))
			--: returns()
			local node_type = NODE_TYPE_BY_PARSER_TYPE[node.type] or "other"
			local syntax_node = { node_type = node_type, grammar_name = node.type, start_byte = node.from - 1, end_byte = node.to, name = node.name, has_error = false, child_nodes = {} }
			--: is(syntax_node, Node)
			sibling_nodes[#sibling_nodes + 1] = syntax_node
			for _, child_node in ipairs(node.nodes) do add_node(child_node, syntax_node.child_nodes) end
		end
		if parsed_file then
			for _, child_node in ipairs(parsed_file.nodes) do add_node(child_node, root_node.child_nodes) end
			for _, token in ipairs(tokens) do
				-- Inserts the comment into the innermost node around it, in the order of the text.
				local path = syntax.find_path_at_byte(root_node, token.from - 1)
				local innermost_node = path[#path] or root_node
				local insertion_index = 1
				while insertion_index <= #innermost_node.child_nodes and (innermost_node.child_nodes[insertion_index] or innermost_node).start_byte < token.from do insertion_index = insertion_index + 1 end
				local comment_node = { node_type = "comment", grammar_name = token.kind, start_byte = token.from - 1, end_byte = token.to, name = nil, has_error = false, child_nodes = {} }
				--: is(comment_node, Node)
				if innermost_node.node_type ~= "comment" then table.insert(innermost_node.child_nodes, insertion_index, comment_node) end
			end
		end
		local syntax_tree = { root_node = root_node, syntax_errors = syntax_errors } --: is(syntax_tree, syntax.SyntaxTree)
		return results.deliver_later(event_loop, callback, results.success(syntax_tree))
	end }
end

return M
