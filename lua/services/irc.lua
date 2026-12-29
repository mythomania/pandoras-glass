-- From irc. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: JOIN_takes = { channel = List(String), key = Optional(List(String)) }
--: JOIN_gives_item = { reply = String, parameters = List(String) }
--: NAMES_takes = { channel = Optional(List(String)), target = Optional(String) }
--: NAMES_gives_item = { reply = String, parameters = List(String) }
--: PRIVMSG_takes = { msgtarget = String, ["text to be sent"] = String }
--: PRIVMSG_gives_item = { reply = String, parameters = List(String) }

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

function M.write_List_of_text(value)
	--: is(value, List(String))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_text, { List(String) }, { Json })
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(String))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_text, { Optional(Json) }, { Optional(List(String)) })

function M.write_JOIN_gives_item(value)
	--: is(value, JOIN_gives_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { is = "object", fields = fields }
end
--: is_function(M.write_JOIN_gives_item, { JOIN_gives_item }, { Json })
function M.read_JOIN_gives_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end
--: is_function(M.read_JOIN_gives_item, { Optional(Json) }, { Optional(JOIN_gives_item) })

function M.write_List_of_JOIN_gives_item(value)
	--: is(value, List(JOIN_gives_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_JOIN_gives_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_JOIN_gives_item, { List(JOIN_gives_item) }, { Json })
function M.read_List_of_JOIN_gives_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(JOIN_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_JOIN_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_JOIN_gives_item, { Optional(Json) }, { Optional(List(JOIN_gives_item)) })

function M.write_NAMES_gives_item(value)
	--: is(value, NAMES_gives_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { is = "object", fields = fields }
end
--: is_function(M.write_NAMES_gives_item, { NAMES_gives_item }, { Json })
function M.read_NAMES_gives_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end
--: is_function(M.read_NAMES_gives_item, { Optional(Json) }, { Optional(NAMES_gives_item) })

function M.write_List_of_NAMES_gives_item(value)
	--: is(value, List(NAMES_gives_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_NAMES_gives_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_NAMES_gives_item, { List(NAMES_gives_item) }, { Json })
function M.read_List_of_NAMES_gives_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(NAMES_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_NAMES_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_NAMES_gives_item, { Optional(Json) }, { Optional(List(NAMES_gives_item)) })

function M.write_PRIVMSG_gives_item(value)
	--: is(value, PRIVMSG_gives_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { is = "object", fields = fields }
end
--: is_function(M.write_PRIVMSG_gives_item, { PRIVMSG_gives_item }, { Json })
function M.read_PRIVMSG_gives_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end
--: is_function(M.read_PRIVMSG_gives_item, { Optional(Json) }, { Optional(PRIVMSG_gives_item) })

function M.write_List_of_PRIVMSG_gives_item(value)
	--: is(value, List(PRIVMSG_gives_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_PRIVMSG_gives_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_PRIVMSG_gives_item, { List(PRIVMSG_gives_item) }, { Json })
function M.read_List_of_PRIVMSG_gives_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(PRIVMSG_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_PRIVMSG_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_PRIVMSG_gives_item, { Optional(Json) }, { Optional(List(PRIVMSG_gives_item)) })

-- The JOIN command is used by a user to request to start listening to the specific channel.
function M.JOIN(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, JOIN_takes)
	--: is(done, Function({ Optional(List(JOIN_gives_item)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.channel = M.write_List_of_text(arguments.channel)
	local v2 = arguments.key
	if v2 ~= nil then own.key = M.write_List_of_text(v2) end
	return connection.call("JOIN", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_of_JOIN_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.JOIN, { services.Connection, JOIN_takes, Function({ Optional(List(JOIN_gives_item)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

-- By using the NAMES command, a user can list all nicknames that are visible to him.
function M.NAMES(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, NAMES_takes)
	--: is(done, Function({ Optional(List(NAMES_gives_item)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.channel
	if v1 ~= nil then own.channel = M.write_List_of_text(v1) end
	local v2 = arguments.target
	if v2 ~= nil then own.target = M.write_text(v2) end
	return connection.call("NAMES", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_of_NAMES_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.NAMES, { services.Connection, NAMES_takes, Function({ Optional(List(NAMES_gives_item)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

-- PRIVMSG is used to send private messages between users, as well as to send messages to channels.
function M.PRIVMSG(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, PRIVMSG_takes)
	--: is(done, Function({ Optional(List(PRIVMSG_gives_item)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.msgtarget = M.write_text(arguments.msgtarget)
	own["text to be sent"] = M.write_text(arguments["text to be sent"])
	return connection.call("PRIVMSG", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_of_PRIVMSG_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.PRIVMSG, { services.Connection, PRIVMSG_takes, Function({ Optional(List(PRIVMSG_gives_item)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
