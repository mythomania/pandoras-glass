-- From osrm.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Route_takes = { profile = String, coordinates = String, steps = Optional(Boolean), geometries = Optional(String), overview = Optional(String), alternatives = Optional(Boolean) }
--: Route_gives_routes_item_geometry = { coordinates = List(List(Number)) }
--: Route_gives_routes_item_legs_item_steps_item_maneuver = { location = List(Number), type = Optional(String) }
--: Route_gives_routes_item_legs_item_steps_item = { distance = Number, duration = Number, maneuver = Route_gives_routes_item_legs_item_steps_item_maneuver, name = Optional(String) }
--: Route_gives_routes_item_legs_item = { steps = List(Route_gives_routes_item_legs_item_steps_item) }
--: Route_gives_routes_item = { distance = Number, duration = Number, geometry = Route_gives_routes_item_geometry, legs = List(Route_gives_routes_item_legs_item) }
--: Route_gives = { code = String, message = Optional(String), routes = Optional(List(Route_gives_routes_item)) }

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

function M.write_List_of_List_of_number(value)
	--: is(value, List(List(Number)))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_List_of_number(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_List_of_number, { List(List(Number)) }, { Json })
function M.read_List_of_List_of_number(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(List(Number)))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_List_of_number(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_List_of_number, { Optional(Json) }, { Optional(List(List(Number))) })

function M.write_Route_gives_routes_item_geometry(value)
	--: is(value, Route_gives_routes_item_geometry)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.coordinates = M.write_List_of_List_of_number(value.coordinates)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives_routes_item_geometry, { Route_gives_routes_item_geometry }, { Json })
function M.read_Route_gives_routes_item_geometry(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_List_of_number(fields.coordinates)
	if v1 == nil then return nil end
	return { coordinates = v1 }
end
--: is_function(M.read_Route_gives_routes_item_geometry, { Optional(Json) }, { Optional(Route_gives_routes_item_geometry) })

function M.write_Route_gives_routes_item_legs_item_steps_item_maneuver(value)
	--: is(value, Route_gives_routes_item_legs_item_steps_item_maneuver)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.location = M.write_List_of_number(value.location)
	local v2 = value.type
	if v2 ~= nil then fields.type = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives_routes_item_legs_item_steps_item_maneuver, { Route_gives_routes_item_legs_item_steps_item_maneuver }, { Json })
function M.read_Route_gives_routes_item_legs_item_steps_item_maneuver(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_number(fields.location)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil and M.is_something(fields.type) then return nil end
	return { location = v1, type = v2 }
end
--: is_function(M.read_Route_gives_routes_item_legs_item_steps_item_maneuver, { Optional(Json) }, { Optional(Route_gives_routes_item_legs_item_steps_item_maneuver) })

function M.write_Route_gives_routes_item_legs_item_steps_item(value)
	--: is(value, Route_gives_routes_item_legs_item_steps_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.distance = M.write_number(value.distance)
	fields.duration = M.write_number(value.duration)
	fields.maneuver = M.write_Route_gives_routes_item_legs_item_steps_item_maneuver(value.maneuver)
	local v4 = value.name
	if v4 ~= nil then fields.name = M.write_text(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives_routes_item_legs_item_steps_item, { Route_gives_routes_item_legs_item_steps_item }, { Json })
function M.read_Route_gives_routes_item_legs_item_steps_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.distance)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.duration)
	if v2 == nil then return nil end
	local v3 = M.read_Route_gives_routes_item_legs_item_steps_item_maneuver(fields.maneuver)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.name)
	if v4 == nil and M.is_something(fields.name) then return nil end
	return { distance = v1, duration = v2, maneuver = v3, name = v4 }
end
--: is_function(M.read_Route_gives_routes_item_legs_item_steps_item, { Optional(Json) }, { Optional(Route_gives_routes_item_legs_item_steps_item) })

function M.write_List_of_Route_gives_routes_item_legs_item_steps_item(value)
	--: is(value, List(Route_gives_routes_item_legs_item_steps_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Route_gives_routes_item_legs_item_steps_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Route_gives_routes_item_legs_item_steps_item, { List(Route_gives_routes_item_legs_item_steps_item) }, { Json })
function M.read_List_of_Route_gives_routes_item_legs_item_steps_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Route_gives_routes_item_legs_item_steps_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Route_gives_routes_item_legs_item_steps_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Route_gives_routes_item_legs_item_steps_item, { Optional(Json) }, { Optional(List(Route_gives_routes_item_legs_item_steps_item)) })

function M.write_Route_gives_routes_item_legs_item(value)
	--: is(value, Route_gives_routes_item_legs_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.steps = M.write_List_of_Route_gives_routes_item_legs_item_steps_item(value.steps)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives_routes_item_legs_item, { Route_gives_routes_item_legs_item }, { Json })
function M.read_Route_gives_routes_item_legs_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Route_gives_routes_item_legs_item_steps_item(fields.steps)
	if v1 == nil then return nil end
	return { steps = v1 }
end
--: is_function(M.read_Route_gives_routes_item_legs_item, { Optional(Json) }, { Optional(Route_gives_routes_item_legs_item) })

function M.write_List_of_Route_gives_routes_item_legs_item(value)
	--: is(value, List(Route_gives_routes_item_legs_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Route_gives_routes_item_legs_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Route_gives_routes_item_legs_item, { List(Route_gives_routes_item_legs_item) }, { Json })
function M.read_List_of_Route_gives_routes_item_legs_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Route_gives_routes_item_legs_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Route_gives_routes_item_legs_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Route_gives_routes_item_legs_item, { Optional(Json) }, { Optional(List(Route_gives_routes_item_legs_item)) })

function M.write_Route_gives_routes_item(value)
	--: is(value, Route_gives_routes_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.distance = M.write_number(value.distance)
	fields.duration = M.write_number(value.duration)
	fields.geometry = M.write_Route_gives_routes_item_geometry(value.geometry)
	fields.legs = M.write_List_of_Route_gives_routes_item_legs_item(value.legs)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives_routes_item, { Route_gives_routes_item }, { Json })
function M.read_Route_gives_routes_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.distance)
	if v1 == nil then return nil end
	local v2 = M.read_number(fields.duration)
	if v2 == nil then return nil end
	local v3 = M.read_Route_gives_routes_item_geometry(fields.geometry)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_Route_gives_routes_item_legs_item(fields.legs)
	if v4 == nil then return nil end
	return { distance = v1, duration = v2, geometry = v3, legs = v4 }
end
--: is_function(M.read_Route_gives_routes_item, { Optional(Json) }, { Optional(Route_gives_routes_item) })

function M.write_List_of_Route_gives_routes_item(value)
	--: is(value, List(Route_gives_routes_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Route_gives_routes_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Route_gives_routes_item, { List(Route_gives_routes_item) }, { Json })
function M.read_List_of_Route_gives_routes_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Route_gives_routes_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Route_gives_routes_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Route_gives_routes_item, { Optional(Json) }, { Optional(List(Route_gives_routes_item)) })

function M.write_Route_gives(value)
	--: is(value, Route_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.code = M.write_text(value.code)
	local v2 = value.message
	if v2 ~= nil then fields.message = M.write_text(v2) end
	local v3 = value.routes
	if v3 ~= nil then fields.routes = M.write_List_of_Route_gives_routes_item(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Route_gives, { Route_gives }, { Json })
function M.read_Route_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.code)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.message)
	if v2 == nil and M.is_something(fields.message) then return nil end
	local v3 = M.read_List_of_Route_gives_routes_item(fields.routes)
	if v3 == nil and M.is_something(fields.routes) then return nil end
	return { code = v1, message = v2, routes = v3 }
end
--: is_function(M.read_Route_gives, { Optional(Json) }, { Optional(Route_gives) })

function M.route(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Route_takes)
	--: is(done, Function({ Optional(Route_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.profile = M.write_text(arguments.profile)
	own.coordinates = M.write_text(arguments.coordinates)
	local v3 = arguments.steps
	if v3 ~= nil then own.steps = M.write_boolean(v3) end
	local v4 = arguments.geometries
	if v4 ~= nil then own.geometries = M.write_text(v4) end
	local v5 = arguments.overview
	if v5 ~= nil then own.overview = M.write_text(v5) end
	local v6 = arguments.alternatives
	if v6 ~= nil then own.alternatives = M.write_boolean(v6) end
	return connection.call("route", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Route_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.route, { services.Connection, Route_takes, Function({ Optional(Route_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
