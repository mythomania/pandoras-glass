-- From imap. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Capability_takes = {  }
--: Resp_text = { ["resp-text-code"] = Optional(Json), text = Optional(String) }
--: Capability_gives = { said = Resp_text, data = List(Json) }
--: Noop_takes = {  }
--: Noop_gives = { said = Resp_text, data = List(Json) }
--: Append_takes = { mailbox = Json, ["flag-list"] = Optional(List(String)), ["date-time"] = Optional(String), literal = String }
--: Append_gives = { said = Resp_text, data = List(Json) }
--: Create_takes = { mailbox = Json }
--: Create_gives = { said = Resp_text, data = List(Json) }
--: Delete_takes = { mailbox = Json }
--: Delete_gives = { said = Resp_text, data = List(Json) }
--: List_select_opts = { word = Optional(Json) }
--: List_return_opts = { RETURN = List(Json) }
--: List_takes = { ["list-select-opts"] = Optional(List_select_opts), mailbox = Json, ["mbox-or-pat"] = Json, ["list-return-opts"] = Optional(List_return_opts) }
--: List_gives = { said = Resp_text, data = List(Json) }
--: Rename_takes = { mailbox = List(Json) }
--: Rename_gives = { said = Resp_text, data = List(Json) }
--: Select_takes = { mailbox = Json }
--: Select_gives = { said = Resp_text, data = List(Json) }
--: Uid_move_takes = { ["sequence-set"] = String, mailbox = Json }
--: Uid_move_gives = { said = Resp_text, data = List(Json) }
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

function M.write_Resp_text(value)
	--: is(value, Resp_text)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["resp-text-code"]
	if v1 ~= nil then fields["resp-text-code"] = M.write_any(v1) end
	local v2 = value.text
	if v2 ~= nil then fields.text = M.write_text(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Resp_text(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Resp_text))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields["resp-text-code"])
	if v1 == nil and M.is_something(fields["resp-text-code"]) then return nil end
	local v2 = M.read_text(fields.text)
	if v2 == nil and M.is_something(fields.text) then return nil end
	return { ["resp-text-code"] = v1, text = v2 }
end

function M.write_List_of_any(value)
	--: is(value, List(Json))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_any(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Json)))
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

function M.write_Capability_gives(value)
	--: is(value, Capability_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Capability_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Capability_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Noop_gives(value)
	--: is(value, Noop_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Noop_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Noop_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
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

function M.write_Append_gives(value)
	--: is(value, Append_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Append_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Append_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Create_gives(value)
	--: is(value, Create_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Create_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Create_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Delete_gives(value)
	--: is(value, Delete_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Delete_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Delete_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_List_select_opts(value)
	--: is(value, List_select_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.word
	if v1 ~= nil then fields.word = M.write_any(v1) end
	return { discriminator = "object", fields = fields }
end
function M.read_List_select_opts(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_select_opts))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_any(fields.word)
	if v1 == nil and M.is_something(fields.word) then return nil end
	return { word = v1 }
end

function M.write_List_return_opts(value)
	--: is(value, List_return_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.RETURN = M.write_List_of_any(value.RETURN)
	return { discriminator = "object", fields = fields }
end
function M.read_List_return_opts(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_return_opts))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_any(fields.RETURN)
	if v1 == nil then return nil end
	return { RETURN = v1 }
end

function M.write_List_gives(value)
	--: is(value, List_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_List_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Rename_gives(value)
	--: is(value, Rename_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Rename_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Rename_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Select_gives(value)
	--: is(value, Select_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Select_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Select_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Uid_move_gives(value)
	--: is(value, Uid_move_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Uid_move_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_move_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Uid_fetch_gives(value)
	--: is(value, Uid_fetch_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Uid_fetch_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_fetch_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Search_return_opts(value)
	--: is(value, Search_return_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.RETURN = M.write_List_of_any(value.RETURN)
	return { discriminator = "object", fields = fields }
end
function M.read_Search_return_opts(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_return_opts))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_any(fields.RETURN)
	if v1 == nil then return nil end
	return { RETURN = v1 }
end

function M.write_Search_program(value)
	--: is(value, Search_program)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.CHARSET
	if v1 ~= nil then fields.CHARSET = M.write_text(v1) end
	fields["search-key"] = M.write_List_of_any(value["search-key"])
	return { discriminator = "object", fields = fields }
end
function M.read_Search_program(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_program))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.CHARSET)
	if v1 == nil and M.is_something(fields.CHARSET) then return nil end
	local v2 = M.read_List_of_any(fields["search-key"])
	if v2 == nil then return nil end
	return { CHARSET = v1, ["search-key"] = v2 }
end

function M.write_Uid_search_gives(value)
	--: is(value, Uid_search_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Uid_search_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_search_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Store_att_flags_FLAGS(value)
	--: is(value, Store_att_flags_FLAGS)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value[".SILENT"]
	if v1 ~= nil then fields[".SILENT"] = M.write_boolean(v1) end
	fields.word = M.write_any(value.word)
	return { discriminator = "object", fields = fields }
end
function M.read_Store_att_flags_FLAGS(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Store_att_flags_FLAGS))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields[".SILENT"])
	if v1 == nil and M.is_something(fields[".SILENT"]) then return nil end
	local v2 = M.read_any(fields.word)
	if v2 == nil then return nil end
	return { [".SILENT"] = v1, word = v2 }
end

function M.write_Store_att_flags(value)
	--: is(value, Store_att_flags)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.word
	if v1 ~= nil then fields.word = M.write_text(v1) end
	fields.FLAGS = M.write_Store_att_flags_FLAGS(value.FLAGS)
	return { discriminator = "object", fields = fields }
end
function M.read_Store_att_flags(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Store_att_flags))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.word)
	if v1 == nil and M.is_something(fields.word) then return nil end
	local v2 = M.read_Store_att_flags_FLAGS(fields.FLAGS)
	if v2 == nil then return nil end
	return { word = v1, FLAGS = v2 }
end

function M.write_Uid_store_gives(value)
	--: is(value, Uid_store_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Uid_store_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_store_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.write_Uid_expunge_gives(value)
	--: is(value, Uid_expunge_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.write_Resp_text(value.said)
	fields.data = M.write_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.read_Uid_expunge_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_expunge_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Resp_text(fields.said)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_any(fields.data)
	if v2 == nil then return nil end
	return { said = v1, data = v2 }
end

function M.capability(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Capability_takes)
	--: is(done, Function({ Optional(Capability_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	return connection.call("capability", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Capability_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.noop(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Noop_takes)
	--: is(done, Function({ Optional(Noop_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	return connection.call("noop", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Noop_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.append(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Append_takes)
	--: is(done, Function({ Optional(Append_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_any(arguments.mailbox)
	local v2 = arguments["flag-list"]
	if v2 ~= nil then own["flag-list"] = M.write_List_of_text(v2) end
	local v3 = arguments["date-time"]
	if v3 ~= nil then own["date-time"] = M.write_text(v3) end
	own.literal = M.write_text(arguments.literal)
	return connection.call("append", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Append_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.create(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Create_takes)
	--: is(done, Function({ Optional(Create_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_any(arguments.mailbox)
	return connection.call("create", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Create_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.delete(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Delete_takes)
	--: is(done, Function({ Optional(Delete_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_any(arguments.mailbox)
	return connection.call("delete", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Delete_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.list(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_takes)
	--: is(done, Function({ Optional(List_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments["list-select-opts"]
	if v1 ~= nil then own["list-select-opts"] = M.write_List_select_opts(v1) end
	own.mailbox = M.write_any(arguments.mailbox)
	own["mbox-or-pat"] = M.write_any(arguments["mbox-or-pat"])
	local v4 = arguments["list-return-opts"]
	if v4 ~= nil then own["list-return-opts"] = M.write_List_return_opts(v4) end
	return connection.call("list", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.rename(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_takes)
	--: is(done, Function({ Optional(Rename_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_List_of_any(arguments.mailbox)
	return connection.call("rename", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Rename_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.select(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Select_takes)
	--: is(done, Function({ Optional(Select_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.mailbox = M.write_any(arguments.mailbox)
	return connection.call("select", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Select_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.uid_move(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_move_takes)
	--: is(done, Function({ Optional(Uid_move_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	own.mailbox = M.write_any(arguments.mailbox)
	return connection.call("uid move", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Uid_move_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.uid_fetch(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_fetch_takes)
	--: is(done, Function({ Optional(Uid_fetch_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	own.word = M.write_any(arguments.word)
	return connection.call("uid fetch", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Uid_fetch_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.uid_search(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_search_takes)
	--: is(done, Function({ Optional(Uid_search_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments["search-return-opts"]
	if v1 ~= nil then own["search-return-opts"] = M.write_Search_return_opts(v1) end
	own["search-program"] = M.write_Search_program(arguments["search-program"])
	return connection.call("uid search", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Uid_search_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.uid_store(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_store_takes)
	--: is(done, Function({ Optional(Uid_store_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	own["store-att-flags"] = M.write_Store_att_flags(arguments["store-att-flags"])
	return connection.call("uid store", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Uid_store_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.uid_expunge(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_expunge_takes)
	--: is(done, Function({ Optional(Uid_expunge_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own["sequence-set"] = M.write_text(arguments["sequence-set"])
	return connection.call("uid expunge", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Uid_expunge_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
