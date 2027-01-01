-- From met-norway.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Compact_arguments = { lat = Number, lon = Number }
--: Compact_result_properties_timeseries_item_data_instant_details = { air_temperature = Optional(Number), wind_speed = Optional(Number) }
--: Compact_result_properties_timeseries_item_data_instant = { details = Optional(Compact_result_properties_timeseries_item_data_instant_details) }
--: Compact_result_properties_timeseries_item_data_next_1_hours_details = { precipitation_amount = Optional(Number) }
--: Compact_result_properties_timeseries_item_data_next_1_hours_summary = { symbol_code = Optional(String) }
--: Compact_result_properties_timeseries_item_data_next_1_hours = { details = Optional(Compact_result_properties_timeseries_item_data_next_1_hours_details), summary = Optional(Compact_result_properties_timeseries_item_data_next_1_hours_summary) }
--: Compact_result_properties_timeseries_item_data_next_6_hours_details = { precipitation_amount = Optional(Number) }
--: Compact_result_properties_timeseries_item_data_next_6_hours_summary = { symbol_code = Optional(String) }
--: Compact_result_properties_timeseries_item_data_next_6_hours = { details = Optional(Compact_result_properties_timeseries_item_data_next_6_hours_details), summary = Optional(Compact_result_properties_timeseries_item_data_next_6_hours_summary) }
--: Compact_result_properties_timeseries_item_data = { instant = Optional(Compact_result_properties_timeseries_item_data_instant), next_1_hours = Optional(Compact_result_properties_timeseries_item_data_next_1_hours), next_6_hours = Optional(Compact_result_properties_timeseries_item_data_next_6_hours) }
--: Compact_result_properties_timeseries_item = { data = Compact_result_properties_timeseries_item_data, time = String }
--: Compact_result_properties = { timeseries = List(Compact_result_properties_timeseries_item) }
--: Compact_result = { properties = Compact_result_properties }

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

function M.json_from_Compact_result_properties_timeseries_item_data_instant_details(value)
	--: is(value, Compact_result_properties_timeseries_item_data_instant_details)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.air_temperature
	if value_1 ~= nil then fields.air_temperature = M.json_from_number(value_1) end
	local value_2 = value.wind_speed
	if value_2 ~= nil then fields.wind_speed = M.json_from_number(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_instant_details_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_instant_details))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.air_temperature)
	if value_1 == nil and M.is_not_null(fields.air_temperature) then return nil end
	local value_2 = M.number_from_json(fields.wind_speed)
	if value_2 == nil and M.is_not_null(fields.wind_speed) then return nil end
	return { air_temperature = value_1, wind_speed = value_2 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_instant(value)
	--: is(value, Compact_result_properties_timeseries_item_data_instant)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.details
	if value_1 ~= nil then fields.details = M.json_from_Compact_result_properties_timeseries_item_data_instant_details(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_instant_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_instant))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_timeseries_item_data_instant_details_from_json(fields.details)
	if value_1 == nil and M.is_not_null(fields.details) then return nil end
	return { details = value_1 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours_details(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_1_hours_details)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.precipitation_amount
	if value_1 ~= nil then fields.precipitation_amount = M.json_from_number(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_1_hours_details_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_1_hours_details))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.precipitation_amount)
	if value_1 == nil and M.is_not_null(fields.precipitation_amount) then return nil end
	return { precipitation_amount = value_1 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours_summary(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_1_hours_summary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.symbol_code
	if value_1 ~= nil then fields.symbol_code = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_1_hours_summary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_1_hours_summary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.symbol_code)
	if value_1 == nil and M.is_not_null(fields.symbol_code) then return nil end
	return { symbol_code = value_1 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_1_hours)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.details
	if value_1 ~= nil then fields.details = M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours_details(value_1) end
	local value_2 = value.summary
	if value_2 ~= nil then fields.summary = M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours_summary(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_1_hours_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_1_hours))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_timeseries_item_data_next_1_hours_details_from_json(fields.details)
	if value_1 == nil and M.is_not_null(fields.details) then return nil end
	local value_2 = M.Compact_result_properties_timeseries_item_data_next_1_hours_summary_from_json(fields.summary)
	if value_2 == nil and M.is_not_null(fields.summary) then return nil end
	return { details = value_1, summary = value_2 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours_details(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_6_hours_details)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.precipitation_amount
	if value_1 ~= nil then fields.precipitation_amount = M.json_from_number(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_6_hours_details_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_6_hours_details))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.precipitation_amount)
	if value_1 == nil and M.is_not_null(fields.precipitation_amount) then return nil end
	return { precipitation_amount = value_1 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours_summary(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_6_hours_summary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.symbol_code
	if value_1 ~= nil then fields.symbol_code = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_6_hours_summary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_6_hours_summary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.symbol_code)
	if value_1 == nil and M.is_not_null(fields.symbol_code) then return nil end
	return { symbol_code = value_1 }
end

function M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours(value)
	--: is(value, Compact_result_properties_timeseries_item_data_next_6_hours)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.details
	if value_1 ~= nil then fields.details = M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours_details(value_1) end
	local value_2 = value.summary
	if value_2 ~= nil then fields.summary = M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours_summary(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_next_6_hours_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data_next_6_hours))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_timeseries_item_data_next_6_hours_details_from_json(fields.details)
	if value_1 == nil and M.is_not_null(fields.details) then return nil end
	local value_2 = M.Compact_result_properties_timeseries_item_data_next_6_hours_summary_from_json(fields.summary)
	if value_2 == nil and M.is_not_null(fields.summary) then return nil end
	return { details = value_1, summary = value_2 }
end

function M.json_from_Compact_result_properties_timeseries_item_data(value)
	--: is(value, Compact_result_properties_timeseries_item_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.instant
	if value_1 ~= nil then fields.instant = M.json_from_Compact_result_properties_timeseries_item_data_instant(value_1) end
	local value_2 = value.next_1_hours
	if value_2 ~= nil then fields.next_1_hours = M.json_from_Compact_result_properties_timeseries_item_data_next_1_hours(value_2) end
	local value_3 = value.next_6_hours
	if value_3 ~= nil then fields.next_6_hours = M.json_from_Compact_result_properties_timeseries_item_data_next_6_hours(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_timeseries_item_data_instant_from_json(fields.instant)
	if value_1 == nil and M.is_not_null(fields.instant) then return nil end
	local value_2 = M.Compact_result_properties_timeseries_item_data_next_1_hours_from_json(fields.next_1_hours)
	if value_2 == nil and M.is_not_null(fields.next_1_hours) then return nil end
	local value_3 = M.Compact_result_properties_timeseries_item_data_next_6_hours_from_json(fields.next_6_hours)
	if value_3 == nil and M.is_not_null(fields.next_6_hours) then return nil end
	return { instant = value_1, next_1_hours = value_2, next_6_hours = value_3 }
end

function M.json_from_Compact_result_properties_timeseries_item(value)
	--: is(value, Compact_result_properties_timeseries_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data = M.json_from_Compact_result_properties_timeseries_item_data(value.data)
	fields.time = M.json_from_text(value.time)
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_timeseries_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties_timeseries_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_timeseries_item_data_from_json(fields.data)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.time)
	if value_2 == nil then return nil end
	return { data = value_1, time = value_2 }
end

function M.json_from_List_of_Compact_result_properties_timeseries_item(value)
	--: is(value, List(Compact_result_properties_timeseries_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Compact_result_properties_timeseries_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Compact_result_properties_timeseries_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Compact_result_properties_timeseries_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Compact_result_properties_timeseries_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Compact_result_properties_timeseries_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Compact_result_properties(value)
	--: is(value, Compact_result_properties)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.timeseries = M.json_from_List_of_Compact_result_properties_timeseries_item(value.timeseries)
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_properties_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result_properties))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Compact_result_properties_timeseries_item_from_json(fields.timeseries)
	if value_1 == nil then return nil end
	return { timeseries = value_1 }
end

function M.json_from_Compact_result(value)
	--: is(value, Compact_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.properties = M.json_from_Compact_result_properties(value.properties)
	return { discriminator = "object", fields = fields }
end
function M.Compact_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Compact_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Compact_result_properties_from_json(fields.properties)
	if value_1 == nil then return nil end
	return { properties = value_1 }
end

function M.compact(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Compact_arguments)
	--: is(callback, Function({ Optional(Compact_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.lat = M.json_from_number(arguments.lat)
	argument_fields.lon = M.json_from_number(arguments.lon)
	return connection.call("compact", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Compact_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
