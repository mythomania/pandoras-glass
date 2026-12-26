-- What a service takes and gives, as its description says it. The values are those of web.json, whatever they travel as, but a
-- text can also hold any bytes where the type is "bytes".
--
--   Type.is:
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
--: Text = { is = "text", format = Optional(String), choices = Optional(List(String)), pattern = Optional(String), least = Optional(Number), most = Optional(Number) }
--: Amount = { is = "number", is_whole = Boolean, format = Optional(String), choices = Optional(List(Number)), least = Optional(Number), most = Optional(Number) }
--: Truth = { is = "boolean" }
--: Nothing = { is = "null" }
--: Bytes = { is = "bytes", format = Optional(String) }
--: Items = { is = "list", of = Type, least = Optional(Number), most = Optional(Number) }
--: Record = { is = "record", fields = List(Field), others = Optional(Type) }
--: Either = { is = "either", types = List(Type) }
--: All = { is = "all", types = List(Type) }
--: Named = { is = "named", name = String }
--: Anything = { is = "anything", why = String }
--: Type = OneOf(Text, Amount, Truth, Nothing, Bytes, Items, Record, Either, All, Named, Anything)
-- How a field is written in XML. space: its namespace; item: the element of each item of a list; is_flat: these have none around them.
--: Xml = { name = String, space = Optional(String), item = Optional(String), is_attribute = Boolean, is_flat = Boolean }
-- usual: what it is if it's left out. is_answer_only: it's given, never taken.
--: Field = { name = String, type = Type, is_required = Boolean, about = Optional(String), usual = Optional(Json), is_answer_only = Optional(Boolean), xml = Optional(Xml) }
--: Names = Map(String, Type)

-- How far names are followed that only stand for each other.
local MOST_NAMES = 32
-- What a list of problems is good for ends here.
local MOST_PROBLEMS = 20
-- From here on, neighboring whole numbers are the same Number.
local EXACT = 2 ^ 53

function M.text() return { is = "text" } end
--: is_function(M.text, {}, { Type })
function M.number(is_whole)
	--: is(is_whole, Boolean)
	return { is = "number", is_whole = is_whole }
end
--: is_function(M.number, { Boolean }, { Type })
function M.anything(why)
	--: is(why, String)
	return { is = "anything", why = why }
end
--: is_function(M.anything, { String }, { Type })

-- The type itself if it is of that kind, or nil.
function M.as_record(type_)
	--: is(type_, Type)
	if type_.is == "record" then return type_ else return nil end
end
--: is_function(M.as_record, { Type }, { Optional(Record) })
function M.as_list(type_)
	--: is(type_, Type)
	if type_.is == "list" then return type_ else return nil end
end
--: is_function(M.as_list, { Type }, { Optional(Items) })
function M.as_either(type_)
	--: is(type_, Type)
	if type_.is == "either" then return type_ else return nil end
end
--: is_function(M.as_either, { Type }, { Optional(Either) })

function M.field(record, name)
	--: is(record, Record)
	--: is(name, String)
	for _, field in ipairs(record.fields) do
		if field.name == name then return field end
	end
	return nil
end
--: is_function(M.field, { Record, String }, { Optional(Field) })

local function follow(type_, names)
	--: is(type_, Type)
	--: is(names, Names)
	for _ = 1, MOST_NAMES do
		if type_.is ~= "named" then return type_ end
		local next_type = names[type_.name]
		if not next_type then return M.anything("the description has no " .. type_.name) end
		type_ = next_type
	end
	return M.anything("names that only stand for each other")
end
--: is_function(follow, { Type, Names }, { Type })
M.follow = follow

-- depth: how many "all" it's within, as one can contain itself.
local function flat(type_, names, depth)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(depth, Number)
	type_ = follow(type_, names)
	if type_.is ~= "all" then return type_ end
	if depth > MOST_NAMES then return M.anything("a type that contains itself") end
	local fields, places, rest, others = {}, {}, {}, nil
	--: is(fields, List(Field))
	--: is(places, Map(String, Number))
	--: is(rest, List(Type))
	--: is(others, Optional(Type))
	local records, is_closed = 0, false
	for _, each in ipairs(type_.types) do
		local one = flat(each, names, depth + 1)
		if one.is == "record" then
			records = records + 1
			for _, field in ipairs(one.fields) do
				local at = places[field.name]
				local before = at and fields[at]
				if at and before then
					-- Said twice: the one that says more, and required if one says so.
					local better = before.type.is == "anything" and field or before
					fields[at] = { name = field.name, type = better.type, is_required = before.is_required or field.is_required, about = better.about or field.about,
						usual = better.usual, is_answer_only = better.is_answer_only }
				else
					fields[#fields + 1] = field
					places[field.name] = #fields
				end
			end
			if not one.others then is_closed = true end
			local is_open = not others or others.is == "anything"
			if is_open then others = one.others or others end
		else
			local says_nothing = one.is == "anything"
			if not says_nothing then rest[#rest + 1] = one end
		end
	end
	if records == 0 then
		if #rest == 1 then return rest[1] or type_ end
		if #rest == 0 then return M.anything("no part of it says what it is") end
		return { is = "all", types = rest }
	end
	local record = { is = "record", fields = fields, others = not is_closed and others or nil }
	--: is(record, Type)
	if #rest == 0 then return record end
	table.insert(rest, 1, record)
	return { is = "all", types = rest }
end
--: is_function(flat, { Type, Names, Number }, { Type })

function M.flat(type_, names) return flat(type_, names, 0) end
--: is_function(M.flat, { Type, Names }, { Type })

-- The type with change(each) in the place of each type in it, from the inside out. Names aren't followed.
function M.map(type_, change)
	--: is(type_, Type)
	--: is(change, Function({ Type }, { Type }))
	if type_.is == "list" then return change({ is = "list", of = M.map(type_.of, change), least = type_.least, most = type_.most }) end
	if type_.is == "either" or type_.is == "all" then
		local list = {}
		--: is(list, List(Type))
		for i, each in ipairs(type_.types) do list[i] = M.map(each, change) end
		if type_.is == "either" then return change({ is = "either", types = list }) end
		return change({ is = "all", types = list })
	end
	if type_.is == "record" then
		local fields = {}
		--: is(fields, List(Field))
		for i, field in ipairs(type_.fields) do
			fields[i] = { name = field.name, type = M.map(field.type, change), is_required = field.is_required, about = field.about, usual = field.usual,
				is_answer_only = field.is_answer_only, xml = field.xml }
		end
		local others = type_.others
		return change({ is = "record", fields = fields, others = others and M.map(others, change) or nil })
	end
	return change(type_)
end
--: is_function(M.map, { Type, Function({ Type }, { Type }) }, { Type })

function M.is_vague(type_, names) return M.flat(type_, names).is == "anything" end
--: is_function(M.is_vague, { Type, Names }, { Boolean })

local function kind_of(value)
	--: is(value, Json)
	if type(value) == "table" then return value.is == "null" and "nothing" or value.is == "list" and "a list" or "a record" end
	return type(value) == "string" and "a text" or type(value) == "number" and "a number" or "true or false"
end
--: is_function(kind_of, { Json }, { String })

local function characters(text)
	--: is(text, String)
	local _, following = text:gsub("[\128-\191]", "")
	return #text - following
end

local check
local function problems_of(value, type_, names, place)
	--: is(value, Json)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(place, String)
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
	if #found >= MOST_PROBLEMS then return end
	type_ = follow(type_, names)
	local function wrong(wanted) found[#found + 1] = (place == "" and "" or place .. ": ") .. wanted .. " was expected, not " .. kind_of(value) end
	local function off(text) found[#found + 1] = (place == "" and "" or place .. ": ") .. text end
	if type_.is == "anything" then
		return
	elseif type_.is == "text" then
		if type(value) ~= "string" then return wrong("a text") end
		local choices = type_.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return off('"' .. value:sub(1, 60) .. '" isn\'t one of ' .. table.concat(choices, ", "):sub(1, 200))
		end
		local length = characters(value)
		if type_.least and length < type_.least then off("shorter than " .. type_.least) end
		if type_.most and length > type_.most then off("longer than " .. type_.most) end
	elseif type_.is == "bytes" then
		if type(value) ~= "string" then return wrong("bytes") end
	elseif type_.is == "number" then
		if type(value) ~= "number" then return wrong(type_.is_whole and "a whole number" or "a number") end
		if type_.is_whole and value % 1 ~= 0 then return off("a whole number was expected") end
		if type_.is_whole and (value >= EXACT or value <= -EXACT) then return off("too large to be exact here") end
		local choices = type_.choices
		if choices then
			for _, choice in ipairs(choices) do if choice == value then return end end
			return off(value .. " isn't one of " .. table.concat(choices, ", "):sub(1, 200))
		end
		if type_.least and value < type_.least then off("less than " .. type_.least) end
		if type_.most and value > type_.most then off("more than " .. type_.most) end
	elseif type_.is == "boolean" then
		if type(value) ~= "boolean" then return wrong("true or false") end
	elseif type_.is == "null" then
		if type(value) ~= "table" or value.is ~= "null" then return wrong("nothing") end
	elseif type_.is == "list" then
		if type(value) ~= "table" or value.is ~= "list" then return wrong("a list") end
		if type_.least and #value.items < type_.least then off("fewer than " .. type_.least) end
		if type_.most and #value.items > type_.most then off("more than " .. type_.most) end
		for i, item in ipairs(value.items) do check(item, type_.of, names, place .. "[" .. i .. "]", found) end
	elseif type_.is == "record" then
		if type(value) ~= "table" or value.is ~= "object" then return wrong("a record") end
		local before = place == "" and "" or place .. "."
		local known = {}
		--: is(known, Set(String))
		for _, field in ipairs(type_.fields) do
			known[field.name] = true
			local item = value.fields[field.name]
			if item ~= nil then
				check(item, field.type, names, before .. field.name, found)
			elseif field.is_required and not field.is_answer_only then
				found[#found + 1] = before .. field.name .. ": missing"
			end
		end
		for name, item in pairs(value.fields) do
			if not known[name] then
				if type_.others then check(item, type_.others, names, before .. name, found)
				else found[#found + 1] = before .. name .. ": there is no such field" end
			end
		end
	elseif type_.is == "all" then
		local whole = M.flat(type_, names)
		if whole.is ~= "all" then return check(value, whole, names, place, found) end
		for _, each in ipairs(whole.types) do check(value, each, names, place, found) end
	elseif type_.is == "either" then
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
--: is_function(check, { Json, Type, Names, String, List(String) }, {})

function M.check(value, type_, names) return problems_of(value, type_, names, "") end
--: is_function(M.check, { Json, Type, Names }, { List(String) })

function M.show(type_, names, depth)
	--: is(type_, Type)
	--: is(names, Names)
	--: is(depth, Number)
	if type_.is == "named" then return type_.name end
	if type_.is == "text" or type_.is == "number" then
		if type_.is == "text" and type_.choices then return '"' .. table.concat(type_.choices, '" or "') .. '"' end
		local own = type_.is == "number" and type_.is_whole and "whole number" or type_.is
		return type_.format and own .. " (" .. type_.format .. ")" or own
	end
	if type_.is == "list" then return "list of " .. M.show(type_.of, names, depth) end
	if type_.is == "either" or type_.is == "all" then
		local parts = {}
		--: is(parts, List(String))
		for _, each in ipairs(type_.types) do parts[#parts + 1] = M.show(each, names, depth - 1) end
		return table.concat(parts, type_.is == "either" and " or " or " and ")
	end
	if type_.is == "record" then
		if depth <= 0 then return "record" end
		local parts = {}
		--: is(parts, List(String))
		for _, field in ipairs(type_.fields) do parts[#parts + 1] = field.name .. (field.is_required and ": " or "?: ") .. M.show(field.type, names, depth - 1) end
		if type_.others then parts[#parts + 1] = "..." end
		return "{ " .. table.concat(parts, ", ") .. " }"
	end
	return type_.is
end
--: is_function(M.show, { Type, Names, Number }, { String })

return M
