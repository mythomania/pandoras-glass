-- From irc. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: JOIN_arguments = { channel = List(String), key = Optional(List(String)) }
--: JOIN_result_item = { reply = String, parameters = List(String) }
--: NAMES_arguments = { channel = Optional(List(String)), target = Optional(String) }
--: NAMES_result_item = { reply = String, parameters = List(String) }
--: PRIVMSG_arguments = { msgtarget = String, ["text to be sent"] = String }
--: PRIVMSG_result_item = { reply = String, parameters = List(String) }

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

function M.json_from_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_text(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(String))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.text_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_JOIN_result_item(value)
	--: is(value, JOIN_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.json_from_text(value.reply)
	fields.parameters = M.json_from_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.JOIN_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(JOIN_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.reply)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_text_from_json(fields.parameters)
	if value_2 == nil then return nil end
	return { reply = value_1, parameters = value_2 }
end

function M.json_from_List_of_JOIN_result_item(value)
	--: is(value, List(JOIN_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_JOIN_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_JOIN_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(JOIN_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(JOIN_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.JOIN_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_NAMES_result_item(value)
	--: is(value, NAMES_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.json_from_text(value.reply)
	fields.parameters = M.json_from_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.NAMES_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NAMES_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.reply)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_text_from_json(fields.parameters)
	if value_2 == nil then return nil end
	return { reply = value_1, parameters = value_2 }
end

function M.json_from_List_of_NAMES_result_item(value)
	--: is(value, List(NAMES_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_NAMES_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_NAMES_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(NAMES_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(NAMES_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.NAMES_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_PRIVMSG_result_item(value)
	--: is(value, PRIVMSG_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.json_from_text(value.reply)
	fields.parameters = M.json_from_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.PRIVMSG_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(PRIVMSG_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.reply)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_text_from_json(fields.parameters)
	if value_2 == nil then return nil end
	return { reply = value_1, parameters = value_2 }
end

function M.json_from_List_of_PRIVMSG_result_item(value)
	--: is(value, List(PRIVMSG_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_PRIVMSG_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_PRIVMSG_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(PRIVMSG_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(PRIVMSG_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.PRIVMSG_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

-- The JOIN command is used by a user to request to start listening to the specific channel.
function M.JOIN(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, JOIN_arguments)
	--: is(callback, Function({ Optional(List(JOIN_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.channel = M.json_from_List_of_text(arguments.channel)
	local value_2 = arguments.key
	if value_2 ~= nil then argument_fields.key = M.json_from_List_of_text(value_2) end
	return connection.call("JOIN", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_JOIN_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- By using the NAMES command, a user can list all nicknames that are visible to him.
function M.NAMES(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, NAMES_arguments)
	--: is(callback, Function({ Optional(List(NAMES_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.channel
	if value_1 ~= nil then argument_fields.channel = M.json_from_List_of_text(value_1) end
	local value_2 = arguments.target
	if value_2 ~= nil then argument_fields.target = M.json_from_text(value_2) end
	return connection.call("NAMES", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_NAMES_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- PRIVMSG is used to send private messages between users, as well as to send messages to channels.
function M.PRIVMSG(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, PRIVMSG_arguments)
	--: is(callback, Function({ Optional(List(PRIVMSG_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.msgtarget = M.json_from_text(arguments.msgtarget)
	argument_fields["text to be sent"] = M.json_from_text(arguments["text to be sent"])
	return connection.call("PRIVMSG", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_PRIVMSG_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
