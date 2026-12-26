-- Marks as lines of JSON, for marks.in_file: each with all that a property can be. Lines that aren't marks are left alone, and told as lost.
local in_file = require("marks.in_file")
local json = require("web.json")
local property = require("finding.property")
local results = require("results")
local schema = require("net.schema")

local function read_property(value)
	--: is(value, json.Json)
	local own = schema.fields(value)
	if not own then return nil end
	local name, text, number, time, is_so = own.name, own.text, own.number, own.unix_seconds, own.is_so
	if type(name) ~= "string" then return nil end
	if type(text) == "string" then return { is = "text", name = name, text = text } end
	if type(number) == "number" then return { is = "number", name = name, number = number } end
	if type(time) == "number" then return { is = "time", name = name, unix_seconds = time } end
	if type(is_so) == "boolean" then return { is = "yes or no", name = name, is_so = is_so } end
	return nil
end
--: is_function(read_property, { json.Json }, { Optional(property.Property) })

local M = {}

function M.read(text)
	--: is(text, String)
	local all, losses, number = {}, {}, 0
	--: is(all, List(in_file.Entry)); is(losses, List(results.Loss))
	for from, line, stop in text:gmatch("()([^\r\n]*)\r?\n?()") do
		--: is(from, Number); is(line, String); is(stop, Number)
		number = number + 1
		local read = json.read(line)
		local own = read and schema.fields(read)
		local note = own and own.note
		if own and type(note) == "string" then
			local properties = {}
			--: is(properties, List(property.Property))
			for _, one in ipairs(schema.items(own.properties) or {}) do
				local known = read_property(one)
				if known then properties[#properties + 1] = known else losses[#losses + 1] = { what = "something about what is in line " .. number, why = "it isn't a property" } end
			end
			all[#all + 1] = { note = note, properties = properties, from_byte = from, to_byte = stop - 1 }
		elseif line:find("%S") then losses[#losses + 1] = { what = "line " .. number, why = "it isn't a mark" } end
	end
	return all, losses
end
--: is_function(M.read, { String }, { List(in_file.Entry), List(results.Loss) })

function M.write(note, properties)
	--: is(note, String)
	--: is(properties, List(property.Property))
	local items = {}
	--: is(items, List(json.Json))
	for i, one in ipairs(properties) do
		local fields = { name = one.name } --: is(fields, schema.Fields)
		if one.is == "unread text" then return nil, "a text that isn't read yet can't be kept there" end
		if one.is == "text" then fields.text = one.text elseif one.is == "number" then fields.number = one.number elseif one.is == "time" then fields.unix_seconds = one.unix_seconds else fields.is_so = one.is_so end
		items[i] = { is = "object", fields = fields }
	end
	return json.write({ is = "object", fields = { note = note, properties = { is = "list", items = items } } }) .. "\n", nil
end
--: is_function(M.write, { String, List(property.Property) }, { Optional(String), Optional(String) })

function M.add(text, new) return text .. ((text == "" or text:find("\n$")) and "" or "\n") .. new end
--: is_function(M.add, { String, String }, { String })

local form = { read = M.read, write = M.write, add = M.add } --: is(form, in_file.Form)
return form
