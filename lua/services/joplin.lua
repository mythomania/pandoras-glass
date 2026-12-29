-- From joplin.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: List_events_takes = { cursor = Optional(String) }
--: Event = { created_time = Optional(Number), id = Optional(Number), item_id = Optional(String), item_type = Optional(Number), type = Optional(Number) }
--: List_events_gives = { cursor = String, has_more = Boolean, items = List(Event) }
--: List_folders_takes = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Folder = { deleted_time = Optional(Number), id = Optional(String), parent_id = Optional(String), title = Optional(String) }
--: List_folders_gives = { has_more = Boolean, items = List(Folder) }
--: Add_folder_body = { parent_id = Optional(String), title = String }
--: Add_folder_takes = { body = Add_folder_body }
--: List_notes_takes = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String), include_deleted = Optional(String), include_conflicts = Optional(String) }
--: Note = { author = Optional(String), body = Optional(String), deleted_time = Optional(Number), encryption_applied = Optional(Number), id = Optional(String), is_conflict = Optional(Number), is_todo = Optional(Number), markup_language = Optional(Number), parent_id = Optional(String), source_url = Optional(String), title = Optional(String), todo_completed = Optional(Number), todo_due = Optional(Number), updated_time = Optional(Number) }
--: List_notes_gives = { has_more = Boolean, items = List(Note) }
--: NoteChange = { author = Optional(String), body = Optional(String), deleted_time = Optional(Number), id = Optional(String), is_todo = Optional(Number), parent_id = Optional(String), source_url = Optional(String), title = Optional(String), todo_completed = Optional(Number), todo_due = Optional(Number) }
--: Add_note_takes = { body = NoteChange }
--: Remove_note_takes = { id = String }
--: Get_note_takes = { id = String, fields = Optional(String) }
--: Change_note_takes = { id = String, body = NoteChange }
--: List_tags_of_note_takes = { id = String, fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Tag = { id = Optional(String), title = Optional(String) }
--: List_tags_of_note_gives = { has_more = Boolean, items = List(Tag) }
--: List_resources_takes = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: Resource = { file_extension = Optional(String), filename = Optional(String), id = Optional(String), size = Optional(Number), title = Optional(String) }
--: List_resources_gives = { has_more = Boolean, items = List(Resource) }
--: Add_resource_body = { data = String, props = String }
--: Add_resource_takes = { body = Add_resource_body }
--: Get_file_of_resource_takes = { id = String }
--: List_tags_takes = { fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: List_tags_gives = { has_more = Boolean, items = List(Tag) }
--: Add_tag_body = { title = String }
--: Add_tag_takes = { body = Add_tag_body }
--: List_notes_with_tag_takes = { id = String, fields = Optional(String), page = Optional(Number), limit = Optional(Number), order_by = Optional(String) }
--: List_notes_with_tag_gives = { has_more = Boolean, items = List(Note) }
--: Put_tag_on_note_body = { id = String }
--: Put_tag_on_note_takes = { id = String, body = Put_tag_on_note_body }
--: Take_tag_off_note_takes = { id = String, note_id = String }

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

function M.write_Event(value)
	--: is(value, Event)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.created_time
	if v1 ~= nil then fields.created_time = M.write_number(v1) end
	local v2 = value.id
	if v2 ~= nil then fields.id = M.write_number(v2) end
	local v3 = value.item_id
	if v3 ~= nil then fields.item_id = M.write_text(v3) end
	local v4 = value.item_type
	if v4 ~= nil then fields.item_type = M.write_number(v4) end
	local v5 = value.type
	if v5 ~= nil then fields.type = M.write_number(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Event, { Event }, { Json })
function M.read_Event(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.created_time)
	if v1 == nil and M.is_something(fields.created_time) then return nil end
	local v2 = M.read_number(fields.id)
	if v2 == nil and M.is_something(fields.id) then return nil end
	local v3 = M.read_text(fields.item_id)
	if v3 == nil and M.is_something(fields.item_id) then return nil end
	local v4 = M.read_number(fields.item_type)
	if v4 == nil and M.is_something(fields.item_type) then return nil end
	local v5 = M.read_number(fields.type)
	if v5 == nil and M.is_something(fields.type) then return nil end
	return { created_time = v1, id = v2, item_id = v3, item_type = v4, type = v5 }
end
--: is_function(M.read_Event, { Optional(Json) }, { Optional(Event) })

function M.write_List_of_Event(value)
	--: is(value, List(Event))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Event(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Event, { List(Event) }, { Json })
function M.read_List_of_Event(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Event))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Event(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Event, { Optional(Json) }, { Optional(List(Event)) })

function M.write_List_events_gives(value)
	--: is(value, List_events_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.cursor = M.write_text(value.cursor)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Event(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_events_gives, { List_events_gives }, { Json })
function M.read_List_events_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.cursor)
	if v1 == nil then return nil end
	local v2 = M.read_boolean(fields.has_more)
	if v2 == nil then return nil end
	local v3 = M.read_List_of_Event(fields.items)
	if v3 == nil then return nil end
	return { cursor = v1, has_more = v2, items = v3 }
end
--: is_function(M.read_List_events_gives, { Optional(Json) }, { Optional(List_events_gives) })

function M.write_Folder(value)
	--: is(value, Folder)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.deleted_time
	if v1 ~= nil then fields.deleted_time = M.write_number(v1) end
	local v2 = value.id
	if v2 ~= nil then fields.id = M.write_text(v2) end
	local v3 = value.parent_id
	if v3 ~= nil then fields.parent_id = M.write_text(v3) end
	local v4 = value.title
	if v4 ~= nil then fields.title = M.write_text(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Folder, { Folder }, { Json })
function M.read_Folder(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.deleted_time)
	if v1 == nil and M.is_something(fields.deleted_time) then return nil end
	local v2 = M.read_text(fields.id)
	if v2 == nil and M.is_something(fields.id) then return nil end
	local v3 = M.read_text(fields.parent_id)
	if v3 == nil and M.is_something(fields.parent_id) then return nil end
	local v4 = M.read_text(fields.title)
	if v4 == nil and M.is_something(fields.title) then return nil end
	return { deleted_time = v1, id = v2, parent_id = v3, title = v4 }
end
--: is_function(M.read_Folder, { Optional(Json) }, { Optional(Folder) })

function M.write_List_of_Folder(value)
	--: is(value, List(Folder))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Folder(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Folder, { List(Folder) }, { Json })
function M.read_List_of_Folder(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Folder))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Folder(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Folder, { Optional(Json) }, { Optional(List(Folder)) })

function M.write_List_folders_gives(value)
	--: is(value, List_folders_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Folder(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_folders_gives, { List_folders_gives }, { Json })
function M.read_List_folders_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Folder(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_folders_gives, { Optional(Json) }, { Optional(List_folders_gives) })

function M.write_Add_folder_body(value)
	--: is(value, Add_folder_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.parent_id
	if v1 ~= nil then fields.parent_id = M.write_text(v1) end
	fields.title = M.write_text(value.title)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Add_folder_body, { Add_folder_body }, { Json })
function M.read_Add_folder_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.parent_id)
	if v1 == nil and M.is_something(fields.parent_id) then return nil end
	local v2 = M.read_text(fields.title)
	if v2 == nil then return nil end
	return { parent_id = v1, title = v2 }
end
--: is_function(M.read_Add_folder_body, { Optional(Json) }, { Optional(Add_folder_body) })

function M.write_Note(value)
	--: is(value, Note)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.author
	if v1 ~= nil then fields.author = M.write_text(v1) end
	local v2 = value.body
	if v2 ~= nil then fields.body = M.write_text(v2) end
	local v3 = value.deleted_time
	if v3 ~= nil then fields.deleted_time = M.write_number(v3) end
	local v4 = value.encryption_applied
	if v4 ~= nil then fields.encryption_applied = M.write_number(v4) end
	local v5 = value.id
	if v5 ~= nil then fields.id = M.write_text(v5) end
	local v6 = value.is_conflict
	if v6 ~= nil then fields.is_conflict = M.write_number(v6) end
	local v7 = value.is_todo
	if v7 ~= nil then fields.is_todo = M.write_number(v7) end
	local v8 = value.markup_language
	if v8 ~= nil then fields.markup_language = M.write_number(v8) end
	local v9 = value.parent_id
	if v9 ~= nil then fields.parent_id = M.write_text(v9) end
	local v10 = value.source_url
	if v10 ~= nil then fields.source_url = M.write_text(v10) end
	local v11 = value.title
	if v11 ~= nil then fields.title = M.write_text(v11) end
	local v12 = value.todo_completed
	if v12 ~= nil then fields.todo_completed = M.write_number(v12) end
	local v13 = value.todo_due
	if v13 ~= nil then fields.todo_due = M.write_number(v13) end
	local v14 = value.updated_time
	if v14 ~= nil then fields.updated_time = M.write_number(v14) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Note, { Note }, { Json })
function M.read_Note(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.author)
	if v1 == nil and M.is_something(fields.author) then return nil end
	local v2 = M.read_text(fields.body)
	if v2 == nil and M.is_something(fields.body) then return nil end
	local v3 = M.read_number(fields.deleted_time)
	if v3 == nil and M.is_something(fields.deleted_time) then return nil end
	local v4 = M.read_number(fields.encryption_applied)
	if v4 == nil and M.is_something(fields.encryption_applied) then return nil end
	local v5 = M.read_text(fields.id)
	if v5 == nil and M.is_something(fields.id) then return nil end
	local v6 = M.read_number(fields.is_conflict)
	if v6 == nil and M.is_something(fields.is_conflict) then return nil end
	local v7 = M.read_number(fields.is_todo)
	if v7 == nil and M.is_something(fields.is_todo) then return nil end
	local v8 = M.read_number(fields.markup_language)
	if v8 == nil and M.is_something(fields.markup_language) then return nil end
	local v9 = M.read_text(fields.parent_id)
	if v9 == nil and M.is_something(fields.parent_id) then return nil end
	local v10 = M.read_text(fields.source_url)
	if v10 == nil and M.is_something(fields.source_url) then return nil end
	local v11 = M.read_text(fields.title)
	if v11 == nil and M.is_something(fields.title) then return nil end
	local v12 = M.read_number(fields.todo_completed)
	if v12 == nil and M.is_something(fields.todo_completed) then return nil end
	local v13 = M.read_number(fields.todo_due)
	if v13 == nil and M.is_something(fields.todo_due) then return nil end
	local v14 = M.read_number(fields.updated_time)
	if v14 == nil and M.is_something(fields.updated_time) then return nil end
	return { author = v1, body = v2, deleted_time = v3, encryption_applied = v4, id = v5, is_conflict = v6, is_todo = v7, markup_language = v8, parent_id = v9, source_url = v10, title = v11, todo_completed = v12, todo_due = v13, updated_time = v14 }
end
--: is_function(M.read_Note, { Optional(Json) }, { Optional(Note) })

function M.write_List_of_Note(value)
	--: is(value, List(Note))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Note(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Note, { List(Note) }, { Json })
function M.read_List_of_Note(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Note))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Note(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Note, { Optional(Json) }, { Optional(List(Note)) })

function M.write_List_notes_gives(value)
	--: is(value, List_notes_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Note(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_notes_gives, { List_notes_gives }, { Json })
function M.read_List_notes_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Note(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_notes_gives, { Optional(Json) }, { Optional(List_notes_gives) })

function M.write_NoteChange(value)
	--: is(value, NoteChange)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.author
	if v1 ~= nil then fields.author = M.write_text(v1) end
	local v2 = value.body
	if v2 ~= nil then fields.body = M.write_text(v2) end
	local v3 = value.deleted_time
	if v3 ~= nil then fields.deleted_time = M.write_number(v3) end
	local v4 = value.id
	if v4 ~= nil then fields.id = M.write_text(v4) end
	local v5 = value.is_todo
	if v5 ~= nil then fields.is_todo = M.write_number(v5) end
	local v6 = value.parent_id
	if v6 ~= nil then fields.parent_id = M.write_text(v6) end
	local v7 = value.source_url
	if v7 ~= nil then fields.source_url = M.write_text(v7) end
	local v8 = value.title
	if v8 ~= nil then fields.title = M.write_text(v8) end
	local v9 = value.todo_completed
	if v9 ~= nil then fields.todo_completed = M.write_number(v9) end
	local v10 = value.todo_due
	if v10 ~= nil then fields.todo_due = M.write_number(v10) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_NoteChange, { NoteChange }, { Json })
function M.read_NoteChange(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.author)
	if v1 == nil and M.is_something(fields.author) then return nil end
	local v2 = M.read_text(fields.body)
	if v2 == nil and M.is_something(fields.body) then return nil end
	local v3 = M.read_number(fields.deleted_time)
	if v3 == nil and M.is_something(fields.deleted_time) then return nil end
	local v4 = M.read_text(fields.id)
	if v4 == nil and M.is_something(fields.id) then return nil end
	local v5 = M.read_number(fields.is_todo)
	if v5 == nil and M.is_something(fields.is_todo) then return nil end
	local v6 = M.read_text(fields.parent_id)
	if v6 == nil and M.is_something(fields.parent_id) then return nil end
	local v7 = M.read_text(fields.source_url)
	if v7 == nil and M.is_something(fields.source_url) then return nil end
	local v8 = M.read_text(fields.title)
	if v8 == nil and M.is_something(fields.title) then return nil end
	local v9 = M.read_number(fields.todo_completed)
	if v9 == nil and M.is_something(fields.todo_completed) then return nil end
	local v10 = M.read_number(fields.todo_due)
	if v10 == nil and M.is_something(fields.todo_due) then return nil end
	return { author = v1, body = v2, deleted_time = v3, id = v4, is_todo = v5, parent_id = v6, source_url = v7, title = v8, todo_completed = v9, todo_due = v10 }
end
--: is_function(M.read_NoteChange, { Optional(Json) }, { Optional(NoteChange) })

function M.write_Tag(value)
	--: is(value, Tag)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.id
	if v1 ~= nil then fields.id = M.write_text(v1) end
	local v2 = value.title
	if v2 ~= nil then fields.title = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Tag, { Tag }, { Json })
function M.read_Tag(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil and M.is_something(fields.id) then return nil end
	local v2 = M.read_text(fields.title)
	if v2 == nil and M.is_something(fields.title) then return nil end
	return { id = v1, title = v2 }
end
--: is_function(M.read_Tag, { Optional(Json) }, { Optional(Tag) })

function M.write_List_of_Tag(value)
	--: is(value, List(Tag))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Tag(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Tag, { List(Tag) }, { Json })
function M.read_List_of_Tag(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Tag))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Tag(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Tag, { Optional(Json) }, { Optional(List(Tag)) })

function M.write_List_tags_of_note_gives(value)
	--: is(value, List_tags_of_note_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Tag(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_tags_of_note_gives, { List_tags_of_note_gives }, { Json })
function M.read_List_tags_of_note_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Tag(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_tags_of_note_gives, { Optional(Json) }, { Optional(List_tags_of_note_gives) })

function M.write_Resource(value)
	--: is(value, Resource)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.file_extension
	if v1 ~= nil then fields.file_extension = M.write_text(v1) end
	local v2 = value.filename
	if v2 ~= nil then fields.filename = M.write_text(v2) end
	local v3 = value.id
	if v3 ~= nil then fields.id = M.write_text(v3) end
	local v4 = value.size
	if v4 ~= nil then fields.size = M.write_number(v4) end
	local v5 = value.title
	if v5 ~= nil then fields.title = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Resource, { Resource }, { Json })
function M.read_Resource(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.file_extension)
	if v1 == nil and M.is_something(fields.file_extension) then return nil end
	local v2 = M.read_text(fields.filename)
	if v2 == nil and M.is_something(fields.filename) then return nil end
	local v3 = M.read_text(fields.id)
	if v3 == nil and M.is_something(fields.id) then return nil end
	local v4 = M.read_number(fields.size)
	if v4 == nil and M.is_something(fields.size) then return nil end
	local v5 = M.read_text(fields.title)
	if v5 == nil and M.is_something(fields.title) then return nil end
	return { file_extension = v1, filename = v2, id = v3, size = v4, title = v5 }
end
--: is_function(M.read_Resource, { Optional(Json) }, { Optional(Resource) })

function M.write_List_of_Resource(value)
	--: is(value, List(Resource))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Resource(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Resource, { List(Resource) }, { Json })
function M.read_List_of_Resource(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Resource))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Resource(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Resource, { Optional(Json) }, { Optional(List(Resource)) })

function M.write_List_resources_gives(value)
	--: is(value, List_resources_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Resource(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_resources_gives, { List_resources_gives }, { Json })
function M.read_List_resources_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Resource(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_resources_gives, { Optional(Json) }, { Optional(List_resources_gives) })

function M.write_Add_resource_body(value)
	--: is(value, Add_resource_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.data = M.write_text(value.data)
	fields.props = M.write_text(value.props)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Add_resource_body, { Add_resource_body }, { Json })
function M.read_Add_resource_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.data)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.props)
	if v2 == nil then return nil end
	return { data = v1, props = v2 }
end
--: is_function(M.read_Add_resource_body, { Optional(Json) }, { Optional(Add_resource_body) })

function M.write_List_tags_gives(value)
	--: is(value, List_tags_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Tag(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_tags_gives, { List_tags_gives }, { Json })
function M.read_List_tags_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Tag(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_tags_gives, { Optional(Json) }, { Optional(List_tags_gives) })

function M.write_Add_tag_body(value)
	--: is(value, Add_tag_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.title = M.write_text(value.title)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Add_tag_body, { Add_tag_body }, { Json })
function M.read_Add_tag_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.title)
	if v1 == nil then return nil end
	return { title = v1 }
end
--: is_function(M.read_Add_tag_body, { Optional(Json) }, { Optional(Add_tag_body) })

function M.write_List_notes_with_tag_gives(value)
	--: is(value, List_notes_with_tag_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.has_more = M.write_boolean(value.has_more)
	fields.items = M.write_List_of_Note(value.items)
	return { is = "object", fields = fields }
end
--: is_function(M.write_List_notes_with_tag_gives, { List_notes_with_tag_gives }, { Json })
function M.read_List_notes_with_tag_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_boolean(fields.has_more)
	if v1 == nil then return nil end
	local v2 = M.read_List_of_Note(fields.items)
	if v2 == nil then return nil end
	return { has_more = v1, items = v2 }
end
--: is_function(M.read_List_notes_with_tag_gives, { Optional(Json) }, { Optional(List_notes_with_tag_gives) })

function M.write_Put_tag_on_note_body(value)
	--: is(value, Put_tag_on_note_body)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.id = M.write_text(value.id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Put_tag_on_note_body, { Put_tag_on_note_body }, { Json })
function M.read_Put_tag_on_note_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.id)
	if v1 == nil then return nil end
	return { id = v1 }
end
--: is_function(M.read_Put_tag_on_note_body, { Optional(Json) }, { Optional(Put_tag_on_note_body) })

-- Without a cursor: only the one of now. type: 1: added, 2: changed, 3: removed. Only notes are told.
function M.list_events(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_events_takes)
	--: is(done, Function({ Optional(List_events_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.cursor
	if v1 ~= nil then own.cursor = M.write_text(v1) end
	return connection.call("list_events", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_events_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_events, { services.Connection, List_events_takes, Function({ Optional(List_events_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_folders(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_folders_takes)
	--: is(done, Function({ Optional(List_folders_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.fields
	if v1 ~= nil then own.fields = M.write_text(v1) end
	local v2 = arguments.page
	if v2 ~= nil then own.page = M.write_number(v2) end
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_number(v3) end
	local v4 = arguments.order_by
	if v4 ~= nil then own.order_by = M.write_text(v4) end
	return connection.call("list_folders", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_folders_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_folders, { services.Connection, List_folders_takes, Function({ Optional(List_folders_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.add_folder(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Add_folder_takes)
	--: is(done, Function({ Optional(Folder), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_Add_folder_body(arguments.body)
	return connection.call("add_folder", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Folder(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.add_folder, { services.Connection, Add_folder_takes, Function({ Optional(Folder), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_notes(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_notes_takes)
	--: is(done, Function({ Optional(List_notes_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.fields
	if v1 ~= nil then own.fields = M.write_text(v1) end
	local v2 = arguments.page
	if v2 ~= nil then own.page = M.write_number(v2) end
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_number(v3) end
	local v4 = arguments.order_by
	if v4 ~= nil then own.order_by = M.write_text(v4) end
	local v5 = arguments.include_deleted
	if v5 ~= nil then own.include_deleted = M.write_text(v5) end
	local v6 = arguments.include_conflicts
	if v6 ~= nil then own.include_conflicts = M.write_text(v6) end
	return connection.call("list_notes", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_notes_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_notes, { services.Connection, List_notes_takes, Function({ Optional(List_notes_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.add_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Add_note_takes)
	--: is(done, Function({ Optional(Note), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_NoteChange(arguments.body)
	return connection.call("add_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Note(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.add_note, { services.Connection, Add_note_takes, Function({ Optional(Note), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

-- Into the trash.
function M.remove_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Remove_note_takes)
	--: is(done, Function({ Optional(Json), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	return connection.call("remove_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.remove_note, { services.Connection, Remove_note_takes, Function({ Optional(Json), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.get_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_note_takes)
	--: is(done, Function({ Optional(Note), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	local v2 = arguments.fields
	if v2 ~= nil then own.fields = M.write_text(v2) end
	return connection.call("get_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Note(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.get_note, { services.Connection, Get_note_takes, Function({ Optional(Note), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.change_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Change_note_takes)
	--: is(done, Function({ Optional(Note), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	own.body = M.write_NoteChange(arguments.body)
	return connection.call("change_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Note(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.change_note, { services.Connection, Change_note_takes, Function({ Optional(Note), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_tags_of_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_tags_of_note_takes)
	--: is(done, Function({ Optional(List_tags_of_note_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	local v2 = arguments.fields
	if v2 ~= nil then own.fields = M.write_text(v2) end
	local v3 = arguments.page
	if v3 ~= nil then own.page = M.write_number(v3) end
	local v4 = arguments.limit
	if v4 ~= nil then own.limit = M.write_number(v4) end
	local v5 = arguments.order_by
	if v5 ~= nil then own.order_by = M.write_text(v5) end
	return connection.call("list_tags_of_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_tags_of_note_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_tags_of_note, { services.Connection, List_tags_of_note_takes, Function({ Optional(List_tags_of_note_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_resources(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_resources_takes)
	--: is(done, Function({ Optional(List_resources_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.fields
	if v1 ~= nil then own.fields = M.write_text(v1) end
	local v2 = arguments.page
	if v2 ~= nil then own.page = M.write_number(v2) end
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_number(v3) end
	local v4 = arguments.order_by
	if v4 ~= nil then own.order_by = M.write_text(v4) end
	return connection.call("list_resources", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_resources_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_resources, { services.Connection, List_resources_takes, Function({ Optional(List_resources_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.add_resource(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Add_resource_takes)
	--: is(done, Function({ Optional(Resource), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_Add_resource_body(arguments.body)
	return connection.call("add_resource", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Resource(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.add_resource, { services.Connection, Add_resource_takes, Function({ Optional(Resource), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.get_file_of_resource(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Get_file_of_resource_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	return connection.call("get_file_of_resource", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.get_file_of_resource, { services.Connection, Get_file_of_resource_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_tags(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_tags_takes)
	--: is(done, Function({ Optional(List_tags_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.fields
	if v1 ~= nil then own.fields = M.write_text(v1) end
	local v2 = arguments.page
	if v2 ~= nil then own.page = M.write_number(v2) end
	local v3 = arguments.limit
	if v3 ~= nil then own.limit = M.write_number(v3) end
	local v4 = arguments.order_by
	if v4 ~= nil then own.order_by = M.write_text(v4) end
	return connection.call("list_tags", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_tags_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_tags, { services.Connection, List_tags_takes, Function({ Optional(List_tags_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.add_tag(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Add_tag_takes)
	--: is(done, Function({ Optional(Tag), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_Add_tag_body(arguments.body)
	return connection.call("add_tag", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Tag(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.add_tag, { services.Connection, Add_tag_takes, Function({ Optional(Tag), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.list_notes_with_tag(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, List_notes_with_tag_takes)
	--: is(done, Function({ Optional(List_notes_with_tag_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	local v2 = arguments.fields
	if v2 ~= nil then own.fields = M.write_text(v2) end
	local v3 = arguments.page
	if v3 ~= nil then own.page = M.write_number(v3) end
	local v4 = arguments.limit
	if v4 ~= nil then own.limit = M.write_number(v4) end
	local v5 = arguments.order_by
	if v5 ~= nil then own.order_by = M.write_text(v5) end
	return connection.call("list_notes_with_tag", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_List_notes_with_tag_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.list_notes_with_tag, { services.Connection, List_notes_with_tag_takes, Function({ Optional(List_notes_with_tag_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.put_tag_on_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Put_tag_on_note_takes)
	--: is(done, Function({ Optional(Json), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	own.body = M.write_Put_tag_on_note_body(arguments.body)
	return connection.call("put_tag_on_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.put_tag_on_note, { services.Connection, Put_tag_on_note_takes, Function({ Optional(Json), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.take_tag_off_note(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Take_tag_off_note_takes)
	--: is(done, Function({ Optional(Json), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.id = M.write_text(arguments.id)
	own.note_id = M.write_text(arguments.note_id)
	return connection.call("take_tag_off_note", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_any(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.take_tag_off_note, { services.Connection, Take_tag_off_note_takes, Function({ Optional(Json), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
