-- What the compiler has to know of a syntax tree, whatever it makes of it.
--
--   strip(node) -> the expression without parentheses around it
--   each(node or list, visit): visit(node) for each node in it, but not for what is inside of an annotation; if it gives
--     false, not for what is inside of that one
--   text(source, node) -> how it is written, without spaces and comments: two that are the same read the same place
local children = require("annotated_lua.syntax").children

local tree = {}

-- The operators that give true or false, in Lua and in JavaScript.
tree.IS_COMPARISON = { ["==="] = true, ["!=="] = true, ["<"] = true, [">"] = true, ["<="] = true, [">="] = true }
tree.COMPARISONS = { ["=="] = true, ["~="] = true, ["<"] = true, [">"] = true, ["<="] = true, [">="] = true }

function tree.strip(node)
	while node.type == "Paren" do
		node = node.expr
	end
	return node
end

function tree.each(node, visit)
	if not node.type then
		for _, one in ipairs(node) do
			tree.each(one, visit)
		end
		return
	elseif visit(node) == false or node.type == "Annotation" then
		return
	end
	for _, name in ipairs(children[node.type]) do
		if node[name] then
			tree.each(node[name], visit)
		end
	end
end

function tree.text(source, node)
	node = tree.strip(node)
	if node.type == "Name" then
		return node.name
	elseif node.type == "Index" then
		local key = tree.strip(node.key)
		return tree.text(source, node.object) .. (key.type == "String" and "." .. key.value or "[" .. tree.text(source, key) .. "]")
	end
	return (source:sub(node.from, node.to):gsub("%s+", " "))
end

return tree
