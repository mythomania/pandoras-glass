-- Describes the syntax tree of a program in any language, and finds nodes in it.
local results = require("results")

local M = {}

--: SyntaxNodeType = OneOf("file", "function", "type", "variable", "call", "name", "text", "number", "comment", "condition", "loop", "result", "block", "other")
-- node_type: "other" if the reader has no general type for it. grammar_name: The type in the reader's grammar.
-- start_byte is 0-based, end_byte is exclusive. name: Of a function, type or variable that is declared here. has_error: Something directly
-- in it, not in a child node, isn't allowed.
-- child_nodes: In the order of the text, without fixed symbols and keywords.
--: SyntaxNode = { node_type = SyntaxNodeType, grammar_name = String, start_byte = Number, end_byte = Number, name = Optional(results.Content(String)), has_error = Boolean, child_nodes = List(SyntaxNode) }
--: MarkupSyntaxError = { start_byte = Number, end_byte = Number, message = results.Content(String) }
-- root_node: Covers the whole text. A reader can stop at the first error; then the root node has no child nodes.
--: SyntaxTree = { root_node = SyntaxNode, syntax_errors = List(MarkupSyntaxError) }
local SyntaxReader = {} --: is_interface(SyntaxReader)
SyntaxReader.language_name = {} --: is_interface_field(SyntaxReader.language_name, String)
function SyntaxReader.parse(parsed_source_text, on_syntax_reader_parse_result)
	--: is(parsed_source_text, results.Content(String))
	--: is(on_syntax_reader_parse_result, results.ResultCallback(SyntaxTree))
	--: returns(results.Operation)
end

-- Lists the nodes that contain the byte, outermost first.
function M.find_path_at_byte(node, byte)
	--: is(node, SyntaxNode); is(byte, Number)
	--: returns(List(SyntaxNode))
	local path = { node }
	--: is(path, List(SyntaxNode))
	while true do
		local child_node = nil
		--: is(child_node, Optional(SyntaxNode))
		for _, candidate in ipairs(node.child_nodes) do if candidate.start_byte <= byte and byte < candidate.end_byte then child_node = candidate end end
		if not child_node then return path end
		path[#path + 1], node = child_node, child_node
	end
end

-- Includes the node itself and lists them in the order of the text.
function M.list_nodes_of_type(node, node_type)
	--: is(node, SyntaxNode); is(node_type, SyntaxNodeType)
	--: returns(List(SyntaxNode))
	local matching_nodes = {}
	--: is(matching_nodes, List(SyntaxNode))
	local function search(current_node)
		--: is(current_node, SyntaxNode)
		--: returns()
		if current_node.node_type == node_type then matching_nodes[#matching_nodes + 1] = current_node end
		for _, child_node in ipairs(current_node.child_nodes) do search(child_node) end
	end
	search(node)
	return matching_nodes
end

function M.is_in_text_or_comment(node, byte)
	--: is(node, SyntaxNode); is(byte, Number)
	--: returns(Boolean)
	for _, path_node in ipairs(M.find_path_at_byte(node, byte)) do if path_node.node_type == "text" or path_node.node_type == "comment" then return true end end
	return false
end

M.SyntaxReader = SyntaxReader
M.syntax_interface_function_effects = {
	[SyntaxReader.parse] = { changes_nothing_observable = true },
}
--: is(M.syntax_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
