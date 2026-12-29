-- From anki_connect.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Ask_body = { action = String, key = Optional(String), params = Optional(Map(String, Json)), version = Number }
--: Ask_takes = { body = Ask_body }
--: Ask_gives = { error = Optional(String), result = Optional(Json) }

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

function M.write_Map_of_any(value)
	--: is(value, Map(String, Json))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_any(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_any, { Map(String, Json) }, { Json })
function M.read_Map_of_any(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Json))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_any, { Optional(Json) }, { Optional(Map(String, Json)) })

function M.write_Ask_body(value)
	--: is(value, Ask_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.action = M.write_text(value.action)
	local v2 = value.key
	if v2 ~= nil then fields.key = M.write_text(v2) end
	local v3 = value.params
	if v3 ~= nil then fields.params = M.write_Map_of_any(v3) end
	fields.version = M.write_number(value.version)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Ask_body, { Ask_body }, { Json })
function M.read_Ask_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.action)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.key)
	if v2 == nil and M.is_something(fields.key) then return nil end
	local v3 = M.read_Map_of_any(fields.params)
	if v3 == nil and M.is_something(fields.params) then return nil end
	local v4 = M.read_number(fields.version)
	if v4 == nil then return nil end
	return { action = v1, key = v2, params = v3, version = v4 }
end
--: is_function(M.read_Ask_body, { Optional(Json) }, { Optional(Ask_body) })

function M.write_Ask_gives(value)
	--: is(value, Ask_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.error
	if v1 ~= nil then fields.error = M.write_text(v1) end
	local v2 = value.result
	if v2 ~= nil then fields.result = M.write_any(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Ask_gives, { Ask_gives }, { Json })
function M.read_Ask_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.error)
	if v1 == nil and M.is_something(fields.error) then return nil end
	local v2 = M.read_any(fields.result)
	if v2 == nil and M.is_something(fields.result) then return nil end
	return { error = v1, result = v2 }
end
--: is_function(M.read_Ask_gives, { Optional(Json) }, { Optional(Ask_gives) })

function M.ask(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Ask_takes)
	--: is(done, Function({ Optional(Ask_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_Ask_body(arguments.body)
	return connection.call("ask", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Ask_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.ask, { services.Connection, Ask_takes, Function({ Optional(Ask_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
