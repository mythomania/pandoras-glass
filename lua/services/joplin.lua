-- From joplin.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: List_events_arguments = { cursor = Optional(String) }
--: Event = { created_time = Optional(Number), id = Optional(Number), item_id = Optional(String), item_type = Optional(Number), type = Optional(Number) }
--: List_events_result = { cursor = String, has_more = Boolean, items = List(Event) }
--: List_folders_arguments = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Folder = { deleted_time = Optional(Number), id = Optional(String), parent_id = Optional(String), title = Optional(String) }
--: List_folders_result = { has_more = Boolean, items = List(Folder) }
--: Add_folder_body = { parent_id = Optional(String), title = String }
--: Add_folder_arguments = { body = Add_folder_body }
--: List_notes_arguments = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String), include_deleted = Optional(String), include_conflicts = Optional(String) }
--: Note = { author = Optional(String), body = Optional(String), deleted_time = Optional(Number), encryption_applied = Optional(Number), id = Optional(String), is_conflict = Optional(Number), is_todo = Optional(Number), markup_language = Optional(Number), parent_id = Optional(String), source_url = Optional(String), title = Optional(String), todo_completed = Optional(Number), todo_due = Optional(Number), updated_time = Optional(Number) }
--: List_notes_result = { has_more = Boolean, items = List(Note) }
--: NoteChange = { author = Optional(String), body = Optional(String), deleted_time = Optional(Number), id = Optional(String), is_todo = Optional(Number), parent_id = Optional(String), source_url = Optional(String), title = Optional(String), todo_completed = Optional(Number), todo_due = Optional(Number) }
--: Add_note_arguments = { body = NoteChange }
--: Remove_note_arguments = { id = String }
--: Get_note_arguments = { id = String, fields = Optional(String) }
--: Change_note_arguments = { id = String, body = NoteChange }
--: List_tags_of_note_arguments = { id = String, fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Tag = { id = Optional(String), title = Optional(String) }
--: List_tags_of_note_result = { has_more = Boolean, items = List(Tag) }
--: List_resources_arguments = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Resource = { file_extension = Optional(String), filename = Optional(String), id = Optional(String), size = Optional(Number), title = Optional(String) }
--: List_resources_result = { has_more = Boolean, items = List(Resource) }
--: Add_resource_body = { data = String, props = String }
--: Add_resource_arguments = { body = Add_resource_body }
--: Get_file_of_resource_arguments = { id = String }
--: List_tags_arguments = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: List_tags_result = { has_more = Boolean, items = List(Tag) }
--: Add_tag_body = { title = String }
--: Add_tag_arguments = { body = Add_tag_body }
--: List_notes_with_tag_arguments = { id = String, fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: List_notes_with_tag_result = { has_more = Boolean, items = List(Note) }
--: Put_tag_on_note_body = { id = String }
--: Put_tag_on_note_arguments = { id = String, body = Put_tag_on_note_body }
--: Take_tag_off_note_arguments = { id = String, note_id = String }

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

function M.json_from_Event(value)
	--: is(value, Event)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.created_time
	if value_1 ~= nil then fields.created_time = M.json_from_number(value_1) end
	local value_2 = value.id
	if value_2 ~= nil then fields.id = M.json_from_number(value_2) end
	local value_3 = value.item_id
	if value_3 ~= nil then fields.item_id = M.json_from_text(value_3) end
	local value_4 = value.item_type
	if value_4 ~= nil then fields.item_type = M.json_from_number(value_4) end
	local value_5 = value.type
	if value_5 ~= nil then fields.type = M.json_from_number(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Event_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Event))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.created_time)
	if value_1 == nil and M.is_not_null(fields.created_time) then return nil end
	local value_2 = M.number_from_json(fields.id)
	if value_2 == nil and M.is_not_null(fields.id) then return nil end
	local value_3 = M.text_from_json(fields.item_id)
	if value_3 == nil and M.is_not_null(fields.item_id) then return nil end
	local value_4 = M.number_from_json(fields.item_type)
	if value_4 == nil and M.is_not_null(fields.item_type) then return nil end
	local value_5 = M.number_from_json(fields.type)
	if value_5 == nil and M.is_not_null(fields.type) then return nil end
	return { created_time = value_1, id = value_2, item_id = value_3, item_type = value_4, type = value_5 }
end

function M.json_from_List_of_Event(value)
	--: is(value, List(Event))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Event(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Event_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Event)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Event))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Event_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_events_result(value)
	--: is(value, List_events_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.cursor = M.json_from_text(value.cursor)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Event(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_events_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_events_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.cursor)
	if value_1 == nil then return nil end
	local value_2 = M.boolean_from_json(fields.has_more)
	if value_2 == nil then return nil end
	local value_3 = M.List_of_Event_from_json(fields.items)
	if value_3 == nil then return nil end
	return { cursor = value_1, has_more = value_2, items = value_3 }
end

function M.json_from_Folder(value)
	--: is(value, Folder)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.deleted_time
	if value_1 ~= nil then fields.deleted_time = M.json_from_number(value_1) end
	local value_2 = value.id
	if value_2 ~= nil then fields.id = M.json_from_text(value_2) end
	local value_3 = value.parent_id
	if value_3 ~= nil then fields.parent_id = M.json_from_text(value_3) end
	local value_4 = value.title
	if value_4 ~= nil then fields.title = M.json_from_text(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Folder_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Folder))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.deleted_time)
	if value_1 == nil and M.is_not_null(fields.deleted_time) then return nil end
	local value_2 = M.text_from_json(fields.id)
	if value_2 == nil and M.is_not_null(fields.id) then return nil end
	local value_3 = M.text_from_json(fields.parent_id)
	if value_3 == nil and M.is_not_null(fields.parent_id) then return nil end
	local value_4 = M.text_from_json(fields.title)
	if value_4 == nil and M.is_not_null(fields.title) then return nil end
	return { deleted_time = value_1, id = value_2, parent_id = value_3, title = value_4 }
end

function M.json_from_List_of_Folder(value)
	--: is(value, List(Folder))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Folder(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Folder_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Folder)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Folder))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Folder_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_folders_result(value)
	--: is(value, List_folders_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Folder(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_folders_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_folders_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Folder_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_Add_folder_body(value)
	--: is(value, Add_folder_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.parent_id
	if value_1 ~= nil then fields.parent_id = M.json_from_text(value_1) end
	fields.title = M.json_from_text(value.title)
	return { discriminator = "object", fields = fields }
end
function M.Add_folder_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_folder_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.parent_id)
	if value_1 == nil and M.is_not_null(fields.parent_id) then return nil end
	local value_2 = M.text_from_json(fields.title)
	if value_2 == nil then return nil end
	return { parent_id = value_1, title = value_2 }
end

function M.json_from_Note(value)
	--: is(value, Note)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.author
	if value_1 ~= nil then fields.author = M.json_from_text(value_1) end
	local value_2 = value.body
	if value_2 ~= nil then fields.body = M.json_from_text(value_2) end
	local value_3 = value.deleted_time
	if value_3 ~= nil then fields.deleted_time = M.json_from_number(value_3) end
	local value_4 = value.encryption_applied
	if value_4 ~= nil then fields.encryption_applied = M.json_from_number(value_4) end
	local value_5 = value.id
	if value_5 ~= nil then fields.id = M.json_from_text(value_5) end
	local value_6 = value.is_conflict
	if value_6 ~= nil then fields.is_conflict = M.json_from_number(value_6) end
	local value_7 = value.is_todo
	if value_7 ~= nil then fields.is_todo = M.json_from_number(value_7) end
	local value_8 = value.markup_language
	if value_8 ~= nil then fields.markup_language = M.json_from_number(value_8) end
	local value_9 = value.parent_id
	if value_9 ~= nil then fields.parent_id = M.json_from_text(value_9) end
	local value_10 = value.source_url
	if value_10 ~= nil then fields.source_url = M.json_from_text(value_10) end
	local value_11 = value.title
	if value_11 ~= nil then fields.title = M.json_from_text(value_11) end
	local value_12 = value.todo_completed
	if value_12 ~= nil then fields.todo_completed = M.json_from_number(value_12) end
	local value_13 = value.todo_due
	if value_13 ~= nil then fields.todo_due = M.json_from_number(value_13) end
	local value_14 = value.updated_time
	if value_14 ~= nil then fields.updated_time = M.json_from_number(value_14) end
	return { discriminator = "object", fields = fields }
end
function M.Note_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Note))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.author)
	if value_1 == nil and M.is_not_null(fields.author) then return nil end
	local value_2 = M.text_from_json(fields.body)
	if value_2 == nil and M.is_not_null(fields.body) then return nil end
	local value_3 = M.number_from_json(fields.deleted_time)
	if value_3 == nil and M.is_not_null(fields.deleted_time) then return nil end
	local value_4 = M.number_from_json(fields.encryption_applied)
	if value_4 == nil and M.is_not_null(fields.encryption_applied) then return nil end
	local value_5 = M.text_from_json(fields.id)
	if value_5 == nil and M.is_not_null(fields.id) then return nil end
	local value_6 = M.number_from_json(fields.is_conflict)
	if value_6 == nil and M.is_not_null(fields.is_conflict) then return nil end
	local value_7 = M.number_from_json(fields.is_todo)
	if value_7 == nil and M.is_not_null(fields.is_todo) then return nil end
	local value_8 = M.number_from_json(fields.markup_language)
	if value_8 == nil and M.is_not_null(fields.markup_language) then return nil end
	local value_9 = M.text_from_json(fields.parent_id)
	if value_9 == nil and M.is_not_null(fields.parent_id) then return nil end
	local value_10 = M.text_from_json(fields.source_url)
	if value_10 == nil and M.is_not_null(fields.source_url) then return nil end
	local value_11 = M.text_from_json(fields.title)
	if value_11 == nil and M.is_not_null(fields.title) then return nil end
	local value_12 = M.number_from_json(fields.todo_completed)
	if value_12 == nil and M.is_not_null(fields.todo_completed) then return nil end
	local value_13 = M.number_from_json(fields.todo_due)
	if value_13 == nil and M.is_not_null(fields.todo_due) then return nil end
	local value_14 = M.number_from_json(fields.updated_time)
	if value_14 == nil and M.is_not_null(fields.updated_time) then return nil end
	return { author = value_1, body = value_2, deleted_time = value_3, encryption_applied = value_4, id = value_5, is_conflict = value_6, is_todo = value_7, markup_language = value_8, parent_id = value_9, source_url = value_10, title = value_11, todo_completed = value_12, todo_due = value_13, updated_time = value_14 }
end

function M.json_from_List_of_Note(value)
	--: is(value, List(Note))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Note(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Note_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Note)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Note))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Note_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_notes_result(value)
	--: is(value, List_notes_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Note(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_notes_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_notes_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Note_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_NoteChange(value)
	--: is(value, NoteChange)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.author
	if value_1 ~= nil then fields.author = M.json_from_text(value_1) end
	local value_2 = value.body
	if value_2 ~= nil then fields.body = M.json_from_text(value_2) end
	local value_3 = value.deleted_time
	if value_3 ~= nil then fields.deleted_time = M.json_from_number(value_3) end
	local value_4 = value.id
	if value_4 ~= nil then fields.id = M.json_from_text(value_4) end
	local value_5 = value.is_todo
	if value_5 ~= nil then fields.is_todo = M.json_from_number(value_5) end
	local value_6 = value.parent_id
	if value_6 ~= nil then fields.parent_id = M.json_from_text(value_6) end
	local value_7 = value.source_url
	if value_7 ~= nil then fields.source_url = M.json_from_text(value_7) end
	local value_8 = value.title
	if value_8 ~= nil then fields.title = M.json_from_text(value_8) end
	local value_9 = value.todo_completed
	if value_9 ~= nil then fields.todo_completed = M.json_from_number(value_9) end
	local value_10 = value.todo_due
	if value_10 ~= nil then fields.todo_due = M.json_from_number(value_10) end
	return { discriminator = "object", fields = fields }
end
function M.NoteChange_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(NoteChange))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.author)
	if value_1 == nil and M.is_not_null(fields.author) then return nil end
	local value_2 = M.text_from_json(fields.body)
	if value_2 == nil and M.is_not_null(fields.body) then return nil end
	local value_3 = M.number_from_json(fields.deleted_time)
	if value_3 == nil and M.is_not_null(fields.deleted_time) then return nil end
	local value_4 = M.text_from_json(fields.id)
	if value_4 == nil and M.is_not_null(fields.id) then return nil end
	local value_5 = M.number_from_json(fields.is_todo)
	if value_5 == nil and M.is_not_null(fields.is_todo) then return nil end
	local value_6 = M.text_from_json(fields.parent_id)
	if value_6 == nil and M.is_not_null(fields.parent_id) then return nil end
	local value_7 = M.text_from_json(fields.source_url)
	if value_7 == nil and M.is_not_null(fields.source_url) then return nil end
	local value_8 = M.text_from_json(fields.title)
	if value_8 == nil and M.is_not_null(fields.title) then return nil end
	local value_9 = M.number_from_json(fields.todo_completed)
	if value_9 == nil and M.is_not_null(fields.todo_completed) then return nil end
	local value_10 = M.number_from_json(fields.todo_due)
	if value_10 == nil and M.is_not_null(fields.todo_due) then return nil end
	return { author = value_1, body = value_2, deleted_time = value_3, id = value_4, is_todo = value_5, parent_id = value_6, source_url = value_7, title = value_8, todo_completed = value_9, todo_due = value_10 }
end

function M.json_from_Tag(value)
	--: is(value, Tag)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.id
	if value_1 ~= nil then fields.id = M.json_from_text(value_1) end
	local value_2 = value.title
	if value_2 ~= nil then fields.title = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Tag_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Tag))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil and M.is_not_null(fields.id) then return nil end
	local value_2 = M.text_from_json(fields.title)
	if value_2 == nil and M.is_not_null(fields.title) then return nil end
	return { id = value_1, title = value_2 }
end

function M.json_from_List_of_Tag(value)
	--: is(value, List(Tag))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Tag(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Tag_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Tag)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Tag))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Tag_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_tags_of_note_result(value)
	--: is(value, List_tags_of_note_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Tag(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_tags_of_note_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_tags_of_note_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Tag_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_Resource(value)
	--: is(value, Resource)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.file_extension
	if value_1 ~= nil then fields.file_extension = M.json_from_text(value_1) end
	local value_2 = value.filename
	if value_2 ~= nil then fields.filename = M.json_from_text(value_2) end
	local value_3 = value.id
	if value_3 ~= nil then fields.id = M.json_from_text(value_3) end
	local value_4 = value.size
	if value_4 ~= nil then fields.size = M.json_from_number(value_4) end
	local value_5 = value.title
	if value_5 ~= nil then fields.title = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Resource_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Resource))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.file_extension)
	if value_1 == nil and M.is_not_null(fields.file_extension) then return nil end
	local value_2 = M.text_from_json(fields.filename)
	if value_2 == nil and M.is_not_null(fields.filename) then return nil end
	local value_3 = M.text_from_json(fields.id)
	if value_3 == nil and M.is_not_null(fields.id) then return nil end
	local value_4 = M.number_from_json(fields.size)
	if value_4 == nil and M.is_not_null(fields.size) then return nil end
	local value_5 = M.text_from_json(fields.title)
	if value_5 == nil and M.is_not_null(fields.title) then return nil end
	return { file_extension = value_1, filename = value_2, id = value_3, size = value_4, title = value_5 }
end

function M.json_from_List_of_Resource(value)
	--: is(value, List(Resource))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Resource(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Resource_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Resource)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Resource))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Resource_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_List_resources_result(value)
	--: is(value, List_resources_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Resource(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_resources_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_resources_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Resource_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_Add_resource_body(value)
	--: is(value, Add_resource_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data = M.json_from_text(value.data)
	fields.props = M.json_from_text(value.props)
	return { discriminator = "object", fields = fields }
end
function M.Add_resource_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_resource_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.data)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.props)
	if value_2 == nil then return nil end
	return { data = value_1, props = value_2 }
end

function M.json_from_List_tags_result(value)
	--: is(value, List_tags_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Tag(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_tags_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_tags_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Tag_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_Add_tag_body(value)
	--: is(value, Add_tag_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.title = M.json_from_text(value.title)
	return { discriminator = "object", fields = fields }
end
function M.Add_tag_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Add_tag_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.title)
	if value_1 == nil then return nil end
	return { title = value_1 }
end

function M.json_from_List_notes_with_tag_result(value)
	--: is(value, List_notes_with_tag_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.json_from_boolean(value.has_more)
	fields.items = M.json_from_List_of_Note(value.items)
	return { discriminator = "object", fields = fields }
end
function M.List_notes_with_tag_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List_notes_with_tag_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.boolean_from_json(fields.has_more)
	if value_1 == nil then return nil end
	local value_2 = M.List_of_Note_from_json(fields.items)
	if value_2 == nil then return nil end
	return { has_more = value_1, items = value_2 }
end

function M.json_from_Put_tag_on_note_body(value)
	--: is(value, Put_tag_on_note_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.json_from_text(value.id)
	return { discriminator = "object", fields = fields }
end
function M.Put_tag_on_note_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Put_tag_on_note_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.id)
	if value_1 == nil then return nil end
	return { id = value_1 }
end

-- Without a cursor: only the one of now. type: 1: added, 2: changed, 3: removed. Only notes are told.
function M.list_events(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_events_arguments)
	--: is(callback, Function({ Optional(List_events_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.cursor
	if value_1 ~= nil then argument_fields.cursor = M.json_from_text(value_1) end
	return connection.call("list_events", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_events_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_folders(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_folders_arguments)
	--: is(callback, Function({ Optional(List_folders_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.fields
	if value_1 ~= nil then argument_fields.fields = M.json_from_text(value_1) end
	local value_2 = arguments.page
	if value_2 ~= nil then argument_fields.page = M.json_from_number(value_2) end
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_number(value_3) end
	local value_4 = arguments.order_by
	if value_4 ~= nil then argument_fields.order_by = M.json_from_text(value_4) end
	return connection.call("list_folders", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_folders_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.add_folder(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Add_folder_arguments)
	--: is(callback, Function({ Optional(Folder), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_Add_folder_body(arguments.body)
	return connection.call("add_folder", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Folder_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_notes(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_notes_arguments)
	--: is(callback, Function({ Optional(List_notes_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.fields
	if value_1 ~= nil then argument_fields.fields = M.json_from_text(value_1) end
	local value_2 = arguments.page
	if value_2 ~= nil then argument_fields.page = M.json_from_number(value_2) end
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_number(value_3) end
	local value_4 = arguments.order_by
	if value_4 ~= nil then argument_fields.order_by = M.json_from_text(value_4) end
	local value_5 = arguments.include_deleted
	if value_5 ~= nil then argument_fields.include_deleted = M.json_from_text(value_5) end
	local value_6 = arguments.include_conflicts
	if value_6 ~= nil then argument_fields.include_conflicts = M.json_from_text(value_6) end
	return connection.call("list_notes", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_notes_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.add_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Add_note_arguments)
	--: is(callback, Function({ Optional(Note), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_NoteChange(arguments.body)
	return connection.call("add_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Note_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

-- Into the trash.
function M.remove_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Remove_note_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	return connection.call("remove_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.get_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_note_arguments)
	--: is(callback, Function({ Optional(Note), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	local value_2 = arguments.fields
	if value_2 ~= nil then argument_fields.fields = M.json_from_text(value_2) end
	return connection.call("get_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Note_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.change_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Change_note_arguments)
	--: is(callback, Function({ Optional(Note), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	argument_fields.body = M.json_from_NoteChange(arguments.body)
	return connection.call("change_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Note_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_tags_of_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_tags_of_note_arguments)
	--: is(callback, Function({ Optional(List_tags_of_note_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	local value_2 = arguments.fields
	if value_2 ~= nil then argument_fields.fields = M.json_from_text(value_2) end
	local value_3 = arguments.page
	if value_3 ~= nil then argument_fields.page = M.json_from_number(value_3) end
	local value_4 = arguments.limit
	if value_4 ~= nil then argument_fields.limit = M.json_from_number(value_4) end
	local value_5 = arguments.order_by
	if value_5 ~= nil then argument_fields.order_by = M.json_from_text(value_5) end
	return connection.call("list_tags_of_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_tags_of_note_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_resources(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_resources_arguments)
	--: is(callback, Function({ Optional(List_resources_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.fields
	if value_1 ~= nil then argument_fields.fields = M.json_from_text(value_1) end
	local value_2 = arguments.page
	if value_2 ~= nil then argument_fields.page = M.json_from_number(value_2) end
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_number(value_3) end
	local value_4 = arguments.order_by
	if value_4 ~= nil then argument_fields.order_by = M.json_from_text(value_4) end
	return connection.call("list_resources", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_resources_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.add_resource(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Add_resource_arguments)
	--: is(callback, Function({ Optional(Resource), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_Add_resource_body(arguments.body)
	return connection.call("add_resource", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Resource_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.get_file_of_resource(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Get_file_of_resource_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	return connection.call("get_file_of_resource", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_tags(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_tags_arguments)
	--: is(callback, Function({ Optional(List_tags_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.fields
	if value_1 ~= nil then argument_fields.fields = M.json_from_text(value_1) end
	local value_2 = arguments.page
	if value_2 ~= nil then argument_fields.page = M.json_from_number(value_2) end
	local value_3 = arguments.limit
	if value_3 ~= nil then argument_fields.limit = M.json_from_number(value_3) end
	local value_4 = arguments.order_by
	if value_4 ~= nil then argument_fields.order_by = M.json_from_text(value_4) end
	return connection.call("list_tags", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_tags_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.add_tag(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Add_tag_arguments)
	--: is(callback, Function({ Optional(Tag), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_Add_tag_body(arguments.body)
	return connection.call("add_tag", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Tag_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.list_notes_with_tag(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, List_notes_with_tag_arguments)
	--: is(callback, Function({ Optional(List_notes_with_tag_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	local value_2 = arguments.fields
	if value_2 ~= nil then argument_fields.fields = M.json_from_text(value_2) end
	local value_3 = arguments.page
	if value_3 ~= nil then argument_fields.page = M.json_from_number(value_3) end
	local value_4 = arguments.limit
	if value_4 ~= nil then argument_fields.limit = M.json_from_number(value_4) end
	local value_5 = arguments.order_by
	if value_5 ~= nil then argument_fields.order_by = M.json_from_text(value_5) end
	return connection.call("list_notes_with_tag", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.List_notes_with_tag_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.put_tag_on_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Put_tag_on_note_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	argument_fields.body = M.json_from_Put_tag_on_note_body(arguments.body)
	return connection.call("put_tag_on_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.take_tag_off_note(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Take_tag_off_note_arguments)
	--: is(callback, Function({ Optional(Json), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.id = M.json_from_text(arguments.id)
	argument_fields.note_id = M.json_from_text(arguments.note_id)
	return connection.call("take_tag_off_note", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.any_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
