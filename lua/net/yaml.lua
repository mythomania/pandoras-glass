-- Converts YAML 1.2.2 to the values of web.json. Types follow the core schema (section 10.3), so `no` is a string. Tags other than `!!str`
-- are ignored. Use data.yaml_read to keep positions and formatting.
local json = require("web.json")
local yaml_parser = require("data.yaml_read")
local syntax_tree = require("data.syntax_tree")

local M = {}

--: local Json = json.Json

-- Reads the first document. Returns nil and an error message with the line number for invalid YAML, and also for keys that are lists or
-- mappings and for explicit keys (`? `). If a key occurs twice, the last value counts.
function M.parse_yaml(text)
	--: is(text, String)
	--: returns(Optional(Json), Optional(String))
	local parsed = yaml_parser.read(text)
	local root = parsed.root.items[1]
	for _, mistake in ipairs(parsed.mistakes) do
		if mistake.error_message == yaml_parser.TWICE or root and mistake.byte_offset > root.entry.end_byte then continue end
		local _, line_breaks = text:sub(1, mistake.byte_offset):gsub("\n", "")
		return nil, "line " .. line_breaks + 1 .. ": " .. mistake.error_message
	end
	if not root or text:find("^%s*$") then return { discriminator = "null" } end
	return M.json_from_node(root)
end

function M.json_from_node(root)
	--: is(root, syntax_tree.Node)
	--: returns(Json)
	-- An aliased node is converted only once. Otherwise a short text with nested aliases could produce an enormous value.
	local values_by_node = {} --: is(values_by_node, Map(syntax_tree.Node, Json))
	local convert
	local function convert_node(node)
		--: is(node, syntax_tree.Node)
		--: returns(Json)
		if node.node_type == "record" then
			local fields = {} --: is(fields, Map(String, Json))
			for _, field in ipairs(node.items) do fields[field.entry.name or ""] = convert(field) end
			return { discriminator = "object", fields = fields }
		elseif node.node_type == "list" then
			local items = {} --: is(items, List(Json))
			for i, item in ipairs(node.items) do items[i] = convert(item) end
			return { discriminator = "list", items = items }
		elseif node.node_type == "yes or no" then return node.value:lower() == "true"
		elseif node.node_type == "number" then
			local octal, number_value = node.value:match("^0o([0-7]+)$"), tonumber((node.value:gsub("^%+", "")))
			if octal then number_value = tonumber(octal, 8) end
			-- JSON has neither infinities nor NaN.
			return number_value and number_value < math.huge and number_value > -math.huge and number_value or node.value
		elseif node.node_type == "nothing" then return { discriminator = "null" } end
		return node.value
	end
	convert = function(node)
		--: is(node, syntax_tree.Node)
		--: returns(Json)
		if node.node_type == "same" then
			local target = node.alias_target
			if not target then return { discriminator = "null" } end
			local known = values_by_node[target]
			if known == nil then
				known = convert(target)
				values_by_node[target] = known
			end
			return known
		end
		return convert_node(node)
	end
	return convert(root)
end

return M
