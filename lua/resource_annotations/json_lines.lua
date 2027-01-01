-- Marks as lines of JSON, for resource_annotations.file_shelf: each with all that a property can be. Lines that aren't marks are left alone, and told as lost.
local in_file = require("resource_annotations.file_shelf")
local json = require("web.json")
local property = require("search.property")
local results = require("results")
local schema = require("net.json_schema")

local function read_property(value)
	--: is(value, json.Json)
	--: returns(Optional(property.Property))
	local own = schema.fields_from_json(value)
	if not own then return nil end
	local name, text, number, time, is_so = own.name, own.text, own.number, own.unix_seconds, own.is_so
	if type(name) ~= "string" then return nil end
	if type(text) == "string" then return { discriminator = "text", name = name, text = text } end
	if type(number) == "number" then return { discriminator = "number", name = name, number = number } end
	if type(time) == "number" then return { discriminator = "time", name = name, unix_seconds = time } end
	if type(is_so) == "boolean" then return { discriminator = "yes or no", name = name, is_true = is_so } end
	return nil
end

local M = {}

function M.read(text)
	--: is(text, String)
	--: returns(List(in_file.Entry), List(results.DataLoss))
	local all, losses, number = {}, {}, 0
	--: is(all, List(in_file.Entry)); is(losses, List(results.DataLoss))
	for from, line, stop in text:gmatch("()([^\r\n]*)\r?\n?()") do
		--: is(from, Number); is(line, String); is(stop, Number)
		number = number + 1
		local read = json.parse(line)
		local own = read and schema.fields_from_json(read)
		local note = own and own.note
		if own and type(note) == "string" then
			local properties = {}
			--: is(properties, List(property.Property))
			for _, one in ipairs(schema.items_from_json(own.properties) or {}) do
				local known = read_property(one)
				if known then properties[#properties + 1] = known else losses[#losses + 1] = { lost_item_description = "a property in line " .. number, reason = "it isn't a property" } end
			end
			all[#all + 1] = { reference = note, properties = properties, from_byte = from, to_byte = stop - 1 }
		elseif line:find("%S") then losses[#losses + 1] = { lost_item_description = "line " .. number, reason = "it isn't a valid mark" } end
	end
	return all, losses
end

function M.write(note, properties)
	--: is(note, String)
	--: is(properties, List(property.Property))
	--: returns(Optional(String), Optional(String))
	local items = {}
	--: is(items, List(json.Json))
	for i, one in ipairs(properties) do
		local fields = { name = one.name } --: is(fields, schema.Fields)
		if one.discriminator == "text" then fields.text = one.text elseif one.discriminator == "number" then fields.number = one.number elseif one.discriminator == "time" then fields.unix_seconds = one.unix_seconds else fields.is_so = one.is_true end
		items[i] = { discriminator = "object", fields = fields }
	end
	return json.serialize({ discriminator = "object", fields = { note = note, properties = { discriminator = "list", items = items } } }) .. "\n", nil
end

function M.add(text, new)
	--: is(text, String); is(new, String)
	--: returns(String)
	return text .. ((text == "" or text:find("\n$")) and "" or "\n") .. new
end

local form = { read = M.read, write = M.write, add = M.add } --: is(form, in_file.Form)
return form
