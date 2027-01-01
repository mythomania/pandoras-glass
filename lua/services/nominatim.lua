-- From nominatim.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Reverse_arguments = { lat = Number, lon = Number, format = String, ["accept-language"] = Optional(String) }
--: Reverse_result = { category = Optional(String), display_name = Optional(String), error = Optional(String), lat = Optional(String), lon = Optional(String), name = Optional(String), type = Optional(String) }
--: Search_arguments = { q = String, format = String, limit = Optional(Number), viewbox = Optional(String), ["accept-language"] = Optional(String) }
--: Search_result_item = { category = Optional(String), display_name = String, importance = Optional(Number), lat = String, lon = String, name = Optional(String), type = Optional(String) }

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

function M.json_from_Reverse_result(value)
	--: is(value, Reverse_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.category
	if value_1 ~= nil then fields.category = M.json_from_text(value_1) end
	local value_2 = value.display_name
	if value_2 ~= nil then fields.display_name = M.json_from_text(value_2) end
	local value_3 = value.error
	if value_3 ~= nil then fields.error = M.json_from_text(value_3) end
	local value_4 = value.lat
	if value_4 ~= nil then fields.lat = M.json_from_text(value_4) end
	local value_5 = value.lon
	if value_5 ~= nil then fields.lon = M.json_from_text(value_5) end
	local value_6 = value.name
	if value_6 ~= nil then fields.name = M.json_from_text(value_6) end
	local value_7 = value.type
	if value_7 ~= nil then fields.type = M.json_from_text(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Reverse_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Reverse_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.category)
	if value_1 == nil and M.is_not_null(fields.category) then return nil end
	local value_2 = M.text_from_json(fields.display_name)
	if value_2 == nil and M.is_not_null(fields.display_name) then return nil end
	local value_3 = M.text_from_json(fields.error)
	if value_3 == nil and M.is_not_null(fields.error) then return nil end
	local value_4 = M.text_from_json(fields.lat)
	if value_4 == nil and M.is_not_null(fields.lat) then return nil end
	local value_5 = M.text_from_json(fields.lon)
	if value_5 == nil and M.is_not_null(fields.lon) then return nil end
	local value_6 = M.text_from_json(fields.name)
	if value_6 == nil and M.is_not_null(fields.name) then return nil end
	local value_7 = M.text_from_json(fields.type)
	if value_7 == nil and M.is_not_null(fields.type) then return nil end
	return { category = value_1, display_name = value_2, error = value_3, lat = value_4, lon = value_5, name = value_6, type = value_7 }
end

function M.json_from_Search_result_item(value)
	--: is(value, Search_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.category
	if value_1 ~= nil then fields.category = M.json_from_text(value_1) end
	fields.display_name = M.json_from_text(value.display_name)
	local value_3 = value.importance
	if value_3 ~= nil then fields.importance = M.json_from_number(value_3) end
	fields.lat = M.json_from_text(value.lat)
	fields.lon = M.json_from_text(value.lon)
	local value_6 = value.name
	if value_6 ~= nil then fields.name = M.json_from_text(value_6) end
	local value_7 = value.type
	if value_7 ~= nil then fields.type = M.json_from_text(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Search_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.category)
	if value_1 == nil and M.is_not_null(fields.category) then return nil end
	local value_2 = M.text_from_json(fields.display_name)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.importance)
	if value_3 == nil and M.is_not_null(fields.importance) then return nil end
	local value_4 = M.text_from_json(fields.lat)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.lon)
	if value_5 == nil then return nil end
	local value_6 = M.text_from_json(fields.name)
	if value_6 == nil and M.is_not_null(fields.name) then return nil end
	local value_7 = M.text_from_json(fields.type)
	if value_7 == nil and M.is_not_null(fields.type) then return nil end
	return { category = value_1, display_name = value_2, importance = value_3, lat = value_4, lon = value_5, name = value_6, type = value_7 }
end

function M.json_from_List_of_Search_result_item(value)
	--: is(value, List(Search_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Search_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Search_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Search_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Search_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Search_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.reverse(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Reverse_arguments)
	--: is(callback, Function({ Optional(Reverse_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.lat = M.json_from_number(arguments.lat)
	argument_fields.lon = M.json_from_number(arguments.lon)
	argument_fields.format = M.json_from_text(arguments.format)
	local value_4 = arguments["accept-language"]
	if value_4 ~= nil then argument_fields["accept-language"] = M.json_from_text(value_4) end
	return connection.call("reverse", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Reverse_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.search(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Search_arguments)
	--: is(callback, Function({ Optional(List(Search_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.q = M.json_from_text(arguments.q)
	argument_fields.format = M.json_from_text(arguments.format)
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_number(value_3) end
	local value_4 = arguments.viewbox
	if value_4 ~= nil then argument_fields.viewbox = M.json_from_text(value_4) end
	local value_5 = arguments["accept-language"]
	if value_5 ~= nil then argument_fields["accept-language"] = M.json_from_text(value_5) end
	return connection.call("search", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_Search_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
