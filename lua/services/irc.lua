-- From irc. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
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
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.write_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.read_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.write_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.read_text = schema.text
function M.write_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.read_number = schema.number
function M.write_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.read_boolean(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

function M.write_List_of_text(value)
	--: is(value, List(String))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_text(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(String)))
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

function M.write_JOIN_gives_item(value)
	--: is(value, JOIN_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.read_JOIN_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(JOIN_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end

function M.write_List_of_JOIN_gives_item(value)
	--: is(value, List(JOIN_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_JOIN_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_JOIN_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(JOIN_gives_item)))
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

function M.write_NAMES_gives_item(value)
	--: is(value, NAMES_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.read_NAMES_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NAMES_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end

function M.write_List_of_NAMES_gives_item(value)
	--: is(value, List(NAMES_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_NAMES_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_NAMES_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(NAMES_gives_item)))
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

function M.write_PRIVMSG_gives_item(value)
	--: is(value, PRIVMSG_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.reply = M.write_text(value.reply)
	fields.parameters = M.write_List_of_text(value.parameters)
	return { discriminator = "object", fields = fields }
end
function M.read_PRIVMSG_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(PRIVMSG_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reply)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.parameters)
	if v2 == nil then return nil end
	return { reply = v1, parameters = v2 }
end

function M.write_List_of_PRIVMSG_gives_item(value)
	--: is(value, List(PRIVMSG_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_PRIVMSG_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_PRIVMSG_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(PRIVMSG_gives_item)))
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

-- The JOIN command is used by a user to request to start listening to the specific channel.
function M.JOIN(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, JOIN_takes)
	--: is(done, Function({ Optional(List(JOIN_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.channel = M.write_List_of_text(arguments.channel)
	local v2 = arguments.key
	if v2 ~= nil then own.key = M.write_List_of_text(v2) end
	return connection.call("JOIN", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_JOIN_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- By using the NAMES command, a user can list all nicknames that are visible to him.
function M.NAMES(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, NAMES_takes)
	--: is(done, Function({ Optional(List(NAMES_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.channel
	if v1 ~= nil then own.channel = M.write_List_of_text(v1) end
	local v2 = arguments.target
	if v2 ~= nil then own.target = M.write_text(v2) end
	return connection.call("NAMES", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_NAMES_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- PRIVMSG is used to send private messages between users, as well as to send messages to channels.
function M.PRIVMSG(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, PRIVMSG_takes)
	--: is(done, Function({ Optional(List(PRIVMSG_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.msgtarget = M.write_text(arguments.msgtarget)
	own["text to be sent"] = M.write_text(arguments["text to be sent"])
	return connection.call("PRIVMSG", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_PRIVMSG_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
