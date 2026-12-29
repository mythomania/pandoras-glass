-- From met-norway.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Compact_takes = { lat = Number, lon = Number }
--: Compact_gives_properties_timeseries_item_data_instant_details = { air_temperature = Optional(Number), wind_speed = Optional(Number) }
--: Compact_gives_properties_timeseries_item_data_instant = { details = Optional(Compact_gives_properties_timeseries_item_data_instant_details) }
--: Compact_gives_properties_timeseries_item_data_next_1_hours_details = { precipitation_amount = Optional(Number) }
--: Compact_gives_properties_timeseries_item_data_next_1_hours_summary = { symbol_code = Optional(String) }
--: Compact_gives_properties_timeseries_item_data_next_1_hours = { details = Optional(Compact_gives_properties_timeseries_item_data_next_1_hours_details), summary = Optional(Compact_gives_properties_timeseries_item_data_next_1_hours_summary) }
--: Compact_gives_properties_timeseries_item_data_next_6_hours_details = { precipitation_amount = Optional(Number) }
--: Compact_gives_properties_timeseries_item_data_next_6_hours_summary = { symbol_code = Optional(String) }
--: Compact_gives_properties_timeseries_item_data_next_6_hours = { details = Optional(Compact_gives_properties_timeseries_item_data_next_6_hours_details), summary = Optional(Compact_gives_properties_timeseries_item_data_next_6_hours_summary) }
--: Compact_gives_properties_timeseries_item_data = { instant = Optional(Compact_gives_properties_timeseries_item_data_instant), next_1_hours = Optional(Compact_gives_properties_timeseries_item_data_next_1_hours), next_6_hours = Optional(Compact_gives_properties_timeseries_item_data_next_6_hours) }
--: Compact_gives_properties_timeseries_item = { data = Compact_gives_properties_timeseries_item_data, time = String }
--: Compact_gives_properties = { timeseries = List(Compact_gives_properties_timeseries_item) }
--: Compact_gives = { properties = Compact_gives_properties }

function M.is_something(value)
	--: is(value, Optional(Json))
	return value ~= nil and not (type(value) == "table" and value.is == "null")
end
function M.write_any(value)
	--: is(value, Json)
	return value
end
--: is_function(M.write_any, { Json }, { Json })
function M.read_any(value)
	--: is(value, Optional(Json))
	return value
end
--: is_function(M.read_any, { Optional(Json) }, { Optional(Json) })
function M.write_text(value)
	--: is(value, String)
	return value
end
--: is_function(M.write_text, { String }, { Json })
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	return value
end
--: is_function(M.write_number, { Number }, { Json })
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	return value
end
--: is_function(M.write_boolean, { Boolean }, { Json })
function M.read_boolean(value)
	--: is(value, Optional(Json))
	if type(value) == "boolean" then return value end
	return nil
end
--: is_function(M.read_boolean, { Optional(Json) }, { Optional(Boolean) })

function M.write_Compact_gives_properties_timeseries_item_data_instant_details(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_instant_details)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.air_temperature
	if v1 ~= nil then fields.air_temperature = M.write_number(v1) end
	local v2 = value.wind_speed
	if v2 ~= nil then fields.wind_speed = M.write_number(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_instant_details, { Compact_gives_properties_timeseries_item_data_instant_details }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_instant_details(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.air_temperature)
	if v1 == nil and M.is_something(fields.air_temperature) then return nil end
	local v2 = M.read_number(fields.wind_speed)
	if v2 == nil and M.is_something(fields.wind_speed) then return nil end
	return { air_temperature = v1, wind_speed = v2 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_instant_details, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_instant_details) })

function M.write_Compact_gives_properties_timeseries_item_data_instant(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_instant)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.details
	if v1 ~= nil then fields.details = M.write_Compact_gives_properties_timeseries_item_data_instant_details(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_instant, { Compact_gives_properties_timeseries_item_data_instant }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_instant(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties_timeseries_item_data_instant_details(fields.details)
	if v1 == nil and M.is_something(fields.details) then return nil end
	return { details = v1 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_instant, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_instant) })

function M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_details(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_1_hours_details)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.precipitation_amount
	if v1 ~= nil then fields.precipitation_amount = M.write_number(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_details, { Compact_gives_properties_timeseries_item_data_next_1_hours_details }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_details(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.precipitation_amount)
	if v1 == nil and M.is_something(fields.precipitation_amount) then return nil end
	return { precipitation_amount = v1 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_details, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_1_hours_details) })

function M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_summary(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_1_hours_summary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.symbol_code
	if v1 ~= nil then fields.symbol_code = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_summary, { Compact_gives_properties_timeseries_item_data_next_1_hours_summary }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_summary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.symbol_code)
	if v1 == nil and M.is_something(fields.symbol_code) then return nil end
	return { symbol_code = v1 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_summary, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_1_hours_summary) })

function M.write_Compact_gives_properties_timeseries_item_data_next_1_hours(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_1_hours)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.details
	if v1 ~= nil then fields.details = M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_details(v1) end
	local v2 = value.summary
	if v2 ~= nil then fields.summary = M.write_Compact_gives_properties_timeseries_item_data_next_1_hours_summary(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_1_hours, { Compact_gives_properties_timeseries_item_data_next_1_hours }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_1_hours(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_details(fields.details)
	if v1 == nil and M.is_something(fields.details) then return nil end
	local v2 = M.read_Compact_gives_properties_timeseries_item_data_next_1_hours_summary(fields.summary)
	if v2 == nil and M.is_something(fields.summary) then return nil end
	return { details = v1, summary = v2 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_1_hours, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_1_hours) })

function M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_details(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_6_hours_details)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.precipitation_amount
	if v1 ~= nil then fields.precipitation_amount = M.write_number(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_details, { Compact_gives_properties_timeseries_item_data_next_6_hours_details }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_details(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.precipitation_amount)
	if v1 == nil and M.is_something(fields.precipitation_amount) then return nil end
	return { precipitation_amount = v1 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_details, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_6_hours_details) })

function M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_summary(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_6_hours_summary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.symbol_code
	if v1 ~= nil then fields.symbol_code = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_summary, { Compact_gives_properties_timeseries_item_data_next_6_hours_summary }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_summary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.symbol_code)
	if v1 == nil and M.is_something(fields.symbol_code) then return nil end
	return { symbol_code = v1 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_summary, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_6_hours_summary) })

function M.write_Compact_gives_properties_timeseries_item_data_next_6_hours(value)
	--: is(value, Compact_gives_properties_timeseries_item_data_next_6_hours)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.details
	if v1 ~= nil then fields.details = M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_details(v1) end
	local v2 = value.summary
	if v2 ~= nil then fields.summary = M.write_Compact_gives_properties_timeseries_item_data_next_6_hours_summary(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data_next_6_hours, { Compact_gives_properties_timeseries_item_data_next_6_hours }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data_next_6_hours(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_details(fields.details)
	if v1 == nil and M.is_something(fields.details) then return nil end
	local v2 = M.read_Compact_gives_properties_timeseries_item_data_next_6_hours_summary(fields.summary)
	if v2 == nil and M.is_something(fields.summary) then return nil end
	return { details = v1, summary = v2 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data_next_6_hours, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data_next_6_hours) })

function M.write_Compact_gives_properties_timeseries_item_data(value)
	--: is(value, Compact_gives_properties_timeseries_item_data)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.instant
	if v1 ~= nil then fields.instant = M.write_Compact_gives_properties_timeseries_item_data_instant(v1) end
	local v2 = value.next_1_hours
	if v2 ~= nil then fields.next_1_hours = M.write_Compact_gives_properties_timeseries_item_data_next_1_hours(v2) end
	local v3 = value.next_6_hours
	if v3 ~= nil then fields.next_6_hours = M.write_Compact_gives_properties_timeseries_item_data_next_6_hours(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item_data, { Compact_gives_properties_timeseries_item_data }, { Json })
function M.read_Compact_gives_properties_timeseries_item_data(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties_timeseries_item_data_instant(fields.instant)
	if v1 == nil and M.is_something(fields.instant) then return nil end
	local v2 = M.read_Compact_gives_properties_timeseries_item_data_next_1_hours(fields.next_1_hours)
	if v2 == nil and M.is_something(fields.next_1_hours) then return nil end
	local v3 = M.read_Compact_gives_properties_timeseries_item_data_next_6_hours(fields.next_6_hours)
	if v3 == nil and M.is_something(fields.next_6_hours) then return nil end
	return { instant = v1, next_1_hours = v2, next_6_hours = v3 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item_data, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item_data) })

function M.write_Compact_gives_properties_timeseries_item(value)
	--: is(value, Compact_gives_properties_timeseries_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data = M.write_Compact_gives_properties_timeseries_item_data(value.data)
	fields.time = M.write_text(value.time)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties_timeseries_item, { Compact_gives_properties_timeseries_item }, { Json })
function M.read_Compact_gives_properties_timeseries_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties_timeseries_item_data(fields.data)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.time)
	if v2 == nil then return nil end
	return { data = v1, time = v2 }
end
--: is_function(M.read_Compact_gives_properties_timeseries_item, { Optional(Json) }, { Optional(Compact_gives_properties_timeseries_item) })

function M.write_List_of_Compact_gives_properties_timeseries_item(value)
	--: is(value, List(Compact_gives_properties_timeseries_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Compact_gives_properties_timeseries_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Compact_gives_properties_timeseries_item, { List(Compact_gives_properties_timeseries_item) }, { Json })
function M.read_List_of_Compact_gives_properties_timeseries_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Compact_gives_properties_timeseries_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Compact_gives_properties_timeseries_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Compact_gives_properties_timeseries_item, { Optional(Json) }, { Optional(List(Compact_gives_properties_timeseries_item)) })

function M.write_Compact_gives_properties(value)
	--: is(value, Compact_gives_properties)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.timeseries = M.write_List_of_Compact_gives_properties_timeseries_item(value.timeseries)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives_properties, { Compact_gives_properties }, { Json })
function M.read_Compact_gives_properties(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Compact_gives_properties_timeseries_item(fields.timeseries)
	if v1 == nil then return nil end
	return { timeseries = v1 }
end
--: is_function(M.read_Compact_gives_properties, { Optional(Json) }, { Optional(Compact_gives_properties) })

function M.write_Compact_gives(value)
	--: is(value, Compact_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.properties = M.write_Compact_gives_properties(value.properties)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Compact_gives, { Compact_gives }, { Json })
function M.read_Compact_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Compact_gives_properties(fields.properties)
	if v1 == nil then return nil end
	return { properties = v1 }
end
--: is_function(M.read_Compact_gives, { Optional(Json) }, { Optional(Compact_gives) })

function M.compact(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Compact_takes)
	--: is(done, Function({ Optional(Compact_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.lat = M.write_number(arguments.lat)
	own.lon = M.write_number(arguments.lon)
	return connection.call("compact", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Compact_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.compact, { services.Connection, Compact_takes, Function({ Optional(Compact_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
