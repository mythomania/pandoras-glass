-- The kernel's descriptions of netlink (data/kernel/netlink), which are written in YAML, for whom the order of the names counts and a number is a text.
--
--   yaml(text) -> a Node, or nil and why
--
--: Node = { text = String, items = List(Node), fields = Map(String, Node), order = List(String) }
--   One of the three has something in it, or none, where nothing is written. text: of a value, without quotes; order: the keys, as written
local reader = require("data.yaml_read")
local tree = require("data.syntax_tree")

return function(text)
	--: is(text, String)
	local read = reader.read(text)
	local top, trouble = read.root.items[1], read.mistakes[1]
	if trouble or not top then return nil, trouble and trouble.error_message or "nothing is in it" end
	local function told(one)
		--: is(one, tree.Node)
		--: returns(Node)
		local same = one.alias_target
		if same then return told(same) end
		local node = { text = one.value, items = {}, fields = {}, order = {} } --: is(node, Node)
		for i, inner in ipairs(one.items) do
			local name = inner.entry.name
			if one.node_type == "record" and name then node.order[#node.order + 1], node.fields[name] = name, told(inner)
			else node.items[i] = told(inner) end
		end
		return node
	end
	return told(top)
end
