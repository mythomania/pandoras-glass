-- Compares two syntax trees for what formatting may not change: the tree with its annotations, and the comments with their positions among
-- the nodes. How something is written may differ if the tree is the same. Because the tree has numbers only as doubles,
-- lua/annotated_lua/flat.lua adds the digits of those that a double can't hold. formatting.formatter also compares the bytecode.
local programs = require("formatting.flat_syntax_tree")

local M = {}

-- Lists the comments, line directives and a first line that begins with "#!", each with the number of nodes that begin before it.
local function list_comments(tree, token_kinds)
	--: is(tree, programs.FlatSyntaxTree); is(token_kinds, Map(String, Number))
	--: returns(List(String))
	local comments, node = {}, 1 --: is(comments, List(String))
	local is_comment_kind = {} --: is(is_comment_kind, Set(Number))
	for _, name in ipairs({ "comment", "long_comment", "line_directive", "first_line" }) do is_comment_kind[token_kinds[name] or 0] = true end
	for token_index, kind in ipairs(tree.token_kind) do
		if is_comment_kind[kind] then
			local start_byte = (tree.token_end[token_index - 1] or 0) + 1
			while (tree.node_start[node] or start_byte) < start_byte do node = node + 1 end
			comments[#comments + 1] = node .. " " .. tree.source:sub(start_byte, tree.token_end[token_index]):gsub("\r\n", "\n"):gsub("%s+$", "")
		end
	end
	return comments
end

local function get_line_number(tree, node)
	--: is(tree, programs.FlatSyntaxTree); is(node, Number)
	--: returns(Number)
	local _, line_break_count = tree.source:sub(1, tree.node_start[node] or 1):gsub("\n", "")
	return line_break_count + 1
end

-- Returns a message with the first difference, or nil. Both trees need node_content.
function M.find_difference(tree, other_tree, token_kinds)
	--: is(tree, programs.FlatSyntaxTree); is(other_tree, programs.FlatSyntaxTree); is(token_kinds, Map(String, Number))
	--: returns(Optional(String))
	for node = 1, math.max(#tree.node_kind, #other_tree.node_kind) do
		if tree.node_kind[node] ~= other_tree.node_kind[node] or tree.node_parent[node] ~= other_tree.node_parent[node] or tree.node_field[node] ~= other_tree.node_field[node] or tree.node_content[node] ~= other_tree.node_content[node] then
			return "the tree would be another one from line " .. get_line_number(tree, math.min(node, #tree.node_kind)) .. " on"
		end
	end
	local comments, other_comments = list_comments(tree, token_kinds), list_comments(other_tree, token_kinds)
	for index = 1, math.max(#comments, #other_comments) do
		if comments[index] ~= other_comments[index] then return "a comment would be another one or elsewhere: " .. (comments[index] or other_comments[index] or ""):gsub("^%d+ ", ""):sub(1, 60) end
	end
	return nil
end

return M
