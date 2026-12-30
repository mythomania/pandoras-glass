-- From notion.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: Get_data_source_takes = { data_source_id = String }
--: Get_data_source_gives_properties_value = { id = Optional(String), name = Optional(String), type = String }
--: Get_data_source_gives = { id = Optional(String), properties = Map(String, Get_data_source_gives_properties_value) }
--: List_pages_body = { page_size = Optional(Number), result_type = Optional(String), start_cursor = Optional(String) }
--: List_pages_takes = { data_source_id = String, body = List_pages_body }
--: Page = { id = String, in_trash = Optional(Boolean), last_edited_time = Optional(String), properties = Map(String, Json), url = Optional(String) }
--: List_pages_gives = { has_more = Boolean, next_cursor = Optional(String), results = List(Page) }
--: Add_page_body_parent = { data_source_id = String, type = String }
--: Add_page_body = { markdown = Optional(String), markdown_version = Optional(String), parent = Add_page_body_parent, properties = Map(String, Json) }
--: Add_page_takes = { body = Add_page_body }
--: Get_page_takes = { page_id = String }
--: Change_page_body = { in_trash = Optional(Boolean), properties = Optional(Map(String, Json)) }
--: Change_page_takes = { page_id = String, body = Change_page_body }
--: Get_markdown_takes = { page_id = String, markdown_version = Optional(String) }
--: Markdown = { id = Optional(String), markdown = String, truncated = Boolean, unknown_block_ids = Optional(List(String)) }
--: Change_markdown_body_insert_content_position = { type = String }
--: Change_markdown_body_insert_content = { content = String, position = Optional(Change_markdown_body_insert_content_position) }
--: Replacement = { new_str = String, old_str = String }
--: Change_markdown_body_update_content = { allow_deleting_content = Optional(Boolean), content_updates = List(Replacement) }
--: Change_markdown_body = { insert_content = Optional(Change_markdown_body_insert_content), markdown_version = Optional(String), type = String, update_content = Optional(Change_markdown_body_update_content) }
--: Change_markdown_takes = { page_id = String, body = Change_markdown_body }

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

function M.write_Get_data_source_gives_properties_value(value)
	--: is(value, Get_data_source_gives_properties_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	local v2 = value.name
	if v2 ~= nil then fields.name = M.write_text(v2) end
	fields.type = M.write_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.read_Get_data_source_gives_properties_value(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_data_source_gives_properties_value))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.name)
	if v2 == nil and M.is_something(fields.name) then return nil end
	local v3 = M.read_text(fields.type)
	if v3 == nil then return nil end
	return { id = v1, name = v2, type = v3 }
end

function M.write_Map_of_Get_data_source_gives_properties_value(value)
	--: is(value, Map(String, Get_data_source_gives_properties_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Get_data_source_gives_properties_value(one) end
	return { discriminator = "object", fields = fields }
end
function M.read_Map_of_Get_data_source_gives_properties_value(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Get_data_source_gives_properties_value)))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Get_data_source_gives_properties_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Get_data_source_gives_properties_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end

function M.write_Get_data_source_gives(value)
	--: is(value, Get_data_source_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	fields.properties = M.write_Map_of_Get_data_source_gives_properties_value(value.properties)
	return { discriminator = "object", fields = fields }
end
function M.read_Get_data_source_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_data_source_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_Map_of_Get_data_source_gives_properties_value(fields.properties)
	if v2 == nil then return nil end
	return { id = v1, properties = v2 }
end

function M.write_List_pages_body(value)
	--: is(value, List_pages_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.page_size
	if v1 ~= nil then fields.page_size = M.write_number(v1) end
	local v2 = value.result_type
	if v2 ~= nil then fields.result_type = M.write_text(v2) end
	local v3 = value.start_cursor
	if v3 ~= nil then fields.start_cursor = M.write_text(v3) end
	return { discriminator = "object", fields = fields }
end
function M.read_List_pages_body(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_pages_body))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.page_size)
	if v1 == nil and M.is_something(fields.page_size) then return nil end
	local v2 = M.read_text(fields.result_type)
	if v2 == nil and M.is_something(fields.result_type) then return nil end
	local v3 = M.read_text(fields.start_cursor)
	if v3 == nil and M.is_something(fields.start_cursor) then return nil end
	return { page_size = v1, result_type = v2, start_cursor = v3 }
end

function M.write_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_any(one) end
	return { discriminator = "object", fields = fields }
end
function M.read_Map_of_any(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Json))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_any(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end

function M.write_Page(value)
	--: is(value, Page)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.write_text(value.id)
	local v2 = value.in_trash
	if v2 ~= nil then fields.in_trash = M.write_boolean(v2) end
	local v3 = value.last_edited_time
	if v3 ~= nil then fields.last_edited_time = M.write_text(v3) end
	fields.properties = M.write_Map_of_any(value.properties)
	local v5 = value.url
	if v5 ~= nil then fields.url = M.write_text(v5) end
	return { discriminator = "object", fields = fields }
end
function M.read_Page(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Page))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil then return nil end
	local v2 = M.read_boolean(fields.in_trash)
	if v2 == nil and M.is_something(fields.in_trash) then return nil end
	local v3 = M.read_text(fields.last_edited_time)
	if v3 == nil and M.is_something(fields.last_edited_time) then return nil end
	local v4 = M.read_Map_of_any(fields.properties)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.url)
	if v5 == nil and M.is_something(fields.url) then return nil end
	return { id = v1, in_trash = v2, last_edited_time = v3, properties = v4, url = v5 }
end

function M.write_List_of_Page(value)
	--: is(value, List(Page))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Page(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Page(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Page)))
	local items, own = schema.items(value), {}
	--: is(own, List(Page))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Page(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_List_pages_gives(value)
	--: is(value, List_pages_gives)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	local v2 = value.next_cursor
	if v2 ~= nil then fields.next_cursor = M.write_text(v2) end
	fields.results = M.write_List_of_Page(value.results)
	return { discriminator = "object", fields = fields }
end
function M.read_List_pages_gives(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_pages_gives))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.next_cursor)
	if v2 == nil and M.is_something(fields.next_cursor) then return nil end
	local v3 = M.read_List_of_Page(fields.results)
	if v3 == nil then return nil end
	return { has_more = v1, next_cursor = v2, results = v3 }
end

function M.write_Add_page_body_parent(value)
	--: is(value, Add_page_body_parent)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data_source_id = M.write_text(value.data_source_id)
	fields.type = M.write_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.read_Add_page_body_parent(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_page_body_parent))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.data_source_id)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { data_source_id = v1, type = v2 }
end

function M.write_Add_page_body(value)
	--: is(value, Add_page_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.markdown
	if v1 ~= nil then fields.markdown = M.write_text(v1) end
	local v2 = value.markdown_version
	if v2 ~= nil then fields.markdown_version = M.write_text(v2) end
	fields.parent = M.write_Add_page_body_parent(value.parent)
	fields.properties = M.write_Map_of_any(value.properties)
	return { discriminator = "object", fields = fields }
end
function M.read_Add_page_body(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_page_body))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.markdown)
	if v1 == nil and M.is_something(fields.markdown) then return nil end
	local v2 = M.read_text(fields.markdown_version)
	if v2 == nil and M.is_something(fields.markdown_version) then return nil end
	local v3 = M.read_Add_page_body_parent(fields.parent)
	if v3 == nil then return nil end
	local v4 = M.read_Map_of_any(fields.properties)
	if v4 == nil then return nil end
	return { markdown = v1, markdown_version = v2, parent = v3, properties = v4 }
end

function M.write_Change_page_body(value)
	--: is(value, Change_page_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.in_trash
	if v1 ~= nil then fields.in_trash = M.write_boolean(v1) end
	local v2 = value.properties
	if v2 ~= nil then fields.properties = M.write_Map_of_any(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Change_page_body(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_page_body))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.in_trash)
	if v1 == nil and M.is_something(fields.in_trash) then return nil end
	local v2 = M.read_Map_of_any(fields.properties)
	if v2 == nil and M.is_something(fields.properties) then return nil end
	return { in_trash = v1, properties = v2 }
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

function M.write_Markdown(value)
	--: is(value, Markdown)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	fields.markdown = M.write_text(value.markdown)
	fields.truncated = M.write_boolean(value.truncated)
	local v4 = value.unknown_block_ids
	if v4 ~= nil then fields.unknown_block_ids = M.write_List_of_text(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_Markdown(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Markdown))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.markdown)
	if v2 == nil then return nil end
	local v3 = M.read_boolean(fields.truncated)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_text(fields.unknown_block_ids)
	if v4 == nil and M.is_something(fields.unknown_block_ids) then return nil end
	return { id = v1, markdown = v2, truncated = v3, unknown_block_ids = v4 }
end

function M.write_Change_markdown_body_insert_content_position(value)
	--: is(value, Change_markdown_body_insert_content_position)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.type = M.write_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.read_Change_markdown_body_insert_content_position(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_insert_content_position))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.type)
	if v1 == nil then return nil end
	return { type = v1 }
end

function M.write_Change_markdown_body_insert_content(value)
	--: is(value, Change_markdown_body_insert_content)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_text(value.content)
	local v2 = value.position
	if v2 ~= nil then fields.position = M.write_Change_markdown_body_insert_content_position(v2) end
	return { discriminator = "object", fields = fields }
end
function M.read_Change_markdown_body_insert_content(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_insert_content))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_Change_markdown_body_insert_content_position(fields.position)
	if v2 == nil and M.is_something(fields.position) then return nil end
	return { content = v1, position = v2 }
end

function M.write_Replacement(value)
	--: is(value, Replacement)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.new_str = M.write_text(value.new_str)
	fields.old_str = M.write_text(value.old_str)
	return { discriminator = "object", fields = fields }
end
function M.read_Replacement(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Replacement))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.new_str)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.old_str)
	if v2 == nil then return nil end
	return { new_str = v1, old_str = v2 }
end

function M.write_List_of_Replacement(value)
	--: is(value, List(Replacement))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Replacement(one) end
	return { discriminator = "list", items = items }
end
function M.read_List_of_Replacement(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Replacement)))
	local items, own = schema.items(value), {}
	--: is(own, List(Replacement))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Replacement(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end

function M.write_Change_markdown_body_update_content(value)
	--: is(value, Change_markdown_body_update_content)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.allow_deleting_content
	if v1 ~= nil then fields.allow_deleting_content = M.write_boolean(v1) end
	fields.content_updates = M.write_List_of_Replacement(value.content_updates)
	return { discriminator = "object", fields = fields }
end
function M.read_Change_markdown_body_update_content(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_update_content))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.allow_deleting_content)
	if v1 == nil and M.is_something(fields.allow_deleting_content) then return nil end
	local v2 = M.read_List_of_Replacement(fields.content_updates)
	if v2 == nil then return nil end
	return { allow_deleting_content = v1, content_updates = v2 }
end

function M.write_Change_markdown_body(value)
	--: is(value, Change_markdown_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.insert_content
	if v1 ~= nil then fields.insert_content = M.write_Change_markdown_body_insert_content(v1) end
	local v2 = value.markdown_version
	if v2 ~= nil then fields.markdown_version = M.write_text(v2) end
	fields.type = M.write_text(value.type)
	local v4 = value.update_content
	if v4 ~= nil then fields.update_content = M.write_Change_markdown_body_update_content(v4) end
	return { discriminator = "object", fields = fields }
end
function M.read_Change_markdown_body(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Change_markdown_body_insert_content(fields.insert_content)
	if v1 == nil and M.is_something(fields.insert_content) then return nil end
	local v2 = M.read_text(fields.markdown_version)
	if v2 == nil and M.is_something(fields.markdown_version) then return nil end
	local v3 = M.read_text(fields.type)
	if v3 == nil then return nil end
	local v4 = M.read_Change_markdown_body_update_content(fields.update_content)
	if v4 == nil and M.is_something(fields.update_content) then return nil end
	return { insert_content = v1, markdown_version = v2, type = v3, update_content = v4 }
end

function M.get_data_source(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_data_source_takes)
	--: is(done, Function({ Optional(Get_data_source_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.data_source_id = M.write_text(arguments.data_source_id)
	return connection.call("get_data_source", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Get_data_source_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.list_pages(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_pages_takes)
	--: is(done, Function({ Optional(List_pages_gives), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.data_source_id = M.write_text(arguments.data_source_id)
	own.body = M.write_List_pages_body(arguments.body)
	return connection.call("list_pages", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_List_pages_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.add_page(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Add_page_takes)
	--: is(done, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_Add_page_body(arguments.body)
	return connection.call("add_page", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Page(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.get_page(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_page_takes)
	--: is(done, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.page_id = M.write_text(arguments.page_id)
	return connection.call("get_page", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Page(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.change_page(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Change_page_takes)
	--: is(done, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.page_id = M.write_text(arguments.page_id)
	own.body = M.write_Change_page_body(arguments.body)
	return connection.call("change_page", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Page(outcome.value), outcome) else done(nil, outcome) end
	end })
end

function M.get_markdown(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_markdown_takes)
	--: is(done, Function({ Optional(Markdown), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.page_id = M.write_text(arguments.page_id)
	local v2 = arguments.markdown_version
	if v2 ~= nil then own.markdown_version = M.write_text(v2) end
	return connection.call("get_markdown", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Markdown(outcome.value), outcome) else done(nil, outcome) end
	end })
end

-- type: update_content replaces old_str where that is there exactly once, and fails if it isn't; insert_content: more, before or after what is there.
function M.change_markdown(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Change_markdown_takes)
	--: is(done, Function({ Optional(Markdown), services.CallOutcome }, {}))
	--: is(hearing, Optional(Hearing))
	--: returns(services.Call)
	local own = {}
	--: is(own, services.Arguments)
	own.page_id = M.write_text(arguments.page_id)
	own.body = M.write_Change_markdown_body(arguments.body)
	return connection.call("change_markdown", own, { on_partial_result = hearing and hearing.part, progress = hearing and hearing.progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then done(M.read_Markdown(outcome.value), outcome) else done(nil, outcome) end
	end })
end

return M
