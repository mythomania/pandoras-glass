-- What a service takes and gives, as its description says it. The values are those of web.json, whatever they travel as, but a
-- text can also hold any bytes where the type is "bytes".
--
--   Type.discriminator:
--     "text", "number", "boolean", "null", "bytes": as they are. format: what the description calls it, such as "date-time";
--       choices: the only ones there are; least, most: of a number, or of the length of a text
--     "list": of. "record": fields, others: the type of fields without a name of their own, nil: there can't be any
--     "either": one of types. "all": what fits all of types. "named": of that name, which a Names has
--     "anything": the description doesn't say. why: what it says instead, or that it says nothing
--   types.check(value, type, names) -> what doesn't fit, as texts that begin with the place, such as "pets[2].name: ..."
--   types.flat(type, names) -> the type without names and "all" at its top, as far as they can be joined
--   types.field(record, name) -> its Field, or nil. types.as_record, as_list, as_either(type) -> itself if it's one, or nil
--   types.show(type, names, depth) -> a short text for people
--   types.is_vague(type, names) -> whether it is "anything" once names are followed
local json = require("web.json")

local M = {}

--: local Json = json.Json
--: Text = { discriminator = "text", format = Optional(String), choices = Optional(List(String)), pattern = Optional(String), min_length = Optional(Number), max_length = Optional(Number) }
--: Amount = { discriminator = "number", is_integer = Boolean, format = Optional(String), choices = Optional(List(Number)), min_value = Optional(Number), max_value = Optional(Number) }
--: Truth = { discriminator = "boolean" }
--: Nothing = { discriminator = "null" }
--: Bytes = { discriminator = "bytes", format = Optional(String) }
--: Items = { discriminator = "list", element_type = Type, min_items = Optional(Number), max_items = Optional(Number) }
--: Record = { discriminator = "record", fields = List(Field), additional_fields_type = Optional(Type) }
--: Either = { discriminator = "either", types = List(Type) }
--: All = { discriminator = "all", types = List(Type) }
--: Named = { discriminator = "named", name = String }
--: Anything = { discriminator = "anything", why = String }
--: Type = OneOf(Text, Amount, Truth, Nothing, Bytes, Items, Record, Either, All, Named, Anything)
-- How a field is written in XML. space: its namespace; item: the element of each item of a list; is_flat: these have none around them.
--: Xml = { name = String, space = Optional(String), item = Optional(String), is_attribute = Boolean, is_flat = Boolean }
-- usual: what it is if it's left out. is_answer_only: it's given, never taken.
--: Field = { name = String, data_type = Type, is_required = Boolean, description = Optional(String), default_value = Optional(Json), is_answer_only = Optional(Boolean), xml = Optional(Xml) }
--: Names = Map(String, Type)

-- How far names are followed that only stand for each other.
local MOST_NAMES = 32
-- What a list of problems is good for ends here.
local MOST_PROBLEMS = 20
-- From here on, neighboring whole numbers are the same Number.
local EXACT = 2 ^ 53

function M.text()
	--: returns(Type)
	return { discriminator = "text" }
end
function M.number(is_whole)
	--: is(is_whole, Boolean)
	--: returns(Type)
	return { discriminator = "number", is_integer = is_whole }
end
function M.anything(why)
	--: is(why, String)
	--: returns(Type)
	return { discriminator = "anything", why = why }
end

-- The type itself if it is of that kind, or nil.
function M.as_record(type_)
	--: is(type_, Type)
	--: returns(Optional(Record))
	if type_.discriminator == "record" then return type_ else return nil end
end
function M.as_list(type_)
	--: is(type_, Type)
	--: returns(Optional(Items))
	if type_.discriminator == "list" then return type_ else return nil end
end
function M.as_either(type_)
	--: is(type_, Type)
	--: returns(Optional(Either))
	if type_.discriminator == "either" then return type_ else return nil end
end

function M.field(record, name)
	--: is(record, Record)
	--: is(name, String)
	--: returns(Optional(Field))
	for _, field in ipairs(record.fields) do
		if field.name == name then return field end
	end
	return nil
end

local function follow(type_, names)
	--: is(type_, Type)
	--: is(names, Names)
	--: returns(Type)
	for _ = 1, MOST_NAMES do
		if type_.discriminator ~= "named" then return type_ end
		local next_type = names[type_.name]
		if not next_type then return M.anything("the description has no " .. type_.name) end
		type_ = next_type
	end
	return M.anything("names that only stand for each other")
end
M.follow = follow

-- depth: how many "all" it's within, as one can contain itself.
local function flat(type_, names, depth)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(depth, Number)
	--: returns(Type)
	type_ = follow(type_, names)
	if type_.discriminator ~= "all" then return type_ end
	if depth > MOST_NAMES then return M.anything("a type that contains itself") end
	local fields, places, rest, others = {}, {}, {}, nil
	--: is(fields, List(Field))
	--: is(places, Map(String, Number))
	--: is(rest, List(Type))
	--: is(others, Optional(Type))
	local records, is_closed = 0, false
	for _, each in ipairs(type_.types) do
		local one = flat(each, names, depth + 1)
		if one.discriminator == "record" then
			records = records + 1
			for _, field in ipairs(one.fields) do
				local at = places[field.name]
				local before = at and fields[at]
				if at and before then
					-- Said twice: the one that says more, and required if one says so.
					local better = before.data_type.discriminator == "anything" and field or before
					fields[at] = { name = field.name, data_type = better.data_type, is_required = before.is_required or field.is_required, description = better.description or field.description,
						default_value = better.default_value, is_answer_only = better.is_answer_only }
				else
					fields[#fields + 1] = field
					places[field.name] = #fields
				end
			end
			if not one.additional_fields_type then is_closed = true end
			local is_open = not others or others.discriminator == "anything"
			if is_open then others = one.additional_fields_type or others end
		else
			local says_nothing = one.discriminator == "anything"
			if not says_nothing then rest[#rest + 1] = one end
		end
	end
	if records == 0 then
		if #rest == 1 then return rest[1] or type_ end
		if #rest == 0 then return M.anything("no part of it says what it is") end
		return { discriminator = "all", types = rest }
	end
	local record = { discriminator = "record", fields = fields, additional_fields_type = not is_closed and others or nil }
	--: is(record, Type)
	if #rest == 0 then return record end
	table.insert(rest, 1, record)
	return { discriminator = "all", types = rest }
end

function M.flat(type_, names)
	--: is(type_, Type); is(names, Names)
	--: returns(Type)
	return flat(type_, names, 0)
end

-- The type with change(each) in the place of each type in it, from the inside out. Names aren't followed.
function M.map(type_, change)
	--: is(type_, Type)
	--: is(change, Function({ Type }, { Type }))
	--: returns(Type)
	if type_.discriminator == "list" then return change({ discriminator = "list", element_type = M.map(type_.element_type, change), min_items = type_.min_items, max_items = type_.max_items }) end
	if type_.discriminator == "either" or type_.discriminator == "all" then
		local list = {}
		--: is(list, List(Type))
		for i, each in ipairs(type_.types) do list[i] = M.map(each, change) end
		if type_.discriminator == "either" then return change({ discriminator = "either", types = list }) end
		return change({ discriminator = "all", types = list })
	end
	if type_.discriminator == "record" then
		local fields = {}
		--: is(fields, List(Field))
		for i, field in ipairs(type_.fields) do
			fields[i] = { name = field.name, data_type = M.map(field.data_type, change), is_required = field.is_required, description = field.description, default_value = field.default_value,
				is_answer_only = field.is_answer_only, xml = field.xml }
		end
		local others = type_.additional_fields_type
		return change({ discriminator = "record", fields = fields, additional_fields_type = others and M.map(others, change) or nil })
	end
	return change(type_)
end

function M.is_vague(type_, names)
	--: is(type_, Type); is(names, Names)
	--: returns(Boolean)
	return M.flat(type_, names).discriminator == "anything"
end

local function kind_of(value)
	--: is(value, Json)
	--: returns(String)
	if type(value) == "table" then return value.discriminator == "null" and "nothing" or value.discriminator == "list" and "a list" or "a record" end
	return type(value) == "string" and "a text" or type(value) == "number" and "a number" or "true or false"
end

local function characters(text)
	--: is(text, String)
	--: returns(Number)
	local _, following = text:gsub("[\128-\191]", "")
	return #text - following
end

local check
local function problems_of(value, type_, names, place)
	--: is(value, Json)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(place, String)
	--: returns(List(String))
	local own = {}
	--: is(own, List(String))
	check(value, type_, names, place, own)
	return own
end

function check(value, type_, names, place, found)
	--: is(value, Json)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(place, String)
	--: is(found, List(String))
	--: returns()
	if #found >= MOST_PROBLEMS then return end
	type_ = follow(type_, names)
	local function wrong(wanted) found[#found + 1] = (place == "" and "" or place .. ": ") .. wanted .. " was expected, not " .. kind_of(value) end
	local function off(text) found[#found + 1] = (place == "" and "" or place .. ": ") .. text end
	if type_.discriminator == "anything" then
		return
	elseif type_.discriminator == "text" then
		if type(value) ~= "string" then return wrong("a text") end
		local choices = type_.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return off('"' .. value:sub(1, 60) .. '" isn\'t one of ' .. table.concat(choices, ", "):sub(1, 200))
		end
		local length = characters(value)
		if type_.min_length and length < type_.min_length then off("shorter than " .. type_.min_length) end
		if type_.max_length and length > type_.max_length then off("longer than " .. type_.max_length) end
	elseif type_.discriminator == "bytes" then
		if type(value) ~= "string" then return wrong("bytes") end
	elseif type_.discriminator == "number" then
		if type(value) ~= "number" then return wrong(type_.is_integer and "a whole number" or "a number") end
		if type_.is_integer and value % 1 ~= 0 then return off("a whole number was expected") end
		if type_.is_integer and (value >= EXACT or value <= -EXACT) then return off("too large to be exact") end
		local choices = type_.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return off(value .. " isn't one of " .. table.concat(choices, ", "):sub(1, 200))
		end
		if type_.min_value and value < type_.min_value then off("less than " .. type_.min_value) end
		if type_.max_value and value > type_.max_value then off("more than " .. type_.max_value) end
	elseif type_.discriminator == "boolean" then
		if type(value) ~= "boolean" then return wrong("true or false") end
	elseif type_.discriminator == "null" then
		if type(value) ~= "table" or value.discriminator ~= "null" then return wrong("nothing") end
	elseif type_.discriminator == "list" then
		if type(value) ~= "table" or value.discriminator ~= "list" then return wrong("a list") end
		if type_.min_items and #value.items < type_.min_items then off("fewer than " .. type_.min_items) end
		if type_.max_items and #value.items > type_.max_items then off("more than " .. type_.max_items) end
		for i, item in ipairs(value.items) do check(item, type_.element_type, names, place .. "[" .. i .. "]", found) end
	elseif type_.discriminator == "record" then
		if type(value) ~= "table" or value.discriminator ~= "object" then return wrong("a record") end
		local before = place == "" and "" or place .. "."
		local known = {}
		--: is(known, Set(String))
		for _, field in ipairs(type_.fields) do
			known[field.name] = true
			local item = value.fields[field.name]
			if item ~= nil then
				check(item, field.data_type, names, before .. field.name, found)
			elseif field.is_required and not field.is_answer_only then
				found[#found + 1] = before .. field.name .. ": missing"
			end
		end
		for name, item in pairs(value.fields) do
			if not known[name] then
				if type_.additional_fields_type then check(item, type_.additional_fields_type, names, before .. name, found)
				else found[#found + 1] = before .. name .. ": there is no such field" end
			end
		end
	elseif type_.discriminator == "all" then
		local whole = M.flat(type_, names)
		if whole.discriminator ~= "all" then return check(value, whole, names, place, found) end
		for _, each in ipairs(whole.types) do check(value, each, names, place, found) end
	elseif type_.discriminator == "either" then
		local closest = nil
		--: is(closest, Optional(List(String)))
		for _, each in ipairs(type_.types) do
			local own = problems_of(value, each, names, place)
			if #own == 0 then return end
			if not closest or #own < #closest then closest = own end
		end
		off("fits none of " .. #type_.types .. " types; closest: " .. (closest and closest[1] or ""))
	else
		-- follow leaves no names.
		return
	end
end

function M.validate_value(value, type_, names)
	--: is(value, Json); is(type_, Type); is(names, Names)
	--: returns(List(String))
	return problems_of(value, type_, names, "")
end

function M.format_type(type_, names, depth)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(depth, Number)
	--: returns(String)
	if type_.discriminator == "named" then return type_.name end
	if type_.discriminator == "text" or type_.discriminator == "number" then
		if type_.discriminator == "text" and type_.choices then return '"' .. table.concat(type_.choices, '" or "') .. '"' end
		local own = type_.discriminator == "number" and type_.is_integer and "whole number" or type_.discriminator
		return type_.format and own .. " (" .. type_.format .. ")" or own
	end
	if type_.discriminator == "list" then return "list of " .. M.format_type(type_.element_type, names, depth) end
	if type_.discriminator == "either" or type_.discriminator == "all" then
		local parts = {}
		--: is(parts, List(String))
		for _, each in ipairs(type_.types) do parts[#parts + 1] = M.format_type(each, names, depth - 1) end
		return table.concat(parts, type_.discriminator == "either" and " or " or " and ")
	end
	if type_.discriminator == "record" then
		if depth <= 0 then return "record" end
		local parts = {}
		--: is(parts, List(String))
		for _, field in ipairs(type_.fields) do parts[#parts + 1] = field.name .. (field.is_required and ": " or "?: ") .. M.format_type(field.data_type, names, depth - 1) end
		if type_.additional_fields_type then parts[#parts + 1] = "..." end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return type_.discriminator
end

return M
