-- From matrix.json. Made by lua/net/from_specifications/module.lua: don't change it here.
local json = require("web.json")
local schema = require("net.schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: Hearing = { part = Optional(Function({ Json }, {})), progress = Optional(Function({ Number, Optional(Number) }, {})) }
--: GetContentAuthed_takes = { serverName = String, mediaId = String, timeout_ms = Optional(Number) }
--: GetRelatingEventsWithRelType_takes = { roomId = String, eventId = String, relType = String, from = Optional(String), to = Optional(String), limit = Optional(Number), dir = Optional(OneOf("b", "f")), recurse = Optional(Boolean) }
--: GetRelatingEventsWithRelType_gives_chunk_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRelatingEventsWithRelType_gives_chunk_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRelatingEventsWithRelType_gives_chunk_item_unsigned), room_id = String }
--: GetRelatingEventsWithRelType_gives = { next_batch = Optional(String), prev_batch = Optional(String), recursion_depth = Optional(Number), chunk = List(GetRelatingEventsWithRelType_gives_chunk_item) }
--: CreateRoom_body_initial_state_item = { content = Map(String, Json), state_key = Optional(String), type = String }
--: CreateRoom_body_invite_3pid_item = { address = String, id_access_token = String, id_server = String, medium = String }
--: CreateRoom_body = { creation_content = Optional(Map(String, Json)), initial_state = Optional(List(CreateRoom_body_initial_state_item)), invite = Optional(List(String)), invite_3pid = Optional(List(CreateRoom_body_invite_3pid_item)), is_direct = Optional(Boolean), name = Optional(String), power_level_content_override = Optional(Map(String, Json)), preset = Optional(String), room_alias_name = Optional(String), room_version = Optional(String), topic = Optional(String), visibility = Optional(String) }
--: CreateRoom_takes = { body = CreateRoom_body }
--: CreateRoom_gives = { room_id = String }
--: JoinRoom_body_third_party_signed = { mxid = String, sender = String, signatures = Map(String, Map(String, String)), token = String }
--: JoinRoom_body = { reason = Optional(String), third_party_signed = Optional(JoinRoom_body_third_party_signed) }
--: JoinRoom_takes = { roomIdOrAlias = String, server_name = Optional(List(String)), body = JoinRoom_body }
--: JoinRoom_gives = { room_id = String }
--: Register_body_auth = { session = Optional(String), type = Optional(String) }
--: Register_body = { auth = Optional(Register_body_auth), device_id = Optional(String), inhibit_login = Optional(Boolean), initial_device_display_name = Optional(String), password = Optional(String), refresh_token = Optional(Boolean), username = Optional(String) }
--: Register_takes = { kind = Optional(OneOf("guest", "user")), body = Register_body }
--: Register_gives = { access_token = Optional(String), device_id = Optional(String), expires_in_ms = Optional(Number), home_server = Optional(String), refresh_token = Optional(String), user_id = String }
--: GetOneRoomEvent_takes = { roomId = String, eventId = String }
--: GetOneRoomEvent_gives_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetOneRoomEvent_gives = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetOneRoomEvent_gives_unsigned), room_id = String }
--: GetJoinedMembersByRoom_takes = { roomId = String }
--: GetJoinedMembersByRoom_gives_joined_value = { avatar_url = Optional(String), display_name = Optional(String) }
--: GetJoinedMembersByRoom_gives = { joined = Optional(Map(String, GetJoinedMembersByRoom_gives_joined_value)) }
--: GetRoomEvents_takes = { roomId = String, from = Optional(String), to = Optional(String), dir = OneOf("b", "f"), limit = Optional(Number), filter = Optional(String) }
--: GetRoomEvents_gives_chunk_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRoomEvents_gives_chunk_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRoomEvents_gives_chunk_item_unsigned), room_id = String }
--: GetRoomEvents_gives_state_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRoomEvents_gives_state_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRoomEvents_gives_state_item_unsigned), room_id = String }
--: GetRoomEvents_gives = { chunk = List(GetRoomEvents_gives_chunk_item), ["end"] = Optional(String), start = String, state = Optional(List(GetRoomEvents_gives_state_item)) }
--: RedactEvent_body = { reason = Optional(String) }
--: RedactEvent_takes = { roomId = String, eventId = String, txnId = String, body = RedactEvent_body }
--: RedactEvent_gives = { event_id = Optional(String) }
--: SendMessage_takes = { roomId = String, eventType = String, txnId = String, body = Map(String, Json) }
--: SendMessage_gives = { event_id = String }
--: Sync_takes = { filter = Optional(String), since = Optional(String), full_state = Optional(Boolean), set_presence = Optional(OneOf("offline", "online", "unavailable")), timeout = Optional(Number) }
--: Sync_gives_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_gives_account_data = { events = Optional(List(Sync_gives_account_data_events_item)) }
--: Sync_gives_presence_events_item = { content = Map(String, Json), type = String }
--: Sync_gives_presence = { events = Optional(List(Sync_gives_presence_events_item)) }
--: Sync_gives_rooms_invite_value_invite_state_events_item = { content = Map(String, Json), sender = String, state_key = String, type = String }
--: Sync_gives_rooms_invite_value_invite_state = { events = Optional(List(Sync_gives_rooms_invite_value_invite_state_events_item)) }
--: Sync_gives_rooms_invite_value = { invite_state = Optional(Sync_gives_rooms_invite_value_invite_state) }
--: Sync_gives_rooms_join_value_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_gives_rooms_join_value_account_data = { events = Optional(List(Sync_gives_rooms_join_value_account_data_events_item)) }
--: Sync_gives_rooms_join_value_ephemeral_events_item = { content = Map(String, Json), type = String }
--: Sync_gives_rooms_join_value_ephemeral = { events = Optional(List(Sync_gives_rooms_join_value_ephemeral_events_item)) }
--: Sync_gives_rooms_join_value_state_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_gives_rooms_join_value_state_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_gives_rooms_join_value_state_events_item_unsigned) }
--: Sync_gives_rooms_join_value_state = { events = Optional(List(Sync_gives_rooms_join_value_state_events_item)) }
--: Sync_gives_rooms_join_value_summary = { ["m.heroes"] = Optional(List(String)), ["m.invited_member_count"] = Optional(Number), ["m.joined_member_count"] = Optional(Number) }
--: Sync_gives_rooms_join_value_timeline_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_gives_rooms_join_value_timeline_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_gives_rooms_join_value_timeline_events_item_unsigned) }
--: Sync_gives_rooms_join_value_timeline = { events = List(Sync_gives_rooms_join_value_timeline_events_item), limited = Optional(Boolean), prev_batch = Optional(String) }
--: Sync_gives_rooms_join_value_unread_notifications = { highlight_count = Optional(Number), notification_count = Optional(Number) }
--: Sync_gives_rooms_join_value_unread_thread_notifications_value = { highlight_count = Optional(Number), notification_count = Optional(Number) }
--: Sync_gives_rooms_join_value = { account_data = Optional(Sync_gives_rooms_join_value_account_data), ephemeral = Optional(Sync_gives_rooms_join_value_ephemeral), state = Optional(Sync_gives_rooms_join_value_state), summary = Optional(Sync_gives_rooms_join_value_summary), timeline = Optional(Sync_gives_rooms_join_value_timeline), unread_notifications = Optional(Sync_gives_rooms_join_value_unread_notifications), unread_thread_notifications = Optional(Map(String, Sync_gives_rooms_join_value_unread_thread_notifications_value)) }
--: Sync_gives_rooms_knock_value_knock_state_events_item = { content = Map(String, Json), sender = String, state_key = String, type = String }
--: Sync_gives_rooms_knock_value_knock_state = { events = Optional(List(Sync_gives_rooms_knock_value_knock_state_events_item)) }
--: Sync_gives_rooms_knock_value = { knock_state = Optional(Sync_gives_rooms_knock_value_knock_state) }
--: Sync_gives_rooms_leave_value_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_gives_rooms_leave_value_account_data = { events = Optional(List(Sync_gives_rooms_leave_value_account_data_events_item)) }
--: Sync_gives_rooms_leave_value_state_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_gives_rooms_leave_value_state_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_gives_rooms_leave_value_state_events_item_unsigned) }
--: Sync_gives_rooms_leave_value_state = { events = Optional(List(Sync_gives_rooms_leave_value_state_events_item)) }
--: Sync_gives_rooms_leave_value_timeline_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_gives_rooms_leave_value_timeline_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_gives_rooms_leave_value_timeline_events_item_unsigned) }
--: Sync_gives_rooms_leave_value_timeline = { events = List(Sync_gives_rooms_leave_value_timeline_events_item), limited = Optional(Boolean), prev_batch = Optional(String) }
--: Sync_gives_rooms_leave_value = { account_data = Optional(Sync_gives_rooms_leave_value_account_data), state = Optional(Sync_gives_rooms_leave_value_state), timeline = Optional(Sync_gives_rooms_leave_value_timeline) }
--: Sync_gives_rooms = { invite = Optional(Map(String, Sync_gives_rooms_invite_value)), join = Optional(Map(String, Sync_gives_rooms_join_value)), knock = Optional(Map(String, Sync_gives_rooms_knock_value)), leave = Optional(Map(String, Sync_gives_rooms_leave_value)) }
--: Sync_gives = { account_data = Optional(Sync_gives_account_data), device_lists = Optional(Map(String, Json)), device_one_time_keys_count = Optional(Map(String, Number)), next_batch = String, presence = Optional(Sync_gives_presence), rooms = Optional(Sync_gives_rooms), to_device = Optional(Map(String, Json)) }
--: UploadContent_takes = { filename = Optional(String), body = String }
--: UploadContent_gives = { content_uri = String }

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

function M.write_Map_of_any(value)
	--: is(value, Map(String, Json))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_any(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_any, { Map(String, Json) }, { Json })
function M.read_Map_of_any(value)
	--: is(value, Optional(Json))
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
--: is_function(M.read_Map_of_any, { Optional(Json) }, { Optional(Map(String, Json)) })

function M.write_GetRelatingEventsWithRelType_gives_chunk_item_unsigned(value)
	--: is(value, GetRelatingEventsWithRelType_gives_chunk_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRelatingEventsWithRelType_gives_chunk_item_unsigned, { GetRelatingEventsWithRelType_gives_chunk_item_unsigned }, { Json })
function M.read_GetRelatingEventsWithRelType_gives_chunk_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_GetRelatingEventsWithRelType_gives_chunk_item_unsigned, { Optional(Json) }, { Optional(GetRelatingEventsWithRelType_gives_chunk_item_unsigned) })

function M.write_GetRelatingEventsWithRelType_gives_chunk_item(value)
	--: is(value, GetRelatingEventsWithRelType_gives_chunk_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_GetRelatingEventsWithRelType_gives_chunk_item_unsigned(v7) end
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRelatingEventsWithRelType_gives_chunk_item, { GetRelatingEventsWithRelType_gives_chunk_item }, { Json })
function M.read_GetRelatingEventsWithRelType_gives_chunk_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_GetRelatingEventsWithRelType_gives_chunk_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	local v8 = M.read_text(fields.room_id)
	if v8 == nil then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7, room_id = v8 }
end
--: is_function(M.read_GetRelatingEventsWithRelType_gives_chunk_item, { Optional(Json) }, { Optional(GetRelatingEventsWithRelType_gives_chunk_item) })

function M.write_List_of_GetRelatingEventsWithRelType_gives_chunk_item(value)
	--: is(value, List(GetRelatingEventsWithRelType_gives_chunk_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetRelatingEventsWithRelType_gives_chunk_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_GetRelatingEventsWithRelType_gives_chunk_item, { List(GetRelatingEventsWithRelType_gives_chunk_item) }, { Json })
function M.read_List_of_GetRelatingEventsWithRelType_gives_chunk_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(GetRelatingEventsWithRelType_gives_chunk_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_GetRelatingEventsWithRelType_gives_chunk_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_GetRelatingEventsWithRelType_gives_chunk_item, { Optional(Json) }, { Optional(List(GetRelatingEventsWithRelType_gives_chunk_item)) })

function M.write_GetRelatingEventsWithRelType_gives(value)
	--: is(value, GetRelatingEventsWithRelType_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.next_batch
	if v1 ~= nil then fields.next_batch = M.write_text(v1) end
	local v2 = value.prev_batch
	if v2 ~= nil then fields.prev_batch = M.write_text(v2) end
	local v3 = value.recursion_depth
	if v3 ~= nil then fields.recursion_depth = M.write_number(v3) end
	fields.chunk = M.write_List_of_GetRelatingEventsWithRelType_gives_chunk_item(value.chunk)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRelatingEventsWithRelType_gives, { GetRelatingEventsWithRelType_gives }, { Json })
function M.read_GetRelatingEventsWithRelType_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.next_batch)
	if v1 == nil and M.is_something(fields.next_batch) then return nil end
	local v2 = M.read_text(fields.prev_batch)
	if v2 == nil and M.is_something(fields.prev_batch) then return nil end
	local v3 = M.read_number(fields.recursion_depth)
	if v3 == nil and M.is_something(fields.recursion_depth) then return nil end
	local v4 = M.read_List_of_GetRelatingEventsWithRelType_gives_chunk_item(fields.chunk)
	if v4 == nil then return nil end
	return { next_batch = v1, prev_batch = v2, recursion_depth = v3, chunk = v4 }
end
--: is_function(M.read_GetRelatingEventsWithRelType_gives, { Optional(Json) }, { Optional(GetRelatingEventsWithRelType_gives) })

function M.write_CreateRoom_body_initial_state_item(value)
	--: is(value, CreateRoom_body_initial_state_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	local v2 = value.state_key
	if v2 ~= nil then fields.state_key = M.write_text(v2) end
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_CreateRoom_body_initial_state_item, { CreateRoom_body_initial_state_item }, { Json })
function M.read_CreateRoom_body_initial_state_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.state_key)
	if v2 == nil and M.is_something(fields.state_key) then return nil end
	local v3 = M.read_text(fields.type)
	if v3 == nil then return nil end
	return { content = v1, state_key = v2, type = v3 }
end
--: is_function(M.read_CreateRoom_body_initial_state_item, { Optional(Json) }, { Optional(CreateRoom_body_initial_state_item) })

function M.write_List_of_CreateRoom_body_initial_state_item(value)
	--: is(value, List(CreateRoom_body_initial_state_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_CreateRoom_body_initial_state_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_CreateRoom_body_initial_state_item, { List(CreateRoom_body_initial_state_item) }, { Json })
function M.read_List_of_CreateRoom_body_initial_state_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(CreateRoom_body_initial_state_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_CreateRoom_body_initial_state_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_CreateRoom_body_initial_state_item, { Optional(Json) }, { Optional(List(CreateRoom_body_initial_state_item)) })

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

function M.write_CreateRoom_body_invite_3pid_item(value)
	--: is(value, CreateRoom_body_invite_3pid_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.address = M.write_text(value.address)
	fields.id_access_token = M.write_text(value.id_access_token)
	fields.id_server = M.write_text(value.id_server)
	fields.medium = M.write_text(value.medium)
	return { is = "object", fields = fields }
end
--: is_function(M.write_CreateRoom_body_invite_3pid_item, { CreateRoom_body_invite_3pid_item }, { Json })
function M.read_CreateRoom_body_invite_3pid_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.address)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.id_access_token)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.id_server)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.medium)
	if v4 == nil then return nil end
	return { address = v1, id_access_token = v2, id_server = v3, medium = v4 }
end
--: is_function(M.read_CreateRoom_body_invite_3pid_item, { Optional(Json) }, { Optional(CreateRoom_body_invite_3pid_item) })

function M.write_List_of_CreateRoom_body_invite_3pid_item(value)
	--: is(value, List(CreateRoom_body_invite_3pid_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_CreateRoom_body_invite_3pid_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_CreateRoom_body_invite_3pid_item, { List(CreateRoom_body_invite_3pid_item) }, { Json })
function M.read_List_of_CreateRoom_body_invite_3pid_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(CreateRoom_body_invite_3pid_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_CreateRoom_body_invite_3pid_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_CreateRoom_body_invite_3pid_item, { Optional(Json) }, { Optional(List(CreateRoom_body_invite_3pid_item)) })

function M.write_CreateRoom_body(value)
	--: is(value, CreateRoom_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.creation_content
	if v1 ~= nil then fields.creation_content = M.write_Map_of_any(v1) end
	local v2 = value.initial_state
	if v2 ~= nil then fields.initial_state = M.write_List_of_CreateRoom_body_initial_state_item(v2) end
	local v3 = value.invite
	if v3 ~= nil then fields.invite = M.write_List_of_text(v3) end
	local v4 = value.invite_3pid
	if v4 ~= nil then fields.invite_3pid = M.write_List_of_CreateRoom_body_invite_3pid_item(v4) end
	local v5 = value.is_direct
	if v5 ~= nil then fields.is_direct = M.write_boolean(v5) end
	local v6 = value.name
	if v6 ~= nil then fields.name = M.write_text(v6) end
	local v7 = value.power_level_content_override
	if v7 ~= nil then fields.power_level_content_override = M.write_Map_of_any(v7) end
	local v8 = value.preset
	if v8 ~= nil then fields.preset = M.write_text(v8) end
	local v9 = value.room_alias_name
	if v9 ~= nil then fields.room_alias_name = M.write_text(v9) end
	local v10 = value.room_version
	if v10 ~= nil then fields.room_version = M.write_text(v10) end
	local v11 = value.topic
	if v11 ~= nil then fields.topic = M.write_text(v11) end
	local v12 = value.visibility
	if v12 ~= nil then fields.visibility = M.write_text(v12) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_CreateRoom_body, { CreateRoom_body }, { Json })
function M.read_CreateRoom_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.creation_content)
	if v1 == nil and M.is_something(fields.creation_content) then return nil end
	local v2 = M.read_List_of_CreateRoom_body_initial_state_item(fields.initial_state)
	if v2 == nil and M.is_something(fields.initial_state) then return nil end
	local v3 = M.read_List_of_text(fields.invite)
	if v3 == nil and M.is_something(fields.invite) then return nil end
	local v4 = M.read_List_of_CreateRoom_body_invite_3pid_item(fields.invite_3pid)
	if v4 == nil and M.is_something(fields.invite_3pid) then return nil end
	local v5 = M.read_boolean(fields.is_direct)
	if v5 == nil and M.is_something(fields.is_direct) then return nil end
	local v6 = M.read_text(fields.name)
	if v6 == nil and M.is_something(fields.name) then return nil end
	local v7 = M.read_Map_of_any(fields.power_level_content_override)
	if v7 == nil and M.is_something(fields.power_level_content_override) then return nil end
	local v8 = M.read_text(fields.preset)
	if v8 == nil and M.is_something(fields.preset) then return nil end
	local v9 = M.read_text(fields.room_alias_name)
	if v9 == nil and M.is_something(fields.room_alias_name) then return nil end
	local v10 = M.read_text(fields.room_version)
	if v10 == nil and M.is_something(fields.room_version) then return nil end
	local v11 = M.read_text(fields.topic)
	if v11 == nil and M.is_something(fields.topic) then return nil end
	local v12 = M.read_text(fields.visibility)
	if v12 == nil and M.is_something(fields.visibility) then return nil end
	return { creation_content = v1, initial_state = v2, invite = v3, invite_3pid = v4, is_direct = v5, name = v6, power_level_content_override = v7, preset = v8, room_alias_name = v9, room_version = v10, topic = v11, visibility = v12 }
end
--: is_function(M.read_CreateRoom_body, { Optional(Json) }, { Optional(CreateRoom_body) })

function M.write_CreateRoom_gives(value)
	--: is(value, CreateRoom_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_CreateRoom_gives, { CreateRoom_gives }, { Json })
function M.read_CreateRoom_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.room_id)
	if v1 == nil then return nil end
	return { room_id = v1 }
end
--: is_function(M.read_CreateRoom_gives, { Optional(Json) }, { Optional(CreateRoom_gives) })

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

function M.write_Map_of_Map_of_text(value)
	--: is(value, Map(String, Map(String, String)))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Map_of_text(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Map_of_text, { Map(String, Map(String, String)) }, { Json })
function M.read_Map_of_Map_of_text(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Map(String, String)))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Map_of_text(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Map_of_text, { Optional(Json) }, { Optional(Map(String, Map(String, String))) })

function M.write_JoinRoom_body_third_party_signed(value)
	--: is(value, JoinRoom_body_third_party_signed)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.mxid = M.write_text(value.mxid)
	fields.sender = M.write_text(value.sender)
	fields.signatures = M.write_Map_of_Map_of_text(value.signatures)
	fields.token = M.write_text(value.token)
	return { is = "object", fields = fields }
end
--: is_function(M.write_JoinRoom_body_third_party_signed, { JoinRoom_body_third_party_signed }, { Json })
function M.read_JoinRoom_body_third_party_signed(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.mxid)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.sender)
	if v2 == nil then return nil end
	local v3 = M.read_Map_of_Map_of_text(fields.signatures)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.token)
	if v4 == nil then return nil end
	return { mxid = v1, sender = v2, signatures = v3, token = v4 }
end
--: is_function(M.read_JoinRoom_body_third_party_signed, { Optional(Json) }, { Optional(JoinRoom_body_third_party_signed) })

function M.write_JoinRoom_body(value)
	--: is(value, JoinRoom_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.reason
	if v1 ~= nil then fields.reason = M.write_text(v1) end
	local v2 = value.third_party_signed
	if v2 ~= nil then fields.third_party_signed = M.write_JoinRoom_body_third_party_signed(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_JoinRoom_body, { JoinRoom_body }, { Json })
function M.read_JoinRoom_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reason)
	if v1 == nil and M.is_something(fields.reason) then return nil end
	local v2 = M.read_JoinRoom_body_third_party_signed(fields.third_party_signed)
	if v2 == nil and M.is_something(fields.third_party_signed) then return nil end
	return { reason = v1, third_party_signed = v2 }
end
--: is_function(M.read_JoinRoom_body, { Optional(Json) }, { Optional(JoinRoom_body) })

function M.write_JoinRoom_gives(value)
	--: is(value, JoinRoom_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_JoinRoom_gives, { JoinRoom_gives }, { Json })
function M.read_JoinRoom_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.room_id)
	if v1 == nil then return nil end
	return { room_id = v1 }
end
--: is_function(M.read_JoinRoom_gives, { Optional(Json) }, { Optional(JoinRoom_gives) })

function M.write_Register_body_auth(value)
	--: is(value, Register_body_auth)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.session
	if v1 ~= nil then fields.session = M.write_text(v1) end
	local v2 = value.type
	if v2 ~= nil then fields.type = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Register_body_auth, { Register_body_auth }, { Json })
function M.read_Register_body_auth(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.session)
	if v1 == nil and M.is_something(fields.session) then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil and M.is_something(fields.type) then return nil end
	return { session = v1, type = v2 }
end
--: is_function(M.read_Register_body_auth, { Optional(Json) }, { Optional(Register_body_auth) })

function M.write_Register_body(value)
	--: is(value, Register_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.auth
	if v1 ~= nil then fields.auth = M.write_Register_body_auth(v1) end
	local v2 = value.device_id
	if v2 ~= nil then fields.device_id = M.write_text(v2) end
	local v3 = value.inhibit_login
	if v3 ~= nil then fields.inhibit_login = M.write_boolean(v3) end
	local v4 = value.initial_device_display_name
	if v4 ~= nil then fields.initial_device_display_name = M.write_text(v4) end
	local v5 = value.password
	if v5 ~= nil then fields.password = M.write_text(v5) end
	local v6 = value.refresh_token
	if v6 ~= nil then fields.refresh_token = M.write_boolean(v6) end
	local v7 = value.username
	if v7 ~= nil then fields.username = M.write_text(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Register_body, { Register_body }, { Json })
function M.read_Register_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Register_body_auth(fields.auth)
	if v1 == nil and M.is_something(fields.auth) then return nil end
	local v2 = M.read_text(fields.device_id)
	if v2 == nil and M.is_something(fields.device_id) then return nil end
	local v3 = M.read_boolean(fields.inhibit_login)
	if v3 == nil and M.is_something(fields.inhibit_login) then return nil end
	local v4 = M.read_text(fields.initial_device_display_name)
	if v4 == nil and M.is_something(fields.initial_device_display_name) then return nil end
	local v5 = M.read_text(fields.password)
	if v5 == nil and M.is_something(fields.password) then return nil end
	local v6 = M.read_boolean(fields.refresh_token)
	if v6 == nil and M.is_something(fields.refresh_token) then return nil end
	local v7 = M.read_text(fields.username)
	if v7 == nil and M.is_something(fields.username) then return nil end
	return { auth = v1, device_id = v2, inhibit_login = v3, initial_device_display_name = v4, password = v5, refresh_token = v6, username = v7 }
end
--: is_function(M.read_Register_body, { Optional(Json) }, { Optional(Register_body) })

function M.write_Register_gives(value)
	--: is(value, Register_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.access_token
	if v1 ~= nil then fields.access_token = M.write_text(v1) end
	local v2 = value.device_id
	if v2 ~= nil then fields.device_id = M.write_text(v2) end
	local v3 = value.expires_in_ms
	if v3 ~= nil then fields.expires_in_ms = M.write_number(v3) end
	local v4 = value.home_server
	if v4 ~= nil then fields.home_server = M.write_text(v4) end
	local v5 = value.refresh_token
	if v5 ~= nil then fields.refresh_token = M.write_text(v5) end
	fields.user_id = M.write_text(value.user_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Register_gives, { Register_gives }, { Json })
function M.read_Register_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.access_token)
	if v1 == nil and M.is_something(fields.access_token) then return nil end
	local v2 = M.read_text(fields.device_id)
	if v2 == nil and M.is_something(fields.device_id) then return nil end
	local v3 = M.read_number(fields.expires_in_ms)
	if v3 == nil and M.is_something(fields.expires_in_ms) then return nil end
	local v4 = M.read_text(fields.home_server)
	if v4 == nil and M.is_something(fields.home_server) then return nil end
	local v5 = M.read_text(fields.refresh_token)
	if v5 == nil and M.is_something(fields.refresh_token) then return nil end
	local v6 = M.read_text(fields.user_id)
	if v6 == nil then return nil end
	return { access_token = v1, device_id = v2, expires_in_ms = v3, home_server = v4, refresh_token = v5, user_id = v6 }
end
--: is_function(M.read_Register_gives, { Optional(Json) }, { Optional(Register_gives) })

function M.write_GetOneRoomEvent_gives_unsigned(value)
	--: is(value, GetOneRoomEvent_gives_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetOneRoomEvent_gives_unsigned, { GetOneRoomEvent_gives_unsigned }, { Json })
function M.read_GetOneRoomEvent_gives_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_GetOneRoomEvent_gives_unsigned, { Optional(Json) }, { Optional(GetOneRoomEvent_gives_unsigned) })

function M.write_GetOneRoomEvent_gives(value)
	--: is(value, GetOneRoomEvent_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_GetOneRoomEvent_gives_unsigned(v7) end
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetOneRoomEvent_gives, { GetOneRoomEvent_gives }, { Json })
function M.read_GetOneRoomEvent_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_GetOneRoomEvent_gives_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	local v8 = M.read_text(fields.room_id)
	if v8 == nil then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7, room_id = v8 }
end
--: is_function(M.read_GetOneRoomEvent_gives, { Optional(Json) }, { Optional(GetOneRoomEvent_gives) })

function M.write_GetJoinedMembersByRoom_gives_joined_value(value)
	--: is(value, GetJoinedMembersByRoom_gives_joined_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.avatar_url
	if v1 ~= nil then fields.avatar_url = M.write_text(v1) end
	local v2 = value.display_name
	if v2 ~= nil then fields.display_name = M.write_text(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetJoinedMembersByRoom_gives_joined_value, { GetJoinedMembersByRoom_gives_joined_value }, { Json })
function M.read_GetJoinedMembersByRoom_gives_joined_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.avatar_url)
	if v1 == nil and M.is_something(fields.avatar_url) then return nil end
	local v2 = M.read_text(fields.display_name)
	if v2 == nil and M.is_something(fields.display_name) then return nil end
	return { avatar_url = v1, display_name = v2 }
end
--: is_function(M.read_GetJoinedMembersByRoom_gives_joined_value, { Optional(Json) }, { Optional(GetJoinedMembersByRoom_gives_joined_value) })

function M.write_Map_of_GetJoinedMembersByRoom_gives_joined_value(value)
	--: is(value, Map(String, GetJoinedMembersByRoom_gives_joined_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_GetJoinedMembersByRoom_gives_joined_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_GetJoinedMembersByRoom_gives_joined_value, { Map(String, GetJoinedMembersByRoom_gives_joined_value) }, { Json })
function M.read_Map_of_GetJoinedMembersByRoom_gives_joined_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, GetJoinedMembersByRoom_gives_joined_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_GetJoinedMembersByRoom_gives_joined_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_GetJoinedMembersByRoom_gives_joined_value, { Optional(Json) }, { Optional(Map(String, GetJoinedMembersByRoom_gives_joined_value)) })

function M.write_GetJoinedMembersByRoom_gives(value)
	--: is(value, GetJoinedMembersByRoom_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.joined
	if v1 ~= nil then fields.joined = M.write_Map_of_GetJoinedMembersByRoom_gives_joined_value(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetJoinedMembersByRoom_gives, { GetJoinedMembersByRoom_gives }, { Json })
function M.read_GetJoinedMembersByRoom_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_GetJoinedMembersByRoom_gives_joined_value(fields.joined)
	if v1 == nil and M.is_something(fields.joined) then return nil end
	return { joined = v1 }
end
--: is_function(M.read_GetJoinedMembersByRoom_gives, { Optional(Json) }, { Optional(GetJoinedMembersByRoom_gives) })

function M.write_GetRoomEvents_gives_chunk_item_unsigned(value)
	--: is(value, GetRoomEvents_gives_chunk_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRoomEvents_gives_chunk_item_unsigned, { GetRoomEvents_gives_chunk_item_unsigned }, { Json })
function M.read_GetRoomEvents_gives_chunk_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_GetRoomEvents_gives_chunk_item_unsigned, { Optional(Json) }, { Optional(GetRoomEvents_gives_chunk_item_unsigned) })

function M.write_GetRoomEvents_gives_chunk_item(value)
	--: is(value, GetRoomEvents_gives_chunk_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_GetRoomEvents_gives_chunk_item_unsigned(v7) end
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRoomEvents_gives_chunk_item, { GetRoomEvents_gives_chunk_item }, { Json })
function M.read_GetRoomEvents_gives_chunk_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_GetRoomEvents_gives_chunk_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	local v8 = M.read_text(fields.room_id)
	if v8 == nil then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7, room_id = v8 }
end
--: is_function(M.read_GetRoomEvents_gives_chunk_item, { Optional(Json) }, { Optional(GetRoomEvents_gives_chunk_item) })

function M.write_List_of_GetRoomEvents_gives_chunk_item(value)
	--: is(value, List(GetRoomEvents_gives_chunk_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetRoomEvents_gives_chunk_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_GetRoomEvents_gives_chunk_item, { List(GetRoomEvents_gives_chunk_item) }, { Json })
function M.read_List_of_GetRoomEvents_gives_chunk_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(GetRoomEvents_gives_chunk_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_GetRoomEvents_gives_chunk_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_GetRoomEvents_gives_chunk_item, { Optional(Json) }, { Optional(List(GetRoomEvents_gives_chunk_item)) })

function M.write_GetRoomEvents_gives_state_item_unsigned(value)
	--: is(value, GetRoomEvents_gives_state_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRoomEvents_gives_state_item_unsigned, { GetRoomEvents_gives_state_item_unsigned }, { Json })
function M.read_GetRoomEvents_gives_state_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_GetRoomEvents_gives_state_item_unsigned, { Optional(Json) }, { Optional(GetRoomEvents_gives_state_item_unsigned) })

function M.write_GetRoomEvents_gives_state_item(value)
	--: is(value, GetRoomEvents_gives_state_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_GetRoomEvents_gives_state_item_unsigned(v7) end
	fields.room_id = M.write_text(value.room_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRoomEvents_gives_state_item, { GetRoomEvents_gives_state_item }, { Json })
function M.read_GetRoomEvents_gives_state_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_GetRoomEvents_gives_state_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	local v8 = M.read_text(fields.room_id)
	if v8 == nil then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7, room_id = v8 }
end
--: is_function(M.read_GetRoomEvents_gives_state_item, { Optional(Json) }, { Optional(GetRoomEvents_gives_state_item) })

function M.write_List_of_GetRoomEvents_gives_state_item(value)
	--: is(value, List(GetRoomEvents_gives_state_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_GetRoomEvents_gives_state_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_GetRoomEvents_gives_state_item, { List(GetRoomEvents_gives_state_item) }, { Json })
function M.read_List_of_GetRoomEvents_gives_state_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(GetRoomEvents_gives_state_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_GetRoomEvents_gives_state_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_GetRoomEvents_gives_state_item, { Optional(Json) }, { Optional(List(GetRoomEvents_gives_state_item)) })

function M.write_GetRoomEvents_gives(value)
	--: is(value, GetRoomEvents_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.chunk = M.write_List_of_GetRoomEvents_gives_chunk_item(value.chunk)
	local v2 = value["end"]
	if v2 ~= nil then fields["end"] = M.write_text(v2) end
	fields.start = M.write_text(value.start)
	local v4 = value.state
	if v4 ~= nil then fields.state = M.write_List_of_GetRoomEvents_gives_state_item(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_GetRoomEvents_gives, { GetRoomEvents_gives }, { Json })
function M.read_GetRoomEvents_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_GetRoomEvents_gives_chunk_item(fields.chunk)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields["end"])
	if v2 == nil and M.is_something(fields["end"]) then return nil end
	local v3 = M.read_text(fields.start)
	if v3 == nil then return nil end
	local v4 = M.read_List_of_GetRoomEvents_gives_state_item(fields.state)
	if v4 == nil and M.is_something(fields.state) then return nil end
	return { chunk = v1, ["end"] = v2, start = v3, state = v4 }
end
--: is_function(M.read_GetRoomEvents_gives, { Optional(Json) }, { Optional(GetRoomEvents_gives) })

function M.write_RedactEvent_body(value)
	--: is(value, RedactEvent_body)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.reason
	if v1 ~= nil then fields.reason = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_RedactEvent_body, { RedactEvent_body }, { Json })
function M.read_RedactEvent_body(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.reason)
	if v1 == nil and M.is_something(fields.reason) then return nil end
	return { reason = v1 }
end
--: is_function(M.read_RedactEvent_body, { Optional(Json) }, { Optional(RedactEvent_body) })

function M.write_RedactEvent_gives(value)
	--: is(value, RedactEvent_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.event_id
	if v1 ~= nil then fields.event_id = M.write_text(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_RedactEvent_gives, { RedactEvent_gives }, { Json })
function M.read_RedactEvent_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.event_id)
	if v1 == nil and M.is_something(fields.event_id) then return nil end
	return { event_id = v1 }
end
--: is_function(M.read_RedactEvent_gives, { Optional(Json) }, { Optional(RedactEvent_gives) })

function M.write_SendMessage_gives(value)
	--: is(value, SendMessage_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.event_id = M.write_text(value.event_id)
	return { is = "object", fields = fields }
end
--: is_function(M.write_SendMessage_gives, { SendMessage_gives }, { Json })
function M.read_SendMessage_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.event_id)
	if v1 == nil then return nil end
	return { event_id = v1 }
end
--: is_function(M.read_SendMessage_gives, { Optional(Json) }, { Optional(SendMessage_gives) })

function M.write_Sync_gives_account_data_events_item(value)
	--: is(value, Sync_gives_account_data_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_account_data_events_item, { Sync_gives_account_data_events_item }, { Json })
function M.read_Sync_gives_account_data_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { content = v1, type = v2 }
end
--: is_function(M.read_Sync_gives_account_data_events_item, { Optional(Json) }, { Optional(Sync_gives_account_data_events_item) })

function M.write_List_of_Sync_gives_account_data_events_item(value)
	--: is(value, List(Sync_gives_account_data_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_account_data_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_account_data_events_item, { List(Sync_gives_account_data_events_item) }, { Json })
function M.read_List_of_Sync_gives_account_data_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_account_data_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_account_data_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_account_data_events_item, { Optional(Json) }, { Optional(List(Sync_gives_account_data_events_item)) })

function M.write_Sync_gives_account_data(value)
	--: is(value, Sync_gives_account_data)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_account_data_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_account_data, { Sync_gives_account_data }, { Json })
function M.read_Sync_gives_account_data(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_account_data_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_account_data, { Optional(Json) }, { Optional(Sync_gives_account_data) })

function M.write_Map_of_number(value)
	--: is(value, Map(String, Number))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_number(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_number, { Map(String, Number) }, { Json })
function M.read_Map_of_number(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Number))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_number(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_number, { Optional(Json) }, { Optional(Map(String, Number)) })

function M.write_Sync_gives_presence_events_item(value)
	--: is(value, Sync_gives_presence_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_presence_events_item, { Sync_gives_presence_events_item }, { Json })
function M.read_Sync_gives_presence_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { content = v1, type = v2 }
end
--: is_function(M.read_Sync_gives_presence_events_item, { Optional(Json) }, { Optional(Sync_gives_presence_events_item) })

function M.write_List_of_Sync_gives_presence_events_item(value)
	--: is(value, List(Sync_gives_presence_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_presence_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_presence_events_item, { List(Sync_gives_presence_events_item) }, { Json })
function M.read_List_of_Sync_gives_presence_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_presence_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_presence_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_presence_events_item, { Optional(Json) }, { Optional(List(Sync_gives_presence_events_item)) })

function M.write_Sync_gives_presence(value)
	--: is(value, Sync_gives_presence)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_presence_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_presence, { Sync_gives_presence }, { Json })
function M.read_Sync_gives_presence(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_presence_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_presence, { Optional(Json) }, { Optional(Sync_gives_presence) })

function M.write_Sync_gives_rooms_invite_value_invite_state_events_item(value)
	--: is(value, Sync_gives_rooms_invite_value_invite_state_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.sender = M.write_text(value.sender)
	fields.state_key = M.write_text(value.state_key)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_invite_value_invite_state_events_item, { Sync_gives_rooms_invite_value_invite_state_events_item }, { Json })
function M.read_Sync_gives_rooms_invite_value_invite_state_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.sender)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.state_key)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.type)
	if v4 == nil then return nil end
	return { content = v1, sender = v2, state_key = v3, type = v4 }
end
--: is_function(M.read_Sync_gives_rooms_invite_value_invite_state_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_invite_value_invite_state_events_item) })

function M.write_List_of_Sync_gives_rooms_invite_value_invite_state_events_item(value)
	--: is(value, List(Sync_gives_rooms_invite_value_invite_state_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_invite_value_invite_state_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_invite_value_invite_state_events_item, { List(Sync_gives_rooms_invite_value_invite_state_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_invite_value_invite_state_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_invite_value_invite_state_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_invite_value_invite_state_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_invite_value_invite_state_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_invite_value_invite_state_events_item)) })

function M.write_Sync_gives_rooms_invite_value_invite_state(value)
	--: is(value, Sync_gives_rooms_invite_value_invite_state)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_invite_value_invite_state_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_invite_value_invite_state, { Sync_gives_rooms_invite_value_invite_state }, { Json })
function M.read_Sync_gives_rooms_invite_value_invite_state(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_invite_value_invite_state_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_invite_value_invite_state, { Optional(Json) }, { Optional(Sync_gives_rooms_invite_value_invite_state) })

function M.write_Sync_gives_rooms_invite_value(value)
	--: is(value, Sync_gives_rooms_invite_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.invite_state
	if v1 ~= nil then fields.invite_state = M.write_Sync_gives_rooms_invite_value_invite_state(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_invite_value, { Sync_gives_rooms_invite_value }, { Json })
function M.read_Sync_gives_rooms_invite_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Sync_gives_rooms_invite_value_invite_state(fields.invite_state)
	if v1 == nil and M.is_something(fields.invite_state) then return nil end
	return { invite_state = v1 }
end
--: is_function(M.read_Sync_gives_rooms_invite_value, { Optional(Json) }, { Optional(Sync_gives_rooms_invite_value) })

function M.write_Map_of_Sync_gives_rooms_invite_value(value)
	--: is(value, Map(String, Sync_gives_rooms_invite_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Sync_gives_rooms_invite_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Sync_gives_rooms_invite_value, { Map(String, Sync_gives_rooms_invite_value) }, { Json })
function M.read_Map_of_Sync_gives_rooms_invite_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Sync_gives_rooms_invite_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Sync_gives_rooms_invite_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Sync_gives_rooms_invite_value, { Optional(Json) }, { Optional(Map(String, Sync_gives_rooms_invite_value)) })

function M.write_Sync_gives_rooms_join_value_account_data_events_item(value)
	--: is(value, Sync_gives_rooms_join_value_account_data_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_account_data_events_item, { Sync_gives_rooms_join_value_account_data_events_item }, { Json })
function M.read_Sync_gives_rooms_join_value_account_data_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { content = v1, type = v2 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_account_data_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_account_data_events_item) })

function M.write_List_of_Sync_gives_rooms_join_value_account_data_events_item(value)
	--: is(value, List(Sync_gives_rooms_join_value_account_data_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_join_value_account_data_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_join_value_account_data_events_item, { List(Sync_gives_rooms_join_value_account_data_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_join_value_account_data_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_join_value_account_data_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_join_value_account_data_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_join_value_account_data_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_join_value_account_data_events_item)) })

function M.write_Sync_gives_rooms_join_value_account_data(value)
	--: is(value, Sync_gives_rooms_join_value_account_data)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_join_value_account_data_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_account_data, { Sync_gives_rooms_join_value_account_data }, { Json })
function M.read_Sync_gives_rooms_join_value_account_data(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_join_value_account_data_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_account_data, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_account_data) })

function M.write_Sync_gives_rooms_join_value_ephemeral_events_item(value)
	--: is(value, Sync_gives_rooms_join_value_ephemeral_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_ephemeral_events_item, { Sync_gives_rooms_join_value_ephemeral_events_item }, { Json })
function M.read_Sync_gives_rooms_join_value_ephemeral_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { content = v1, type = v2 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_ephemeral_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_ephemeral_events_item) })

function M.write_List_of_Sync_gives_rooms_join_value_ephemeral_events_item(value)
	--: is(value, List(Sync_gives_rooms_join_value_ephemeral_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_join_value_ephemeral_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_join_value_ephemeral_events_item, { List(Sync_gives_rooms_join_value_ephemeral_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_join_value_ephemeral_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_join_value_ephemeral_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_join_value_ephemeral_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_join_value_ephemeral_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_join_value_ephemeral_events_item)) })

function M.write_Sync_gives_rooms_join_value_ephemeral(value)
	--: is(value, Sync_gives_rooms_join_value_ephemeral)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_join_value_ephemeral_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_ephemeral, { Sync_gives_rooms_join_value_ephemeral }, { Json })
function M.read_Sync_gives_rooms_join_value_ephemeral(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_join_value_ephemeral_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_ephemeral, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_ephemeral) })

function M.write_Sync_gives_rooms_join_value_state_events_item_unsigned(value)
	--: is(value, Sync_gives_rooms_join_value_state_events_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_state_events_item_unsigned, { Sync_gives_rooms_join_value_state_events_item_unsigned }, { Json })
function M.read_Sync_gives_rooms_join_value_state_events_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_state_events_item_unsigned, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_state_events_item_unsigned) })

function M.write_Sync_gives_rooms_join_value_state_events_item(value)
	--: is(value, Sync_gives_rooms_join_value_state_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_Sync_gives_rooms_join_value_state_events_item_unsigned(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_state_events_item, { Sync_gives_rooms_join_value_state_events_item }, { Json })
function M.read_Sync_gives_rooms_join_value_state_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_Sync_gives_rooms_join_value_state_events_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_state_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_state_events_item) })

function M.write_List_of_Sync_gives_rooms_join_value_state_events_item(value)
	--: is(value, List(Sync_gives_rooms_join_value_state_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_join_value_state_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_join_value_state_events_item, { List(Sync_gives_rooms_join_value_state_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_join_value_state_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_join_value_state_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_join_value_state_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_join_value_state_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_join_value_state_events_item)) })

function M.write_Sync_gives_rooms_join_value_state(value)
	--: is(value, Sync_gives_rooms_join_value_state)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_join_value_state_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_state, { Sync_gives_rooms_join_value_state }, { Json })
function M.read_Sync_gives_rooms_join_value_state(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_join_value_state_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_state, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_state) })

function M.write_Sync_gives_rooms_join_value_summary(value)
	--: is(value, Sync_gives_rooms_join_value_summary)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value["m.heroes"]
	if v1 ~= nil then fields["m.heroes"] = M.write_List_of_text(v1) end
	local v2 = value["m.invited_member_count"]
	if v2 ~= nil then fields["m.invited_member_count"] = M.write_number(v2) end
	local v3 = value["m.joined_member_count"]
	if v3 ~= nil then fields["m.joined_member_count"] = M.write_number(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_summary, { Sync_gives_rooms_join_value_summary }, { Json })
function M.read_Sync_gives_rooms_join_value_summary(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_text(fields["m.heroes"])
	if v1 == nil and M.is_something(fields["m.heroes"]) then return nil end
	local v2 = M.read_number(fields["m.invited_member_count"])
	if v2 == nil and M.is_something(fields["m.invited_member_count"]) then return nil end
	local v3 = M.read_number(fields["m.joined_member_count"])
	if v3 == nil and M.is_something(fields["m.joined_member_count"]) then return nil end
	return { ["m.heroes"] = v1, ["m.invited_member_count"] = v2, ["m.joined_member_count"] = v3 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_summary, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_summary) })

function M.write_Sync_gives_rooms_join_value_timeline_events_item_unsigned(value)
	--: is(value, Sync_gives_rooms_join_value_timeline_events_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_timeline_events_item_unsigned, { Sync_gives_rooms_join_value_timeline_events_item_unsigned }, { Json })
function M.read_Sync_gives_rooms_join_value_timeline_events_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_timeline_events_item_unsigned, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_timeline_events_item_unsigned) })

function M.write_Sync_gives_rooms_join_value_timeline_events_item(value)
	--: is(value, Sync_gives_rooms_join_value_timeline_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_Sync_gives_rooms_join_value_timeline_events_item_unsigned(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_timeline_events_item, { Sync_gives_rooms_join_value_timeline_events_item }, { Json })
function M.read_Sync_gives_rooms_join_value_timeline_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_Sync_gives_rooms_join_value_timeline_events_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_timeline_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_timeline_events_item) })

function M.write_List_of_Sync_gives_rooms_join_value_timeline_events_item(value)
	--: is(value, List(Sync_gives_rooms_join_value_timeline_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_join_value_timeline_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_join_value_timeline_events_item, { List(Sync_gives_rooms_join_value_timeline_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_join_value_timeline_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_join_value_timeline_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_join_value_timeline_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_join_value_timeline_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_join_value_timeline_events_item)) })

function M.write_Sync_gives_rooms_join_value_timeline(value)
	--: is(value, Sync_gives_rooms_join_value_timeline)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.events = M.write_List_of_Sync_gives_rooms_join_value_timeline_events_item(value.events)
	local v2 = value.limited
	if v2 ~= nil then fields.limited = M.write_boolean(v2) end
	local v3 = value.prev_batch
	if v3 ~= nil then fields.prev_batch = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_timeline, { Sync_gives_rooms_join_value_timeline }, { Json })
function M.read_Sync_gives_rooms_join_value_timeline(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_join_value_timeline_events_item(fields.events)
	if v1 == nil then return nil end
	local v2 = M.read_boolean(fields.limited)
	if v2 == nil and M.is_something(fields.limited) then return nil end
	local v3 = M.read_text(fields.prev_batch)
	if v3 == nil and M.is_something(fields.prev_batch) then return nil end
	return { events = v1, limited = v2, prev_batch = v3 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_timeline, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_timeline) })

function M.write_Sync_gives_rooms_join_value_unread_notifications(value)
	--: is(value, Sync_gives_rooms_join_value_unread_notifications)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.highlight_count
	if v1 ~= nil then fields.highlight_count = M.write_number(v1) end
	local v2 = value.notification_count
	if v2 ~= nil then fields.notification_count = M.write_number(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_unread_notifications, { Sync_gives_rooms_join_value_unread_notifications }, { Json })
function M.read_Sync_gives_rooms_join_value_unread_notifications(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.highlight_count)
	if v1 == nil and M.is_something(fields.highlight_count) then return nil end
	local v2 = M.read_number(fields.notification_count)
	if v2 == nil and M.is_something(fields.notification_count) then return nil end
	return { highlight_count = v1, notification_count = v2 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_unread_notifications, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_unread_notifications) })

function M.write_Sync_gives_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Sync_gives_rooms_join_value_unread_thread_notifications_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.highlight_count
	if v1 ~= nil then fields.highlight_count = M.write_number(v1) end
	local v2 = value.notification_count
	if v2 ~= nil then fields.notification_count = M.write_number(v2) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value_unread_thread_notifications_value, { Sync_gives_rooms_join_value_unread_thread_notifications_value }, { Json })
function M.read_Sync_gives_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.highlight_count)
	if v1 == nil and M.is_something(fields.highlight_count) then return nil end
	local v2 = M.read_number(fields.notification_count)
	if v2 == nil and M.is_something(fields.notification_count) then return nil end
	return { highlight_count = v1, notification_count = v2 }
end
--: is_function(M.read_Sync_gives_rooms_join_value_unread_thread_notifications_value, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value_unread_thread_notifications_value) })

function M.write_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Map(String, Sync_gives_rooms_join_value_unread_thread_notifications_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Sync_gives_rooms_join_value_unread_thread_notifications_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value, { Map(String, Sync_gives_rooms_join_value_unread_thread_notifications_value) }, { Json })
function M.read_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Sync_gives_rooms_join_value_unread_thread_notifications_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Sync_gives_rooms_join_value_unread_thread_notifications_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value, { Optional(Json) }, { Optional(Map(String, Sync_gives_rooms_join_value_unread_thread_notifications_value)) })

function M.write_Sync_gives_rooms_join_value(value)
	--: is(value, Sync_gives_rooms_join_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.account_data
	if v1 ~= nil then fields.account_data = M.write_Sync_gives_rooms_join_value_account_data(v1) end
	local v2 = value.ephemeral
	if v2 ~= nil then fields.ephemeral = M.write_Sync_gives_rooms_join_value_ephemeral(v2) end
	local v3 = value.state
	if v3 ~= nil then fields.state = M.write_Sync_gives_rooms_join_value_state(v3) end
	local v4 = value.summary
	if v4 ~= nil then fields.summary = M.write_Sync_gives_rooms_join_value_summary(v4) end
	local v5 = value.timeline
	if v5 ~= nil then fields.timeline = M.write_Sync_gives_rooms_join_value_timeline(v5) end
	local v6 = value.unread_notifications
	if v6 ~= nil then fields.unread_notifications = M.write_Sync_gives_rooms_join_value_unread_notifications(v6) end
	local v7 = value.unread_thread_notifications
	if v7 ~= nil then fields.unread_thread_notifications = M.write_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_join_value, { Sync_gives_rooms_join_value }, { Json })
function M.read_Sync_gives_rooms_join_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Sync_gives_rooms_join_value_account_data(fields.account_data)
	if v1 == nil and M.is_something(fields.account_data) then return nil end
	local v2 = M.read_Sync_gives_rooms_join_value_ephemeral(fields.ephemeral)
	if v2 == nil and M.is_something(fields.ephemeral) then return nil end
	local v3 = M.read_Sync_gives_rooms_join_value_state(fields.state)
	if v3 == nil and M.is_something(fields.state) then return nil end
	local v4 = M.read_Sync_gives_rooms_join_value_summary(fields.summary)
	if v4 == nil and M.is_something(fields.summary) then return nil end
	local v5 = M.read_Sync_gives_rooms_join_value_timeline(fields.timeline)
	if v5 == nil and M.is_something(fields.timeline) then return nil end
	local v6 = M.read_Sync_gives_rooms_join_value_unread_notifications(fields.unread_notifications)
	if v6 == nil and M.is_something(fields.unread_notifications) then return nil end
	local v7 = M.read_Map_of_Sync_gives_rooms_join_value_unread_thread_notifications_value(fields.unread_thread_notifications)
	if v7 == nil and M.is_something(fields.unread_thread_notifications) then return nil end
	return { account_data = v1, ephemeral = v2, state = v3, summary = v4, timeline = v5, unread_notifications = v6, unread_thread_notifications = v7 }
end
--: is_function(M.read_Sync_gives_rooms_join_value, { Optional(Json) }, { Optional(Sync_gives_rooms_join_value) })

function M.write_Map_of_Sync_gives_rooms_join_value(value)
	--: is(value, Map(String, Sync_gives_rooms_join_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Sync_gives_rooms_join_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Sync_gives_rooms_join_value, { Map(String, Sync_gives_rooms_join_value) }, { Json })
function M.read_Map_of_Sync_gives_rooms_join_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Sync_gives_rooms_join_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Sync_gives_rooms_join_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Sync_gives_rooms_join_value, { Optional(Json) }, { Optional(Map(String, Sync_gives_rooms_join_value)) })

function M.write_Sync_gives_rooms_knock_value_knock_state_events_item(value)
	--: is(value, Sync_gives_rooms_knock_value_knock_state_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.sender = M.write_text(value.sender)
	fields.state_key = M.write_text(value.state_key)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_knock_value_knock_state_events_item, { Sync_gives_rooms_knock_value_knock_state_events_item }, { Json })
function M.read_Sync_gives_rooms_knock_value_knock_state_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.sender)
	if v2 == nil then return nil end
	local v3 = M.read_text(fields.state_key)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.type)
	if v4 == nil then return nil end
	return { content = v1, sender = v2, state_key = v3, type = v4 }
end
--: is_function(M.read_Sync_gives_rooms_knock_value_knock_state_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_knock_value_knock_state_events_item) })

function M.write_List_of_Sync_gives_rooms_knock_value_knock_state_events_item(value)
	--: is(value, List(Sync_gives_rooms_knock_value_knock_state_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_knock_value_knock_state_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_knock_value_knock_state_events_item, { List(Sync_gives_rooms_knock_value_knock_state_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_knock_value_knock_state_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_knock_value_knock_state_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_knock_value_knock_state_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_knock_value_knock_state_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_knock_value_knock_state_events_item)) })

function M.write_Sync_gives_rooms_knock_value_knock_state(value)
	--: is(value, Sync_gives_rooms_knock_value_knock_state)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_knock_value_knock_state_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_knock_value_knock_state, { Sync_gives_rooms_knock_value_knock_state }, { Json })
function M.read_Sync_gives_rooms_knock_value_knock_state(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_knock_value_knock_state_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_knock_value_knock_state, { Optional(Json) }, { Optional(Sync_gives_rooms_knock_value_knock_state) })

function M.write_Sync_gives_rooms_knock_value(value)
	--: is(value, Sync_gives_rooms_knock_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.knock_state
	if v1 ~= nil then fields.knock_state = M.write_Sync_gives_rooms_knock_value_knock_state(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_knock_value, { Sync_gives_rooms_knock_value }, { Json })
function M.read_Sync_gives_rooms_knock_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Sync_gives_rooms_knock_value_knock_state(fields.knock_state)
	if v1 == nil and M.is_something(fields.knock_state) then return nil end
	return { knock_state = v1 }
end
--: is_function(M.read_Sync_gives_rooms_knock_value, { Optional(Json) }, { Optional(Sync_gives_rooms_knock_value) })

function M.write_Map_of_Sync_gives_rooms_knock_value(value)
	--: is(value, Map(String, Sync_gives_rooms_knock_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Sync_gives_rooms_knock_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Sync_gives_rooms_knock_value, { Map(String, Sync_gives_rooms_knock_value) }, { Json })
function M.read_Map_of_Sync_gives_rooms_knock_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Sync_gives_rooms_knock_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Sync_gives_rooms_knock_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Sync_gives_rooms_knock_value, { Optional(Json) }, { Optional(Map(String, Sync_gives_rooms_knock_value)) })

function M.write_Sync_gives_rooms_leave_value_account_data_events_item(value)
	--: is(value, Sync_gives_rooms_leave_value_account_data_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.type = M.write_text(value.type)
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_account_data_events_item, { Sync_gives_rooms_leave_value_account_data_events_item }, { Json })
function M.read_Sync_gives_rooms_leave_value_account_data_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.type)
	if v2 == nil then return nil end
	return { content = v1, type = v2 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_account_data_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_account_data_events_item) })

function M.write_List_of_Sync_gives_rooms_leave_value_account_data_events_item(value)
	--: is(value, List(Sync_gives_rooms_leave_value_account_data_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_leave_value_account_data_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_leave_value_account_data_events_item, { List(Sync_gives_rooms_leave_value_account_data_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_leave_value_account_data_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_leave_value_account_data_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_leave_value_account_data_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_leave_value_account_data_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_leave_value_account_data_events_item)) })

function M.write_Sync_gives_rooms_leave_value_account_data(value)
	--: is(value, Sync_gives_rooms_leave_value_account_data)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_leave_value_account_data_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_account_data, { Sync_gives_rooms_leave_value_account_data }, { Json })
function M.read_Sync_gives_rooms_leave_value_account_data(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_leave_value_account_data_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_account_data, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_account_data) })

function M.write_Sync_gives_rooms_leave_value_state_events_item_unsigned(value)
	--: is(value, Sync_gives_rooms_leave_value_state_events_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_state_events_item_unsigned, { Sync_gives_rooms_leave_value_state_events_item_unsigned }, { Json })
function M.read_Sync_gives_rooms_leave_value_state_events_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_state_events_item_unsigned, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_state_events_item_unsigned) })

function M.write_Sync_gives_rooms_leave_value_state_events_item(value)
	--: is(value, Sync_gives_rooms_leave_value_state_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_Sync_gives_rooms_leave_value_state_events_item_unsigned(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_state_events_item, { Sync_gives_rooms_leave_value_state_events_item }, { Json })
function M.read_Sync_gives_rooms_leave_value_state_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_Sync_gives_rooms_leave_value_state_events_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_state_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_state_events_item) })

function M.write_List_of_Sync_gives_rooms_leave_value_state_events_item(value)
	--: is(value, List(Sync_gives_rooms_leave_value_state_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_leave_value_state_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_leave_value_state_events_item, { List(Sync_gives_rooms_leave_value_state_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_leave_value_state_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_leave_value_state_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_leave_value_state_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_leave_value_state_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_leave_value_state_events_item)) })

function M.write_Sync_gives_rooms_leave_value_state(value)
	--: is(value, Sync_gives_rooms_leave_value_state)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.events
	if v1 ~= nil then fields.events = M.write_List_of_Sync_gives_rooms_leave_value_state_events_item(v1) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_state, { Sync_gives_rooms_leave_value_state }, { Json })
function M.read_Sync_gives_rooms_leave_value_state(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_leave_value_state_events_item(fields.events)
	if v1 == nil and M.is_something(fields.events) then return nil end
	return { events = v1 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_state, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_state) })

function M.write_Sync_gives_rooms_leave_value_timeline_events_item_unsigned(value)
	--: is(value, Sync_gives_rooms_leave_value_timeline_events_item_unsigned)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.age
	if v1 ~= nil then fields.age = M.write_number(v1) end
	local v2 = value.membership
	if v2 ~= nil then fields.membership = M.write_text(v2) end
	local v3 = value.prev_content
	if v3 ~= nil then fields.prev_content = M.write_Map_of_any(v3) end
	local v4 = value.redacted_because
	if v4 ~= nil then fields.redacted_because = M.write_Map_of_any(v4) end
	local v5 = value.transaction_id
	if v5 ~= nil then fields.transaction_id = M.write_text(v5) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_timeline_events_item_unsigned, { Sync_gives_rooms_leave_value_timeline_events_item_unsigned }, { Json })
function M.read_Sync_gives_rooms_leave_value_timeline_events_item_unsigned(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_number(fields.age)
	if v1 == nil and M.is_something(fields.age) then return nil end
	local v2 = M.read_text(fields.membership)
	if v2 == nil and M.is_something(fields.membership) then return nil end
	local v3 = M.read_Map_of_any(fields.prev_content)
	if v3 == nil and M.is_something(fields.prev_content) then return nil end
	local v4 = M.read_Map_of_any(fields.redacted_because)
	if v4 == nil and M.is_something(fields.redacted_because) then return nil end
	local v5 = M.read_text(fields.transaction_id)
	if v5 == nil and M.is_something(fields.transaction_id) then return nil end
	return { age = v1, membership = v2, prev_content = v3, redacted_because = v4, transaction_id = v5 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_timeline_events_item_unsigned, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_timeline_events_item_unsigned) })

function M.write_Sync_gives_rooms_leave_value_timeline_events_item(value)
	--: is(value, Sync_gives_rooms_leave_value_timeline_events_item)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.write_Map_of_any(value.content)
	fields.event_id = M.write_text(value.event_id)
	fields.origin_server_ts = M.write_number(value.origin_server_ts)
	fields.sender = M.write_text(value.sender)
	local v5 = value.state_key
	if v5 ~= nil then fields.state_key = M.write_text(v5) end
	fields.type = M.write_text(value.type)
	local v7 = value.unsigned
	if v7 ~= nil then fields.unsigned = M.write_Sync_gives_rooms_leave_value_timeline_events_item_unsigned(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_timeline_events_item, { Sync_gives_rooms_leave_value_timeline_events_item }, { Json })
function M.read_Sync_gives_rooms_leave_value_timeline_events_item(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_any(fields.content)
	if v1 == nil then return nil end
	local v2 = M.read_text(fields.event_id)
	if v2 == nil then return nil end
	local v3 = M.read_number(fields.origin_server_ts)
	if v3 == nil then return nil end
	local v4 = M.read_text(fields.sender)
	if v4 == nil then return nil end
	local v5 = M.read_text(fields.state_key)
	if v5 == nil and M.is_something(fields.state_key) then return nil end
	local v6 = M.read_text(fields.type)
	if v6 == nil then return nil end
	local v7 = M.read_Sync_gives_rooms_leave_value_timeline_events_item_unsigned(fields.unsigned)
	if v7 == nil and M.is_something(fields.unsigned) then return nil end
	return { content = v1, event_id = v2, origin_server_ts = v3, sender = v4, state_key = v5, type = v6, unsigned = v7 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_timeline_events_item, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_timeline_events_item) })

function M.write_List_of_Sync_gives_rooms_leave_value_timeline_events_item(value)
	--: is(value, List(Sync_gives_rooms_leave_value_timeline_events_item))
	local items = {}
	--: is(items, List(Json))
	for i, one in ipairs(value) do items[i] = M.write_Sync_gives_rooms_leave_value_timeline_events_item(one) end
	return { is = "list", items = items }
end
--: is_function(M.write_List_of_Sync_gives_rooms_leave_value_timeline_events_item, { List(Sync_gives_rooms_leave_value_timeline_events_item) }, { Json })
function M.read_List_of_Sync_gives_rooms_leave_value_timeline_events_item(value)
	--: is(value, Optional(Json))
	local items, own = schema.items(value), {}
	--: is(own, List(Sync_gives_rooms_leave_value_timeline_events_item))
	if not items then return nil end
	for i, each in ipairs(items) do
		local one = M.read_Sync_gives_rooms_leave_value_timeline_events_item(each)
		if one == nil then return nil end
		own[i] = one
	end
	return own
end
--: is_function(M.read_List_of_Sync_gives_rooms_leave_value_timeline_events_item, { Optional(Json) }, { Optional(List(Sync_gives_rooms_leave_value_timeline_events_item)) })

function M.write_Sync_gives_rooms_leave_value_timeline(value)
	--: is(value, Sync_gives_rooms_leave_value_timeline)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.events = M.write_List_of_Sync_gives_rooms_leave_value_timeline_events_item(value.events)
	local v2 = value.limited
	if v2 ~= nil then fields.limited = M.write_boolean(v2) end
	local v3 = value.prev_batch
	if v3 ~= nil then fields.prev_batch = M.write_text(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value_timeline, { Sync_gives_rooms_leave_value_timeline }, { Json })
function M.read_Sync_gives_rooms_leave_value_timeline(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_List_of_Sync_gives_rooms_leave_value_timeline_events_item(fields.events)
	if v1 == nil then return nil end
	local v2 = M.read_boolean(fields.limited)
	if v2 == nil and M.is_something(fields.limited) then return nil end
	local v3 = M.read_text(fields.prev_batch)
	if v3 == nil and M.is_something(fields.prev_batch) then return nil end
	return { events = v1, limited = v2, prev_batch = v3 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value_timeline, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value_timeline) })

function M.write_Sync_gives_rooms_leave_value(value)
	--: is(value, Sync_gives_rooms_leave_value)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.account_data
	if v1 ~= nil then fields.account_data = M.write_Sync_gives_rooms_leave_value_account_data(v1) end
	local v2 = value.state
	if v2 ~= nil then fields.state = M.write_Sync_gives_rooms_leave_value_state(v2) end
	local v3 = value.timeline
	if v3 ~= nil then fields.timeline = M.write_Sync_gives_rooms_leave_value_timeline(v3) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms_leave_value, { Sync_gives_rooms_leave_value }, { Json })
function M.read_Sync_gives_rooms_leave_value(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Sync_gives_rooms_leave_value_account_data(fields.account_data)
	if v1 == nil and M.is_something(fields.account_data) then return nil end
	local v2 = M.read_Sync_gives_rooms_leave_value_state(fields.state)
	if v2 == nil and M.is_something(fields.state) then return nil end
	local v3 = M.read_Sync_gives_rooms_leave_value_timeline(fields.timeline)
	if v3 == nil and M.is_something(fields.timeline) then return nil end
	return { account_data = v1, state = v2, timeline = v3 }
end
--: is_function(M.read_Sync_gives_rooms_leave_value, { Optional(Json) }, { Optional(Sync_gives_rooms_leave_value) })

function M.write_Map_of_Sync_gives_rooms_leave_value(value)
	--: is(value, Map(String, Sync_gives_rooms_leave_value))
	local fields = {}
	--: is(fields, schema.Fields)
	for name, one in pairs(value) do fields[name] = M.write_Sync_gives_rooms_leave_value(one) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Map_of_Sync_gives_rooms_leave_value, { Map(String, Sync_gives_rooms_leave_value) }, { Json })
function M.read_Map_of_Sync_gives_rooms_leave_value(value)
	--: is(value, Optional(Json))
	local fields, own = schema.fields(value), {}
	--: is(own, Map(String, Sync_gives_rooms_leave_value))
	if not fields then return nil end
	for name, each in pairs(fields) do
		local one = M.read_Sync_gives_rooms_leave_value(each)
		if one == nil then return nil end
		own[name] = one
	end
	return own
end
--: is_function(M.read_Map_of_Sync_gives_rooms_leave_value, { Optional(Json) }, { Optional(Map(String, Sync_gives_rooms_leave_value)) })

function M.write_Sync_gives_rooms(value)
	--: is(value, Sync_gives_rooms)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.invite
	if v1 ~= nil then fields.invite = M.write_Map_of_Sync_gives_rooms_invite_value(v1) end
	local v2 = value.join
	if v2 ~= nil then fields.join = M.write_Map_of_Sync_gives_rooms_join_value(v2) end
	local v3 = value.knock
	if v3 ~= nil then fields.knock = M.write_Map_of_Sync_gives_rooms_knock_value(v3) end
	local v4 = value.leave
	if v4 ~= nil then fields.leave = M.write_Map_of_Sync_gives_rooms_leave_value(v4) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives_rooms, { Sync_gives_rooms }, { Json })
function M.read_Sync_gives_rooms(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Map_of_Sync_gives_rooms_invite_value(fields.invite)
	if v1 == nil and M.is_something(fields.invite) then return nil end
	local v2 = M.read_Map_of_Sync_gives_rooms_join_value(fields.join)
	if v2 == nil and M.is_something(fields.join) then return nil end
	local v3 = M.read_Map_of_Sync_gives_rooms_knock_value(fields.knock)
	if v3 == nil and M.is_something(fields.knock) then return nil end
	local v4 = M.read_Map_of_Sync_gives_rooms_leave_value(fields.leave)
	if v4 == nil and M.is_something(fields.leave) then return nil end
	return { invite = v1, join = v2, knock = v3, leave = v4 }
end
--: is_function(M.read_Sync_gives_rooms, { Optional(Json) }, { Optional(Sync_gives_rooms) })

function M.write_Sync_gives(value)
	--: is(value, Sync_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	local v1 = value.account_data
	if v1 ~= nil then fields.account_data = M.write_Sync_gives_account_data(v1) end
	local v2 = value.device_lists
	if v2 ~= nil then fields.device_lists = M.write_Map_of_any(v2) end
	local v3 = value.device_one_time_keys_count
	if v3 ~= nil then fields.device_one_time_keys_count = M.write_Map_of_number(v3) end
	fields.next_batch = M.write_text(value.next_batch)
	local v5 = value.presence
	if v5 ~= nil then fields.presence = M.write_Sync_gives_presence(v5) end
	local v6 = value.rooms
	if v6 ~= nil then fields.rooms = M.write_Sync_gives_rooms(v6) end
	local v7 = value.to_device
	if v7 ~= nil then fields.to_device = M.write_Map_of_any(v7) end
	return { is = "object", fields = fields }
end
--: is_function(M.write_Sync_gives, { Sync_gives }, { Json })
function M.read_Sync_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_Sync_gives_account_data(fields.account_data)
	if v1 == nil and M.is_something(fields.account_data) then return nil end
	local v2 = M.read_Map_of_any(fields.device_lists)
	if v2 == nil and M.is_something(fields.device_lists) then return nil end
	local v3 = M.read_Map_of_number(fields.device_one_time_keys_count)
	if v3 == nil and M.is_something(fields.device_one_time_keys_count) then return nil end
	local v4 = M.read_text(fields.next_batch)
	if v4 == nil then return nil end
	local v5 = M.read_Sync_gives_presence(fields.presence)
	if v5 == nil and M.is_something(fields.presence) then return nil end
	local v6 = M.read_Sync_gives_rooms(fields.rooms)
	if v6 == nil and M.is_something(fields.rooms) then return nil end
	local v7 = M.read_Map_of_any(fields.to_device)
	if v7 == nil and M.is_something(fields.to_device) then return nil end
	return { account_data = v1, device_lists = v2, device_one_time_keys_count = v3, next_batch = v4, presence = v5, rooms = v6, to_device = v7 }
end
--: is_function(M.read_Sync_gives, { Optional(Json) }, { Optional(Sync_gives) })

function M.write_UploadContent_gives(value)
	--: is(value, UploadContent_gives)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content_uri = M.write_text(value.content_uri)
	return { is = "object", fields = fields }
end
--: is_function(M.write_UploadContent_gives, { UploadContent_gives }, { Json })
function M.read_UploadContent_gives(value)
	--: is(value, Optional(Json))
	local fields = schema.fields(value)
	if not fields then return nil end
	local v1 = M.read_text(fields.content_uri)
	if v1 == nil then return nil end
	return { content_uri = v1 }
end
--: is_function(M.read_UploadContent_gives, { Optional(Json) }, { Optional(UploadContent_gives) })

function M.getContentAuthed(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetContentAuthed_takes)
	--: is(done, Function({ Optional(String), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.serverName = M.write_text(arguments.serverName)
	own.mediaId = M.write_text(arguments.mediaId)
	local v3 = arguments.timeout_ms
	if v3 ~= nil then own.timeout_ms = M.write_number(v3) end
	return connection.call("getContentAuthed", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_text(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getContentAuthed, { services.Connection, GetContentAuthed_takes, Function({ Optional(String), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getRelatingEventsWithRelType(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetRelatingEventsWithRelType_takes)
	--: is(done, Function({ Optional(GetRelatingEventsWithRelType_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	own.eventId = M.write_text(arguments.eventId)
	own.relType = M.write_text(arguments.relType)
	local v4 = arguments.from
	if v4 ~= nil then own.from = M.write_text(v4) end
	local v5 = arguments.to
	if v5 ~= nil then own.to = M.write_text(v5) end
	local v6 = arguments.limit
	if v6 ~= nil then own.limit = M.write_number(v6) end
	local v7 = arguments.dir
	if v7 ~= nil then own.dir = M.write_text(v7) end
	local v8 = arguments.recurse
	if v8 ~= nil then own.recurse = M.write_boolean(v8) end
	return connection.call("getRelatingEventsWithRelType", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetRelatingEventsWithRelType_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getRelatingEventsWithRelType, { services.Connection, GetRelatingEventsWithRelType_takes, Function({ Optional(GetRelatingEventsWithRelType_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.createRoom(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, CreateRoom_takes)
	--: is(done, Function({ Optional(CreateRoom_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.body = M.write_CreateRoom_body(arguments.body)
	return connection.call("createRoom", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_CreateRoom_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.createRoom, { services.Connection, CreateRoom_takes, Function({ Optional(CreateRoom_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.joinRoom(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, JoinRoom_takes)
	--: is(done, Function({ Optional(JoinRoom_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomIdOrAlias = M.write_text(arguments.roomIdOrAlias)
	local v2 = arguments.server_name
	if v2 ~= nil then own.server_name = M.write_List_of_text(v2) end
	own.body = M.write_JoinRoom_body(arguments.body)
	return connection.call("joinRoom", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_JoinRoom_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.joinRoom, { services.Connection, JoinRoom_takes, Function({ Optional(JoinRoom_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.register(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Register_takes)
	--: is(done, Function({ Optional(Register_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.kind
	if v1 ~= nil then own.kind = M.write_text(v1) end
	own.body = M.write_Register_body(arguments.body)
	return connection.call("register", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Register_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.register, { services.Connection, Register_takes, Function({ Optional(Register_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getOneRoomEvent(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetOneRoomEvent_takes)
	--: is(done, Function({ Optional(GetOneRoomEvent_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	own.eventId = M.write_text(arguments.eventId)
	return connection.call("getOneRoomEvent", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetOneRoomEvent_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getOneRoomEvent, { services.Connection, GetOneRoomEvent_takes, Function({ Optional(GetOneRoomEvent_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getJoinedMembersByRoom(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetJoinedMembersByRoom_takes)
	--: is(done, Function({ Optional(GetJoinedMembersByRoom_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	return connection.call("getJoinedMembersByRoom", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetJoinedMembersByRoom_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getJoinedMembersByRoom, { services.Connection, GetJoinedMembersByRoom_takes, Function({ Optional(GetJoinedMembersByRoom_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.getRoomEvents(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, GetRoomEvents_takes)
	--: is(done, Function({ Optional(GetRoomEvents_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	local v2 = arguments.from
	if v2 ~= nil then own.from = M.write_text(v2) end
	local v3 = arguments.to
	if v3 ~= nil then own.to = M.write_text(v3) end
	own.dir = M.write_text(arguments.dir)
	local v5 = arguments.limit
	if v5 ~= nil then own.limit = M.write_number(v5) end
	local v6 = arguments.filter
	if v6 ~= nil then own.filter = M.write_text(v6) end
	return connection.call("getRoomEvents", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_GetRoomEvents_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.getRoomEvents, { services.Connection, GetRoomEvents_takes, Function({ Optional(GetRoomEvents_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.redactEvent(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, RedactEvent_takes)
	--: is(done, Function({ Optional(RedactEvent_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	own.eventId = M.write_text(arguments.eventId)
	own.txnId = M.write_text(arguments.txnId)
	own.body = M.write_RedactEvent_body(arguments.body)
	return connection.call("redactEvent", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_RedactEvent_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.redactEvent, { services.Connection, RedactEvent_takes, Function({ Optional(RedactEvent_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.sendMessage(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, SendMessage_takes)
	--: is(done, Function({ Optional(SendMessage_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	own.roomId = M.write_text(arguments.roomId)
	own.eventType = M.write_text(arguments.eventType)
	own.txnId = M.write_text(arguments.txnId)
	own.body = M.write_Map_of_any(arguments.body)
	return connection.call("sendMessage", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_SendMessage_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.sendMessage, { services.Connection, SendMessage_takes, Function({ Optional(SendMessage_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.sync(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, Sync_takes)
	--: is(done, Function({ Optional(Sync_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.filter
	if v1 ~= nil then own.filter = M.write_text(v1) end
	local v2 = arguments.since
	if v2 ~= nil then own.since = M.write_text(v2) end
	local v3 = arguments.full_state
	if v3 ~= nil then own.full_state = M.write_boolean(v3) end
	local v4 = arguments.set_presence
	if v4 ~= nil then own.set_presence = M.write_text(v4) end
	local v5 = arguments.timeout
	if v5 ~= nil then own.timeout = M.write_number(v5) end
	return connection.call("sync", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_Sync_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.sync, { services.Connection, Sync_takes, Function({ Optional(Sync_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

function M.uploadContent(connection, arguments, done, hearing)
	--: is(connection, services.Connection)
	--: is(arguments, UploadContent_takes)
	--: is(done, Function({ Optional(UploadContent_gives), services.Outcome }, {}))
	--: is(hearing, Optional(Hearing))
	local own = {}
	--: is(own, services.Arguments)
	local v1 = arguments.filename
	if v1 ~= nil then own.filename = M.write_text(v1) end
	own.body = M.write_text(arguments.body)
	return connection.call("uploadContent", own, { part = hearing and hearing.part, progress = hearing and hearing.progress, ended = function(outcome)
		if outcome.is == "answer" then done(M.read_UploadContent_gives(outcome.value), outcome) else done(nil, outcome) end
	end })
end
--: is_function(M.uploadContent, { services.Connection, UploadContent_takes, Function({ Optional(UploadContent_gives), services.Outcome }, {}), Optional(Hearing) }, { services.Call })

return M
