-- What can be in a file with data, for data.structure: a type (net.types) with explanations and limits, and what holds where nothing is said. A text whose format is "color" is one such as #1d2127.
--
--   description.of_name(type, name) -> what may be there with that name, and what is said of it; nil if there is no such name
--   description.fields(type) -> those that are always offered. choices(type): the only ones there are, as people see them; nil: there's no such list
--   description.wrong(type, kind, said) -> what is wrong with this value by itself, or nil. kind: that of an Entry. said: as people see it
local types = require("net.types")

local M = {}

--: local Type = types.Type
-- holds(names): what a program goes by if nothing is there, as people see it; nil: that isn't known. opens: what is open to begin with.
--: Description = { type = Type, holds = Function({ List(String) }, { Optional(String) }), opens = List(String) }

local COLOR = "^#%x%x%x%x%x%x$"

-- The record that is one of what it can be.
local function record_of(type_)
	--: is(type_, Optional(Type))
	if not type_ then return nil end
	local either = types.as_either(type_)
	for _, one in ipairs(either and either.types or { type_ }) do
		local record = types.as_record(one)
		if record then return record end
	end
	return nil
end
--: is_function(record_of, { Optional(Type) }, { Optional(types.Record) })

function M.of_name(type_, name)
	--: is(type_, Optional(Type)); is(name, String)
	local record = record_of(type_)
	if not record then return nil, nil end
	local field = types.field(record, name)
	if field then return field.type, field.about end
	return record.others, nil
end
--: is_function(M.of_name, { Optional(Type), String }, { Optional(Type), Optional(String) })

function M.fields(type_)
	--: is(type_, Optional(Type))
	local record = record_of(type_)
	return record and record.fields or {}
end
--: is_function(M.fields, { Optional(Type) }, { List(types.Field) })

function M.choices(type_)
	--: is(type_, Optional(Type))
	if not type_ then return nil end
	if type_.is == "boolean" then return { "true", "false" } end
	return type_.is == "text" and type_.choices or nil
end
--: is_function(M.choices, { Optional(Type) }, { Optional(List(String)) })

-- Whether it can be something else than what others are in.
function M.takes_value(type_)
	--: is(type_, Optional(Type))
	return type_ ~= nil and type_.is ~= "record" and type_.is ~= "list"
end
--: is_function(M.takes_value, { Optional(Type) }, { Boolean })

-- As what a person types something there, for data.language's source_of.
function M.kind(type_)
	--: is(type_, Type)
	return type_.is == "text" and "text" or type_.is == "number" and "number" or ""
end
--: is_function(M.kind, { Type }, { String })

function M.is_color(type_)
	--: is(type_, Optional(Type))
	return type_ ~= nil and type_.is == "text" and type_.format == "color"
end
--: is_function(M.is_color, { Optional(Type) }, { Boolean })

local function wrong(type_, kind, said)
	--: is(type_, Type); is(kind, String); is(said, String)
	if type_.is == "either" then
		local first = nil --: is(first, Optional(String))
		for _, one in ipairs(type_.types) do
			local why = wrong(one, kind, said)
			if not why then return nil end
			first = first or why
		end
		return first
	elseif type_.is == "record" then return kind ~= "record" and "Expected a group of settings." or nil
	elseif type_.is == "list" then return kind ~= "list" and "Expected a list." or nil
	elseif type_.is == "boolean" then return kind ~= "yes or no" and "Expected true or false." or nil
	elseif type_.is == "number" then
		local number, least, most = kind == "number" and tonumber(said), type_.least, type_.most
		if number and (not least or number >= least) and (not most or number <= most) then return nil end
		return least and most and ("Expected a number from %g to %g."):format(least, most) or least and "Expected a number of at least " .. least .. "." or "Expected a number."
	elseif type_.is == "text" then
		local choices = type_.choices
		if choices then
			for _, one in ipairs(choices) do if kind == "text" and one == said then return nil end end
			return "Expected " .. table.concat(choices, ", ", 1, #choices - 1) .. (#choices > 1 and " or " or "") .. (choices[#choices] or "") .. "."
		end
		if M.is_color(type_) and not (kind == "text" and said:find(COLOR)) then return "Expected a color such as #1d2127." end
		return kind ~= "text" and "Expected text." or nil
	end
	return nil
end
--: is_function(wrong, { Type, String, String }, { Optional(String) })
M.wrong = wrong

return M
