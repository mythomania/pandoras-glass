-- From mailpit.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: GetHeadersParams_arguments = { ID = String }
--: DownloadRawParams_arguments = { ID = String }
--: DeleteMessagesParams_body = { IDs = Optional(List(String)) }
--: DeleteMessagesParams_arguments = { body = Optional(DeleteMessagesParams_body) }
--: GetMessagesParams_arguments = { start = Optional(Number), limit = Optional(Number) }
--: Address = { Address = Optional(String), Name = Optional(String) }
--: MessageSummary = { Attachments = Optional(Number), Bcc = Optional(List(Address)), Cc = Optional(List(Address)), Created = Optional(String), From = Optional(Address), ID = Optional(String), MessageID = Optional(String), Read = Optional(Boolean), ReplyTo = Optional(List(Address)), Size = Optional(Number), Snippet = Optional(String), Subject = Optional(String), Tags = Optional(List(String)), To = Optional(List(Address)), Username = Optional(String) }
--: MessagesSummary = { messages = Optional(List(MessageSummary)), messages_count = Optional(Number), messages_unread = Optional(Number), start = Optional(Number), tags = Optional(List(String)), total = Optional(Number), unread = Optional(Number) }
--: SetReadStatusParams_body = { IDs = Optional(List(String)), Read = Optional(Boolean), Search = Optional(String) }
--: SetReadStatusParams_arguments = { body = Optional(SetReadStatusParams_body), tz = Optional(String) }
--: SearchParams_arguments = { query = String, start = Optional(String), limit = Optional(String), tz = Optional(String) }
--: SendMessageParams_body_Attachments_item = { Content = String, ContentID = Optional(String), ContentType = Optional(String), Filename = String }
--: SendMessageParams_body_Cc_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_From = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_ReplyTo_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body_To_item = { Email = String, Name = Optional(String) }
--: SendMessageParams_body = { Attachments = Optional(List(SendMessageParams_body_Attachments_item)), Bcc = Optional(List(String)), Cc = Optional(List(SendMessageParams_body_Cc_item)), From = SendMessageParams_body_From, HTML = Optional(String), Headers = Optional(Map(String, String)), ReplyTo = Optional(List(SendMessageParams_body_ReplyTo_item)), Subject = Optional(String), Tags = Optional(List(String)), Text = Optional(String), To = Optional(List(SendMessageParams_body_To_item)) }
--: SendMessageParams_arguments = { body = Optional(SendMessageParams_body) }
--: SendMessageParams_result = { ID = Optional(String) }
--: GetAllTags_arguments = {  }
--: SetTagsParams_body = { IDs = List(String), Tags = List(String) }
--: SetTagsParams_arguments = { body = Optional(SetTagsParams_body) }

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

function M.json_from_Map_of_List_of_text(value)
	--: is(value, Map(String, List(String)))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_List_of_text(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_List_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, List(String))))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, List(String)))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.List_of_text_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_DeleteMessagesParams_body(value)
	--: is(value, DeleteMessagesParams_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.IDs
	if value_1 ~= nil then fields.IDs = M.json_from_List_of_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.DeleteMessagesParams_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(DeleteMessagesParams_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.IDs)
	if value_1 == nil and M.is_not_null(fields.IDs) then return nil end
	return { IDs = value_1 }
end

function M.json_from_Address(value)
	--: is(value, Address)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Address
	if value_1 ~= nil then fields.Address = M.json_from_text(value_1) end
	local value_2 = value.Name
	if value_2 ~= nil then fields.Name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Address_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Address))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Address)
	if value_1 == nil and M.is_not_null(fields.Address) then return nil end
	local value_2 = M.text_from_json(fields.Name)
	if value_2 == nil and M.is_not_null(fields.Name) then return nil end
	return { Address = value_1, Name = value_2 }
end

function M.json_from_List_of_Address(value)
	--: is(value, List(Address))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Address(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Address_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Address)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Address))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Address_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_MessageSummary(value)
	--: is(value, MessageSummary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Attachments
	if value_1 ~= nil then fields.Attachments = M.json_from_number(value_1) end
	local value_2 = value.Bcc
	if value_2 ~= nil then fields.Bcc = M.json_from_List_of_Address(value_2) end
	local value_3 = value.Cc
	if value_3 ~= nil then fields.Cc = M.json_from_List_of_Address(value_3) end
	local value_4 = value.Created
	if value_4 ~= nil then fields.Created = M.json_from_text(value_4) end
	local value_5 = value.From
	if value_5 ~= nil then fields.From = M.json_from_Address(value_5) end
	local value_6 = value.ID
	if value_6 ~= nil then fields.ID = M.json_from_text(value_6) end
	local value_7 = value.MessageID
	if value_7 ~= nil then fields.MessageID = M.json_from_text(value_7) end
	local value_8 = value.Read
	if value_8 ~= nil then fields.Read = M.json_from_boolean(value_8) end
	local value_9 = value.ReplyTo
	if value_9 ~= nil then fields.ReplyTo = M.json_from_List_of_Address(value_9) end
	local value_10 = value.Size
	if value_10 ~= nil then fields.Size = M.json_from_number(value_10) end
	local value_11 = value.Snippet
	if value_11 ~= nil then fields.Snippet = M.json_from_text(value_11) end
	local value_12 = value.Subject
	if value_12 ~= nil then fields.Subject = M.json_from_text(value_12) end
	local value_13 = value.Tags
	if value_13 ~= nil then fields.Tags = M.json_from_List_of_text(value_13) end
	local value_14 = value.To
	if value_14 ~= nil then fields.To = M.json_from_List_of_Address(value_14) end
	local value_15 = value.Username
	if value_15 ~= nil then fields.Username = M.json_from_text(value_15) end
	return { discriminator = "object", fields = fields }
end
function M.MessageSummary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(MessageSummary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.Attachments)
	if value_1 == nil and M.is_not_null(fields.Attachments) then return nil end
	local value_2 = M.List_of_Address_from_json(fields.Bcc)
	if value_2 == nil and M.is_not_null(fields.Bcc) then return nil end
	local value_3 = M.List_of_Address_from_json(fields.Cc)
	if value_3 == nil and M.is_not_null(fields.Cc) then return nil end
	local value_4 = M.text_from_json(fields.Created)
	if value_4 == nil and M.is_not_null(fields.Created) then return nil end
	local value_5 = M.Address_from_json(fields.From)
	if value_5 == nil and M.is_not_null(fields.From) then return nil end
	local value_6 = M.text_from_json(fields.ID)
	if value_6 == nil and M.is_not_null(fields.ID) then return nil end
	local value_7 = M.text_from_json(fields.MessageID)
	if value_7 == nil and M.is_not_null(fields.MessageID) then return nil end
	local value_8 = M.boolean_from_json(fields.Read)
	if value_8 == nil and M.is_not_null(fields.Read) then return nil end
	local value_9 = M.List_of_Address_from_json(fields.ReplyTo)
	if value_9 == nil and M.is_not_null(fields.ReplyTo) then return nil end
	local value_10 = M.number_from_json(fields.Size)
	if value_10 == nil and M.is_not_null(fields.Size) then return nil end
	local value_11 = M.text_from_json(fields.Snippet)
	if value_11 == nil and M.is_not_null(fields.Snippet) then return nil end
	local value_12 = M.text_from_json(fields.Subject)
	if value_12 == nil and M.is_not_null(fields.Subject) then return nil end
	local value_13 = M.List_of_text_from_json(fields.Tags)
	if value_13 == nil and M.is_not_null(fields.Tags) then return nil end
	local value_14 = M.List_of_Address_from_json(fields.To)
	if value_14 == nil and M.is_not_null(fields.To) then return nil end
	local value_15 = M.text_from_json(fields.Username)
	if value_15 == nil and M.is_not_null(fields.Username) then return nil end
	return { Attachments = value_1, Bcc = value_2, Cc = value_3, Created = value_4, From = value_5, ID = value_6, MessageID = value_7, Read = value_8, ReplyTo = value_9, Size = value_10, Snippet = value_11, Subject = value_12, Tags = value_13, To = value_14, Username = value_15 }
end

function M.json_from_List_of_MessageSummary(value)
	--: is(value, List(MessageSummary))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_MessageSummary(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_MessageSummary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(MessageSummary)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(MessageSummary))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.MessageSummary_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_MessagesSummary(value)
	--: is(value, MessagesSummary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.messages
	if value_1 ~= nil then fields.messages = M.json_from_List_of_MessageSummary(value_1) end
	local value_2 = value.messages_count
	if value_2 ~= nil then fields.messages_count = M.json_from_number(value_2) end
	local value_3 = value.messages_unread
	if value_3 ~= nil then fields.messages_unread = M.json_from_number(value_3) end
	local value_4 = value.start
	if value_4 ~= nil then fields.start = M.json_from_number(value_4) end
	local value_5 = value.tags
	if value_5 ~= nil then fields.tags = M.json_from_List_of_text(value_5) end
	local value_6 = value.total
	if value_6 ~= nil then fields.total = M.json_from_number(value_6) end
	local value_7 = value.unread
	if value_7 ~= nil then fields.unread = M.json_from_number(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.MessagesSummary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(MessagesSummary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_MessageSummary_from_json(fields.messages)
	if value_1 == nil and M.is_not_null(fields.messages) then return nil end
	local value_2 = M.number_from_json(fields.messages_count)
	if value_2 == nil and M.is_not_null(fields.messages_count) then return nil end
	local value_3 = M.number_from_json(fields.messages_unread)
	if value_3 == nil and M.is_not_null(fields.messages_unread) then return nil end
	local value_4 = M.number_from_json(fields.start)
	if value_4 == nil and M.is_not_null(fields.start) then return nil end
	local value_5 = M.List_of_text_from_json(fields.tags)
	if value_5 == nil and M.is_not_null(fields.tags) then return nil end
	local value_6 = M.number_from_json(fields.total)
	if value_6 == nil and M.is_not_null(fields.total) then return nil end
	local value_7 = M.number_from_json(fields.unread)
	if value_7 == nil and M.is_not_null(fields.unread) then return nil end
	return { messages = value_1, messages_count = value_2, messages_unread = value_3, start = value_4, tags = value_5, total = value_6, unread = value_7 }
end

function M.json_from_SetReadStatusParams_body(value)
	--: is(value, SetReadStatusParams_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.IDs
	if value_1 ~= nil then fields.IDs = M.json_from_List_of_text(value_1) end
	local value_2 = value.Read
	if value_2 ~= nil then fields.Read = M.json_from_boolean(value_2) end
	local value_3 = value.Search
	if value_3 ~= nil then fields.Search = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.SetReadStatusParams_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SetReadStatusParams_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.IDs)
	if value_1 == nil and M.is_not_null(fields.IDs) then return nil end
	local value_2 = M.boolean_from_json(fields.Read)
	if value_2 == nil and M.is_not_null(fields.Read) then return nil end
	local value_3 = M.text_from_json(fields.Search)
	if value_3 == nil and M.is_not_null(fields.Search) then return nil end
	return { IDs = value_1, Read = value_2, Search = value_3 }
end

function M.json_from_SendMessageParams_body_Attachments_item(value)
	--: is(value, SendMessageParams_body_Attachments_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Content = M.json_from_text(value.Content)
	local value_2 = value.ContentID
	if value_2 ~= nil then fields.ContentID = M.json_from_text(value_2) end
	local value_3 = value.ContentType
	if value_3 ~= nil then fields.ContentType = M.json_from_text(value_3) end
	fields.Filename = M.json_from_text(value.Filename)
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_Attachments_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body_Attachments_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.ContentID)
	if value_2 == nil and M.is_not_null(fields.ContentID) then return nil end
	local value_3 = M.text_from_json(fields.ContentType)
	if value_3 == nil and M.is_not_null(fields.ContentType) then return nil end
	local value_4 = M.text_from_json(fields.Filename)
	if value_4 == nil then return nil end
	return { Content = value_1, ContentID = value_2, ContentType = value_3, Filename = value_4 }
end

function M.json_from_List_of_SendMessageParams_body_Attachments_item(value)
	--: is(value, List(SendMessageParams_body_Attachments_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_SendMessageParams_body_Attachments_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_SendMessageParams_body_Attachments_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(SendMessageParams_body_Attachments_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(SendMessageParams_body_Attachments_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.SendMessageParams_body_Attachments_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SendMessageParams_body_Cc_item(value)
	--: is(value, SendMessageParams_body_Cc_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.json_from_text(value.Email)
	local value_2 = value.Name
	if value_2 ~= nil then fields.Name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_Cc_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body_Cc_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Email)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.Name)
	if value_2 == nil and M.is_not_null(fields.Name) then return nil end
	return { Email = value_1, Name = value_2 }
end

function M.json_from_List_of_SendMessageParams_body_Cc_item(value)
	--: is(value, List(SendMessageParams_body_Cc_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_SendMessageParams_body_Cc_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_SendMessageParams_body_Cc_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(SendMessageParams_body_Cc_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(SendMessageParams_body_Cc_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.SendMessageParams_body_Cc_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SendMessageParams_body_From(value)
	--: is(value, SendMessageParams_body_From)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.json_from_text(value.Email)
	local value_2 = value.Name
	if value_2 ~= nil then fields.Name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_From_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body_From))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Email)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.Name)
	if value_2 == nil and M.is_not_null(fields.Name) then return nil end
	return { Email = value_1, Name = value_2 }
end

function M.json_from_Map_of_text(value)
	--: is(value, Map(String, String))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_text(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, String)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, String))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.text_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, SendMessageParams_body_ReplyTo_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.json_from_text(value.Email)
	local value_2 = value.Name
	if value_2 ~= nil then fields.Name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_ReplyTo_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body_ReplyTo_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Email)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.Name)
	if value_2 == nil and M.is_not_null(fields.Name) then return nil end
	return { Email = value_1, Name = value_2 }
end

function M.json_from_List_of_SendMessageParams_body_ReplyTo_item(value)
	--: is(value, List(SendMessageParams_body_ReplyTo_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_SendMessageParams_body_ReplyTo_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_SendMessageParams_body_ReplyTo_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(SendMessageParams_body_ReplyTo_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(SendMessageParams_body_ReplyTo_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.SendMessageParams_body_ReplyTo_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SendMessageParams_body_To_item(value)
	--: is(value, SendMessageParams_body_To_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.Email = M.json_from_text(value.Email)
	local value_2 = value.Name
	if value_2 ~= nil then fields.Name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_To_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body_To_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.Email)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.Name)
	if value_2 == nil and M.is_not_null(fields.Name) then return nil end
	return { Email = value_1, Name = value_2 }
end

function M.json_from_List_of_SendMessageParams_body_To_item(value)
	--: is(value, List(SendMessageParams_body_To_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_SendMessageParams_body_To_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_SendMessageParams_body_To_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(SendMessageParams_body_To_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(SendMessageParams_body_To_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.SendMessageParams_body_To_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_SendMessageParams_body(value)
	--: is(value, SendMessageParams_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.Attachments
	if value_1 ~= nil then fields.Attachments = M.json_from_List_of_SendMessageParams_body_Attachments_item(value_1) end
	local value_2 = value.Bcc
	if value_2 ~= nil then fields.Bcc = M.json_from_List_of_text(value_2) end
	local value_3 = value.Cc
	if value_3 ~= nil then fields.Cc = M.json_from_List_of_SendMessageParams_body_Cc_item(value_3) end
	fields.From = M.json_from_SendMessageParams_body_From(value.From)
	local value_5 = value.HTML
	if value_5 ~= nil then fields.HTML = M.json_from_text(value_5) end
	local value_6 = value.Headers
	if value_6 ~= nil then fields.Headers = M.json_from_Map_of_text(value_6) end
	local value_7 = value.ReplyTo
	if value_7 ~= nil then fields.ReplyTo = M.json_from_List_of_SendMessageParams_body_ReplyTo_item(value_7) end
	local value_8 = value.Subject
	if value_8 ~= nil then fields.Subject = M.json_from_text(value_8) end
	local value_9 = value.Tags
	if value_9 ~= nil then fields.Tags = M.json_from_List_of_text(value_9) end
	local value_10 = value.Text
	if value_10 ~= nil then fields.Text = M.json_from_text(value_10) end
	local value_11 = value.To
	if value_11 ~= nil then fields.To = M.json_from_List_of_SendMessageParams_body_To_item(value_11) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_SendMessageParams_body_Attachments_item_from_json(fields.Attachments)
	if value_1 == nil and M.is_not_null(fields.Attachments) then return nil end
	local value_2 = M.List_of_text_from_json(fields.Bcc)
	if value_2 == nil and M.is_not_null(fields.Bcc) then return nil end
	local value_3 = M.List_of_SendMessageParams_body_Cc_item_from_json(fields.Cc)
	if value_3 == nil and M.is_not_null(fields.Cc) then return nil end
	local value_4 = M.SendMessageParams_body_From_from_json(fields.From)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.HTML)
	if value_5 == nil and M.is_not_null(fields.HTML) then return nil end
	local value_6 = M.Map_of_text_from_json(fields.Headers)
	if value_6 == nil and M.is_not_null(fields.Headers) then return nil end
	local value_7 = M.List_of_SendMessageParams_body_ReplyTo_item_from_json(fields.ReplyTo)
	if value_7 == nil and M.is_not_null(fields.ReplyTo) then return nil end
	local value_8 = M.text_from_json(fields.Subject)
	if value_8 == nil and M.is_not_null(fields.Subject) then return nil end
	local value_9 = M.List_of_text_from_json(fields.Tags)
	if value_9 == nil and M.is_not_null(fields.Tags) then return nil end
	local value_10 = M.text_from_json(fields.Text)
	if value_10 == nil and M.is_not_null(fields.Text) then return nil end
	local value_11 = M.List_of_SendMessageParams_body_To_item_from_json(fields.To)
	if value_11 == nil and M.is_not_null(fields.To) then return nil end
	return { Attachments = value_1, Bcc = value_2, Cc = value_3, From = value_4, HTML = value_5, Headers = value_6, ReplyTo = value_7, Subject = value_8, Tags = value_9, Text = value_10, To = value_11 }
end

function M.json_from_SendMessageParams_result(value)
	--: is(value, SendMessageParams_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.ID
	if value_1 ~= nil then fields.ID = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.SendMessageParams_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessageParams_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.ID)
	if value_1 == nil and M.is_not_null(fields.ID) then return nil end
	return { ID = value_1 }
end

function M.json_from_SetTagsParams_body(value)
	--: is(value, SetTagsParams_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.IDs = M.json_from_List_of_text(value.IDs)
	fields.Tags = M.json_from_List_of_text(value.Tags)
	return { discriminator = "object", fields = fields }
end
function M.SetTagsParams_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SetTagsParams_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields.IDs)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_text_from_json(fields.Tags)
	if value_2 == nil then return nil end
	return { IDs = value_1, Tags = value_2 }
end

function M.GetHeadersParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetHeadersParams_arguments)
	--: is(callback, Function({ Optional(Map(String, List(String))), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.ID = M.json_from_text(arguments.ID)
	return connection.call("GetHeadersParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Map_of_List_of_text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.DownloadRawParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, DownloadRawParams_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.ID = M.json_from_text(arguments.ID)
	return connection.call("DownloadRawParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.DeleteMessagesParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, DeleteMessagesParams_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.body
	if value_1 ~= nil then argument_fields.body = M.json_from_DeleteMessagesParams_body(value_1) end
	return connection.call("DeleteMessagesParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.GetMessagesParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetMessagesParams_arguments)
	--: is(callback, Function({ Optional(MessagesSummary), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.start
	if value_1 ~= nil then argument_fields.start = M.json_from_number(value_1) end
	local value_2 = arguments.limit
	if value_2 ~= nil then argument_fields.limit = M.json_from_number(value_2) end
	return connection.call("GetMessagesParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.MessagesSummary_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.SetReadStatusParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SetReadStatusParams_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.body
	if value_1 ~= nil then argument_fields.body = M.json_from_SetReadStatusParams_body(value_1) end
	local value_2 = arguments.tz
	if value_2 ~= nil then argument_fields.tz = M.json_from_text(value_2) end
	return connection.call("SetReadStatusParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.SearchParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SearchParams_arguments)
	--: is(callback, Function({ Optional(MessagesSummary), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.query = M.json_from_text(arguments.query)
	local value_2 = arguments.start
	if value_2 ~= nil then argument_fields.start = M.json_from_text(value_2) end
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_text(value_3) end
	local value_4 = arguments.tz
	if value_4 ~= nil then argument_fields.tz = M.json_from_text(value_4) end
	return connection.call("SearchParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.MessagesSummary_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.SendMessageParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SendMessageParams_arguments)
	--: is(callback, Function({ Optional(SendMessageParams_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.body
	if value_1 ~= nil then argument_fields.body = M.json_from_SendMessageParams_body(value_1) end
	return connection.call("SendMessageParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.SendMessageParams_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.GetAllTags(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetAllTags_arguments)
	--: is(callback, Function({ Optional(List(String)), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	return connection.call("GetAllTags", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_of_text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.SetTagsParams(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SetTagsParams_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.body
	if value_1 ~= nil then argument_fields.body = M.json_from_SetTagsParams_body(value_1) end
	return connection.call("SetTagsParams", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
