-- From sftp. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Lstat_arguments = { path = String }
--: ATTRS = { size = Optional(Number), uid = Optional(Number), gid = Optional(Number), permissions = Optional(Number), atime = Optional(Number), mtime = Optional(Number) }
--: Mkdir_arguments = { path = String, attrs = Optional(ATTRS) }
--: Readlink_arguments = { path = String }
--: Readlink_result_item = { filename = String, longname = String, attrs = Optional(ATTRS) }
--: Remove_arguments = { filename = String }
--: Rename_arguments = { oldpath = String, newpath = String }
--: Rmdir_arguments = { path = String }
--: Setstat_arguments = { path = String, attrs = Optional(ATTRS) }
--: Symlink_arguments = { linkpath = String, targetpath = String }
--: Get_arguments = { path = String, offset = Optional(Number), count = Optional(Number) }
--: Put_arguments = { path = String, content = String, offset = Optional(Number), attrs = Optional(ATTRS) }
--: Rename_over_arguments = { oldpath = String, newpath = String }
--: List_arguments = { path = String }
--: List_result_item = { filename = String, longname = String, attrs = Optional(ATTRS) }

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

function M.json_from_ATTRS(value)
	--: is(value, ATTRS)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.size
	if value_1 ~= nil then fields.size = M.json_from_number(value_1) end
	local value_2 = value.uid
	if value_2 ~= nil then fields.uid = M.json_from_number(value_2) end
	local value_3 = value.gid
	if value_3 ~= nil then fields.gid = M.json_from_number(value_3) end
	local value_4 = value.permissions
	if value_4 ~= nil then fields.permissions = M.json_from_number(value_4) end
	local value_5 = value.atime
	if value_5 ~= nil then fields.atime = M.json_from_number(value_5) end
	local value_6 = value.mtime
	if value_6 ~= nil then fields.mtime = M.json_from_number(value_6) end
	return { discriminator = "object", fields = fields }
end
function M.ATTRS_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ATTRS))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.size)
	if value_1 == nil and M.is_not_null(fields.size) then return nil end
	local value_2 = M.number_from_json(fields.uid)
	if value_2 == nil and M.is_not_null(fields.uid) then return nil end
	local value_3 = M.number_from_json(fields.gid)
	if value_3 == nil and M.is_not_null(fields.gid) then return nil end
	local value_4 = M.number_from_json(fields.permissions)
	if value_4 == nil and M.is_not_null(fields.permissions) then return nil end
	local value_5 = M.number_from_json(fields.atime)
	if value_5 == nil and M.is_not_null(fields.atime) then return nil end
	local value_6 = M.number_from_json(fields.mtime)
	if value_6 == nil and M.is_not_null(fields.mtime) then return nil end
	return { size = value_1, uid = value_2, gid = value_3, permissions = value_4, atime = value_5, mtime = value_6 }
end

function M.json_from_Readlink_result_item(value)
	--: is(value, Readlink_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.filename = M.json_from_text(value.filename)
	fields.longname = M.json_from_text(value.longname)
	local value_3 = value.attrs
	if value_3 ~= nil then fields.attrs = M.json_from_ATTRS(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Readlink_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Readlink_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.filename)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.longname)
	if value_2 == nil then return nil end
	local value_3 = M.ATTRS_from_json(fields.attrs)
	if value_3 == nil and M.is_not_null(fields.attrs) then return nil end
	return { filename = value_1, longname = value_2, attrs = value_3 }
end

function M.json_from_List_of_Readlink_result_item(value)
	--: is(value, List(Readlink_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Readlink_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Readlink_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Readlink_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Readlink_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Readlink_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_result_item(value)
	--: is(value, List_result_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.filename = M.json_from_text(value.filename)
	fields.longname = M.json_from_text(value.longname)
	local value_3 = value.attrs
	if value_3 ~= nil then fields.attrs = M.json_from_ATTRS(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.List_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_result_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.filename)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.longname)
	if value_2 == nil then return nil end
	local value_3 = M.ATTRS_from_json(fields.attrs)
	if value_3 == nil and M.is_not_null(fields.attrs) then return nil end
	return { filename = value_1, longname = value_2, attrs = value_3 }
end

function M.json_from_List_of_List_result_item(value)
	--: is(value, List(List_result_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_List_result_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_List_result_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(List_result_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(List_result_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.List_result_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.lstat(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Lstat_arguments)
	--: is(callback, Function({ Optional(ATTRS), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	return connection.call("lstat", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.ATTRS_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.mkdir(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Mkdir_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	local value_2 = arguments.attrs
	if value_2 ~= nil then argument_fields.attrs = M.json_from_ATTRS(value_2) end
	return connection.call("mkdir", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.readlink(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Readlink_arguments)
	--: is(callback, Function({ Optional(List(Readlink_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	return connection.call("readlink", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_Readlink_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.remove(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Remove_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.filename = M.json_from_text(arguments.filename)
	return connection.call("remove", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.rename(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.oldpath = M.json_from_text(arguments.oldpath)
	argument_fields.newpath = M.json_from_text(arguments.newpath)
	return connection.call("rename", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.rmdir(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Rmdir_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	return connection.call("rmdir", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.setstat(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Setstat_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	local value_2 = arguments.attrs
	if value_2 ~= nil then argument_fields.attrs = M.json_from_ATTRS(value_2) end
	return connection.call("setstat", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.symlink(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Symlink_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.linkpath = M.json_from_text(arguments.linkpath)
	argument_fields.targetpath = M.json_from_text(arguments.targetpath)
	return connection.call("symlink", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- A whole file, or from `offset` on, and at most `count` bytes.
function M.get(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	local value_2 = arguments.offset
	if value_2 ~= nil then argument_fields.offset = M.json_from_number(value_2) end
	local value_3 = arguments.count
	if value_3 ~= nil then argument_fields.count = M.json_from_number(value_3) end
	return connection.call("get", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Replaces a file, or makes it. With an `offset` it writes into one that is there. If it's stopped or fails on the way, a part of it is there.
function M.put(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Put_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	argument_fields.content = M.json_from_text(arguments.content)
	local value_3 = arguments.offset
	if value_3 ~= nil then argument_fields.offset = M.json_from_number(value_3) end
	local value_4 = arguments.attrs
	if value_4 ~= nil then argument_fields.attrs = M.json_from_ATTRS(value_4) end
	return connection.call("put", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Renames, and in the same step replaces what has the new name. Refused as OP_UNSUPPORTED where the server doesn't have it.
function M.rename_over(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_over_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.oldpath = M.json_from_text(arguments.oldpath)
	argument_fields.newpath = M.json_from_text(arguments.newpath)
	return connection.call("rename-over", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- All that is in a directory.
function M.list(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_arguments)
	--: is(callback, Function({ Optional(List(List_result_item)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.path = M.json_from_text(arguments.path)
	return connection.call("list", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_List_result_item_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
