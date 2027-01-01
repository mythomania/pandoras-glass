-- From open-meteo.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Forecast_arguments = { latitude = Number, longitude = Number, hourly = String, timeformat = Optional(String), wind_speed_unit = Optional(String), forecast_days = Optional(Number) }
--: Forecast_result_hourly = { precipitation = Optional(List(Json)), temperature_2m = List(Json), time = List(Number), weather_code = Optional(List(Json)), wind_speed_10m = Optional(List(Json)) }
--: Forecast_result = { hourly = Forecast_result_hourly }

function M.is_not_null(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.json_from_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.json_from_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.text_from_json = schema.text_from_json
function M.json_from_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.number_from_json = schema.number_from_json
function M.json_from_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.boolean_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.json_from_List_of_any(value)
	--: is(value, List(Json))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_any(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Json))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.any_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_of_number(value)
	--: is(value, List(Number))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_number(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_number_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Number)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Number))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.number_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Forecast_result_hourly(value)
	--: is(value, Forecast_result_hourly)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.precipitation
	if value_1 ~= nil then fields.precipitation = M.json_from_List_of_any(value_1) end
	fields.temperature_2m = M.json_from_List_of_any(value.temperature_2m)
	fields.time = M.json_from_List_of_number(value.time)
	local value_4 = value.weather_code
	if value_4 ~= nil then fields.weather_code = M.json_from_List_of_any(value_4) end
	local value_5 = value.wind_speed_10m
	if value_5 ~= nil then fields.wind_speed_10m = M.json_from_List_of_any(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Forecast_result_hourly_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Forecast_result_hourly))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_any_from_json(fields.precipitation)
	if value_1 == nil and M.is_not_null(fields.precipitation) then return nil end
	local value_2 = M.List_of_any_from_json(fields.temperature_2m)
	if value_2 == nil then return nil end
	local value_3 = M.List_of_number_from_json(fields.time)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_any_from_json(fields.weather_code)
	if value_4 == nil and M.is_not_null(fields.weather_code) then return nil end
	local value_5 = M.List_of_any_from_json(fields.wind_speed_10m)
	if value_5 == nil and M.is_not_null(fields.wind_speed_10m) then return nil end
	return { precipitation = value_1, temperature_2m = value_2, time = value_3, weather_code = value_4, wind_speed_10m = value_5 }
end

function M.json_from_Forecast_result(value)
	--: is(value, Forecast_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.hourly = M.json_from_Forecast_result_hourly(value.hourly)
	return { discriminator = "object", fields = fields }
end
function M.Forecast_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Forecast_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Forecast_result_hourly_from_json(fields.hourly)
	if value_1 == nil then return nil end
	return { hourly = value_1 }
end

function M.forecast(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Forecast_arguments)
	--: is(callback, Function({ Optional(Forecast_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.latitude = M.json_from_number(arguments.latitude)
	argument_fields.longitude = M.json_from_number(arguments.longitude)
	argument_fields.hourly = M.json_from_text(arguments.hourly)
	local value_4 = arguments.timeformat
	if value_4 ~= nil then argument_fields.timeformat = M.json_from_text(value_4) end
	local value_5 = arguments.wind_speed_unit
	if value_5 ~= nil then argument_fields.wind_speed_unit = M.json_from_text(value_5) end
	local value_6 = arguments.forecast_days
	if value_6 ~= nil then argument_fields.forecast_days = M.json_from_number(value_6) end
	return connection.call("forecast", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Forecast_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
