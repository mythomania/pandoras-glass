-- From anki_connect.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Ask_body = { action = String, key = Optional(String), params = Optional(Map(String, Json)), version = Number }
--: Ask_arguments = { body = Ask_body }
--: Ask_result = { error = Optional(String), result = Optional(Json) }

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

function M.json_from_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_any(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Json))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.any_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Ask_body(value)
	--: is(value, Ask_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.action = M.json_from_text(value.action)
	local value_2 = value.key
	if value_2 ~= nil then fields.key = M.json_from_text(value_2) end
	local value_3 = value.params
	if value_3 ~= nil then fields.params = M.json_from_Map_of_any(value_3) end
	fields.version = M.json_from_number(value.version)
	return { discriminator = "object", fields = fields }
end
function M.Ask_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Ask_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.action)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.key)
	if value_2 == nil and M.is_not_null(fields.key) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.params)
	if value_3 == nil and M.is_not_null(fields.params) then return nil end
	local value_4 = M.number_from_json(fields.version)
	if value_4 == nil then return nil end
	return { action = value_1, key = value_2, params = value_3, version = value_4 }
end

function M.json_from_Ask_result(value)
	--: is(value, Ask_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.error
	if value_1 ~= nil then fields.error = M.json_from_text(value_1) end
	local value_2 = value.result
	if value_2 ~= nil then fields.result = M.json_from_any(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Ask_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Ask_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.error)
	if value_1 == nil and M.is_not_null(fields.error) then return nil end
	local value_2 = M.any_from_json(fields.result)
	if value_2 == nil and M.is_not_null(fields.result) then return nil end
	return { error = value_1, result = value_2 }
end

function M.ask(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Ask_arguments)
	--: is(callback, Function({ Optional(Ask_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_Ask_body(arguments.body)
	return connection.call("ask", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Ask_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
