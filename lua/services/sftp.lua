-- From sftp. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Lstat_takes = { path = String }
--: ATTRS = { size = Optional(Number), uid = Optional(Number), gid = Optional(Number), permissions = Optional(Number), atime = Optional(Number), mtime = Optional(Number) }
--: Mkdir_takes = { path = String, attrs = Optional(ATTRS) }
--: Readlink_takes = { path = String }
--: Readlink_gives_item = { filename = String, longname = String, attrs = Optional(ATTRS) }
--: Remove_takes = { filename = String }
--: Rename_takes = { oldpath = String, newpath = String }
--: Rmdir_takes = { path = String }
--: Setstat_takes = { path = String, attrs = Optional(ATTRS) }
--: Symlink_takes = { linkpath = String, targetpath = String }
--: Get_takes = { path = String, offset = Optional(Number), count = Optional(Number) }
--: Put_takes = { path = String, content = String, offset = Optional(Number), attrs = Optional(ATTRS) }
--: Rename_over_takes = { oldpath = String, newpath = String }
--: List_takes = { path = String }
--: List_gives_item = { filename = String, longname = String, attrs = Optional(ATTRS) }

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

function M.write_ATTRS(value)
	--: is(value, ATTRS)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.size
	if v1 ~= nil then fields.size = M.write_number(v1) end
	local v2 = value.uid
	if v2 ~= nil then fields.uid = M.write_number(v2) end
	local v3 = value.gid
	if v3 ~= nil then fields.gid = M.write_number(v3) end
	local v4 = value.permissions
	if v4 ~= nil then fields.permissions = M.write_number(v4) end
	local v5 = value.atime
	if v5 ~= nil then fields.atime = M.write_number(v5) end
	local v6 = value.mtime
	if v6 ~= nil then fields.mtime = M.write_number(v6) end
	return { discriminator = "object", fields = fields }
end
function M.read_ATTRS(value)
	--: is(value, Optional(Json))
	--: returns(Optional(ATTRS))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.size)
	if v1 == nil and M.is_something(fields.size) then return nil end
	local v2 = M.read_number(fields.uid)
	if v2 == nil and M.is_something(fields.uid) then return nil end
	local v3 = M.read_number(fields.gid)
	if v3 == nil and M.is_something(fields.gid) then return nil end
	local v4 = M.read_number(fields.permissions)
	if v4 == nil and M.is_something(fields.permissions) then return nil end
	local v5 = M.read_number(fields.atime)
	if v5 == nil and M.is_something(fields.atime) then return nil end
	local v6 = M.read_number(fields.mtime)
	if v6 == nil and M.is_something(fields.mtime) then return nil end
	return { size = v1, uid = v2, gid = v3, permissions = v4, atime = v5, mtime = v6 }
end

function M.write_Readlink_gives_item(value)
	--: is(value, Readlink_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.filename = M.write_text(value.filename)
	fields.longname = M.write_text(value.longname)
	local v3 = value.attrs
	if v3 ~= nil then fields.attrs = M.write_ATTRS(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_Readlink_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Readlink_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.filename)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.longname)
	if v2 == nil then return nil end
	local v3 = M.read_ATTRS(fields.attrs)
	if v3 == nil and M.is_something(fields.attrs) then return nil end
	return { filename = v1, longname = v2, attrs = v3 }
end

function M.write_List_of_Readlink_gives_item(value)
	--: is(value, List(Readlink_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Readlink_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Readlink_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Readlink_gives_item)))
	local items, own = schema.items(value), {}
	--: is(own, List(Readlink_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Readlink_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_List_gives_item(value)
	--: is(value, List_gives_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.filename = M.write_text(value.filename)
	fields.longname = M.write_text(value.longname)
	local v3 = value.attrs
	if v3 ~= nil then fields.attrs = M.write_ATTRS(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_List_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_gives_item))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.filename)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.longname)
	if v2 == nil then return nil end
	local v3 = M.read_ATTRS(fields.attrs)
	if v3 == nil and M.is_something(fields.attrs) then return nil end
	return { filename = v1, longname = v2, attrs = v3 }
end

function M.write_List_of_List_gives_item(value)
	--: is(value, List(List_gives_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_List_gives_item(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_List_gives_item(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(List_gives_item)))
	local items, own = schema.items(value), {}
	--: is(own, List(List_gives_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_List_gives_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.lstat(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Lstat_takes)
	--: is(done, Function({ Optional(ATTRS), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	return connection.call("lstat", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_ATTRS(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.mkdir(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Mkdir_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	local v2 = arguments.attrs
	if v2 ~= nil then own.attrs = M.write_ATTRS(v2) end
	return connection.call("mkdir", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.readlink(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Readlink_takes)
	--: is(done, Function({ Optional(List(Readlink_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	return connection.call("readlink", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_Readlink_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.remove(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Remove_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.filename = M.write_text(arguments.filename)
	return connection.call("remove", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.rename(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.oldpath = M.write_text(arguments.oldpath)
	own.newpath = M.write_text(arguments.newpath)
	return connection.call("rename", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.rmdir(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Rmdir_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	return connection.call("rmdir", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.setstat(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Setstat_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	local v2 = arguments.attrs
	if v2 ~= nil then own.attrs = M.write_ATTRS(v2) end
	return connection.call("setstat", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.symlink(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Symlink_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.linkpath = M.write_text(arguments.linkpath)
	own.targetpath = M.write_text(arguments.targetpath)
	return connection.call("symlink", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- A whole file, or from `offset` on, and at most `count` bytes.
function M.get(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_takes)
	--: is(done, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	local v2 = arguments.offset
	if v2 ~= nil then own.offset = M.write_number(v2) end
	local v3 = arguments.count
	if v3 ~= nil then own.count = M.write_number(v3) end
	return connection.call("get", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Replaces a file, or makes it. With an `offset` it writes into one that is there. If it's stopped or fails on the way, a part of it is there.
function M.put(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Put_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	own.content = M.write_text(arguments.content)
	local v3 = arguments.offset
	if v3 ~= nil then own.offset = M.write_number(v3) end
	local v4 = arguments.attrs
	if v4 ~= nil then own.attrs = M.write_ATTRS(v4) end
	return connection.call("put", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- Renames, and in the same step replaces what has the new name. Refused as OP_UNSUPPORTED where the server doesn't have it.
function M.rename_over(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Rename_over_takes)
	--: is(done, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.oldpath = M.write_text(arguments.oldpath)
	own.newpath = M.write_text(arguments.newpath)
	return connection.call("rename-over", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- All that is in a directory.
function M.list(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_takes)
	--: is(done, Function({ Optional(List(List_gives_item)), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.path = M.write_text(arguments.path)
	return connection.call("list", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_of_List_gives_item(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
