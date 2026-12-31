-- The types of the arguments and results of a service (net.service), as its description defines them. The values are JSON values of
-- web.json, whatever format they travel in, except that a text can hold arbitrary bytes if its type is "bytes".
local json = require("web.json")

local M = {}

--: local Json = json.Json
-- format: The description's own name for the format, such as "date-time".
-- choices: The only allowed values, or nil if there is no such list.
-- min_length, max_length, min_value, max_value, min_items, max_items: Inclusive limits, or nil for none.
--: TextDataType = { discriminator = "text", format = Optional(String), choices = Optional(List(String)), pattern = Optional(String), min_length = Optional(Number), max_length = Optional(Number) }
--: NumberDataType = { discriminator = "number", is_integer = Boolean, format = Optional(String), choices = Optional(List(Number)), min_value = Optional(Number), max_value = Optional(Number) }
--: BooleanDataType = { discriminator = "boolean" }
--: NullDataType = { discriminator = "null" }
--: BytesDataType = { discriminator = "bytes", format = Optional(String) }
--: ListDataType = { discriminator = "list", element_type = DataType, min_items = Optional(Number), max_items = Optional(Number) }
-- additional_fields_type: The type of fields that aren't in `fields`, or nil if no other fields are allowed.
--: RecordDataType = { discriminator = "record", fields = List(Field), additional_fields_type = Optional(DataType) }
-- "any_of": A value has to match at least one of member_types. "all_of": It has to match all of them.
--: AnyOfDataType = { discriminator = "any_of", member_types = List(DataType) }
--: AllOfDataType = { discriminator = "all_of", member_types = List(DataType) }
-- name: A key of the service's NamedDataTypes.
--: NamedDataType = { discriminator = "named", name = String }
-- The description doesn't restrict the value, or its type is unknown. reason: What the description says instead, or why the type is
-- unknown.
--: AnyDataType = { discriminator = "any", reason = String }
--: DataType = OneOf(TextDataType, NumberDataType, BooleanDataType, NullDataType, BytesDataType, ListDataType, RecordDataType, AnyOfDataType, AllOfDataType, NamedDataType, AnyDataType)
-- How a field is written in XML. item_name: The element name of each list item. is_flattened: The items are direct children of the record's
-- element, without an element around the list.
--: XmlMapping = { name = String, xml_namespace = Optional(String), item_name = Optional(String), is_attribute = Boolean, is_flattened = Boolean }
-- default_value: The value that applies if the field is missing. is_response_only: The service returns the field but doesn't accept it
-- (readOnly in OpenAPI).
--: Field = { name = String, data_type = DataType, is_required = Boolean, description = Optional(String), default_value = Optional(Json), is_response_only = Optional(Boolean), xml_mapping = Optional(XmlMapping) }
--: NamedTypes = Map(String, DataType)

-- The maximum length of a chain of names that refer to other names.
local MAX_NAME_DEPTH = 32
-- More problems than this don't help anybody.
local MAX_PROBLEMS = 20
-- Above this, neighboring integers have the same Number.
local MAX_EXACT_INTEGER = 2 ^ 53

function M.create_text_type()
	--: returns(DataType)
	return { discriminator = "text" }
end
function M.create_number_type(is_integer)
	--: is(is_integer, Boolean)
	--: returns(DataType)
	return { discriminator = "number", is_integer = is_integer }
end
function M.create_any_type(reason)
	--: is(reason, String)
	--: returns(DataType)
	return { discriminator = "any", reason = reason }
end

-- as_record(), as_list(), as_any_of(): Return the type if it is of this kind, otherwise nil.
function M.as_record(data_type)
	--: is(data_type, DataType)
	--: returns(Optional(RecordDataType))
	if data_type.discriminator == "record" then return data_type else return nil end
end
function M.as_list(data_type)
	--: is(data_type, DataType)
	--: returns(Optional(ListDataType))
	if data_type.discriminator == "list" then return data_type else return nil end
end
function M.as_any_of(data_type)
	--: is(data_type, DataType)
	--: returns(Optional(AnyOfDataType))
	if data_type.discriminator == "any_of" then return data_type else return nil end
end

function M.find_field(record, name)
	--: is(record, RecordDataType)
	--: is(name, String)
	--: returns(Optional(Field))
	for _, field in ipairs(record.fields) do
		if field.name == name then return field end
	end
	return nil
end

local function resolve_named_type(data_type, named_types)
	--: is(data_type, DataType)
	--: is(named_types, NamedTypes)
	--: returns(DataType)
	for _ = 1, MAX_NAME_DEPTH do
		if data_type.discriminator ~= "named" then return data_type end
		local next_type = named_types[data_type.name]
		if not next_type then return M.create_any_type("the description has no " .. data_type.name) end
		data_type = next_type
	end
	return M.create_any_type("names that only stand for each other")
end
M.resolve_named_type = resolve_named_type

-- depth: How many "all_of" types contain this one. The limit is necessary because a type can contain itself.
local function flatten(data_type, named_types, depth)
	--: is(data_type, DataType)
	--: is(named_types, NamedTypes)
	--: is(depth, Number)
	--: returns(DataType)
	data_type = resolve_named_type(data_type, named_types)
	if data_type.discriminator ~= "all_of" then return data_type end
	if depth > MAX_NAME_DEPTH then return M.create_any_type("a type that contains itself") end
	local fields, index_by_name, other_types, additional_fields_type = {}, {}, {}, nil
	--: is(fields, List(Field))
	--: is(index_by_name, Map(String, Number))
	--: is(other_types, List(DataType))
	--: is(additional_fields_type, Optional(DataType))
	local record_count, is_closed = 0, false
	for _, combined_type in ipairs(data_type.member_types) do
		local part = flatten(combined_type, named_types, depth + 1)
		if part.discriminator == "record" then
			record_count = record_count + 1
			for _, field in ipairs(part.fields) do
				local index = index_by_name[field.name]
				local earlier_field = index and fields[index]
				if index and earlier_field then
					-- If both parts describe the field, the more specific type wins, and the field is required if either part requires it.
					local better_field = earlier_field.data_type.discriminator == "any" and field or earlier_field
					fields[index] = { name = field.name, data_type = better_field.data_type, is_required = earlier_field.is_required or field.is_required, description = better_field.description or field.description,
						default_value = better_field.default_value, is_response_only = better_field.is_response_only,
						xml_mapping = earlier_field.xml_mapping or field.xml_mapping }
				else
					fields[#fields + 1] = field
					index_by_name[field.name] = #fields
				end
			end
			if not part.additional_fields_type then is_closed = true end
			local is_open = not additional_fields_type or additional_fields_type.discriminator == "any"
			if is_open then additional_fields_type = part.additional_fields_type or additional_fields_type end
		else
			local says_nothing = part.discriminator == "any"
			if not says_nothing then other_types[#other_types + 1] = part end
		end
	end
	if record_count == 0 then
		if #other_types == 1 then return other_types[1] or data_type end
		if #other_types == 0 then return M.create_any_type("no part of it says what it is") end
		return { discriminator = "all_of", member_types = other_types }
	end
	local record = { discriminator = "record", fields = fields, additional_fields_type = not is_closed and additional_fields_type or nil }
	--: is(record, DataType)
	if #other_types == 0 then return record end
	table.insert(other_types, 1, record)
	return { discriminator = "all_of", member_types = other_types }
end

-- Follows names and merges the records of an "all_of" into one record. What can't be merged stays an "all_of".
function M.flatten_type(data_type, named_types)
	--: is(data_type, DataType); is(named_types, NamedTypes)
	--: returns(DataType)
	return flatten(data_type, named_types, 0)
end

-- Returns the type with every type inside it replaced by convert(type), from the innermost outwards. Doesn't follow names.
function M.map_type(data_type, convert)
	--: is(data_type, DataType)
	--: is(convert, Function({ DataType }, { DataType }))
	--: returns(DataType)
	if data_type.discriminator == "list" then return convert({ discriminator = "list", element_type = M.map_type(data_type.element_type, convert), min_items = data_type.min_items, max_items = data_type.max_items }) end
	if data_type.discriminator == "any_of" or data_type.discriminator == "all_of" then
		local converted_types = {}
		--: is(converted_types, List(DataType))
		for i, part in ipairs(data_type.member_types) do converted_types[i] = M.map_type(part, convert) end
		if data_type.discriminator == "any_of" then return convert({ discriminator = "any_of", member_types = converted_types }) end
		return convert({ discriminator = "all_of", member_types = converted_types })
	end
	if data_type.discriminator == "record" then
		local fields = {}
		--: is(fields, List(Field))
		for i, field in ipairs(data_type.fields) do
			fields[i] = { name = field.name, data_type = M.map_type(field.data_type, convert), is_required = field.is_required, description = field.description, default_value = field.default_value,
				is_response_only = field.is_response_only, xml_mapping = field.xml_mapping }
		end
		local additional_fields_type = data_type.additional_fields_type
		return convert({ discriminator = "record", fields = fields, additional_fields_type = additional_fields_type and M.map_type(additional_fields_type, convert) or nil })
	end
	return convert(data_type)
end

-- Returns whether the type is "any" after following names.
function M.is_any_type(data_type, named_types)
	--: is(data_type, DataType); is(named_types, NamedTypes)
	--: returns(Boolean)
	return M.flatten_type(data_type, named_types).discriminator == "any"
end

local function describe_value(value)
	--: is(value, Json)
	--: returns(String)
	if type(value) == "table" then return value.discriminator == "null" and "nothing" or value.discriminator == "list" and "a list" or "a record" end
	return type(value) == "string" and "a text" or type(value) == "number" and "a number" or "true or false"
end

local function count_characters(text)
	--: is(text, String)
	--: returns(Number)
	local _, continuation_bytes = text:gsub("[\128-\191]", "")
	return #text - continuation_bytes
end

local add_problems
local function list_problems(value, data_type, named_types, path)
	--: is(value, Json)
	--: is(data_type, DataType)
	--: is(named_types, NamedTypes)
	--: is(path, String)
	--: returns(List(String))
	local problems = {}
	--: is(problems, List(String))
	add_problems(value, data_type, named_types, path, problems)
	return problems
end

function add_problems(value, data_type, named_types, path, problems)
	--: is(value, Json)
	--: is(data_type, DataType)
	--: is(named_types, NamedTypes)
	--: is(path, String)
	--: is(problems, List(String))
	--: returns()
	if #problems >= MAX_PROBLEMS then return end
	data_type = resolve_named_type(data_type, named_types)
	local function add_type_problem(expected) problems[#problems + 1] = (path == "" and "" or path .. ": ") .. expected .. " was expected, not " .. describe_value(value) end
	local function add_problem(text) problems[#problems + 1] = (path == "" and "" or path .. ": ") .. text end
	if data_type.discriminator == "any" then
		return
	elseif data_type.discriminator == "text" then
		if type(value) ~= "string" then return add_type_problem("a text") end
		local choices = data_type.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return add_problem('"' .. value:sub(1, 60) .. '" isn\'t one of ' .. table.concat(choices, ", "):sub(1, 200))
		end
		local length = count_characters(value)
		if data_type.min_length and length < data_type.min_length then add_problem("shorter than " .. data_type.min_length) end
		if data_type.max_length and length > data_type.max_length then add_problem("longer than " .. data_type.max_length) end
	elseif data_type.discriminator == "bytes" then
		if type(value) ~= "string" then return add_type_problem("bytes") end
	elseif data_type.discriminator == "number" then
		if type(value) ~= "number" then return add_type_problem(data_type.is_integer and "a whole number" or "a number") end
		if data_type.is_integer and value % 1 ~= 0 then return add_problem("a whole number was expected") end
		if data_type.is_integer and (value >= MAX_EXACT_INTEGER or value <= -MAX_EXACT_INTEGER) then return add_problem("too large to be exact") end
		local choices = data_type.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return add_problem(value .. " isn't one of " .. table.concat(choices, ", "):sub(1, 200))
		end
		if data_type.min_value and value < data_type.min_value then add_problem("less than " .. data_type.min_value) end
		if data_type.max_value and value > data_type.max_value then add_problem("more than " .. data_type.max_value) end
	elseif data_type.discriminator == "boolean" then
		if type(value) ~= "boolean" then return add_type_problem("true or false") end
	elseif data_type.discriminator == "null" then
		if type(value) ~= "table" or value.discriminator ~= "null" then return add_type_problem("nothing") end
	elseif data_type.discriminator == "list" then
		if type(value) ~= "table" or value.discriminator ~= "list" then return add_type_problem("a list") end
		if data_type.min_items and #value.items < data_type.min_items then add_problem("fewer than " .. data_type.min_items) end
		if data_type.max_items and #value.items > data_type.max_items then add_problem("more than " .. data_type.max_items) end
		for i, item in ipairs(value.items) do add_problems(item, data_type.element_type, named_types, path .. "[" .. i .. "]", problems) end
	elseif data_type.discriminator == "record" then
		if type(value) ~= "table" or value.discriminator ~= "object" then return add_type_problem("a record") end
		local path_prefix = path == "" and "" or path .. "."
		local declared_names = {}
		--: is(declared_names, Set(String))
		for _, field in ipairs(data_type.fields) do
			declared_names[field.name] = true
			local item = value.fields[field.name]
			if item ~= nil then
				add_problems(item, field.data_type, named_types, path_prefix .. field.name, problems)
			elseif field.is_required and not field.is_response_only then
				problems[#problems + 1] = path_prefix .. field.name .. ": missing"
			end
		end
		for name, item in pairs(value.fields) do
			if not declared_names[name] then
				if data_type.additional_fields_type then add_problems(item, data_type.additional_fields_type, named_types, path_prefix .. name, problems)
				else problems[#problems + 1] = path_prefix .. name .. ": there is no such field" end
			end
		end
	elseif data_type.discriminator == "all_of" then
		local flattened_type = M.flatten_type(data_type, named_types)
		if flattened_type.discriminator ~= "all_of" then return add_problems(value, flattened_type, named_types, path, problems) end
		for _, combined_type in ipairs(flattened_type.member_types) do add_problems(value, combined_type, named_types, path, problems) end
	elseif data_type.discriminator == "any_of" then
		local fewest_problems = nil
		--: is(fewest_problems, Optional(List(String)))
		for _, alternative in ipairs(data_type.member_types) do
			local alternative_problems = list_problems(value, alternative, named_types, path)
			if #alternative_problems == 0 then return end
			if not fewest_problems or #alternative_problems < #fewest_problems then fewest_problems = alternative_problems end
		end
		add_problem("fits none of " .. #data_type.member_types .. " types; closest: " .. (fewest_problems and fewest_problems[1] or ""))
	else
		-- resolve_named_type() never returns a "named" type.
		return
	end
end

-- Returns the deviations from the type, at most about 20. Each text starts with the path of the value, such as "pets[2].name: missing".
-- Doesn't check pattern and format.
function M.validate_value(value, data_type, named_types)
	--: is(value, Json); is(data_type, DataType); is(named_types, NamedTypes)
	--: returns(List(String))
	return list_problems(value, data_type, named_types, "")
end

-- Returns a short description of the type for people. depth: How many levels of records are written out.
function M.format_type(data_type, named_types, depth)
	--: is(data_type, DataType)
	--: is(named_types, NamedTypes)
	--: is(depth, Number)
	--: returns(String)
	if data_type.discriminator == "named" then return data_type.name end
	if data_type.discriminator == "text" or data_type.discriminator == "number" then
		if data_type.discriminator == "text" and data_type.choices then return '"' .. table.concat(data_type.choices, '" or "') .. '"' end
		local type_name = data_type.discriminator == "number" and data_type.is_integer and "whole number" or data_type.discriminator
		return data_type.format and type_name .. " (" .. data_type.format .. ")" or type_name
	end
	if data_type.discriminator == "list" then return "list of " .. M.format_type(data_type.element_type, named_types, depth) end
	if data_type.discriminator == "any_of" or data_type.discriminator == "all_of" then
		local parts = {}
		--: is(parts, List(String))
		for _, part in ipairs(data_type.member_types) do parts[#parts + 1] = M.format_type(part, named_types, depth - 1) end
		return table.concat(parts, data_type.discriminator == "any_of" and " or " or " and ")
	end
	if data_type.discriminator == "record" then
		if depth <= 0 then return "record" end
		local parts = {}
		--: is(parts, List(String))
		for _, field in ipairs(data_type.fields) do parts[#parts + 1] = field.name .. (field.is_required and ": " or "?: ") .. M.format_type(field.data_type, named_types, depth - 1) end
		if data_type.additional_fields_type then parts[#parts + 1] = "..." end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return data_type.discriminator
end

return M
