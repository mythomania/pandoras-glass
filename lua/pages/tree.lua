-- A page as a tree: what HTML says, or what a Document was made into.
--
--   tree.element(name, attributes, from_byte) -> an Element with nothing in it. tree.text(text) -> a Text
--   tree.add(parent, node), tree.insert(parent, node, before): before: a child of parent, or nil for the end. A node that is elsewhere is taken away there
--   tree.remove(node)
--   tree.all(element, name) -> all elements in it with this name, in order. name: nil for any
--   tree.words(element) -> all text in it
local M = {}

-- kind: which language it is of. attributes: names are small, but for those that SVG and MathML write otherwise. from_byte: where its tag begins in the source; -1 if it isn't written
-- there. index: which child of its parent it is.
--: Element = { discriminator = "element", name = String, kind = OneOf("html", "svg", "math"), attributes = Map(String, String), nodes = List(Node), parent = Optional(Element), index = Number, from_byte = Number }
--: Text = { discriminator = "text", text = String, parent = Optional(Element), index = Number }
--: Node = OneOf(Element, Text)
-- quirks: how the page is to be laid out: "no", "limited" or "quirks", as the HTML standard has it.
--: Page = { root = Element, quirks = OneOf("no", "limited", "quirks") }

function M.element(name, attributes, from_byte, kind)
	--: is(name, String); is(from_byte, Number); is(attributes, Map(String, String)); is(kind, Optional(OneOf("html", "svg", "math")))
	--: returns(Element)
	return { discriminator = "element", name = name, kind = kind or "html", attributes = attributes, nodes = {}, parent = nil, index = 0, from_byte = from_byte }
end

function M.text(text)
	--: is(text, String)
	--: returns(Text)
	return { discriminator = "text", text = text, parent = nil, index = 0 }
end

local function number_from(parent, first)
	--: is(parent, Element); is(first, Number)
	--: returns()
	for i = first, #parent.nodes do
		local node = parent.nodes[i]
		if node then node.index = i end
	end
end

function M.remove(node)
	--: is(node, Node)
	--: returns()
	local parent = node.parent
	if not parent then return end
	table.remove(parent.nodes, node.index)
	number_from(parent, node.index)
	node.parent, node.index = nil, 0
end

function M.insert(parent, node, before)
	--: is(parent, Element); is(node, Node); is(before, Optional(Node))
	--: returns()
	M.remove(node)
	node.parent = parent
	if before and before.parent == parent then
		table.insert(parent.nodes, before.index, node)
		number_from(parent, before.index)
	else
		parent.nodes[#parent.nodes + 1] = node
		node.index = #parent.nodes
	end
end

function M.append_child(parent, node)
	--: is(parent, Element); is(node, Node)
	--: returns()
	M.insert(parent, node, nil)
end

function M.list_elements_by_name(element, name)
	--: is(element, Element); is(name, Optional(String))
	--: returns(List(Element))
	local found = {}
	--: is(found, List(Element))
	local function look(one)
		--: is(one, Element)
		--: returns()
		for _, node in ipairs(one.nodes) do
			if node.discriminator == "element" then
				if not name or node.name == name then found[#found + 1] = node end
				look(node)
			else continue end
		end
	end
	look(element)
	return found
end

function M.get_text_content(element)
	--: is(element, Element)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	local function look(one)
		--: is(one, Element)
		--: returns()
		for _, node in ipairs(one.nodes) do
			if node.discriminator == "text" then out[#out + 1] = node.text else look(node) end
		end
	end
	look(element)
	return table.concat(out)
end

return M
