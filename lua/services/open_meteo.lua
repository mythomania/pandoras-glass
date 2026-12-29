-- From open-meteo.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Forecast_takes = { latitude = Number, longitude = Number, hourly = String, timeformat = Optional(String), wind_speed_unit = Optional(String), forecast_days = Optional(Number) }
--: Forecast_gives_hourly = { precipitation = Optional(List(Json)), temperature_2m = List(Json), time = List(Number), weather_code = Optional(List(Json)), wind_speed_10m = Optional(List(Json)) }
--: Forecast_gives = { hourly = Forecast_gives_hourly }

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

function M.write_List_of_any(value)
	--: is(value, List(Json))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_any(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_any, { List(Json) }, { Json })
function M.read_List_of_any(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Json))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_any, { Optional(Json) }, { Optional(List(Json)) })

function M.write_List_of_number(value)
	--: is(value, List(Number))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_number(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_number, { List(Number) }, { Json })
function M.read_List_of_number(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Number))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_number(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_number, { Optional(Json) }, { Optional(List(Number)) })

function M.write_Forecast_gives_hourly(value)
	--: is(value, Forecast_gives_hourly)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.precipitation
	if v1 ~= nil then fields.precipitation = M.write_List_of_any(v1) end
	fields.temperature_2m = M.write_List_of_any(value.temperature_2m)
	fields.time = M.write_List_of_number(value.time)
	local v4 = value.weather_code
	if v4 ~= nil then fields.weather_code = M.write_List_of_any(v4) end
	local v5 = value.wind_speed_10m
	if v5 ~= nil then fields.wind_speed_10m = M.write_List_of_any(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Forecast_gives_hourly, { Forecast_gives_hourly }, { Json })
function M.read_Forecast_gives_hourly(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_any(fields.precipitation)
	if v1 == nil and M.is_something(fields.precipitation) then return nil end
	local v2 = M.read_List_of_any(fields.temperature_2m)
	if v2 == nil then return nil end
	local v3 = M.read_List_of_number(fields.time)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_any(fields.weather_code)
	if v4 == nil and M.is_something(fields.weather_code) then return nil end
	local v5 = M.read_List_of_any(fields.wind_speed_10m)
	if v5 == nil and M.is_something(fields.wind_speed_10m) then return nil end
	return { precipitation = v1, temperature_2m = v2, time = v3, weather_code = v4, wind_speed_10m = v5 }
end
--: is_function(M.read_Forecast_gives_hourly, { Optional(Json) }, { Optional(Forecast_gives_hourly) })

function M.write_Forecast_gives(value)
	--: is(value, Forecast_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.hourly = M.write_Forecast_gives_hourly(value.hourly)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Forecast_gives, { Forecast_gives }, { Json })
function M.read_Forecast_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Forecast_gives_hourly(fields.hourly)
	if v1 == nil then return nil end
	return { hourly = v1 }
end
--: is_function(M.read_Forecast_gives, { Optional(Json) }, { Optional(Forecast_gives) })

function M.forecast(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Forecast_takes)
	--: is(done, Function({ Optional(Forecast_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.latitude = M.write_number(arguments.latitude)
	own.longitude = M.write_number(arguments.longitude)
	own.hourly = M.write_text(arguments.hourly)
	local v4 = arguments.timeformat
	if v4 ~= nil then own.timeformat = M.write_text(v4) end
	local v5 = arguments.wind_speed_unit
	if v5 ~= nil then own.wind_speed_unit = M.write_text(v5) end
	local v6 = arguments.forecast_days
	if v6 ~= nil then own.forecast_days = M.write_number(v6) end
	return connection.call("forecast", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Forecast_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.forecast, { services.Connection, Forecast_takes, Function({ Optional(Forecast_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
