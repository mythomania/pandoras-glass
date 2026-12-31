-- From imap. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Capability_arguments = {  }
--: Resp_text = { ["resp-text-code"] = Optional(Json), text = Optional(String) }
--: Capability_result = { said = Resp_text, data = List(Json) }
--: Noop_arguments = {  }
--: Noop_result = { said = Resp_text, data = List(Json) }
--: Append_arguments = { mailbox = Json, ["flag-list"] = Optional(List(String)), ["date-time"] = Optional(String), literal = String }
--: Append_result = { said = Resp_text, data = List(Json) }
--: Create_arguments = { mailbox = Json }
--: Create_result = { said = Resp_text, data = List(Json) }
--: Delete_arguments = { mailbox = Json }
--: Delete_result = { said = Resp_text, data = List(Json) }
--: List_select_opts = { word = Optional(Json) }
--: List_return_opts = { RETURN = List(Json) }
--: List_arguments = { ["list-select-opts"] = Optional(List_select_opts), mailbox = Json, ["mbox-or-pat"] = Json, ["list-return-opts"] = Optional(List_return_opts) }
--: List_result = { said = Resp_text, data = List(Json) }
--: Rename_arguments = { mailbox = List(Json) }
--: Rename_result = { said = Resp_text, data = List(Json) }
--: Select_arguments = { mailbox = Json }
--: Select_result = { said = Resp_text, data = List(Json) }
--: Uid_move_arguments = { ["sequence-set"] = String, mailbox = Json }
--: Uid_move_result = { said = Resp_text, data = List(Json) }
--: Uid_fetch_arguments = { ["sequence-set"] = String, word = Json }
--: Uid_fetch_result = { said = Resp_text, data = List(Json) }
--: Search_return_opts = { RETURN = List(Json) }
--: Search_program = { CHARSET = Optional(String), ["search-key"] = List(Json) }
--: Uid_search_arguments = { ["search-return-opts"] = Optional(Search_return_opts), ["search-program"] = Search_program }
--: Uid_search_result = { said = Resp_text, data = List(Json) }
--: Store_att_flags_FLAGS = { [".SILENT"] = Optional(Boolean), word = Json }
--: Store_att_flags = { word = Optional(String), FLAGS = Store_att_flags_FLAGS }
--: Uid_store_arguments = { ["sequence-set"] = String, ["store-att-flags"] = Store_att_flags }
--: Uid_store_result = { said = Resp_text, data = List(Json) }
--: Uid_expunge_arguments = { ["sequence-set"] = String }
--: Uid_expunge_result = { said = Resp_text, data = List(Json) }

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

function M.json_from_Resp_text(value)
	--: is(value, Resp_text)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["resp-text-code"]
	if value_1 ~= nil then fields["resp-text-code"] = M.json_from_any(value_1) end
	local value_2 = value.text
	if value_2 ~= nil then fields.text = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Resp_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Resp_text))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields["resp-text-code"])
	if value_1 == nil and M.is_not_null(fields["resp-text-code"]) then return nil end
	local value_2 = M.text_from_json(fields.text)
	if value_2 == nil and M.is_not_null(fields.text) then return nil end
	return { ["resp-text-code"] = value_1, text = value_2 }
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

function M.json_from_Capability_result(value)
	--: is(value, Capability_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Capability_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Capability_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Noop_result(value)
	--: is(value, Noop_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Noop_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Noop_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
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

function M.json_from_Append_result(value)
	--: is(value, Append_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Append_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Append_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Create_result(value)
	--: is(value, Create_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Create_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Create_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Delete_result(value)
	--: is(value, Delete_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Delete_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Delete_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_List_select_opts(value)
	--: is(value, List_select_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.word
	if value_1 ~= nil then fields.word = M.json_from_any(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.List_select_opts_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_select_opts))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.any_from_json(fields.word)
	if value_1 == nil and M.is_not_null(fields.word) then return nil end
	return { word = value_1 }
end

function M.json_from_List_return_opts(value)
	--: is(value, List_return_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.RETURN = M.json_from_List_of_any(value.RETURN)
	return { discriminator = "object", fields = fields }
end
function M.List_return_opts_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_return_opts))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_any_from_json(fields.RETURN)
	if value_1 == nil then return nil end
	return { RETURN = value_1 }
end

function M.json_from_List_result(value)
	--: is(value, List_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.List_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Rename_result(value)
	--: is(value, Rename_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Rename_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Rename_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Select_result(value)
	--: is(value, Select_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Select_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Select_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Uid_move_result(value)
	--: is(value, Uid_move_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Uid_move_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_move_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Uid_fetch_result(value)
	--: is(value, Uid_fetch_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Uid_fetch_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_fetch_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Search_return_opts(value)
	--: is(value, Search_return_opts)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.RETURN = M.json_from_List_of_any(value.RETURN)
	return { discriminator = "object", fields = fields }
end
function M.Search_return_opts_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_return_opts))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_any_from_json(fields.RETURN)
	if value_1 == nil then return nil end
	return { RETURN = value_1 }
end

function M.json_from_Search_program(value)
	--: is(value, Search_program)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.CHARSET
	if value_1 ~= nil then fields.CHARSET = M.json_from_text(value_1) end
	fields["search-key"] = M.json_from_List_of_any(value["search-key"])
	return { discriminator = "object", fields = fields }
end
function M.Search_program_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Search_program))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.CHARSET)
	if value_1 == nil and M.is_not_null(fields.CHARSET) then return nil end
	local value_2 = M.List_of_any_from_json(fields["search-key"])
	if value_2 == nil then return nil end
	return { CHARSET = value_1, ["search-key"] = value_2 }
end

function M.json_from_Uid_search_result(value)
	--: is(value, Uid_search_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Uid_search_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_search_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Store_att_flags_FLAGS(value)
	--: is(value, Store_att_flags_FLAGS)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value[".SILENT"]
	if value_1 ~= nil then fields[".SILENT"] = M.json_from_boolean(value_1) end
	fields.word = M.json_from_any(value.word)
	return { discriminator = "object", fields = fields }
end
function M.Store_att_flags_FLAGS_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Store_att_flags_FLAGS))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields[".SILENT"])
	if value_1 == nil and M.is_not_null(fields[".SILENT"]) then return nil end
	local value_2 = M.any_from_json(fields.word)
	if value_2 == nil then return nil end
	return { [".SILENT"] = value_1, word = value_2 }
end

function M.json_from_Store_att_flags(value)
	--: is(value, Store_att_flags)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.word
	if value_1 ~= nil then fields.word = M.json_from_text(value_1) end
	fields.FLAGS = M.json_from_Store_att_flags_FLAGS(value.FLAGS)
	return { discriminator = "object", fields = fields }
end
function M.Store_att_flags_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Store_att_flags))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.word)
	if value_1 == nil and M.is_not_null(fields.word) then return nil end
	local value_2 = M.Store_att_flags_FLAGS_from_json(fields.FLAGS)
	if value_2 == nil then return nil end
	return { word = value_1, FLAGS = value_2 }
end

function M.json_from_Uid_store_result(value)
	--: is(value, Uid_store_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Uid_store_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_store_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.json_from_Uid_expunge_result(value)
	--: is(value, Uid_expunge_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.said = M.json_from_Resp_text(value.said)
	fields.data = M.json_from_List_of_any(value.data)
	return { discriminator = "object", fields = fields }
end
function M.Uid_expunge_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Uid_expunge_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Resp_text_from_json(fields.said)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_any_from_json(fields.data)
	if value_2 == nil then return nil end
	return { said = value_1, data = value_2 }
end

function M.capability(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Capability_arguments)
	--: is(callback, Function({ Optional(Capability_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	return connection.call("capability", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Capability_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.noop(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Noop_arguments)
	--: is(callback, Function({ Optional(Noop_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	return connection.call("noop", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Noop_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.append(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Append_arguments)
	--: is(callback, Function({ Optional(Append_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	local value_2 = arguments["flag-list"]
	if value_2 ~= nil then argument_fields["flag-list"] = M.json_from_List_of_text(value_2) end
	local value_3 = arguments["date-time"]
	if value_3 ~= nil then argument_fields["date-time"] = M.json_from_text(value_3) end
	argument_fields.literal = M.json_from_text(arguments.literal)
	return connection.call("append", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Append_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.create(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Create_arguments)
	--: is(callback, Function({ Optional(Create_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	return connection.call("create", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Create_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.delete(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Delete_arguments)
	--: is(callback, Function({ Optional(Delete_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	return connection.call("delete", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Delete_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_arguments)
	--: is(callback, Function({ Optional(List_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments["list-select-opts"]
	if value_1 ~= nil then argument_fields["list-select-opts"] = M.json_from_List_select_opts(value_1) end
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	argument_fields["mbox-or-pat"] = M.json_from_any(arguments["mbox-or-pat"])
	local value_4 = arguments["list-return-opts"]
	if value_4 ~= nil then argument_fields["list-return-opts"] = M.json_from_List_return_opts(value_4) end
	return connection.call("list", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.rename(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_arguments)
	--: is(callback, Function({ Optional(Rename_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.mailbox = M.json_from_List_of_any(arguments.mailbox)
	return connection.call("rename", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Rename_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.select(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Select_arguments)
	--: is(callback, Function({ Optional(Select_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	return connection.call("select", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Select_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uid_move(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_move_arguments)
	--: is(callback, Function({ Optional(Uid_move_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields["sequence-set"] = M.json_from_text(arguments["sequence-set"])
	argument_fields.mailbox = M.json_from_any(arguments.mailbox)
	return connection.call("uid move", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Uid_move_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uid_fetch(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_fetch_arguments)
	--: is(callback, Function({ Optional(Uid_fetch_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields["sequence-set"] = M.json_from_text(arguments["sequence-set"])
	argument_fields.word = M.json_from_any(arguments.word)
	return connection.call("uid fetch", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Uid_fetch_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uid_search(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_search_arguments)
	--: is(callback, Function({ Optional(Uid_search_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments["search-return-opts"]
	if value_1 ~= nil then argument_fields["search-return-opts"] = M.json_from_Search_return_opts(value_1) end
	argument_fields["search-program"] = M.json_from_Search_program(arguments["search-program"])
	return connection.call("uid search", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Uid_search_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uid_store(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_store_arguments)
	--: is(callback, Function({ Optional(Uid_store_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields["sequence-set"] = M.json_from_text(arguments["sequence-set"])
	argument_fields["store-att-flags"] = M.json_from_Store_att_flags(arguments["store-att-flags"])
	return connection.call("uid store", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Uid_store_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uid_expunge(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Uid_expunge_arguments)
	--: is(callback, Function({ Optional(Uid_expunge_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields["sequence-set"] = M.json_from_text(arguments["sequence-set"])
	return connection.call("uid expunge", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Uid_expunge_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
