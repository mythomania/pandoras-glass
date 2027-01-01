-- What the tests of HTML have in common: a tree as lines, as html5lib's tests write it, and values of JSON.
local handed = require("pdog_tests.handed")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local json = require("web.json")
local tree = require("pages.dom_tree")

local NAMESPACED = { ["xml:lang"] = "xml lang", ["xml:space"] = "xml space", ["xmlns:xlink"] = "xmlns xlink", ["xlink:actuate"] = "xlink actuate", ["xlink:arcrole"] = "xlink arcrole",
	["xlink:href"] = "xlink href", ["xlink:role"] = "xlink role", ["xlink:show"] = "xlink show", ["xlink:title"] = "xlink title", ["xlink:type"] = "xlink type" }
--: is(NAMESPACED, Map(String, String))

-- A line of a tree as the tests write it. text: nil for anything else than text.
--: Line = { depth = Number, says = String, is_text = Boolean }

-- As one text, with the texts together that have only a comment between them.
local function joined(lines)
	--: is(lines, List(Line))
	--: returns(String)
	local out, last = {}, nil
	--: is(out, List(String)); is(last, Optional(Line))
	local function done()
		if not last then return end
		local says = last.says
		if last.is_text then says = '"' .. says .. '"' end
		out[#out + 1] = ("  "):rep(last.depth) .. says
	end
	for _, line in ipairs(lines) do
		if last and last.is_text and line.is_text and last.depth == line.depth then last.says = last.says .. line.says else
			done()
			last = line
		end
	end
	done()
	return table.concat(out, "\n")
end

local function lines_of(root, contents, depth)
	--: is(root, tree.Element); is(contents, Map(tree.Element, tree.Element)); is(depth, Number)
	--: returns(List(Line))
	local lines = {}
	--: is(lines, List(Line))
	local function add(at, says, is_text)
		--: is(at, Number); is(says, String); is(is_text, Boolean)
		--: returns()
		lines[#lines + 1] = { depth = at, says = says, is_text = is_text }
	end
	local function look(element, at)
		--: is(element, tree.Element); is(at, Number)
		--: returns()
		for i, node in ipairs(element.child_nodes) do
			eq(node.child_index, i, "the index of a node")
			assert(node.parent == element, "a node doesn't know its parent")
			if node.discriminator == "text" then add(at, node.text, true) else
				add(at, "<" .. (node.element_namespace == "html" and "" or node.element_namespace .. " ") .. node.name .. ">", false)
				local attributes = {}
				--: is(attributes, List(String))
				for name, value in pairs(node.attributes) do attributes[#attributes + 1] = (node.element_namespace ~= "html" and NAMESPACED[name] or name) .. '="' .. value .. '"' end
				table.sort(attributes)
				for _, attribute in ipairs(attributes) do add(at + 1, attribute, false) end
				local content = contents[node]
				if content then
					add(at + 1, "content", false)
					look(content, at + 2)
				end
				look(node, at + 1)
			end
		end
	end
	look(root, depth)
	return lines
end

local function text_in(value)
	--: is(value, Optional(json.Json))
	--: returns(String)
	return type(value) == "string" and value or ""
end

local function list_in(value)
	--: is(value, Optional(json.Json))
	--: returns(List(json.Json))
	if type(value) == "table" and value.discriminator == "list" then return value.items end
	return {}
end

return { joined = joined, lines_of = lines_of, text_in = text_in, list_in = list_in }
