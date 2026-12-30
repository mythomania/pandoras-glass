-- YAML (1.2.2) as the values of web.json: what descriptions are written in. The first document of a text, with the types of the core schema (section 10.3), so `no` is a text. Tags are passed over but for `!!str`.
-- Refused: names that are lists or records, and `? `. Of a name that is there twice, the last one counts. What has to keep its places and how it's written is for data.yaml_read.
--
--   yaml.read(text) -> value, or nil and why not, with the line. yaml.value(node) -> that of a node of data.yaml_read
local json = require("web.json")
local reader = require("data.yaml_read")
local tree = require("data.syntax_tree")

local M = {}

--: local Json = json.Json

function M.read(text)
	--: is(text, String)
	--: returns(Optional(Json), Optional(String))
	local read = reader.read(text)
	local top = read.root.items[1]
	for _, one in ipairs(read.mistakes) do
		if one.error_message == reader.TWICE or top and one.byte_offset > top.entry.end_byte then continue end
		local _, lines = text:sub(1, one.byte_offset):gsub("\n", "")
		return nil, "line " .. lines + 1 .. ": " .. one.error_message
	end
	if not top or text:find("^%s*$") then return { discriminator = "null" } end
	return M.value(top)
end

function M.value(top)
	--: is(top, tree.Node)
	--: returns(Json)
	-- One that is used in many places is made once, as a short text could otherwise become any number of them.
	local made = {} --: is(made, Map(tree.Node, Json))
	local value
	local function new(node)
		--: is(node, tree.Node)
		--: returns(Json)
		if node.node_type == "record" then
			local fields = {} --: is(fields, Map(String, Json))
			for _, one in ipairs(node.items) do fields[one.entry.name or ""] = value(one) end
			return { discriminator = "object", fields = fields }
		elseif node.node_type == "list" then
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(node.items) do items[i] = value(one) end
			return { discriminator = "list", items = items }
		elseif node.node_type == "yes or no" then return node.value:lower() == "true"
		elseif node.node_type == "number" then
			local octal, n = node.value:match("^0o([0-7]+)$"), tonumber((node.value:gsub("^%+", "")))
			if octal then n = tonumber(octal, 8) end
			-- JSON has neither infinity nor what isn't a number.
			return n and n < math.huge and n > -math.huge and n or node.value
		elseif node.node_type == "nothing" then return { discriminator = "null" } end
		return node.value
	end
	value = function(node)
		--: is(node, tree.Node)
		--: returns(Json)
		if node.node_type == "same" then
			local other = node.alias_target
			if not other then return { discriminator = "null" } end
			local known = made[other]
			if known == nil then
				known = value(other)
				made[other] = known
			end
			return known
		end
		return new(node)
	end
	return value(top)
end

return M
