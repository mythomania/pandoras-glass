-- How a program's text is built.
--
--   SyntaxReader: language_name. read(text, told): the Syntax of it
--   Syntax: tree: the outermost node, all of the text. problems: where it isn't what the language allows. A reader may stop at the first: then there is nothing below the outermost one
--   Node: what: what it is in any language, "other" if that isn't known. called: what its reader calls it, for people. from_byte (0 is the first) to before to_byte. name: of a function, a type
--     or a variable that comes into being here. is_wrong: whether something in it, but in none of its nodes, isn't allowed. nodes: what it consists of, in the order of the text. Signs and words that are
--     always there aren't among them
--
-- For any Syntax:
--   syntax.at(node, byte) -> the nodes around this byte, from the outermost to the innermost; at the border between two the one that begins there
--   syntax.all(node, what) -> all of that kind in it, in the order of the text
--   syntax.is_text(node, byte) -> whether there is only something for people or a text at this byte, such as a comment
local results = require("results")

local M = {}

--: What = OneOf("file", "function", "type", "variable", "call", "name", "text", "number", "comment", "condition", "loop", "result", "block", "other")
--: Node = { node_type = What, called = String, from_byte = Number, to_byte = Number, name = Optional(results.Content(String)), is_wrong = Boolean, nodes = List(Node) }
--: Problem = { from_byte = Number, to_byte = Number, message = results.Content(String) }
--: Syntax = { tree = Node, problems = List(Problem) }
--: SyntaxReader = { language_name = String, read = results.ReadOnly(Function({ results.Content(String), results.ResultCallback(Syntax) }, { results.Operation })) }

function M.find_path_at_byte(node, byte)
	--: is(node, Node); is(byte, Number)
	--: returns(List(Node))
	local path = { node }
	--: is(path, List(Node))
	while true do
		local inner = nil
		--: is(inner, Optional(Node))
		for _, one in ipairs(node.nodes) do if one.from_byte <= byte and byte < one.to_byte then inner = one end end
		if not inner then return path end
		path[#path + 1], node = inner, inner
	end
end

function M.list_nodes_of_type(node, what)
	--: is(node, Node); is(what, What)
	--: returns(List(Node))
	local found = {}
	--: is(found, List(Node))
	local function look(one)
		--: is(one, Node)
		--: returns()
		if one.node_type == what then found[#found + 1] = one end
		for _, inner in ipairs(one.nodes) do look(inner) end
	end
	look(node)
	return found
end

function M.is_text(node, byte)
	--: is(node, Node); is(byte, Number)
	--: returns(Boolean)
	for _, one in ipairs(M.find_path_at_byte(node, byte)) do if one.node_type == "text" or one.node_type == "comment" then return true end end
	return false
end

return M
