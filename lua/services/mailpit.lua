-- From mailpit.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: GetHeadersParams_takes = { ID = String }
--: DownloadRawParams_takes = { ID = String }
--: DeleteMessagesParams_body = { IDs = Optional(List(String)) }
--: DeleteMessagesParams_takes = { body = Optional(DeleteMessagesParams_body) }
--: GetMessagesParams_takes = { start = Optional(Number), limit = Optional(Number) }
--: Address = { Address = Optional(String), Name = Optional(String) }
--: MessageSummary = { Attachments = Optional(Number), Bcc = Optional(List(Address)), Cc = Optional(List(Address)), Created = Optional(String), From = Optional(Address), ID = Optional(String), MessageID = Optional(String), Read = Optional(Boolean), ReplyTo = Optional(List(Address)), Size = Optional(Number), Snippet = Optional(String), Subject = Optional(String), Tags = Optional(List(String)), To = Optional(List(Address)), Username = Optional(String) }
--: MessagesSummary = { messages = Optional(List(MessageSummary)), messages_count = Optional(Number), messages_unread = Optional(Number), start = Optional(Number), tags = Optional(List(String)), total = Optional(Number), unread = Optional(Number) }
--: SetReadStatusParams_body = { IDs = Optional(List(String)), Read = Optional(Boolean), Search = Optional(String) }
--: SetReadStatusParams_takes = { body = Optional(SetReadStatusParams_body), tz = Optional(String) }
--: SearchParams_takes = { query = String, start = Optional(String), limit = Optional(String), tz = Optional(String) }
--: SendMessageParams_body_Attachments_item = { Content = String, ContentID = Optional(String), ContentType = Optional(String), Filename = String }
--: SendMessageParams_body_Cc_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_From = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_ReplyTo_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_To_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body = { Attachments = Optional(List(SendMessageParams_body_Attachments_item)), Bcc = Optional(List(String)), Cc = Optional(List(SendMessageParams_body_Cc_item)), From = SendMessageParams_body_From, HTML = Optional(String), Headers = Optional(Map(String, String)), ReplyTo = Optional(List(SendMessageParams_body_ReplyTo_item)), Subject = Optional(String), Tags = Optional(List(String)), Text = Optional(String), To = Optional(List(SendMessageParams_body_To_item)) }
--: SendMessageParams_takes = { body = Optional(SendMessageParams_body) }
--: SendMessageParams_gives = { ID = Optional(String) }
--: GetAllTags_takes = {  }
--: SetTagsParams_body = { IDs = List(String), Tags = List(String) }
--: SetTagsParams_takes = { body = Optional(SetTagsParams_body) }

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

function M.write_Map_of_List_of_text(value)
	--: is(value, Map(String, List(String)))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_List_of_text(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_List_of_text, { Map(String, List(String)) }, { Json })
function M.read_Map_of_List_of_text(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, List(String)))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_List_of_text(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_List_of_text, { Optional(Json) }, { Optional(Map(String, List(String))) })

function M.write_DeleteMessagesParams_body(value)
	--: is(value, DeleteMessagesParams_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.IDs
	if v1 ~= nil then fields.IDs = M.write_List_of_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_DeleteMessagesParams_body, { DeleteMessagesParams_body }, { Json })
function M.read_DeleteMessagesParams_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.IDs)
	if v1 == nil and M.is_something(fields.IDs) then return nil end
	return { IDs = v1 }
end
--: is_function(M.read_DeleteMessagesParams_body, { Optional(Json) }, { Optional(DeleteMessagesParams_body) })

function M.write_Address(value)
	--: is(value, Address)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.Address
	if v1 ~= nil then fields.Address = M.write_text(v1) end
	local v2 = value.Name
	if v2 ~= nil then fields.Name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Address, { Address }, { Json })
function M.read_Address(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Address)
	if v1 == nil and M.is_something(fields.Address) then return nil end
	local v2 = M.read_text(fields.Name)
	if v2 == nil and M.is_something(fields.Name) then return nil end
	return { Address = v1, Name = v2 }
end
--: is_function(M.read_Address, { Optional(Json) }, { Optional(Address) })

function M.write_List_of_Address(value)
	--: is(value, List(Address))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Address(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Address, { List(Address) }, { Json })
function M.read_List_of_Address(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Address))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Address(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Address, { Optional(Json) }, { Optional(List(Address)) })

function M.write_MessageSummary(value)
	--: is(value, MessageSummary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.Attachments
	if v1 ~= nil then fields.Attachments = M.write_number(v1) end
	local v2 = value.Bcc
	if v2 ~= nil then fields.Bcc = M.write_List_of_Address(v2) end
	local v3 = value.Cc
	if v3 ~= nil then fields.Cc = M.write_List_of_Address(v3) end
	local v4 = value.Created
	if v4 ~= nil then fields.Created = M.write_text(v4) end
	local v5 = value.From
	if v5 ~= nil then fields.From = M.write_Address(v5) end
	local v6 = value.ID
	if v6 ~= nil then fields.ID = M.write_text(v6) end
	local v7 = value.MessageID
	if v7 ~= nil then fields.MessageID = M.write_text(v7) end
	local v8 = value.Read
	if v8 ~= nil then fields.Read = M.write_boolean(v8) end
	local v9 = value.ReplyTo
	if v9 ~= nil then fields.ReplyTo = M.write_List_of_Address(v9) end
	local v10 = value.Size
	if v10 ~= nil then fields.Size = M.write_number(v10) end
	local v11 = value.Snippet
	if v11 ~= nil then fields.Snippet = M.write_text(v11) end
	local v12 = value.Subject
	if v12 ~= nil then fields.Subject = M.write_text(v12) end
	local v13 = value.Tags
	if v13 ~= nil then fields.Tags = M.write_List_of_text(v13) end
	local v14 = value.To
	if v14 ~= nil then fields.To = M.write_List_of_Address(v14) end
	local v15 = value.Username
	if v15 ~= nil then fields.Username = M.write_text(v15) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_MessageSummary, { MessageSummary }, { Json })
function M.read_MessageSummary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.Attachments)
	if v1 == nil and M.is_something(fields.Attachments) then return nil end
	local v2 = M.read_List_of_Address(fields.Bcc)
	if v2 == nil and M.is_something(fields.Bcc) then return nil end
	local v3 = M.read_List_of_Address(fields.Cc)
	if v3 == nil and M.is_something(fields.Cc) then return nil end
	local v4 = M.read_text(fields.Created)
	if v4 == nil and M.is_something(fields.Created) then return nil end
	local v5 = M.read_Address(fields.From)
	if v5 == nil and M.is_something(fields.From) then return nil end
	local v6 = M.read_text(fields.ID)
	if v6 == nil and M.is_something(fields.ID) then return nil end
	local v7 = M.read_text(fields.MessageID)
	if v7 == nil and M.is_something(fields.MessageID) then return nil end
	local v8 = M.read_boolean(fields.Read)
	if v8 == nil and M.is_something(fields.Read) then return nil end
	local v9 = M.read_List_of_Address(fields.ReplyTo)
	if v9 == nil and M.is_something(fields.ReplyTo) then return nil end
	local v10 = M.read_number(fields.Size)
	if v10 == nil and M.is_something(fields.Size) then return nil end
	local v11 = M.read_text(fields.Snippet)
	if v11 == nil and M.is_something(fields.Snippet) then return nil end
	local v12 = M.read_text(fields.Subject)
	if v12 == nil and M.is_something(fields.Subject) then return nil end
	local v13 = M.read_List_of_text(fields.Tags)
	if v13 == nil and M.is_something(fields.Tags) then return nil end
	local v14 = M.read_List_of_Address(fields.To)
	if v14 == nil and M.is_something(fields.To) then return nil end
	local v15 = M.read_text(fields.Username)
	if v15 == nil and M.is_something(fields.Username) then return nil end
	return { Attachments = v1, Bcc = v2, Cc = v3, Created = v4, From = v5, ID = v6, MessageID = v7, Read = v8, ReplyTo = v9, Size = v10, Snippet = v11, Subject = v12, Tags = v13, To = v14, Username = v15 }
end
--: is_function(M.read_MessageSummary, { Optional(Json) }, { Optional(MessageSummary) })

function M.write_List_of_MessageSummary(value)
	--: is(value, List(MessageSummary))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_MessageSummary(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_MessageSummary, { List(MessageSummary) }, { Json })
function M.read_List_of_MessageSummary(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(MessageSummary))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_MessageSummary(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_MessageSummary, { Optional(Json) }, { Optional(List(MessageSummary)) })

function M.write_MessagesSummary(value)
	--: is(value, MessagesSummary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.messages
	if v1 ~= nil then fields.messages = M.write_List_of_MessageSummary(v1) end
	local v2 = value.messages_count
	if v2 ~= nil then fields.messages_count = M.write_number(v2) end
	local v3 = value.messages_unread
	if v3 ~= nil then fields.messages_unread = M.write_number(v3) end
	local v4 = value.start
	if v4 ~= nil then fields.start = M.write_number(v4) end
	local v5 = value.tags
	if v5 ~= nil then fields.tags = M.write_List_of_text(v5) end
	local v6 = value.total
	if v6 ~= nil then fields.total = M.write_number(v6) end
	local v7 = value.unread
	if v7 ~= nil then fields.unread = M.write_number(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_MessagesSummary, { MessagesSummary }, { Json })
function M.read_MessagesSummary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_MessageSummary(fields.messages)
	if v1 == nil and M.is_something(fields.messages) then return nil end
	local v2 = M.read_number(fields.messages_count)
	if v2 == nil and M.is_something(fields.messages_count) then return nil end
	local v3 = M.read_number(fields.messages_unread)
	if v3 == nil and M.is_something(fields.messages_unread) then return nil end
	local v4 = M.read_number(fields.start)
	if v4 == nil and M.is_something(fields.start) then return nil end
	local v5 = M.read_List_of_text(fields.tags)
	if v5 == nil and M.is_something(fields.tags) then return nil end
	local v6 = M.read_number(fields.total)
	if v6 == nil and M.is_something(fields.total) then return nil end
	local v7 = M.read_number(fields.unread)
	if v7 == nil and M.is_something(fields.unread) then return nil end
	return { messages = v1, messages_count = v2, messages_unread = v3, start = v4, tags = v5, total = v6, unread = v7 }
end
--: is_function(M.read_MessagesSummary, { Optional(Json) }, { Optional(MessagesSummary) })

function M.write_SetReadStatusParams_body(value)
	--: is(value, SetReadStatusParams_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.IDs
	if v1 ~= nil then fields.IDs = M.write_List_of_text(v1) end
	local v2 = value.Read
	if v2 ~= nil then fields.Read = M.write_boolean(v2) end
	local v3 = value.Search
	if v3 ~= nil then fields.Search = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SetReadStatusParams_body, { SetReadStatusParams_body }, { Json })
function M.read_SetReadStatusParams_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.IDs)
	if v1 == nil and M.is_something(fields.IDs) then return nil end
	local v2 = M.read_boolean(fields.Read)
	if v2 == nil and M.is_something(fields.Read) then return nil end
	local v3 = M.read_text(fields.Search)
	if v3 == nil and M.is_something(fields.Search) then return nil end
	return { IDs = v1, Read = v2, Search = v3 }
end
--: is_function(M.read_SetReadStatusParams_body, { Optional(Json) }, { Optional(SetReadStatusParams_body) })

function M.write_SendMessageParams_body_Attachments_item(value)
	--: is(value, SendMessageParams_body_Attachments_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Content = M.write_text(value.Content)
	local v2 = value.ContentID
	if v2 ~= nil then fields.ContentID = M.write_text(v2) end
	local v3 = value.ContentType
	if v3 ~= nil then fields.ContentType = M.write_text(v3) end
	fields.Filename = M.write_text(value.Filename)
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body_Attachments_item, { SendMessageParams_body_Attachments_item }, { Json })
function M.read_SendMessageParams_body_Attachments_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.ContentID)
	if v2 == nil and M.is_something(fields.ContentID) then return nil end
	local v3 = M.read_text(fields.ContentType)
	if v3 == nil and M.is_something(fields.ContentType) then return nil end
	local v4 = M.read_text(fields.Filename)
	if v4 == nil then return nil end
	return { Content = v1, ContentID = v2, ContentType = v3, Filename = v4 }
end
--: is_function(M.read_SendMessageParams_body_Attachments_item, { Optional(Json) }, { Optional(SendMessageParams_body_Attachments_item) })

function M.write_List_of_SendMessageParams_body_Attachments_item(value)
	--: is(value, List(SendMessageParams_body_Attachments_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_SendMessageParams_body_Attachments_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_SendMessageParams_body_Attachments_item, { List(SendMessageParams_body_Attachments_item) }, { Json })
function M.read_List_of_SendMessageParams_body_Attachments_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(SendMessageParams_body_Attachments_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_SendMessageParams_body_Attachments_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_SendMessageParams_body_Attachments_item, { Optional(Json) }, { Optional(List(SendMessageParams_body_Attachments_item)) })

function M.write_SendMessageParams_body_Cc_item(value)
	--: is(value, SendMessageParams_body_Cc_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.write_text(value.Email)
	local v2 = value.Name
	if v2 ~= nil then fields.Name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body_Cc_item, { SendMessageParams_body_Cc_item }, { Json })
function M.read_SendMessageParams_body_Cc_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Email)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.Name)
	if v2 == nil and M.is_something(fields.Name) then return nil end
	return { Email = v1, Name = v2 }
end
--: is_function(M.read_SendMessageParams_body_Cc_item, { Optional(Json) }, { Optional(SendMessageParams_body_Cc_item) })

function M.write_List_of_SendMessageParams_body_Cc_item(value)
	--: is(value, List(SendMessageParams_body_Cc_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_SendMessageParams_body_Cc_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_SendMessageParams_body_Cc_item, { List(SendMessageParams_body_Cc_item) }, { Json })
function M.read_List_of_SendMessageParams_body_Cc_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(SendMessageParams_body_Cc_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_SendMessageParams_body_Cc_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_SendMessageParams_body_Cc_item, { Optional(Json) }, { Optional(List(SendMessageParams_body_Cc_item)) })

function M.write_SendMessageParams_body_From(value)
	--: is(value, SendMessageParams_body_From)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.write_text(value.Email)
	local v2 = value.Name
	if v2 ~= nil then fields.Name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body_From, { SendMessageParams_body_From }, { Json })
function M.read_SendMessageParams_body_From(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Email)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.Name)
	if v2 == nil and M.is_something(fields.Name) then return nil end
	return { Email = v1, Name = v2 }
end
--: is_function(M.read_SendMessageParams_body_From, { Optional(Json) }, { Optional(SendMessageParams_body_From) })

function M.write_Map_of_text(value)
	--: is(value, Map(String, String))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_text(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_text, { Map(String, String) }, { Json })
function M.read_Map_of_text(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, String))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_text(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_text, { Optional(Json) }, { Optional(Map(String, String)) })

function M.write_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, SendMessageParams_body_ReplyTo_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.write_text(value.Email)
	local v2 = value.Name
	if v2 ~= nil then fields.Name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body_ReplyTo_item, { SendMessageParams_body_ReplyTo_item }, { Json })
function M.read_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Email)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.Name)
	if v2 == nil and M.is_something(fields.Name) then return nil end
	return { Email = v1, Name = v2 }
end
--: is_function(M.read_SendMessageParams_body_ReplyTo_item, { Optional(Json) }, { Optional(SendMessageParams_body_ReplyTo_item) })

function M.write_List_of_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, List(SendMessageParams_body_ReplyTo_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_SendMessageParams_body_ReplyTo_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_SendMessageParams_body_ReplyTo_item, { List(SendMessageParams_body_ReplyTo_item) }, { Json })
function M.read_List_of_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(SendMessageParams_body_ReplyTo_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_SendMessageParams_body_ReplyTo_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_SendMessageParams_body_ReplyTo_item, { Optional(Json) }, { Optional(List(SendMessageParams_body_ReplyTo_item)) })

function M.write_SendMessageParams_body_To_item(value)
	--: is(value, SendMessageParams_body_To_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.write_text(value.Email)
	local v2 = value.Name
	if v2 ~= nil then fields.Name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body_To_item, { SendMessageParams_body_To_item }, { Json })
function M.read_SendMessageParams_body_To_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.Email)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.Name)
	if v2 == nil and M.is_something(fields.Name) then return nil end
	return { Email = v1, Name = v2 }
end
--: is_function(M.read_SendMessageParams_body_To_item, { Optional(Json) }, { Optional(SendMessageParams_body_To_item) })

function M.write_List_of_SendMessageParams_body_To_item(value)
	--: is(value, List(SendMessageParams_body_To_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_SendMessageParams_body_To_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_SendMessageParams_body_To_item, { List(SendMessageParams_body_To_item) }, { Json })
function M.read_List_of_SendMessageParams_body_To_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(SendMessageParams_body_To_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_SendMessageParams_body_To_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_SendMessageParams_body_To_item, { Optional(Json) }, { Optional(List(SendMessageParams_body_To_item)) })

function M.write_SendMessageParams_body(value)
	--: is(value, SendMessageParams_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.Attachments
	if v1 ~= nil then fields.Attachments = M.write_List_of_SendMessageParams_body_Attachments_item(v1) end
	local v2 = value.Bcc
	if v2 ~= nil then fields.Bcc = M.write_List_of_text(v2) end
	local v3 = value.Cc
	if v3 ~= nil then fields.Cc = M.write_List_of_SendMessageParams_body_Cc_item(v3) end
	fields.From = M.write_SendMessageParams_body_From(value.From)
	local v5 = value.HTML
	if v5 ~= nil then fields.HTML = M.write_text(v5) end
	local v6 = value.Headers
	if v6 ~= nil then fields.Headers = M.write_Map_of_text(v6) end
	local v7 = value.ReplyTo
	if v7 ~= nil then fields.ReplyTo = M.write_List_of_SendMessageParams_body_ReplyTo_item(v7) end
	local v8 = value.Subject
	if v8 ~= nil then fields.Subject = M.write_text(v8) end
	local v9 = value.Tags
	if v9 ~= nil then fields.Tags = M.write_List_of_text(v9) end
	local v10 = value.Text
	if v10 ~= nil then fields.Text = M.write_text(v10) end
	local v11 = value.To
	if v11 ~= nil then fields.To = M.write_List_of_SendMessageParams_body_To_item(v11) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_body, { SendMessageParams_body }, { Json })
function M.read_SendMessageParams_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_SendMessageParams_body_Attachments_item(fields.Attachments)
	if v1 == nil and M.is_something(fields.Attachments) then return nil end
	local v2 = M.read_List_of_text(fields.Bcc)
	if v2 == nil and M.is_something(fields.Bcc) then return nil end
	local v3 = M.read_List_of_SendMessageParams_body_Cc_item(fields.Cc)
	if v3 == nil and M.is_something(fields.Cc) then return nil end
	local v4 = M.read_SendMessageParams_body_From(fields.From)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.HTML)
	if v5 == nil and M.is_something(fields.HTML) then return nil end
	local v6 = M.read_Map_of_text(fields.Headers)
	if v6 == nil and M.is_something(fields.Headers) then return nil end
	local v7 = M.read_List_of_SendMessageParams_body_ReplyTo_item(fields.ReplyTo)
	if v7 == nil and M.is_something(fields.ReplyTo) then return nil end
	local v8 = M.read_text(fields.Subject)
	if v8 == nil and M.is_something(fields.Subject) then return nil end
	local v9 = M.read_List_of_text(fields.Tags)
	if v9 == nil and M.is_something(fields.Tags) then return nil end
	local v10 = M.read_text(fields.Text)
	if v10 == nil and M.is_something(fields.Text) then return nil end
	local v11 = M.read_List_of_SendMessageParams_body_To_item(fields.To)
	if v11 == nil and M.is_something(fields.To) then return nil end
	return { Attachments = v1, Bcc = v2, Cc = v3, From = v4, HTML = v5, Headers = v6, ReplyTo = v7, Subject = v8, Tags = v9, Text = v10, To = v11 }
end
--: is_function(M.read_SendMessageParams_body, { Optional(Json) }, { Optional(SendMessageParams_body) })

function M.write_SendMessageParams_gives(value)
	--: is(value, SendMessageParams_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.ID
	if v1 ~= nil then fields.ID = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessageParams_gives, { SendMessageParams_gives }, { Json })
function M.read_SendMessageParams_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.ID)
	if v1 == nil and M.is_something(fields.ID) then return nil end
	return { ID = v1 }
end
--: is_function(M.read_SendMessageParams_gives, { Optional(Json) }, { Optional(SendMessageParams_gives) })

function M.write_SetTagsParams_body(value)
	--: is(value, SetTagsParams_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.IDs = M.write_List_of_text(value.IDs)
	fields.Tags = M.write_List_of_text(value.Tags)
	return { is = "object", fields = fields }
end
--: is_function(M.write_SetTagsParams_body, { SetTagsParams_body }, { Json })
function M.read_SetTagsParams_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields.IDs)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_text(fields.Tags)
	if v2 == nil then return nil end
	return { IDs = v1, Tags = v2 }
end
--: is_function(M.read_SetTagsParams_body, { Optional(Json) }, { Optional(SetTagsParams_body) })

function M.GetHeadersParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetHeadersParams_takes)
	--: is(done, Function({ Optional(Map(String, List(String))), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.ID = M.write_text(arguments.ID)
	return connection.call("GetHeadersParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Map_of_List_of_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.GetHeadersParams, { services.Connection, GetHeadersParams_takes, Function({ Optional(Map(String, List(String))), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.DownloadRawParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, DownloadRawParams_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.ID = M.write_text(arguments.ID)
	return connection.call("DownloadRawParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.DownloadRawParams, { services.Connection, DownloadRawParams_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.DeleteMessagesParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteMessagesParams_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.body
	if v1 ~= nil then own.body = M.write_DeleteMessagesParams_body(v1) end
	return connection.call("DeleteMessagesParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.DeleteMessagesParams, { services.Connection, DeleteMessagesParams_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.GetMessagesParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetMessagesParams_takes)
	--: is(done, Function({ Optional(MessagesSummary), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.start
	if v1 ~= nil then own.start = M.write_number(v1) end
	local v2 = arguments.limit
	if v2 ~= nil then own.limit = M.write_number(v2) end
	return connection.call("GetMessagesParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_MessagesSummary(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.GetMessagesParams, { services.Connection, GetMessagesParams_takes, Function({ Optional(MessagesSummary), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.SetReadStatusParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SetReadStatusParams_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.body
	if v1 ~= nil then own.body = M.write_SetReadStatusParams_body(v1) end
	local v2 = arguments.tz
	if v2 ~= nil then own.tz = M.write_text(v2) end
	return connection.call("SetReadStatusParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.SetReadStatusParams, { services.Connection, SetReadStatusParams_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.SearchParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SearchParams_takes)
	--: is(done, Function({ Optional(MessagesSummary), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.query = M.write_text(arguments.query)
	local v2 = arguments.start
	if v2 ~= nil then own.start = M.write_text(v2) end
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_text(v3) end
	local v4 = arguments.tz
	if v4 ~= nil then own.tz = M.write_text(v4) end
	return connection.call("SearchParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_MessagesSummary(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.SearchParams, { services.Connection, SearchParams_takes, Function({ Optional(MessagesSummary), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.SendMessageParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SendMessageParams_takes)
	--: is(done, Function({ Optional(SendMessageParams_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.body
	if v1 ~= nil then own.body = M.write_SendMessageParams_body(v1) end
	return connection.call("SendMessageParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_SendMessageParams_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.SendMessageParams, { services.Connection, SendMessageParams_takes, Function({ Optional(SendMessageParams_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.GetAllTags(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetAllTags_takes)
	--: is(done, Function({ Optional(List(String)), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	return connection.call("GetAllTags", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_of_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.GetAllTags, { services.Connection, GetAllTags_takes, Function({ Optional(List(String)), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.SetTagsParams(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SetTagsParams_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.body
	if v1 ~= nil then own.body = M.write_SetTagsParams_body(v1) end
	return connection.call("SetTagsParams", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.SetTagsParams, { services.Connection, SetTagsParams_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
