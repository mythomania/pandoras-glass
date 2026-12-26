-- YAML (1.2.2) as the values of web.json: what descriptions are written in. The first document of a text, with the types of the core schema (section 10.3), so `no` is a text. Tags are passed over but for `!!str`.
-- Refused: names that are lists or records, and `? `. Of a name that is there twice, the last one counts. What has to keep its places and how it's written is for data.yaml_read.
--
--   yaml.read(text) -> value, or nil and why not, with the line. yaml.value(node) -> that of a node of data.yaml_read
local json = require("web.json")
local reader = require("data.yaml_read")
local tree = require("data.tree")

local M = {}

--: local Json = json.Json

function M.read(text)
	--: is(text, String)
	local read = reader.read(text)
	local top = read.root.items[1]
	for _, one in ipairs(read.mistakes) do
		if one.why == reader.TWICE or top and one.at > top.entry.to then continue end
		local _, lines = text:sub(1, one.at):gsub("\n", "")
		return nil, "line " .. lines + 1 .. ": " .. one.why
	end
	if not top or text:find("^%s*$") then return { is = "null" } end
	return M.value(top)
end
--: is_function(M.read, { String }, { Optional(Json), Optional(String) })

function M.value(top)
	--: is(top, tree.Node)
	-- One that is used in many places is made once, as a short text could otherwise become any number of them.
	local made = {} --: is(made, Map(tree.Node, Json))
	local value
	local function new(node)
		--: is(node, tree.Node)
		if node.kind == "record" then
			local fields = {} --: is(fields, Map(String, Json))
			for _, one in ipairs(node.items) do fields[one.entry.name or ""] = value(one) end
			return { is = "object", fields = fields }
		elseif node.kind == "list" then
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(node.items) do items[i] = value(one) end
			return { is = "list", items = items }
		elseif node.kind == "yes or no" then return node.value:lower() == "true"
		elseif node.kind == "number" then
			local octal, n = node.value:match("^0o([0-7]+)$"), tonumber((node.value:gsub("^%+", "")))
			if octal then n = tonumber(octal, 8) end
			-- JSON has neither infinity nor what isn't a number.
			return n and n < math.huge and n > -math.huge and n or node.value
		elseif node.kind == "nothing" then return { is = "null" } end
		return node.value
	end
	--: is_function(new, { tree.Node }, { Json })
	value = function(node)
		--: is(node, tree.Node)
		if node.kind == "same" then
			local other = node.same
			if not other then return { is = "null" } end
			local known = made[other]
			if known == nil then
				known = value(other)
				made[other] = known
			end
			return known
		end
		return new(node)
	end
	--: is_function(value, { tree.Node }, { Json })
	return value(top)
end
--: is_function(M.value, { tree.Node }, { Json })

return M
