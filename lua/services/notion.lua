-- From notion.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Get_data_source_arguments = { data_source_id = String }
--: Get_data_source_result_properties_value = { id = Optional(String), name = Optional(String), type = String }
--: Get_data_source_result = { id = Optional(String), properties = Map(String, Get_data_source_result_properties_value) }
--: List_pages_body = { page_size = Optional(Number), result_type = Optional(String), start_cursor = Optional(String) }
--: List_pages_arguments = { data_source_id = String, body = List_pages_body }
--: Page = { id = String, in_trash = Optional(Boolean), last_edited_time = Optional(String), properties = Map(String, Json), url = Optional(String) }
--: List_pages_result = { has_more = Boolean, next_cursor = Optional(String), results = List(Page) }
--: Add_page_body_parent = { data_source_id = String, type = String }
--: Add_page_body = { markdown = Optional(String), markdown_version = Optional(String), parent = Add_page_body_parent, properties = Map(String, Json) }
--: Add_page_arguments = { body = Add_page_body }
--: Get_page_arguments = { page_id = String }
--: Change_page_body = { in_trash = Optional(Boolean), properties = Optional(Map(String, Json)) }
--: Change_page_arguments = { page_id = String, body = Change_page_body }
--: Get_markdown_arguments = { page_id = String, markdown_version = Optional(String) }
--: Markdown = { id = Optional(String), markdown = String, truncated = Boolean, unknown_block_ids = Optional(List(String)) }
--: Change_markdown_body_insert_content_position = { type = String }
--: Change_markdown_body_insert_content = { content = String, position = Optional(Change_markdown_body_insert_content_position) }
--: Replacement = { new_str = String, old_str = String }
--: Change_markdown_body_update_content = { allow_deleting_content = Optional(Boolean), content_updates = List(Replacement) }
--: Change_markdown_body = { insert_content = Optional(Change_markdown_body_insert_content), markdown_version = Optional(String), type = String, update_content = Optional(Change_markdown_body_update_content) }
--: Change_markdown_arguments = { page_id = String, body = Change_markdown_body }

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

function M.json_from_Get_data_source_result_properties_value(value)
	--: is(value, Get_data_source_result_properties_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	local value_2 = value.name
	if value_2 ~= nil then fields.name = M.json_from_text(value_2) end
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Get_data_source_result_properties_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_data_source_result_properties_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.name)
	if value_2 == nil and M.is_not_null(fields.name) then return nil end
	local value_3 = M.text_from_json(fields.type)
	if value_3 == nil then return nil end
	return { id = value_1, name = value_2, type = value_3 }
end

function M.json_from_Map_of_Get_data_source_result_properties_value(value)
	--: is(value, Map(String, Get_data_source_result_properties_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Get_data_source_result_properties_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Get_data_source_result_properties_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Get_data_source_result_properties_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Get_data_source_result_properties_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Get_data_source_result_properties_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Get_data_source_result(value)
	--: is(value, Get_data_source_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	fields.properties = M.json_from_Map_of_Get_data_source_result_properties_value(value.properties)
	return { discriminator = "object", fields = fields }
end
function M.Get_data_source_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Get_data_source_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.Map_of_Get_data_source_result_properties_value_from_json(fields.properties)
	if value_2 == nil then return nil end
	return { id = value_1, properties = value_2 }
end

function M.json_from_List_pages_body(value)
	--: is(value, List_pages_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.page_size
	if value_1 ~= nil then fields.page_size = M.json_from_number(value_1) end
	local value_2 = value.result_type
	if value_2 ~= nil then fields.result_type = M.json_from_text(value_2) end
	local value_3 = value.start_cursor
	if value_3 ~= nil then fields.start_cursor = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.List_pages_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_pages_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.page_size)
	if value_1 == nil and M.is_not_null(fields.page_size) then return nil end
	local value_2 = M.text_from_json(fields.result_type)
	if value_2 == nil and M.is_not_null(fields.result_type) then return nil end
	local value_3 = M.text_from_json(fields.start_cursor)
	if value_3 == nil and M.is_not_null(fields.start_cursor) then return nil end
	return { page_size = value_1, result_type = value_2, start_cursor = value_3 }
end

function M.json_from_Map_of_any(value)
	--: is(value, Map(String, Json))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_any(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Json)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Json))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.any_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Page(value)
	--: is(value, Page)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.json_from_text(value.id)
	local value_2 = value.in_trash
	if value_2 ~= nil then fields.in_trash = M.json_from_boolean(value_2) end
	local value_3 = value.last_edited_time
	if value_3 ~= nil then fields.last_edited_time = M.json_from_text(value_3) end
	fields.properties = M.json_from_Map_of_any(value.properties)
	local value_5 = value.url
	if value_5 ~= nil then fields.url = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Page_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Page))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil then return nil end
	local value_2 = M.boolean_from_json(fields.in_trash)
	if value_2 == nil and M.is_not_null(fields.in_trash) then return nil end
	local value_3 = M.text_from_json(fields.last_edited_time)
	if value_3 == nil and M.is_not_null(fields.last_edited_time) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.properties)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.url)
	if value_5 == nil and M.is_not_null(fields.url) then return nil end
	return { id = value_1, in_trash = value_2, last_edited_time = value_3, properties = value_4, url = value_5 }
end

function M.json_from_List_of_Page(value)
	--: is(value, List(Page))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Page(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Page_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Page)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Page))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Page_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_pages_result(value)
	--: is(value, List_pages_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	local value_2 = value.next_cursor
	if value_2 ~= nil then fields.next_cursor = M.json_from_text(value_2) end
	fields.results = M.json_from_List_of_Page(value.results)
	return { discriminator = "object", fields = fields }
end
function M.List_pages_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_pages_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.next_cursor)
	if value_2 == nil and M.is_not_null(fields.next_cursor) then return nil end
	local value_3 = M.List_of_Page_from_json(fields.results)
	if value_3 == nil then return nil end
	return { has_more = value_1, next_cursor = value_2, results = value_3 }
end

function M.json_from_Add_page_body_parent(value)
	--: is(value, Add_page_body_parent)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data_source_id = M.json_from_text(value.data_source_id)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Add_page_body_parent_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_page_body_parent))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.data_source_id)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { data_source_id = value_1, type = value_2 }
end

function M.json_from_Add_page_body(value)
	--: is(value, Add_page_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.markdown
	if value_1 ~= nil then fields.markdown = M.json_from_text(value_1) end
	local value_2 = value.markdown_version
	if value_2 ~= nil then fields.markdown_version = M.json_from_text(value_2) end
	fields.parent = M.json_from_Add_page_body_parent(value.parent)
	fields.properties = M.json_from_Map_of_any(value.properties)
	return { discriminator = "object", fields = fields }
end
function M.Add_page_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_page_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.markdown)
	if value_1 == nil and M.is_not_null(fields.markdown) then return nil end
	local value_2 = M.text_from_json(fields.markdown_version)
	if value_2 == nil and M.is_not_null(fields.markdown_version) then return nil end
	local value_3 = M.Add_page_body_parent_from_json(fields.parent)
	if value_3 == nil then return nil end
	local value_4 = M.Map_of_any_from_json(fields.properties)
	if value_4 == nil then return nil end
	return { markdown = value_1, markdown_version = value_2, parent = value_3, properties = value_4 }
end

function M.json_from_Change_page_body(value)
	--: is(value, Change_page_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.in_trash
	if value_1 ~= nil then fields.in_trash = M.json_from_boolean(value_1) end
	local value_2 = value.properties
	if value_2 ~= nil then fields.properties = M.json_from_Map_of_any(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Change_page_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_page_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.in_trash)
	if value_1 == nil and M.is_not_null(fields.in_trash) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.properties)
	if value_2 == nil and M.is_not_null(fields.properties) then return nil end
	return { in_trash = value_1, properties = value_2 }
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

function M.json_from_Markdown(value)
	--: is(value, Markdown)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	fields.markdown = M.json_from_text(value.markdown)
	fields.truncated = M.json_from_boolean(value.truncated)
	local value_4 = value.unknown_block_ids
	if value_4 ~= nil then fields.unknown_block_ids = M.json_from_List_of_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Markdown_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Markdown))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.markdown)
	if value_2 == nil then return nil end
	local value_3 = M.boolean_from_json(fields.truncated)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_text_from_json(fields.unknown_block_ids)
	if value_4 == nil and M.is_not_null(fields.unknown_block_ids) then return nil end
	return { id = value_1, markdown = value_2, truncated = value_3, unknown_block_ids = value_4 }
end

function M.json_from_Change_markdown_body_insert_content_position(value)
	--: is(value, Change_markdown_body_insert_content_position)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Change_markdown_body_insert_content_position_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_insert_content_position))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.type)
	if value_1 == nil then return nil end
	return { type = value_1 }
end

function M.json_from_Change_markdown_body_insert_content(value)
	--: is(value, Change_markdown_body_insert_content)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_text(value.content)
	local value_2 = value.position
	if value_2 ~= nil then fields.position = M.json_from_Change_markdown_body_insert_content_position(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Change_markdown_body_insert_content_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_insert_content))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.Change_markdown_body_insert_content_position_from_json(fields.position)
	if value_2 == nil and M.is_not_null(fields.position) then return nil end
	return { content = value_1, position = value_2 }
end

function M.json_from_Replacement(value)
	--: is(value, Replacement)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.new_str = M.json_from_text(value.new_str)
	fields.old_str = M.json_from_text(value.old_str)
	return { discriminator = "object", fields = fields }
end
function M.Replacement_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Replacement))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.new_str)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.old_str)
	if value_2 == nil then return nil end
	return { new_str = value_1, old_str = value_2 }
end

function M.json_from_List_of_Replacement(value)
	--: is(value, List(Replacement))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Replacement(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Replacement_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Replacement)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Replacement))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Replacement_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Change_markdown_body_update_content(value)
	--: is(value, Change_markdown_body_update_content)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.allow_deleting_content
	if value_1 ~= nil then fields.allow_deleting_content = M.json_from_boolean(value_1) end
	fields.content_updates = M.json_from_List_of_Replacement(value.content_updates)
	return { discriminator = "object", fields = fields }
end
function M.Change_markdown_body_update_content_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body_update_content))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.allow_deleting_content)
	if value_1 == nil and M.is_not_null(fields.allow_deleting_content) then return nil end
	local value_2 = M.List_of_Replacement_from_json(fields.content_updates)
	if value_2 == nil then return nil end
	return { allow_deleting_content = value_1, content_updates = value_2 }
end

function M.json_from_Change_markdown_body(value)
	--: is(value, Change_markdown_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.insert_content
	if value_1 ~= nil then fields.insert_content = M.json_from_Change_markdown_body_insert_content(value_1) end
	local value_2 = value.markdown_version
	if value_2 ~= nil then fields.markdown_version = M.json_from_text(value_2) end
	fields.type = M.json_from_text(value.type)
	local value_4 = value.update_content
	if value_4 ~= nil then fields.update_content = M.json_from_Change_markdown_body_update_content(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Change_markdown_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Change_markdown_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Change_markdown_body_insert_content_from_json(fields.insert_content)
	if value_1 == nil and M.is_not_null(fields.insert_content) then return nil end
	local value_2 = M.text_from_json(fields.markdown_version)
	if value_2 == nil and M.is_not_null(fields.markdown_version) then return nil end
	local value_3 = M.text_from_json(fields.type)
	if value_3 == nil then return nil end
	local value_4 = M.Change_markdown_body_update_content_from_json(fields.update_content)
	if value_4 == nil and M.is_not_null(fields.update_content) then return nil end
	return { insert_content = value_1, markdown_version = value_2, type = value_3, update_content = value_4 }
end

function M.get_data_source(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_data_source_arguments)
	--: is(callback, Function({ Optional(Get_data_source_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.data_source_id = M.json_from_text(arguments.data_source_id)
	return connection.call("get_data_source", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Get_data_source_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_pages(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_pages_arguments)
	--: is(callback, Function({ Optional(List_pages_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.data_source_id = M.json_from_text(arguments.data_source_id)
	argument_fields.body = M.json_from_List_pages_body(arguments.body)
	return connection.call("list_pages", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_pages_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.add_page(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Add_page_arguments)
	--: is(callback, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_Add_page_body(arguments.body)
	return connection.call("add_page", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Page_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.get_page(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_page_arguments)
	--: is(callback, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.page_id = M.json_from_text(arguments.page_id)
	return connection.call("get_page", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Page_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.change_page(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Change_page_arguments)
	--: is(callback, Function({ Optional(Page), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.page_id = M.json_from_text(arguments.page_id)
	argument_fields.body = M.json_from_Change_page_body(arguments.body)
	return connection.call("change_page", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Page_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.get_markdown(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_markdown_arguments)
	--: is(callback, Function({ Optional(Markdown), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.page_id = M.json_from_text(arguments.page_id)
	local value_2 = arguments.markdown_version
	if value_2 ~= nil then argument_fields.markdown_version = M.json_from_text(value_2) end
	return connection.call("get_markdown", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Markdown_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- type: update_content replaces old_str where that is there exactly once, and fails if it isn't; insert_content: more, before or after what is there.
function M.change_markdown(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Change_markdown_arguments)
	--: is(callback, Function({ Optional(Markdown), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.page_id = M.json_from_text(arguments.page_id)
	argument_fields.body = M.json_from_Change_markdown_body(arguments.body)
	return connection.call("change_markdown", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Markdown_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
