-- What stands before a text in Markdown between two lines of "---": properties, in YAML. Only the lines of a property change that is changed; comments, their order, how
-- the others are written, and what isn't understood stay. Only a comment behind a value that is changed goes with it.
--
--   front.read(content) -> properties, body_from: how many bytes come before the text. A list is several properties with one name; what is in something else isn't told
--   front.change(content, taken, put, rules) -> the content, or nil and why. rules.lists: names that are always lists there. In YAML a property is called as `rules.written` says, if it does
--   front.links(content) -> each "[[Note]]" in a value: { name, address: with the brackets, from_source, to_source }
--   front.property(name, value) -> what a value of JSON is as properties
local json = require("web.json")
local property = require("finding.property")
local schema = require("net.schema")
local yaml = require("net.yaml")

local M = {}

--: Rules = { lists = Set(String), written = Map(String, String) }
-- from_byte: 1 is the first. to_byte: with the end of its last line
--: Entry = { name = String, from_byte = Number, to_byte = Number }
--: Front = { entries = List(Entry), inner_from = Number, inner_to = Number, body_from = Number, ends = String }

local function name_in(line)
	--: is(line, String)
	local quoted = line:match('^"([^"\\]*)"%s*:%s') or line:match("^'([^']*)'%s*:%s")
	if quoted then return quoted end
	return line:match("^([^%s#%-\"'%[%]{},&*!|>%%@`][^:]-)%s*:%s") or line:match("^(%-[^%s:][^:]-)%s*:%s")
end

-- nil: there is none.
local function find(content)
	--: is(content, String)
	local start, ends = content:match("^%-%-%-[ \t]*()(\r?\n)")
	if not start or not ends then return nil end
	local entries, at, inner_from = {}, start + #ends, start + #ends
	--: is(entries, List(Entry))
	while true do
		local line, next_at = content:match("^([^\n]*)\n()", at)
		if not line or not next_at then
			line, next_at = content:sub(at), #content + 1
			if line == "" then return nil end
		end
		line = line:gsub("\r$", "")
		if line:find("^%-%-%-[ \t]*$") or line:find("^%.%.%.[ \t]*$") then return { entries = entries, inner_from = inner_from, inner_to = at, body_from = next_at - 1, ends = ends } end
		if next_at > #content then return nil end
		local name, last = name_in(line .. " "), entries[#entries]
		if name then entries[#entries + 1] = { name = name, from_byte = at, to_byte = next_at - 1 }
		-- Empty lines and comments belong to nothing, unless something follows that goes on with the last one.
		elseif last and not line:find("^%s*$") and not line:find("^#") then last.to_byte = next_at - 1 end
		at = next_at
	end
end
--: is_function(find, { String }, { Optional(Front) })

function M.property(name, value)
	--: is(name, String); is(value, json.Json)
	local all = {}
	--: is(all, List(property.Property))
	local function add(one)
		--: is(one, json.Json)
		if type(one) == "string" then all[#all + 1] = { is = "text", name = name, text = one }
		elseif type(one) == "number" then all[#all + 1] = { is = "number", name = name, number = one }
		elseif type(one) == "boolean" then all[#all + 1] = { is = "yes or no", name = name, is_so = one } end
	end
	--: is_function(add, { json.Json }, {})
	local items = schema.items(value)
	if items then for _, one in ipairs(items) do add(one) end else add(value) end
	return all
end
--: is_function(M.property, { String, json.Json }, { List(property.Property) })

local function value_of(content, entry)
	--: is(content, String); is(entry, Entry)
	local read = yaml.read((content:sub(entry.from_byte, entry.to_byte):gsub("\r", "")))
	local fields = read ~= nil and schema.fields(read) or nil
	return fields and fields[entry.name]
end
--: is_function(value_of, { String, Entry }, { Optional(json.Json) })

local function is_understood(value)
	--: is(value, Optional(json.Json))
	for _, one in ipairs(value ~= nil and schema.items(value) or {}) do if type(one) == "table" and one.is ~= "null" then return false end end
	return value ~= nil and schema.fields(value) == nil
end
--: is_function(is_understood, { Optional(json.Json) }, { Boolean })

-- Those for whom others have another name.
local TOLD = { tags = property.names.tag, aliases = "alias" }
--: is(TOLD, Map(String, String))
-- Obsidian also takes several in one text.
local function several(name, value)
	--: is(name, String); is(value, json.Json)
	if (name ~= "tags" and name ~= "tag") or type(value) ~= "string" then return value end
	local items = {}
	--: is(items, List(json.Json))
	for one in value:gmatch("[^%s,]+") do items[#items + 1] = one end
	return { is = "list", items = items }
end
--: is_function(several, { String, json.Json }, { json.Json })
local function properties_of(content, entry)
	--: is(content, String); is(entry, Entry)
	local value = value_of(content, entry)
	if value == nil then return {} end
	local all = M.property(TOLD[entry.name] or entry.name, several(entry.name, value))
	if all[1] and all[1].name == property.names.tag then for _, one in ipairs(all) do if one.is == "text" then one.text = one.text:gsub("^#", "") else continue end end end
	return all
end
--: is_function(properties_of, { String, Entry }, { List(property.Property) })

function M.read(content)
	--: is(content, String)
	local front, all = find(content), {}
	--: is(all, List(property.Property))
	if not front then return all, 0 end
	for _, entry in ipairs(front.entries) do for _, one in ipairs(properties_of(content, entry)) do all[#all + 1] = one end end
	return all, front.body_from
end
--: is_function(M.read, { String }, { List(property.Property), Number })

--: LinkThere = { name = String, address = String, from_source = Number, to_source = Number }
function M.links(content)
	--: is(content, String)
	local front, all = find(content), {}
	--: is(all, List(LinkThere))
	for _, entry in ipairs(front and front.entries or {}) do
		for from, target, to in content:sub(entry.from_byte, entry.to_byte):gmatch("()%[%[([^%[%]\n|]+)[^%[%]\n]*%]%]()") do
			all[#all + 1] = { name = TOLD[entry.name] or entry.name, address = "[[" .. target .. "]]", from_source = entry.from_byte + from - 2, to_source = entry.from_byte + to - 2 }
		end
	end
	return all
end
--: is_function(M.links, { String }, { List(LinkThere) })

local function same(a, b)
	--: is(a, property.Property); is(b, property.Property)
	if a.is == "text" and b.is == "text" then return a.text == b.text elseif a.is == "number" and b.is == "number" then return a.number == b.number
	elseif a.is == "time" and b.is == "time" then return a.unix_seconds == b.unix_seconds elseif a.is == "yes or no" and b.is == "yes or no" then return a.is_so == b.is_so else return false end
end
--: is_function(same, { property.Property, property.Property }, { Boolean })
M.same = same

-- As short as it can be and still be read as the same.
local function scalar(one, is_in_brackets)
	--: is(one, property.Property); is(is_in_brackets, Boolean)
	if one.is == "number" then return json.number(one.number), nil elseif one.is == "yes or no" then return one.is_so and "true" or "false", nil
	elseif one.is == "time" then return nil, "it has days and times without a zone, as texts" end
	local text = one.text
	-- Older programs take more words for yes and no.
	local low = text:lower()
	local is_word = low == "yes" or low == "no" or low == "on" or low == "off" or low == "y" or low == "n"
	if text ~= "" and not is_word and not text:find("[%z\1-\31\"'#]") and not text:find(":%s") and not text:find(":$") and not text:find("^[%-?:,%[%]{}&*!|>%%@`=]") and not text:find("^%s") and not text:find("%s$") and not (is_in_brackets and text:find("[,%[%]{}]")) then
		local read = yaml.read("x: " .. text)
		local fields = read ~= nil and schema.fields(read) or nil
		if fields and fields.x == text then return text, nil end
	end
	if not json.is_utf8(text) then return nil, "it isn't UTF-8" end
	return json.text(text), nil
end
--: is_function(scalar, { property.Property, Boolean }, { Optional(String), Optional(String) })

local function key_written(name)
	--: is(name, String)
	if name_in(name .. ": ") == name and not name:find("[#\"']") and not name:find("^[%d.]+$") then return name end
	return json.text(name)
end

function M.change(content, taken, put, rules)
	--: is(content, String); is(taken, List(property.Property)); is(put, List(property.Property)); is(rules, Rules)
	local front, order, wanted = find(content), {}, {}
	--: is(order, List(String)); is(wanted, Map(String, List(property.Property)))
	local entry_of = {}
	--: is(entry_of, Map(String, Entry))
	if front then for _, entry in ipairs(front.entries) do
		local name = TOLD[entry.name] or (entry.name == "tag" and property.names.tag) or entry.name
		if not entry_of[name] then entry_of[name] = entry end
	end end
	local function now(name)
		--: is(name, String)
		local known = wanted[name]
		if known then return known end
		local entry, all = entry_of[name], {}
		--: is(all, List(property.Property))
		if entry then all = properties_of(content, entry) end
		order[#order + 1], wanted[name] = name, all
		return all
	end
	--: is_function(now, { String }, { List(property.Property) })
	for _, one in ipairs(taken) do
		local all, found = now(one.name), nil
		--: is(found, Optional(Number))
		for i, own in ipairs(all) do if not found and same(own, one) then found = i end end
		if not found then return nil, "it has no such " .. one.name end
		table.remove(all, found)
	end
	for _, one in ipairs(put) do
		if one.name == "" then return nil, "a property needs a name" end
		local all = now(one.name)
		all[#all + 1] = one
	end

	local ends = front and front.ends or content:match("\r?\n") or "\n"
	-- From the last to the first, so that the places of the others stay.
	table.sort(order, function(a, b)
		local first, second = entry_of[a], entry_of[b]
		if first and second then return first.from_byte > second.from_byte end
		if first or second then return second ~= nil end
		return a < b
	end)
	local added = {}
	--: is(added, List(String))
	for _, name in ipairs(order) do
		local all, entry = wanted[name] or {}, entry_of[name]
		local before = entry and content:sub(entry.from_byte, entry.to_byte) or ""
		local key = entry and before:match("^(\"[^\"]*\"%s*:)") or entry and before:match("^('[^']*'%s*:)") or entry and before:match("^([^:]*:)") or key_written(rules.written[name] or name) .. ":"
		local text = ""
		local in_brackets = before:find("^[^\n]*:%s*%[") ~= nil
		local was_list = in_brackets or before:find("\n%s*%-") ~= nil
		if entry and not is_understood(value_of(content, entry)) then return nil, name .. " says something there that isn't understood here" end
		if #all == 1 and not was_list and not rules.lists[name] then
			local first = all[1]
			if first then
				local value, why = scalar(first, false)
				if not value then return nil, why end
				text = key .. " " .. value .. ends
			end
		elseif #all > 0 then
			local values, indent = {}, before:match("\n([ \t]*)%-") or "  "
			--: is(values, List(String))
			for i, one in ipairs(all) do
				local value, why = scalar(one, in_brackets)
				if not value then return nil, why end
				values[i] = value
			end
			if in_brackets then text = key .. " [" .. table.concat(values, ", ") .. "]" .. ends
			else text = key .. ends .. indent .. "- " .. table.concat(values, ends .. indent .. "- ") .. ends end
		end
		if entry then content = content:sub(1, entry.from_byte - 1) .. text .. content:sub(entry.to_byte + 1)
		else table.insert(added, 1, text) end
	end
	table.sort(added)
	local new = table.concat(added)
	local there = find(content)
	if there then
		content = content:sub(1, there.inner_to - 1) .. new .. content:sub(there.inner_to)
		-- Nothing is left between the lines.
		if new == "" and content:sub(there.inner_from, there.inner_to - 1) == "" and front and front.inner_from < front.inner_to then content = content:sub(there.body_from + 1) end
	elseif new ~= "" then content = "---" .. ends .. new .. "---" .. ends .. content end
	return content, nil
end
--: is_function(M.change, { String, List(property.Property), List(property.Property), Rules }, { Optional(String), Optional(String) })

return M
