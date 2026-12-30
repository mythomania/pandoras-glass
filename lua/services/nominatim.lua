-- From nominatim.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Reverse_takes = { lat = Number, lon = Number, format = String, ["accept-language"] = Optional(String) }
--: Reverse_gives = { category = Optional(String), display_name = Optional(String), error = Optional(String), lat = Optional(String), lon = Optional(String), name = Optional(String), type = Optional(String) }
--: Search_takes = { q = String, format = String, limit = Optional(Number), viewbox = Optional(String), ["accept-language"] = Optional(String) }
--: Search_gives_item = { category = Optional(String), display_name = String, importance = Optional(Number), lat = String, lon = String, name = Optional(String), type = Optional(String) }

function M.is_something(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.write_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.read_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.write_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.read_boolean(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.write_Reverse_gives(value)
	--: is(value, Reverse_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.category
	if v1 ~= nil then fields.category = M.write_text(v1) end
	local v2 = value.display_name
	if v2 ~= nil then fields.display_name = M.write_text(v2) end
	local v3 = value.error
	if v3 ~= nil then fields.error = M.write_text(v3) end
	local v4 = value.lat
	if v4 ~= nil then fields.lat = M.write_text(v4) end
	local v5 = value.lon
	if v5 ~= nil then fields.lon = M.write_text(v5) end
	local v6 = value.name
	if v6 ~= nil then fields.name = M.write_text(v6) end
	local v7 = value.type
	if v7 ~= nil then fields.type = M.write_text(v7) end
	return { discriminator = "object", fields = fields }
end
function M.read_Reverse_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Reverse_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.category)
	if v1 == nil and M.is_something(fields.category) then return nil end
	local v2 = M.read_text(fields.display_name)
	if v2 == nil and M.is_something(fields.display_name) then return nil end
	local v3 = M.read_text(fields.error)
	if v3 == nil and M.is_something(fields.error) then return nil end
	local v4 = M.read_text(fields.lat)
	if v4 == nil and M.is_something(fields.lat) then return nil end
	local v5 = M.read_text(fields.lon)
	if v5 == nil and M.is_something(fields.lon) then return nil end
	local v6 = M.read_text(fields.name)
	if v6 == nil and M.is_something(fields.name) then return nil end
	local v7 = M.read_text(fields.type)
	if v7 == nil and M.is_something(fields.type) then return nil end
	return { category = v1, display_name = v2, error = v3, lat = v4, lon = v5, name = v6, type = v7 }
end

function M.write_Search_gives_item(value)
	--: is(value, Search_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.category
	if v1 ~= nil then fields.category = M.write_text(v1) end
	fields.display_name = M.write_text(value.display_name)
	local v3 = value.importance
	if v3 ~= nil then fields.importance = M.write_number(v3) end
	fields.lat = M.write_text(value.lat)
	fields.lon = M.write_text(value.lon)
	local v6 = value.name
	if v6 ~= nil then fields.name = M.write_text(v6) end
	local v7 = value.type
	if v7 ~= nil then fields.type = M.write_text(v7) end
	return { discriminator = "object", fields = fields }
end
function M.read_Search_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.category)
	if v1 == nil and M.is_something(fields.category) then return nil end
	local v2 = M.read_text(fields.display_name)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.importance)
	if v3 == nil and M.is_something(fields.importance) then return nil end
	local v4 = M.read_text(fields.lat)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.lon)
	if v5 == nil then return nil end
	local v6 = M.read_text(fields.name)
	if v6 == nil and M.is_something(fields.name) then return nil end
	local v7 = M.read_text(fields.type)
	if v7 == nil and M.is_something(fields.type) then return nil end
	return { category = v1, display_name = v2, importance = v3, lat = v4, lon = v5, name = v6, type = v7 }
end

function M.write_List_of_Search_gives_item(value)
	--: is(value, List(Search_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Search_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Search_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Search_gives_item)))
	local items, own = schema.items(value), {}
	--: is(own, List(Search_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Search_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.reverse(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Reverse_takes)
	--: is(done, Function({ Optional(Reverse_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.lat = M.write_number(arguments.lat)
	own.lon = M.write_number(arguments.lon)
	own.format = M.write_text(arguments.format)
	local v4 = arguments["accept-language"]
	if v4 ~= nil then own["accept-language"] = M.write_text(v4) end
	return connection.call("reverse", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Reverse_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.search(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Search_takes)
	--: is(done, Function({ Optional(List(Search_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.q = M.write_text(arguments.q)
	own.format = M.write_text(arguments.format)
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_number(v3) end
	local v4 = arguments.viewbox
	if v4 ~= nil then own.viewbox = M.write_text(v4) end
	local v5 = arguments["accept-language"]
	if v5 ~= nil then own["accept-language"] = M.write_text(v5) end
	return connection.call("search", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_Search_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
