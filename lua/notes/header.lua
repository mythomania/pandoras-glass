-- What is said about a note that isn't kept as a text, as the first lines of one: for a Keeping whose notes have fields. What a Notation gets is a single text, which holds all of it.
-- They're lines `"name": value` between two of "---", so that they're also what others put before Markdown. It's always written the same way for the same properties, whatever their order was.
--
--   header.written(properties, body) -> the content. header.read(content) -> the properties, and how many bytes come before the body. header.title(properties)
--   header.name: "title", which is always there, and only once
local json = require("web.json")
local property = require("search.property")
local schema = require("net.json_schema")

local M = {}

M.name = property.names.title
local TIME = "unix_seconds"

local function line_of(one)
	--: is(one, property.Property)
	--: returns(String)
	local value = ""
	if one.discriminator == "text" then value = json.serialize(one.text) elseif one.discriminator == "number" then value = json.serialize(one.number) elseif one.discriminator == "yes or no" then value = one.is_true and "true" or "false" else value = '{ "' .. TIME .. '": ' .. json.serialize(one.unix_seconds) .. " }" end
	return json.serialize(one.name) .. ": " .. value
end

function M.serialize_note(properties, body)
	--: is(properties, List(property.Property)); is(body, String)
	--: returns(String)
	local first, lines = {}, {}
	--: is(first, List(String)); is(lines, List(String))
	for _, one in ipairs(properties) do
		if one.name == M.name then first[#first + 1] = line_of(one) else lines[#lines + 1] = line_of(one) end
	end
	table.sort(lines)
	for _, line in ipairs(lines) do first[#first + 1] = line end
	return "---\n" .. table.concat(first, "\n") .. "\n---\n" .. body
end

function M.read(content)
	--: is(content, String)
	--: returns(List(property.Property), Number)
	local all, at = {}, content:match("^%-%-%-\n()")
	--: is(all, List(property.Property))
	while at do
		local line, after = content:match("^([^\n]*)\n()", at)
		if not line or not after then return all, 0 end
		if line == "---" then return all, after - 1 end
		at = after
		local quoted, rest = line:match('^("[^"]*"): (.*)$')
		if not quoted or not rest or quoted:find("\\", 1, true) then quoted, rest = line:match('^(".-[^\\]"): (.*)$') end
		local name, value = quoted and json.parse(quoted), rest and json.parse(rest)
		local own = schema.text_from_json(name)
		if own and value ~= nil then
			local text, number = schema.text_from_json(value), schema.number_from_json(value)
			if text then all[#all + 1] = { discriminator = "text", name = own, text = text }
			elseif number then all[#all + 1] = { discriminator = "number", name = own, number = number }
			elseif value == true or value == false then all[#all + 1] = { discriminator = "yes or no", name = own, is_true = value == true }
			else
				local fields = schema.fields_from_json(value)
				local seconds = fields and schema.number_from_json(fields[TIME])
				if seconds then all[#all + 1] = { discriminator = "time", name = own, unix_seconds = seconds } end
			end
		end
	end
	return all, 0
end

function M.title(properties)
	--: is(properties, List(property.Property))
	--: returns(String)
	return property.list_texts(properties, M.name)[1] or ""
end

return M
