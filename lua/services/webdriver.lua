-- From webdriver.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: NewSession_body = { capabilities = Json }
--: NewSession_arguments = { body = NewSession_body }
--: NewSession_result_value = { sessionId = String }
--: NewSession_result = { value = NewSession_result_value }
--: DeleteSession_arguments = { session = String }
--: ExecuteScript_body = { args = List(Json), script = String }
--: ExecuteScript_arguments = { session = String, body = ExecuteScript_body }
--: ExecuteScript_result = { value = Optional(Json) }
--: GetPageSource_arguments = { session = String }
--: GetPageSource_result = { value = String }
--: GetCurrentUrl_arguments = { session = String }
--: GetCurrentUrl_result = { value = String }
--: NavigateTo_body = { url = String }
--: NavigateTo_arguments = { session = String, body = NavigateTo_body }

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

function M.json_from_NewSession_body(value)
	--: is(value, NewSession_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.capabilities = M.json_from_any(value.capabilities)
	return { discriminator = "object", fields = fields }
end
function M.NewSession_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NewSession_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.capabilities)
	if value_1 == nil then return nil end
	return { capabilities = value_1 }
end

function M.json_from_NewSession_result_value(value)
	--: is(value, NewSession_result_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.sessionId = M.json_from_text(value.sessionId)
	return { discriminator = "object", fields = fields }
end
function M.NewSession_result_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NewSession_result_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.sessionId)
	if value_1 == nil then return nil end
	return { sessionId = value_1 }
end

function M.json_from_NewSession_result(value)
	--: is(value, NewSession_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.json_from_NewSession_result_value(value.value)
	return { discriminator = "object", fields = fields }
end
function M.NewSession_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NewSession_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.NewSession_result_value_from_json(fields.value)
	if value_1 == nil then return nil end
	return { value = value_1 }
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

function M.json_from_ExecuteScript_body(value)
	--: is(value, ExecuteScript_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.args = M.json_from_List_of_any(value.args)
	fields.script = M.json_from_text(value.script)
	return { discriminator = "object", fields = fields }
end
function M.ExecuteScript_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ExecuteScript_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_any_from_json(fields.args)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.script)
	if value_2 == nil then return nil end
	return { args = value_1, script = value_2 }
end

function M.json_from_ExecuteScript_result(value)
	--: is(value, ExecuteScript_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.value
	if value_1 ~= nil then fields.value = M.json_from_any(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.ExecuteScript_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ExecuteScript_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.value)
	if value_1 == nil and M.is_not_null(fields.value) then return nil end
	return { value = value_1 }
end

function M.json_from_GetPageSource_result(value)
	--: is(value, GetPageSource_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.json_from_text(value.value)
	return { discriminator = "object", fields = fields }
end
function M.GetPageSource_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetPageSource_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.value)
	if value_1 == nil then return nil end
	return { value = value_1 }
end

function M.json_from_GetCurrentUrl_result(value)
	--: is(value, GetCurrentUrl_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.value = M.json_from_text(value.value)
	return { discriminator = "object", fields = fields }
end
function M.GetCurrentUrl_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetCurrentUrl_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.value)
	if value_1 == nil then return nil end
	return { value = value_1 }
end

function M.json_from_NavigateTo_body(value)
	--: is(value, NavigateTo_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.url = M.json_from_text(value.url)
	return { discriminator = "object", fields = fields }
end
function M.NavigateTo_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NavigateTo_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.url)
	if value_1 == nil then return nil end
	return { url = value_1 }
end

function M.newSession(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, NewSession_arguments)
	--: is(callback, Function({ Optional(NewSession_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_NewSession_body(arguments.body)
	return connection.call("newSession", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.NewSession_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.deleteSession(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteSession_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.session = M.json_from_text(arguments.session)
	return connection.call("deleteSession", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.executeScript(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, ExecuteScript_arguments)
	--: is(callback, Function({ Optional(ExecuteScript_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.session = M.json_from_text(arguments.session)
	argument_fields.body = M.json_from_ExecuteScript_body(arguments.body)
	return connection.call("executeScript", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.ExecuteScript_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getPageSource(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetPageSource_arguments)
	--: is(callback, Function({ Optional(GetPageSource_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.session = M.json_from_text(arguments.session)
	return connection.call("getPageSource", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetPageSource_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getCurrentUrl(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetCurrentUrl_arguments)
	--: is(callback, Function({ Optional(GetCurrentUrl_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.session = M.json_from_text(arguments.session)
	return connection.call("getCurrentUrl", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetCurrentUrl_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.navigateTo(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, NavigateTo_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.session = M.json_from_text(arguments.session)
	argument_fields.body = M.json_from_NavigateTo_body(arguments.body)
	return connection.call("navigateTo", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
