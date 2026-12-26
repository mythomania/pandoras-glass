-- What is said about a note that isn't kept as a text, as the first lines of one: for a Keeping whose notes have fields. What a Notation gets is a single text, which holds all of it.
-- They're lines `"name": value` between two of "---", so that they're also what others put before Markdown. It's always written the same way for the same properties, whatever their order was.
--
--   header.written(properties, body) -> the content. header.read(content) -> the properties, and how many bytes come before the body. header.title(properties)
--   header.name: "title", which is always there, and only once
local json = require("web.json")
local property = require("finding.property")
local schema = require("net.schema")

local M = {}

M.name = property.names.title
local TIME = "unix_seconds"

local function line_of(one)
	--: is(one, property.Property)
	local value = ""
	if one.is == "text" then value = json.write(one.text) elseif one.is == "number" then value = json.write(one.number) elseif one.is == "yes or no" then value = one.is_so and "true" or "false" else value = '{ "' .. TIME .. '": ' .. json.write(one.unix_seconds) .. " }" end
	return json.write(one.name) .. ": " .. value
end
--: is_function(line_of, { property.Property }, { String })

function M.written(properties, body)
	--: is(properties, List(property.Property)); is(body, String)
	local first, lines = {}, {}
	--: is(first, List(String)); is(lines, List(String))
	for _, one in ipairs(properties) do
		if one.name == M.name then first[#first + 1] = line_of(one) else lines[#lines + 1] = line_of(one) end
	end
	table.sort(lines)
	for _, line in ipairs(lines) do first[#first + 1] = line end
	return "---\n" .. table.concat(first, "\n") .. "\n---\n" .. body
end
--: is_function(M.written, { List(property.Property), String }, { String })

function M.read(content)
	--: is(content, String)
	local all, at = {}, content:match("^%-%-%-\n()")
	--: is(all, List(property.Property))
	while at do
		local line, after = content:match("^([^\n]*)\n()", at)
		if not line or not after then return all, 0 end
		if line == "---" then return all, after - 1 end
		at = after
		local quoted, rest = line:match('^("[^"]*"): (.*)$')
		if not quoted or not rest or quoted:find("\\", 1, true) then quoted, rest = line:match('^(".-[^\\]"): (.*)$') end
		local name, value = quoted and json.read(quoted), rest and json.read(rest)
		local own = schema.text(name)
		if own and value ~= nil then
			local text, number = schema.text(value), schema.number(value)
			if text then all[#all + 1] = { is = "text", name = own, text = text }
			elseif number then all[#all + 1] = { is = "number", name = own, number = number }
			elseif value == true or value == false then all[#all + 1] = { is = "yes or no", name = own, is_so = value == true }
			else
				local fields = schema.fields(value)
				local seconds = fields and schema.number(fields[TIME])
				if seconds then all[#all + 1] = { is = "time", name = own, unix_seconds = seconds } end
			end
		end
	end
	return all, 0
end
--: is_function(M.read, { String }, { List(property.Property), Number })

function M.title(properties)
	--: is(properties, List(property.Property))
	return property.texts(properties, M.name)[1] or ""
end
--: is_function(M.title, { List(property.Property) }, { String })

return M
