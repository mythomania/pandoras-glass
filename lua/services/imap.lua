-- From imap. Made by tools/net/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Noop_takes = {  }
--: Resp_text = { ["resp-text-code"] = Optional(Json), text = Optional(String) }
--: Noop_gives = { said = Resp_text, data = List(Json) }
--: Select_takes = { mailbox = Json }
--: Select_gives = { said = Resp_text, data = List(Json) }
--: Uid_fetch_takes = { ["sequence-set"] = String, word = Json }
--: Uid_fetch_gives = { said = Resp_text, data = List(Json) }
--: Search_return_opts = { RETURN = List(Json) }
--: Search_program = { CHARSET = Optional(String), ["search-key"] = List(Json) }
--: Uid_search_takes = { ["search-return-opts"] = Optional(Search_return_opts), ["search-program"] = Search_program }
--: Uid_search_gives = { said = Resp_text, data = List(Json) }
--: Store_att_flags_FLAGS = { [".SILENT"] = Optional(Boolean), word = Json }
--: Store_att_flags = { word = Optional(String), FLAGS = Store_att_flags_FLAGS }
--: Uid_store_takes = { ["sequence-set"] = String, ["store-att-flags"] = Store_att_flags }
--: Uid_store_gives = { said = Resp_text, data = List(Json) }
--: Uid_expunge_takes = { ["sequence-set"] = String }
--: Uid_expunge_gives = { said = Resp_text, data = List(Json) }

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

function M.write_Resp_text(value)
	--: is(value, Resp_text)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["resp-text-code"]
	if v1 ~= nil then fields["resp-text-code"] = M.write_any(v1) end
	local v2 = value.text
	if v2 ~= nil then fields.text = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Resp_text, { Resp_text }, { Json })
function M.read_Resp_text(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields["resp-text-code"])
	if v1 == nil and M.is_something(fields["resp-text-code"]) then return nil end
	local v2 = M.read_text(fields.text)
	if v2 == nil and M.is_something(fields.text) then return nil end
	return { ["resp-text-code"] = v1, text = v2 }
end
--: is_function(M.read_Resp_text, { Optional(Json) }, { Optional(Resp_text) })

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

function M.write_Noop_gives(value)
	--: is(value, Noop_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Noop_gives, { Noop_gives }, { Json })
function M.read_Noop_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Noop_gives, { Optional(Json) }, { Optional(Noop_gives) })

function M.write_Select_gives(value)
	--: is(value, Select_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Select_gives, { Select_gives }, { Json })
function M.read_Select_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Select_gives, { Optional(Json) }, { Optional(Select_gives) })

function M.write_Uid_fetch_gives(value)
	--: is(value, Uid_fetch_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Uid_fetch_gives, { Uid_fetch_gives }, { Json })
function M.read_Uid_fetch_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Uid_fetch_gives, { Optional(Json) }, { Optional(Uid_fetch_gives) })

function M.write_Search_return_opts(value)
	--: is(value, Search_return_opts)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.RETURN = M.write_List_of_any(value.RETURN)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Search_return_opts, { Search_return_opts }, { Json })
function M.read_Search_return_opts(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_any(fields.RETURN)
	if v1 == nil then return nil end
	return { RETURN = v1 }
end
--: is_function(M.read_Search_return_opts, { Optional(Json) }, { Optional(Search_return_opts) })

function M.write_Search_program(value)
	--: is(value, Search_program)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.CHARSET
	if v1 ~= nil then fields.CHARSET = M.write_text(v1) end
	fields["search-key"] = M.write_List_of_any(value["search-key"])
	return { is = "object", fields = fields }
end
--: is_function(M.write_Search_program, { Search_program }, { Json })
function M.read_Search_program(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.CHARSET)
	if v1 == nil and M.is_something(fields.CHARSET) then return nil end
	local v2 = M.read_List_of_any(fields["search-key"])
	if v2 == nil then return nil end
	return { CHARSET = v1, ["search-key"] = v2 }
end
--: is_function(M.read_Search_program, { Optional(Json) }, { Optional(Search_program) })

function M.write_Uid_search_gives(value)
	--: is(value, Uid_search_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Uid_search_gives, { Uid_search_gives }, { Json })
function M.read_Uid_search_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Uid_search_gives, { Optional(Json) }, { Optional(Uid_search_gives) })

function M.write_Store_att_flags_FLAGS(value)
	--: is(value, Store_att_flags_FLAGS)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value[".SILENT"]
	if v1 ~= nil then fields[".SILENT"] = M.write_boolean(v1) end
	fields.word = M.write_any(value.word)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Store_att_flags_FLAGS, { Store_att_flags_FLAGS }, { Json })
function M.read_Store_att_flags_FLAGS(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields[".SILENT"])
	if v1 == nil and M.is_something(fields[".SILENT"]) then return nil end
	local v2 = M.read_any(fields.word)
	if v2 == nil then return nil end
	return { [".SILENT"] = v1, word = v2 }
end
--: is_function(M.read_Store_att_flags_FLAGS, { Optional(Json) }, { Optional(Store_att_flags_FLAGS) })

function M.write_Store_att_flags(value)
	--: is(value, Store_att_flags)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.word
	if v1 ~= nil then fields.word = M.write_text(v1) end
	fields.FLAGS = M.write_Store_att_flags_FLAGS(value.FLAGS)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Store_att_flags, { Store_att_flags }, { Json })
function M.read_Store_att_flags(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.word)
	if v1 == nil and M.is_something(fields.word) then return nil end
	local v2 = M.read_Store_att_flags_FLAGS(fields.FLAGS)
	if v2 == nil then return nil end
	return { word = v1, FLAGS = v2 }
end
--: is_function(M.read_Store_att_flags, { Optional(Json) }, { Optional(Store_att_flags) })

function M.write_Uid_store_gives(value)
	--: is(value, Uid_store_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Uid_store_gives, { Uid_store_gives }, { Json })
function M.read_Uid_store_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Uid_store_gives, { Optional(Json) }, { Optional(Uid_store_gives) })

function M.write_Uid_expunge_gives(value)
	--: is(value, Uid_expunge_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Uid_expunge_gives, { Uid_expunge_gives }, { Json })
function M.read_Uid_expunge_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end
--: is_function(M.read_Uid_expunge_gives, { Optional(Json) }, { Optional(Uid_expunge_gives) })

function M.noop(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Noop_takes)
	--: is(done, Function({ Optional(Noop_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	return connection.call("noop", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Noop_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.noop, { services.Connection, Noop_takes, Function({ Optional(Noop_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.select(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Select_takes)
	--: is(done, Function({ Optional(Select_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_any(arguments.mailbox)
	return connection.call("select", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Select_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.select, { services.Connection, Select_takes, Function({ Optional(Select_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.uid_fetch(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_fetch_takes)
	--: is(done, Function({ Optional(Uid_fetch_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	own.word = M.write_any(arguments.word)
	return connection.call("uid fetch", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Uid_fetch_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.uid_fetch, { services.Connection, Uid_fetch_takes, Function({ Optional(Uid_fetch_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.uid_search(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_search_takes)
	--: is(done, Function({ Optional(Uid_search_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments["search-return-opts"]
	if v1 ~= nil then own["search-return-opts"] = M.write_Search_return_opts(v1) end
	own["search-program"] = M.write_Search_program(arguments["search-program"])
	return connection.call("uid search", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Uid_search_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.uid_search, { services.Connection, Uid_search_takes, Function({ Optional(Uid_search_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.uid_store(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_store_takes)
	--: is(done, Function({ Optional(Uid_store_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	own["store-att-flags"] = M.write_Store_att_flags(arguments["store-att-flags"])
	return connection.call("uid store", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Uid_store_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.uid_store, { services.Connection, Uid_store_takes, Function({ Optional(Uid_store_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.uid_expunge(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_expunge_takes)
	--: is(done, Function({ Optional(Uid_expunge_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	return connection.call("uid expunge", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Uid_expunge_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.uid_expunge, { services.Connection, Uid_expunge_takes, Function({ Optional(Uid_expunge_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
