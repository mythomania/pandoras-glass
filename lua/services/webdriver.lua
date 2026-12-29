-- From webdriver.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: NewSession_body = { capabilities = Json }
--: NewSession_takes = { body = NewSession_body }
--: NewSession_gives_value = { sessionId = String }
--: NewSession_gives = { value = NewSession_gives_value }
--: DeleteSession_takes = { session = String }
--: ExecuteScript_body = { args = List(Json), script = String }
--: ExecuteScript_takes = { session = String, body = ExecuteScript_body }
--: ExecuteScript_gives = { value = Optional(Json) }
--: GetPageSource_takes = { session = String }
--: GetPageSource_gives = { value = String }
--: GetCurrentUrl_takes = { session = String }
--: GetCurrentUrl_gives = { value = String }
--: NavigateTo_body = { url = String }
--: NavigateTo_takes = { session = String, body = NavigateTo_body }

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

function M.write_NewSession_body(value)
	--: is(value, NewSession_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.capabilities = M.write_any(value.capabilities)
	return { is = "object", fields = fields }
end
--: is_function(M.write_NewSession_body, { NewSession_body }, { Json })
function M.read_NewSession_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.capabilities)
	if v1 == nil then return nil end
	return { capabilities = v1 }
end
--: is_function(M.read_NewSession_body, { Optional(Json) }, { Optional(NewSession_body) })

function M.write_NewSession_gives_value(value)
	--: is(value, NewSession_gives_value)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.sessionId = M.write_text(value.sessionId)
	return { is = "object", fields = fields }
end
--: is_function(M.write_NewSession_gives_value, { NewSession_gives_value }, { Json })
function M.read_NewSession_gives_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.sessionId)
	if v1 == nil then return nil end
	return { sessionId = v1 }
end
--: is_function(M.read_NewSession_gives_value, { Optional(Json) }, { Optional(NewSession_gives_value) })

function M.write_NewSession_gives(value)
	--: is(value, NewSession_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.write_NewSession_gives_value(value.value)
	return { is = "object", fields = fields }
end
--: is_function(M.write_NewSession_gives, { NewSession_gives }, { Json })
function M.read_NewSession_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_NewSession_gives_value(fields.value)
	if v1 == nil then return nil end
	return { value = v1 }
end
--: is_function(M.read_NewSession_gives, { Optional(Json) }, { Optional(NewSession_gives) })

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

function M.write_ExecuteScript_body(value)
	--: is(value, ExecuteScript_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.args = M.write_List_of_any(value.args)
	fields.script = M.write_text(value.script)
	return { is = "object", fields = fields }
end
--: is_function(M.write_ExecuteScript_body, { ExecuteScript_body }, { Json })
function M.read_ExecuteScript_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_any(fields.args)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.script)
	if v2 == nil then return nil end
	return { args = v1, script = v2 }
end
--: is_function(M.read_ExecuteScript_body, { Optional(Json) }, { Optional(ExecuteScript_body) })

function M.write_ExecuteScript_gives(value)
	--: is(value, ExecuteScript_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.value
	if v1 ~= nil then fields.value = M.write_any(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_ExecuteScript_gives, { ExecuteScript_gives }, { Json })
function M.read_ExecuteScript_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.value)
	if v1 == nil and M.is_something(fields.value) then return nil end
	return { value = v1 }
end
--: is_function(M.read_ExecuteScript_gives, { Optional(Json) }, { Optional(ExecuteScript_gives) })

function M.write_GetPageSource_gives(value)
	--: is(value, GetPageSource_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.write_text(value.value)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetPageSource_gives, { GetPageSource_gives }, { Json })
function M.read_GetPageSource_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.value)
	if v1 == nil then return nil end
	return { value = v1 }
end
--: is_function(M.read_GetPageSource_gives, { Optional(Json) }, { Optional(GetPageSource_gives) })

function M.write_GetCurrentUrl_gives(value)
	--: is(value, GetCurrentUrl_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.write_text(value.value)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetCurrentUrl_gives, { GetCurrentUrl_gives }, { Json })
function M.read_GetCurrentUrl_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.value)
	if v1 == nil then return nil end
	return { value = v1 }
end
--: is_function(M.read_GetCurrentUrl_gives, { Optional(Json) }, { Optional(GetCurrentUrl_gives) })

function M.write_NavigateTo_body(value)
	--: is(value, NavigateTo_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.url = M.write_text(value.url)
	return { is = "object", fields = fields }
end
--: is_function(M.write_NavigateTo_body, { NavigateTo_body }, { Json })
function M.read_NavigateTo_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.url)
	if v1 == nil then return nil end
	return { url = v1 }
end
--: is_function(M.read_NavigateTo_body, { Optional(Json) }, { Optional(NavigateTo_body) })

function M.newSession(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, NewSession_takes)
	--: is(done, Function({ Optional(NewSession_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_NewSession_body(arguments.body)
	return connection.call("newSession", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_NewSession_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.newSession, { services.Connection, NewSession_takes, Function({ Optional(NewSession_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.deleteSession(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteSession_takes)
	--: is(done, Function({ Optional(Json), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.session = M.write_text(arguments.session)
	return connection.call("deleteSession", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.deleteSession, { services.Connection, DeleteSession_takes, Function({ Optional(Json), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.executeScript(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, ExecuteScript_takes)
	--: is(done, Function({ Optional(ExecuteScript_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.session = M.write_text(arguments.session)
	own.body = M.write_ExecuteScript_body(arguments.body)
	return connection.call("executeScript", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_ExecuteScript_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.executeScript, { services.Connection, ExecuteScript_takes, Function({ Optional(ExecuteScript_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getPageSource(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetPageSource_takes)
	--: is(done, Function({ Optional(GetPageSource_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.session = M.write_text(arguments.session)
	return connection.call("getPageSource", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetPageSource_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getPageSource, { services.Connection, GetPageSource_takes, Function({ Optional(GetPageSource_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getCurrentUrl(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetCurrentUrl_takes)
	--: is(done, Function({ Optional(GetCurrentUrl_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.session = M.write_text(arguments.session)
	return connection.call("getCurrentUrl", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetCurrentUrl_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getCurrentUrl, { services.Connection, GetCurrentUrl_takes, Function({ Optional(GetCurrentUrl_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.navigateTo(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, NavigateTo_takes)
	--: is(done, Function({ Optional(Json), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.session = M.write_text(arguments.session)
	own.body = M.write_NavigateTo_body(arguments.body)
	return connection.call("navigateTo", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.navigateTo, { services.Connection, NavigateTo_takes, Function({ Optional(Json), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
