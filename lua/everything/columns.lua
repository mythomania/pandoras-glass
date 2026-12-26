-- What a table shows of each thing in a list: the values that have no parts, of it and of what is directly in it, made of its type alone.
--
--   columns.of(types, kind) -> List(Column), what it's found by first. Which of them say anything, only the things tell
--   Column: name: as the field; label; steps: the names of the fields that lead there from the thing
--   columns.value(item, column) -> the value there, or nil
--   columns.type_name(kind) -> the name of its type, or nil
--   columns.type_of(types, name, value) -> the name of the one of its cases that the value is
--   columns.records(types, name) -> the records that a type can be
--   columns.is_object(json): whether it has fields
--   columns.key(types, kind, item) -> by what it's found again among the others (results.Key), or nil
local described = require("web.described")
local json = require("web.json")
local places = require("everything.places")
local values = require("web.values")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: local Kind = described.Kind
--: Column = { name = String, label = String, steps = List(String) }

local SIMPLE = { text = true, just = true, number = true, ["yes or no"] = true } --: is(SIMPLE, Map(String, Boolean))

local function is_object(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "object"
end
--: is_function(is_object, { Optional(Json) }, { Boolean })
M.is_object = is_object

local function records(types, name)
	--: is(types, described.Types)
	--: is(name, String)
	local own, all = types[name], {}
	--: is(all, List(described.Record))
	if not own then return all end
	if own.is == "record" then all[1] = own
	elseif own.is == "cases" then
		for _, one in ipairs(own.of) do for _, record in ipairs(records(types, one)) do all[#all + 1] = record end end
	else return all end
	return all
end
--: is_function(records, { described.Types, String }, { List(described.Record) })
M.records = records

-- Of a type that has a name, also if it's Optional or comes with losses.
function M.type_name(kind)
	--: is(kind, Optional(Kind))
	local own = places.bare(kind)
	if not own then return nil end
	if own.is == "type" then return own.name else return nil end
end
--: is_function(M.type_name, { Optional(Kind) }, { Optional(String) })

-- Which of its cases a value is.
function M.type_of(types, name, value)
	--: is(types, described.Types)
	--: is(name, String)
	--: is(value, Json)
	local own = types[name]
	if not own then return name end
	if own.is == "cases" then
		local which = is_object(value) and values.fields(value)[own.field] or nil
		for _, one in ipairs(own.of) do
			for _, record in ipairs(records(types, one)) do
				for _, field in ipairs(record.fields) do
					local kind = field.kind
					if kind.is == "just" then
						if field.name == own.field and kind.text == which then return one end
					else continue end
				end
			end
		end
		return name
	else return name end
end
--: is_function(M.type_of, { described.Types, String, Json }, { String })

function M.of(types, kind)
	--: is(types, described.Types)
	--: is(kind, Kind)
	local first, rest, seen = {}, {}, {}
	--: is(first, List(Column)); is(rest, List(Column)); is(seen, Map(String, Boolean))
	local function add(name, before, deep)
		--: is(name, String)
		--: is(before, List(String))
		--: is(deep, Boolean)
		for _, record in ipairs(records(types, name)) do
			for _, field in ipairs(record.fields) do
				local steps, inner = { unpack(before) }, places.bare(field.kind)
				--: is(steps, List(String))
				steps[#steps + 1] = field.name
				local at = table.concat(steps, ".")
				if inner and not seen[at] then
					local is_choice = false
					if inner.is == "type" then
						local own = types[inner.name]
						is_choice = own ~= nil and own.is == "choice"
						if deep and not is_choice then add(inner.name, steps, false) end
					else is_choice = false end
					if SIMPLE[inner.is] or is_choice then
						seen[at] = true
						local column = { name = field.name, label = field.name == "is" and "Kind" or words.label(field.name), steps = steps } --: is(column, Column)
						local to = #before == 0 and record.key == field.name and first or rest
						to[#to + 1] = column
					end
				end
			end
		end
	end
	--: is_function(add, { String, List(String), Boolean }, {})
	local own = M.type_name(kind)
	if own then add(own, {}, true) end
	for _, one in ipairs(rest) do first[#first + 1] = one end
	if #first == 0 then first[1] = { name = "", label = "What it is", steps = {} } end
	return first
end
--: is_function(M.of, { described.Types, Kind }, { List(Column) })

function M.value(item, column)
	--: is(item, Json)
	--: is(column, Column)
	local now = item --: is(now, Optional(Json))
	for _, step in ipairs(column.steps) do
		if now == nil or not is_object(now) then return nil end
		now = values.fields(now)[step]
	end
	if values.is_nil(now) then return nil end
	return now
end
--: is_function(M.value, { Json, Column }, { Optional(Json) })

function M.key(types, kind, item)
	--: is(types, described.Types)
	--: is(kind, Kind)
	--: is(item, Json)
	local own = M.type_name(kind)
	if not own or not is_object(item) then return nil end
	for _, record in ipairs(records(types, own)) do
		local name = record.key
		local key = name and values.fields(item)[name]
		if type(key) == "string" then return key end
	end
	return nil
end
--: is_function(M.key, { described.Types, Kind, Json }, { Optional(String) })

return M
