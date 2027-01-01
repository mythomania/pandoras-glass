-- From osrm.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Route_arguments = { profile = String, coordinates = String, steps = Optional(Boolean), geometries = Optional(String), overview = Optional(String), alternatives = Optional(Boolean) }
--: Route_result_routes_item_geometry = { coordinates = List(List(Number)) }
--: Route_result_routes_item_legs_item_steps_item_maneuver = { location = List(Number), type = Optional(String) }
--: Route_result_routes_item_legs_item_steps_item = { distance = Number, duration = Number, maneuver = Route_result_routes_item_legs_item_steps_item_maneuver, name = Optional(String) }
--: Route_result_routes_item_legs_item = { steps = List(Route_result_routes_item_legs_item_steps_item) }
--: Route_result_routes_item = { distance = Number, duration = Number, geometry = Route_result_routes_item_geometry, legs = List(Route_result_routes_item_legs_item) }
--: Route_result = { code = String, message = Optional(String), routes = Optional(List(Route_result_routes_item)) }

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

function M.json_from_List_of_List_of_number(value)
	--: is(value, List(List(Number)))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_List_of_number(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_List_of_number_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(List(Number))))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(List(Number)))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.List_of_number_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Route_result_routes_item_geometry(value)
	--: is(value, Route_result_routes_item_geometry)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.coordinates = M.json_from_List_of_List_of_number(value.coordinates)
	return { discriminator = "object", fields = fields }
end
function M.Route_result_routes_item_geometry_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result_routes_item_geometry))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_List_of_number_from_json(fields.coordinates)
	if value_1 == nil then return nil end
	return { coordinates = value_1 }
end

function M.json_from_Route_result_routes_item_legs_item_steps_item_maneuver(value)
	--: is(value, Route_result_routes_item_legs_item_steps_item_maneuver)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.location = M.json_from_List_of_number(value.location)
	local value_2 = value.type
	if value_2 ~= nil then fields.type = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Route_result_routes_item_legs_item_steps_item_maneuver_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result_routes_item_legs_item_steps_item_maneuver))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_number_from_json(fields.location)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil and M.is_not_null(fields.type) then return nil end
	return { location = value_1, type = value_2 }
end

function M.json_from_Route_result_routes_item_legs_item_steps_item(value)
	--: is(value, Route_result_routes_item_legs_item_steps_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.distance = M.json_from_number(value.distance)
	fields.duration = M.json_from_number(value.duration)
	fields.maneuver = M.json_from_Route_result_routes_item_legs_item_steps_item_maneuver(value.maneuver)
	local value_4 = value.name
	if value_4 ~= nil then fields.name = M.json_from_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Route_result_routes_item_legs_item_steps_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result_routes_item_legs_item_steps_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.distance)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.duration)
	if value_2 == nil then return nil end
	local value_3 = M.Route_result_routes_item_legs_item_steps_item_maneuver_from_json(fields.maneuver)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.name)
	if value_4 == nil and M.is_not_null(fields.name) then return nil end
	return { distance = value_1, duration = value_2, maneuver = value_3, name = value_4 }
end

function M.json_from_List_of_Route_result_routes_item_legs_item_steps_item(value)
	--: is(value, List(Route_result_routes_item_legs_item_steps_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Route_result_routes_item_legs_item_steps_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Route_result_routes_item_legs_item_steps_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Route_result_routes_item_legs_item_steps_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Route_result_routes_item_legs_item_steps_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Route_result_routes_item_legs_item_steps_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Route_result_routes_item_legs_item(value)
	--: is(value, Route_result_routes_item_legs_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.steps = M.json_from_List_of_Route_result_routes_item_legs_item_steps_item(value.steps)
	return { discriminator = "object", fields = fields }
end
function M.Route_result_routes_item_legs_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result_routes_item_legs_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Route_result_routes_item_legs_item_steps_item_from_json(fields.steps)
	if value_1 == nil then return nil end
	return { steps = value_1 }
end

function M.json_from_List_of_Route_result_routes_item_legs_item(value)
	--: is(value, List(Route_result_routes_item_legs_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Route_result_routes_item_legs_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Route_result_routes_item_legs_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Route_result_routes_item_legs_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Route_result_routes_item_legs_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Route_result_routes_item_legs_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Route_result_routes_item(value)
	--: is(value, Route_result_routes_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.distance = M.json_from_number(value.distance)
	fields.duration = M.json_from_number(value.duration)
	fields.geometry = M.json_from_Route_result_routes_item_geometry(value.geometry)
	fields.legs = M.json_from_List_of_Route_result_routes_item_legs_item(value.legs)
	return { discriminator = "object", fields = fields }
end
function M.Route_result_routes_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result_routes_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.distance)
	if value_1 == nil then return nil end
	local value_2 = M.number_from_json(fields.duration)
	if value_2 == nil then return nil end
	local value_3 = M.Route_result_routes_item_geometry_from_json(fields.geometry)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_Route_result_routes_item_legs_item_from_json(fields.legs)
	if value_4 == nil then return nil end
	return { distance = value_1, duration = value_2, geometry = value_3, legs = value_4 }
end

function M.json_from_List_of_Route_result_routes_item(value)
	--: is(value, List(Route_result_routes_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Route_result_routes_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Route_result_routes_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Route_result_routes_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Route_result_routes_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Route_result_routes_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Route_result(value)
	--: is(value, Route_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.code = M.json_from_text(value.code)
	local value_2 = value.message
	if value_2 ~= nil then fields.message = M.json_from_text(value_2) end
	local value_3 = value.routes
	if value_3 ~= nil then fields.routes = M.json_from_List_of_Route_result_routes_item(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Route_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Route_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.code)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.message)
	if value_2 == nil and M.is_not_null(fields.message) then return nil end
	local value_3 = M.List_of_Route_result_routes_item_from_json(fields.routes)
	if value_3 == nil and M.is_not_null(fields.routes) then return nil end
	return { code = value_1, message = value_2, routes = value_3 }
end

function M.route(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Route_arguments)
	--: is(callback, Function({ Optional(Route_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.profile = M.json_from_text(arguments.profile)
	argument_fields.coordinates = M.json_from_text(arguments.coordinates)
	local value_3 = arguments.steps
	if value_3 ~= nil then argument_fields.steps = M.json_from_boolean(value_3) end
	local value_4 = arguments.geometries
	if value_4 ~= nil then argument_fields.geometries = M.json_from_text(value_4) end
	local value_5 = arguments.overview
	if value_5 ~= nil then argument_fields.overview = M.json_from_text(value_5) end
	local value_6 = arguments.alternatives
	if value_6 ~= nil then argument_fields.alternatives = M.json_from_boolean(value_6) end
	return connection.call("route", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Route_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
