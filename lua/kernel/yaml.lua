-- Reads the part of YAML that the kernel's descriptions of netlink use (data/kernel/netlink): maps, lists, both also in one line, texts over several lines,
-- and names for what is used twice.
--
--   yaml(text) -> a Node, or nil and why
--
--: Node = { text = String, items = List(Node), fields = Map(String, Node), order = List(String) }
--   One of the three has something in it, or none, where nothing is written. text: of a value, without quotes; order: the keys, as written
--: Line = { indent = Number, text = String, number = Number }
--: Reading = { lines = List(Line), at = Number, names = Map(String, Node), trouble = Optional(String) }

local function new(text)
	--: is(text, String)
	return { text = text, items = {}, fields = {}, order = {} }
end
--: is_function(new, { String }, { Node })

local function put(node, key, value)
	--: is(node, Node); is(key, String); is(value, Node)
	if not node.fields[key] then node.order[#node.order + 1] = key end
	node.fields[key] = value
end

local function without_comment(text)
	--: is(text, String)
	local quote = ""
	for at = 1, #text do
		local one = text:sub(at, at)
		if quote ~= "" then
			if one == quote then quote = "" end
		elseif (one == '"' or one == "'") and (at == 1 or text:sub(at - 1, at - 1):find("[%s:,%[]")) then
			quote = one
		elseif one == "#" and (at == 1 or text:sub(at - 1, at - 1):find("%s")) then
			return (text:sub(1, at - 1):gsub("%s+$", ""))
		end
	end
	return (text:gsub("%s+$", ""))
end

local function plain(text)
	--: is(text, String)
	return new(text:match('^"(.*)"$') or text:match("^'(.*)'$") or text)
end

-- `[a, {b: c}]`. Returns the node and where it ends.
local function flow(text, at)
	--: is(text, String); is(at, Number)
	at = text:find("%S", at) or #text + 1
	local opens = text:sub(at, at)
	if opens ~= "[" and opens ~= "{" then
		local last = (text:find("[,%]}]", at) or #text + 1) - 1
		return plain((text:sub(at, last):gsub("%s+$", ""))), last + 1
	end
	local node, closes = new(""), opens == "[" and "]" or "}"
	at = at + 1
	while at <= #text do
		at = text:find("%S", at) or #text + 1
		local one = text:sub(at, at)
		if one == closes then return node, at + 1 end
		if one == "," then
			at = at + 1
		elseif opens == "[" then
			local item, after = flow(text, at)
			node.items[#node.items + 1] = item
			at = after
		else
			local key, after = text:match("^([^:]-)%s*:%s*()", at)
			if not key then return node, #text + 1 end
			local value, stop = flow(text, tonumber(after) or #text)
			put(node, key, value)
			at = stop
		end
	end
	return node, at
end
--: is_function(flow, { String, Number }, { Node, Number })

local block

-- What stands behind a key or a dash; indent: of that line. What continues it is deeper.
local function value(reading, text, indent)
	--: is(reading, Reading); is(text, String); is(indent, Number)
	local name, rest = text:match("^&(%S+)%s*(.*)$")
	if name then
		local own = value(reading, rest or "", indent)
		reading.names[name] = own
		return own
	end
	name = text:match("^%*(%S+)$")
	if name then
		local known = reading.names[name]
		if not known then reading.trouble = reading.trouble ?? "nothing is called " .. name end
		return known ?? new("")
	end
	if text == "" then
		local next_ = reading.lines[reading.at]
		-- A list below a key can begin at the key's own column.
		local is_text = next_ and next_.indent > indent and not next_.text:find("^%-") and not next_.text:find("^[%w_-]+:%s") and not next_.text:find("^[%w_-]+:$")
		if next_ and not is_text and (next_.indent > indent or next_.indent == indent and next_.text:find("^%-")) then return block(reading, next_.indent) end
		if not is_text then return new("") end
	end
	local parts = { text:find("^[|>][-+]?$") and "" or text }
	while true do
		local next_ = reading.lines[reading.at]
		if not next_ or next_.indent <= indent then break end
		parts[#parts + 1] = next_.text
		reading.at = reading.at + 1
	end
	local whole = (table.concat(parts, " "):gsub("^%s+", ""))
	if text:find("^[%[{]") then return (flow(whole, 1)) end
	return plain(whole)
end
--: is_function(value, { Reading, String, Number }, { Node })

function block(reading, indent)
	--: is(reading, Reading); is(indent, Number)
	local node = new("")
	while true do
		local line = reading.lines[reading.at]
		if not line or line.indent < indent or reading.trouble then break end
		if line.indent > indent then
			reading.trouble = "line " .. line.number .. " stands too far to the right"
			break
		end
		local dash, item = line.text:match("^(%-%s*)(.*)$")
		if dash and (item == "" or #dash > 1) then
			if item and item:find("^[%w_-]+:%s") or item and item:find("^[%w_-]+:$") then
				-- A map that begins behind the dash.
				reading.lines[reading.at] = { indent = indent + #dash, text = item, number = line.number }
				node.items[#node.items + 1] = block(reading, indent + #dash)
			else
				reading.at = reading.at + 1
				node.items[#node.items + 1] = value(reading, item or "", indent)
			end
		else
			local key, rest = line.text:match("^([^:]+):%s+(.*)$")
			if not key then key, rest = line.text:match("^([^:]+):$"), "" end
			if not key then
				reading.trouble = "line " .. line.number .. " has no key"
				break
			end
			reading.at = reading.at + 1
			put(node, key, value(reading, rest or "", indent))
		end
	end
	return node
end
--: is_function(block, { Reading, Number }, { Node })

return function(text)
	--: is(text, String)
	local reading = { lines = {}, at = 1, names = {}, trouble = nil }
	--: is(reading, Reading)
	local number = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		number = number + 1
		local indent, rest = line:match("^( *)(.*)$")
		rest = without_comment(rest or "")
		if rest ~= "" and rest ~= "---" and rest ~= "..." then reading.lines[#reading.lines + 1] = { indent = #(indent or ""), text = rest, number = number } end
	end
	local node = block(reading, 0)
	if reading.trouble then return nil, reading.trouble end
	return node
end
