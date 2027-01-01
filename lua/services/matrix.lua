-- From matrix.json. Made by lua/net/from_specifications/generate_module.lua: don't change it here.
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
--: GetContentAuthed_arguments = { serverName = String, mediaId = String, timeout_ms = Optional(Number) }
--: GetRelatingEventsWithRelType_arguments = { roomId = String, eventId = String, relType = String, from = Optional(String), to = Optional(String), limit = Optional(Number), dir = Optional(OneOf("b", "f")), recurse = Optional(Boolean) }
--: GetRelatingEventsWithRelType_result_chunk_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRelatingEventsWithRelType_result_chunk_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRelatingEventsWithRelType_result_chunk_item_unsigned), room_id = String }
--: GetRelatingEventsWithRelType_result = { next_batch = Optional(String), prev_batch = Optional(String), recursion_depth = Optional(Number), chunk = List(GetRelatingEventsWithRelType_result_chunk_item) }
--: CreateRoom_body_initial_state_item = { content = Map(String, Json), state_key = Optional(String), type = String }
--: CreateRoom_body_invite_3pid_item = { address = String, id_access_token = String, id_server = String, medium = String }
--: CreateRoom_body = { creation_content = Optional(Map(String, Json)), initial_state = Optional(List(CreateRoom_body_initial_state_item)), invite = Optional(List(String)), invite_3pid = Optional(List(CreateRoom_body_invite_3pid_item)), is_direct = Optional(Boolean), name = Optional(String), power_level_content_override = Optional(Map(String, Json)), preset = Optional(String), room_alias_name = Optional(String), room_version = Optional(String), topic = Optional(String), visibility = Optional(String) }
--: CreateRoom_arguments = { body = CreateRoom_body }
--: CreateRoom_result = { room_id = String }
--: JoinRoom_body_third_party_signed = { mxid = String, sender = String, signatures = Map(String, Map(String, String)), token = String }
--: JoinRoom_body = { reason = Optional(String), third_party_signed = Optional(JoinRoom_body_third_party_signed) }
--: JoinRoom_arguments = { roomIdOrAlias = String, server_name = Optional(List(String)), body = JoinRoom_body }
--: JoinRoom_result = { room_id = String }
--: Register_body_auth = { session = Optional(String), type = Optional(String) }
--: Register_body = { auth = Optional(Register_body_auth), device_id = Optional(String), inhibit_login = Optional(Boolean), initial_device_display_name = Optional(String), password = Optional(String), refresh_token = Optional(Boolean), username = Optional(String) }
--: Register_arguments = { kind = Optional(OneOf("guest", "user")), body = Register_body }
--: Register_result = { access_token = Optional(String), device_id = Optional(String), expires_in_ms = Optional(Number), home_server = Optional(String), refresh_token = Optional(String), user_id = String }
--: GetOneRoomEvent_arguments = { roomId = String, eventId = String }
--: GetOneRoomEvent_result_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetOneRoomEvent_result = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetOneRoomEvent_result_unsigned), room_id = String }
--: GetJoinedMembersByRoom_arguments = { roomId = String }
--: GetJoinedMembersByRoom_result_joined_value = { avatar_url = Optional(String), display_name = Optional(String) }
--: GetJoinedMembersByRoom_result = { joined = Optional(Map(String, GetJoinedMembersByRoom_result_joined_value)) }
--: GetRoomEvents_arguments = { roomId = String, from = Optional(String), to = Optional(String), dir = OneOf("b", "f"), limit = Optional(Number), filter = Optional(String) }
--: GetRoomEvents_result_chunk_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRoomEvents_result_chunk_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRoomEvents_result_chunk_item_unsigned), room_id = String }
--: GetRoomEvents_result_state_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: GetRoomEvents_result_state_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(GetRoomEvents_result_state_item_unsigned), room_id = String }
--: GetRoomEvents_result = { chunk = List(GetRoomEvents_result_chunk_item), ["end"] = Optional(String), start = String, state = Optional(List(GetRoomEvents_result_state_item)) }
--: RedactEvent_body = { reason = Optional(String) }
--: RedactEvent_arguments = { roomId = String, eventId = String, txnId = String, body = RedactEvent_body }
--: RedactEvent_result = { event_id = Optional(String) }
--: SendMessage_arguments = { roomId = String, eventType = String, txnId = String, body = Map(String, Json) }
--: SendMessage_result = { event_id = String }
--: Sync_arguments = { filter = Optional(String), since = Optional(String), full_state = Optional(Boolean), set_presence = Optional(OneOf("offline", "online", "unavailable")), timeout = Optional(Number) }
--: Sync_result_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_result_account_data = { events = Optional(List(Sync_result_account_data_events_item)) }
--: Sync_result_presence_events_item = { content = Map(String, Json), type = String }
--: Sync_result_presence = { events = Optional(List(Sync_result_presence_events_item)) }
--: Sync_result_rooms_invite_value_invite_state_events_item = { content = Map(String, Json), sender = String, state_key = String, type = String }
--: Sync_result_rooms_invite_value_invite_state = { events = Optional(List(Sync_result_rooms_invite_value_invite_state_events_item)) }
--: Sync_result_rooms_invite_value = { invite_state = Optional(Sync_result_rooms_invite_value_invite_state) }
--: Sync_result_rooms_join_value_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_result_rooms_join_value_account_data = { events = Optional(List(Sync_result_rooms_join_value_account_data_events_item)) }
--: Sync_result_rooms_join_value_ephemeral_events_item = { content = Map(String, Json), type = String }
--: Sync_result_rooms_join_value_ephemeral = { events = Optional(List(Sync_result_rooms_join_value_ephemeral_events_item)) }
--: Sync_result_rooms_join_value_state_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_result_rooms_join_value_state_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_result_rooms_join_value_state_events_item_unsigned) }
--: Sync_result_rooms_join_value_state = { events = Optional(List(Sync_result_rooms_join_value_state_events_item)) }
--: Sync_result_rooms_join_value_summary = { ["m.heroes"] = Optional(List(String)), ["m.invited_member_count"] = Optional(Number), ["m.joined_member_count"] = Optional(Number) }
--: Sync_result_rooms_join_value_timeline_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_result_rooms_join_value_timeline_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_result_rooms_join_value_timeline_events_item_unsigned) }
--: Sync_result_rooms_join_value_timeline = { events = List(Sync_result_rooms_join_value_timeline_events_item), limited = Optional(Boolean), prev_batch = Optional(String) }
--: Sync_result_rooms_join_value_unread_notifications = { highlight_count = Optional(Number), notification_count = Optional(Number) }
--: Sync_result_rooms_join_value_unread_thread_notifications_value = { highlight_count = Optional(Number), notification_count = Optional(Number) }
--: Sync_result_rooms_join_value = { account_data = Optional(Sync_result_rooms_join_value_account_data), ephemeral = Optional(Sync_result_rooms_join_value_ephemeral), state = Optional(Sync_result_rooms_join_value_state), summary = Optional(Sync_result_rooms_join_value_summary), timeline = Optional(Sync_result_rooms_join_value_timeline), unread_notifications = Optional(Sync_result_rooms_join_value_unread_notifications), unread_thread_notifications = Optional(Map(String, Sync_result_rooms_join_value_unread_thread_notifications_value)) }
--: Sync_result_rooms_knock_value_knock_state_events_item = { content = Map(String, Json), sender = String, state_key = String, type = String }
--: Sync_result_rooms_knock_value_knock_state = { events = Optional(List(Sync_result_rooms_knock_value_knock_state_events_item)) }
--: Sync_result_rooms_knock_value = { knock_state = Optional(Sync_result_rooms_knock_value_knock_state) }
--: Sync_result_rooms_leave_value_account_data_events_item = { content = Map(String, Json), type = String }
--: Sync_result_rooms_leave_value_account_data = { events = Optional(List(Sync_result_rooms_leave_value_account_data_events_item)) }
--: Sync_result_rooms_leave_value_state_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_result_rooms_leave_value_state_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_result_rooms_leave_value_state_events_item_unsigned) }
--: Sync_result_rooms_leave_value_state = { events = Optional(List(Sync_result_rooms_leave_value_state_events_item)) }
--: Sync_result_rooms_leave_value_timeline_events_item_unsigned = { age = Optional(Number), membership = Optional(String), prev_content = Optional(Map(String, Json)), redacted_because = Optional(Map(String, Json)), transaction_id = Optional(String) }
--: Sync_result_rooms_leave_value_timeline_events_item = { content = Map(String, Json), event_id = String, origin_server_ts = Number, sender = String, state_key = Optional(String), type = String, unsigned = Optional(Sync_result_rooms_leave_value_timeline_events_item_unsigned) }
--: Sync_result_rooms_leave_value_timeline = { events = List(Sync_result_rooms_leave_value_timeline_events_item), limited = Optional(Boolean), prev_batch = Optional(String) }
--: Sync_result_rooms_leave_value = { account_data = Optional(Sync_result_rooms_leave_value_account_data), state = Optional(Sync_result_rooms_leave_value_state), timeline = Optional(Sync_result_rooms_leave_value_timeline) }
--: Sync_result_rooms = { invite = Optional(Map(String, Sync_result_rooms_invite_value)), join = Optional(Map(String, Sync_result_rooms_join_value)), knock = Optional(Map(String, Sync_result_rooms_knock_value)), leave = Optional(Map(String, Sync_result_rooms_leave_value)) }
--: Sync_result = { account_data = Optional(Sync_result_account_data), device_lists = Optional(Map(String, Json)), device_one_time_keys_count = Optional(Map(String, Number)), next_batch = String, presence = Optional(Sync_result_presence), rooms = Optional(Sync_result_rooms), to_device = Optional(Map(String, Json)) }
--: UploadContent_arguments = { filename = Optional(String), body = String }
--: UploadContent_result = { content_uri = String }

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

function M.json_from_GetRelatingEventsWithRelType_result_chunk_item_unsigned(value)
	--: is(value, GetRelatingEventsWithRelType_result_chunk_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.GetRelatingEventsWithRelType_result_chunk_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRelatingEventsWithRelType_result_chunk_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_GetRelatingEventsWithRelType_result_chunk_item(value)
	--: is(value, GetRelatingEventsWithRelType_result_chunk_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_GetRelatingEventsWithRelType_result_chunk_item_unsigned(value_7) end
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.GetRelatingEventsWithRelType_result_chunk_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRelatingEventsWithRelType_result_chunk_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.GetRelatingEventsWithRelType_result_chunk_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	local value_8 = M.text_from_json(fields.room_id)
	if value_8 == nil then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7, room_id = value_8 }
end

function M.json_from_List_of_GetRelatingEventsWithRelType_result_chunk_item(value)
	--: is(value, List(GetRelatingEventsWithRelType_result_chunk_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_GetRelatingEventsWithRelType_result_chunk_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_GetRelatingEventsWithRelType_result_chunk_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetRelatingEventsWithRelType_result_chunk_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(GetRelatingEventsWithRelType_result_chunk_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.GetRelatingEventsWithRelType_result_chunk_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetRelatingEventsWithRelType_result(value)
	--: is(value, GetRelatingEventsWithRelType_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.next_batch
	if value_1 ~= nil then fields.next_batch = M.json_from_text(value_1) end
	local value_2 = value.prev_batch
	if value_2 ~= nil then fields.prev_batch = M.json_from_text(value_2) end
	local value_3 = value.recursion_depth
	if value_3 ~= nil then fields.recursion_depth = M.json_from_number(value_3) end
	fields.chunk = M.json_from_List_of_GetRelatingEventsWithRelType_result_chunk_item(value.chunk)
	return { discriminator = "object", fields = fields }
end
function M.GetRelatingEventsWithRelType_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRelatingEventsWithRelType_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.next_batch)
	if value_1 == nil and M.is_not_null(fields.next_batch) then return nil end
	local value_2 = M.text_from_json(fields.prev_batch)
	if value_2 == nil and M.is_not_null(fields.prev_batch) then return nil end
	local value_3 = M.number_from_json(fields.recursion_depth)
	if value_3 == nil and M.is_not_null(fields.recursion_depth) then return nil end
	local value_4 = M.List_of_GetRelatingEventsWithRelType_result_chunk_item_from_json(fields.chunk)
	if value_4 == nil then return nil end
	return { next_batch = value_1, prev_batch = value_2, recursion_depth = value_3, chunk = value_4 }
end

function M.json_from_CreateRoom_body_initial_state_item(value)
	--: is(value, CreateRoom_body_initial_state_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	local value_2 = value.state_key
	if value_2 ~= nil then fields.state_key = M.json_from_text(value_2) end
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.CreateRoom_body_initial_state_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CreateRoom_body_initial_state_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.state_key)
	if value_2 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_3 = M.text_from_json(fields.type)
	if value_3 == nil then return nil end
	return { content = value_1, state_key = value_2, type = value_3 }
end

function M.json_from_List_of_CreateRoom_body_initial_state_item(value)
	--: is(value, List(CreateRoom_body_initial_state_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_CreateRoom_body_initial_state_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_CreateRoom_body_initial_state_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(CreateRoom_body_initial_state_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(CreateRoom_body_initial_state_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.CreateRoom_body_initial_state_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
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

function M.json_from_CreateRoom_body_invite_3pid_item(value)
	--: is(value, CreateRoom_body_invite_3pid_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.address = M.json_from_text(value.address)
	fields.id_access_token = M.json_from_text(value.id_access_token)
	fields.id_server = M.json_from_text(value.id_server)
	fields.medium = M.json_from_text(value.medium)
	return { discriminator = "object", fields = fields }
end
function M.CreateRoom_body_invite_3pid_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CreateRoom_body_invite_3pid_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.address)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.id_access_token)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.id_server)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.medium)
	if value_4 == nil then return nil end
	return { address = value_1, id_access_token = value_2, id_server = value_3, medium = value_4 }
end

function M.json_from_List_of_CreateRoom_body_invite_3pid_item(value)
	--: is(value, List(CreateRoom_body_invite_3pid_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_CreateRoom_body_invite_3pid_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_CreateRoom_body_invite_3pid_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(CreateRoom_body_invite_3pid_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(CreateRoom_body_invite_3pid_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.CreateRoom_body_invite_3pid_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_CreateRoom_body(value)
	--: is(value, CreateRoom_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.creation_content
	if value_1 ~= nil then fields.creation_content = M.json_from_Map_of_any(value_1) end
	local value_2 = value.initial_state
	if value_2 ~= nil then fields.initial_state = M.json_from_List_of_CreateRoom_body_initial_state_item(value_2) end
	local value_3 = value.invite
	if value_3 ~= nil then fields.invite = M.json_from_List_of_text(value_3) end
	local value_4 = value.invite_3pid
	if value_4 ~= nil then fields.invite_3pid = M.json_from_List_of_CreateRoom_body_invite_3pid_item(value_4) end
	local value_5 = value.is_direct
	if value_5 ~= nil then fields.is_direct = M.json_from_boolean(value_5) end
	local value_6 = value.name
	if value_6 ~= nil then fields.name = M.json_from_text(value_6) end
	local value_7 = value.power_level_content_override
	if value_7 ~= nil then fields.power_level_content_override = M.json_from_Map_of_any(value_7) end
	local value_8 = value.preset
	if value_8 ~= nil then fields.preset = M.json_from_text(value_8) end
	local value_9 = value.room_alias_name
	if value_9 ~= nil then fields.room_alias_name = M.json_from_text(value_9) end
	local value_10 = value.room_version
	if value_10 ~= nil then fields.room_version = M.json_from_text(value_10) end
	local value_11 = value.topic
	if value_11 ~= nil then fields.topic = M.json_from_text(value_11) end
	local value_12 = value.visibility
	if value_12 ~= nil then fields.visibility = M.json_from_text(value_12) end
	return { discriminator = "object", fields = fields }
end
function M.CreateRoom_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CreateRoom_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.creation_content)
	if value_1 == nil and M.is_not_null(fields.creation_content) then return nil end
	local value_2 = M.List_of_CreateRoom_body_initial_state_item_from_json(fields.initial_state)
	if value_2 == nil and M.is_not_null(fields.initial_state) then return nil end
	local value_3 = M.List_of_text_from_json(fields.invite)
	if value_3 == nil and M.is_not_null(fields.invite) then return nil end
	local value_4 = M.List_of_CreateRoom_body_invite_3pid_item_from_json(fields.invite_3pid)
	if value_4 == nil and M.is_not_null(fields.invite_3pid) then return nil end
	local value_5 = M.boolean_from_json(fields.is_direct)
	if value_5 == nil and M.is_not_null(fields.is_direct) then return nil end
	local value_6 = M.text_from_json(fields.name)
	if value_6 == nil and M.is_not_null(fields.name) then return nil end
	local value_7 = M.Map_of_any_from_json(fields.power_level_content_override)
	if value_7 == nil and M.is_not_null(fields.power_level_content_override) then return nil end
	local value_8 = M.text_from_json(fields.preset)
	if value_8 == nil and M.is_not_null(fields.preset) then return nil end
	local value_9 = M.text_from_json(fields.room_alias_name)
	if value_9 == nil and M.is_not_null(fields.room_alias_name) then return nil end
	local value_10 = M.text_from_json(fields.room_version)
	if value_10 == nil and M.is_not_null(fields.room_version) then return nil end
	local value_11 = M.text_from_json(fields.topic)
	if value_11 == nil and M.is_not_null(fields.topic) then return nil end
	local value_12 = M.text_from_json(fields.visibility)
	if value_12 == nil and M.is_not_null(fields.visibility) then return nil end
	return { creation_content = value_1, initial_state = value_2, invite = value_3, invite_3pid = value_4, is_direct = value_5, name = value_6, power_level_content_override = value_7, preset = value_8, room_alias_name = value_9, room_version = value_10, topic = value_11, visibility = value_12 }
end

function M.json_from_CreateRoom_result(value)
	--: is(value, CreateRoom_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.CreateRoom_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(CreateRoom_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.room_id)
	if value_1 == nil then return nil end
	return { room_id = value_1 }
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

function M.json_from_Map_of_Map_of_text(value)
	--: is(value, Map(String, Map(String, String)))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Map_of_text(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Map_of_text_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Map(String, String))))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Map(String, String)))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Map_of_text_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_JoinRoom_body_third_party_signed(value)
	--: is(value, JoinRoom_body_third_party_signed)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.mxid = M.json_from_text(value.mxid)
	fields.sender = M.json_from_text(value.sender)
	fields.signatures = M.json_from_Map_of_Map_of_text(value.signatures)
	fields.token = M.json_from_text(value.token)
	return { discriminator = "object", fields = fields }
end
function M.JoinRoom_body_third_party_signed_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(JoinRoom_body_third_party_signed))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.mxid)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.sender)
	if value_2 == nil then return nil end
	local value_3 = M.Map_of_Map_of_text_from_json(fields.signatures)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.token)
	if value_4 == nil then return nil end
	return { mxid = value_1, sender = value_2, signatures = value_3, token = value_4 }
end

function M.json_from_JoinRoom_body(value)
	--: is(value, JoinRoom_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.reason
	if value_1 ~= nil then fields.reason = M.json_from_text(value_1) end
	local value_2 = value.third_party_signed
	if value_2 ~= nil then fields.third_party_signed = M.json_from_JoinRoom_body_third_party_signed(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.JoinRoom_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(JoinRoom_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.reason)
	if value_1 == nil and M.is_not_null(fields.reason) then return nil end
	local value_2 = M.JoinRoom_body_third_party_signed_from_json(fields.third_party_signed)
	if value_2 == nil and M.is_not_null(fields.third_party_signed) then return nil end
	return { reason = value_1, third_party_signed = value_2 }
end

function M.json_from_JoinRoom_result(value)
	--: is(value, JoinRoom_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.JoinRoom_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(JoinRoom_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.room_id)
	if value_1 == nil then return nil end
	return { room_id = value_1 }
end

function M.json_from_Register_body_auth(value)
	--: is(value, Register_body_auth)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.session
	if value_1 ~= nil then fields.session = M.json_from_text(value_1) end
	local value_2 = value.type
	if value_2 ~= nil then fields.type = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Register_body_auth_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Register_body_auth))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.session)
	if value_1 == nil and M.is_not_null(fields.session) then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil and M.is_not_null(fields.type) then return nil end
	return { session = value_1, type = value_2 }
end

function M.json_from_Register_body(value)
	--: is(value, Register_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.auth
	if value_1 ~= nil then fields.auth = M.json_from_Register_body_auth(value_1) end
	local value_2 = value.device_id
	if value_2 ~= nil then fields.device_id = M.json_from_text(value_2) end
	local value_3 = value.inhibit_login
	if value_3 ~= nil then fields.inhibit_login = M.json_from_boolean(value_3) end
	local value_4 = value.initial_device_display_name
	if value_4 ~= nil then fields.initial_device_display_name = M.json_from_text(value_4) end
	local value_5 = value.password
	if value_5 ~= nil then fields.password = M.json_from_text(value_5) end
	local value_6 = value.refresh_token
	if value_6 ~= nil then fields.refresh_token = M.json_from_boolean(value_6) end
	local value_7 = value.username
	if value_7 ~= nil then fields.username = M.json_from_text(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Register_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Register_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Register_body_auth_from_json(fields.auth)
	if value_1 == nil and M.is_not_null(fields.auth) then return nil end
	local value_2 = M.text_from_json(fields.device_id)
	if value_2 == nil and M.is_not_null(fields.device_id) then return nil end
	local value_3 = M.boolean_from_json(fields.inhibit_login)
	if value_3 == nil and M.is_not_null(fields.inhibit_login) then return nil end
	local value_4 = M.text_from_json(fields.initial_device_display_name)
	if value_4 == nil and M.is_not_null(fields.initial_device_display_name) then return nil end
	local value_5 = M.text_from_json(fields.password)
	if value_5 == nil and M.is_not_null(fields.password) then return nil end
	local value_6 = M.boolean_from_json(fields.refresh_token)
	if value_6 == nil and M.is_not_null(fields.refresh_token) then return nil end
	local value_7 = M.text_from_json(fields.username)
	if value_7 == nil and M.is_not_null(fields.username) then return nil end
	return { auth = value_1, device_id = value_2, inhibit_login = value_3, initial_device_display_name = value_4, password = value_5, refresh_token = value_6, username = value_7 }
end

function M.json_from_Register_result(value)
	--: is(value, Register_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.access_token
	if value_1 ~= nil then fields.access_token = M.json_from_text(value_1) end
	local value_2 = value.device_id
	if value_2 ~= nil then fields.device_id = M.json_from_text(value_2) end
	local value_3 = value.expires_in_ms
	if value_3 ~= nil then fields.expires_in_ms = M.json_from_number(value_3) end
	local value_4 = value.home_server
	if value_4 ~= nil then fields.home_server = M.json_from_text(value_4) end
	local value_5 = value.refresh_token
	if value_5 ~= nil then fields.refresh_token = M.json_from_text(value_5) end
	fields.user_id = M.json_from_text(value.user_id)
	return { discriminator = "object", fields = fields }
end
function M.Register_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Register_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.access_token)
	if value_1 == nil and M.is_not_null(fields.access_token) then return nil end
	local value_2 = M.text_from_json(fields.device_id)
	if value_2 == nil and M.is_not_null(fields.device_id) then return nil end
	local value_3 = M.number_from_json(fields.expires_in_ms)
	if value_3 == nil and M.is_not_null(fields.expires_in_ms) then return nil end
	local value_4 = M.text_from_json(fields.home_server)
	if value_4 == nil and M.is_not_null(fields.home_server) then return nil end
	local value_5 = M.text_from_json(fields.refresh_token)
	if value_5 == nil and M.is_not_null(fields.refresh_token) then return nil end
	local value_6 = M.text_from_json(fields.user_id)
	if value_6 == nil then return nil end
	return { access_token = value_1, device_id = value_2, expires_in_ms = value_3, home_server = value_4, refresh_token = value_5, user_id = value_6 }
end

function M.json_from_GetOneRoomEvent_result_unsigned(value)
	--: is(value, GetOneRoomEvent_result_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.GetOneRoomEvent_result_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOneRoomEvent_result_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_GetOneRoomEvent_result(value)
	--: is(value, GetOneRoomEvent_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_GetOneRoomEvent_result_unsigned(value_7) end
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.GetOneRoomEvent_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetOneRoomEvent_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.GetOneRoomEvent_result_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	local value_8 = M.text_from_json(fields.room_id)
	if value_8 == nil then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7, room_id = value_8 }
end

function M.json_from_GetJoinedMembersByRoom_result_joined_value(value)
	--: is(value, GetJoinedMembersByRoom_result_joined_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.avatar_url
	if value_1 ~= nil then fields.avatar_url = M.json_from_text(value_1) end
	local value_2 = value.display_name
	if value_2 ~= nil then fields.display_name = M.json_from_text(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.GetJoinedMembersByRoom_result_joined_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetJoinedMembersByRoom_result_joined_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.avatar_url)
	if value_1 == nil and M.is_not_null(fields.avatar_url) then return nil end
	local value_2 = M.text_from_json(fields.display_name)
	if value_2 == nil and M.is_not_null(fields.display_name) then return nil end
	return { avatar_url = value_1, display_name = value_2 }
end

function M.json_from_Map_of_GetJoinedMembersByRoom_result_joined_value(value)
	--: is(value, Map(String, GetJoinedMembersByRoom_result_joined_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_GetJoinedMembersByRoom_result_joined_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_GetJoinedMembersByRoom_result_joined_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, GetJoinedMembersByRoom_result_joined_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, GetJoinedMembersByRoom_result_joined_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.GetJoinedMembersByRoom_result_joined_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_GetJoinedMembersByRoom_result(value)
	--: is(value, GetJoinedMembersByRoom_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.joined
	if value_1 ~= nil then fields.joined = M.json_from_Map_of_GetJoinedMembersByRoom_result_joined_value(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.GetJoinedMembersByRoom_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetJoinedMembersByRoom_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_GetJoinedMembersByRoom_result_joined_value_from_json(fields.joined)
	if value_1 == nil and M.is_not_null(fields.joined) then return nil end
	return { joined = value_1 }
end

function M.json_from_GetRoomEvents_result_chunk_item_unsigned(value)
	--: is(value, GetRoomEvents_result_chunk_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.GetRoomEvents_result_chunk_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRoomEvents_result_chunk_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_GetRoomEvents_result_chunk_item(value)
	--: is(value, GetRoomEvents_result_chunk_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_GetRoomEvents_result_chunk_item_unsigned(value_7) end
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.GetRoomEvents_result_chunk_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRoomEvents_result_chunk_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.GetRoomEvents_result_chunk_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	local value_8 = M.text_from_json(fields.room_id)
	if value_8 == nil then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7, room_id = value_8 }
end

function M.json_from_List_of_GetRoomEvents_result_chunk_item(value)
	--: is(value, List(GetRoomEvents_result_chunk_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_GetRoomEvents_result_chunk_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_GetRoomEvents_result_chunk_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetRoomEvents_result_chunk_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(GetRoomEvents_result_chunk_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.GetRoomEvents_result_chunk_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetRoomEvents_result_state_item_unsigned(value)
	--: is(value, GetRoomEvents_result_state_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.GetRoomEvents_result_state_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRoomEvents_result_state_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_GetRoomEvents_result_state_item(value)
	--: is(value, GetRoomEvents_result_state_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_GetRoomEvents_result_state_item_unsigned(value_7) end
	fields.room_id = M.json_from_text(value.room_id)
	return { discriminator = "object", fields = fields }
end
function M.GetRoomEvents_result_state_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRoomEvents_result_state_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.GetRoomEvents_result_state_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	local value_8 = M.text_from_json(fields.room_id)
	if value_8 == nil then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7, room_id = value_8 }
end

function M.json_from_List_of_GetRoomEvents_result_state_item(value)
	--: is(value, List(GetRoomEvents_result_state_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_GetRoomEvents_result_state_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_GetRoomEvents_result_state_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(GetRoomEvents_result_state_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(GetRoomEvents_result_state_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.GetRoomEvents_result_state_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_GetRoomEvents_result(value)
	--: is(value, GetRoomEvents_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.chunk = M.json_from_List_of_GetRoomEvents_result_chunk_item(value.chunk)
	local value_2 = value["end"]
	if value_2 ~= nil then fields["end"] = M.json_from_text(value_2) end
	fields.start = M.json_from_text(value.start)
	local value_4 = value.state
	if value_4 ~= nil then fields.state = M.json_from_List_of_GetRoomEvents_result_state_item(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.GetRoomEvents_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(GetRoomEvents_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_GetRoomEvents_result_chunk_item_from_json(fields.chunk)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields["end"])
	if value_2 == nil and M.is_not_null(fields["end"]) then return nil end
	local value_3 = M.text_from_json(fields.start)
	if value_3 == nil then return nil end
	local value_4 = M.List_of_GetRoomEvents_result_state_item_from_json(fields.state)
	if value_4 == nil and M.is_not_null(fields.state) then return nil end
	return { chunk = value_1, ["end"] = value_2, start = value_3, state = value_4 }
end

function M.json_from_RedactEvent_body(value)
	--: is(value, RedactEvent_body)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.reason
	if value_1 ~= nil then fields.reason = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.RedactEvent_body_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(RedactEvent_body))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.reason)
	if value_1 == nil and M.is_not_null(fields.reason) then return nil end
	return { reason = value_1 }
end

function M.json_from_RedactEvent_result(value)
	--: is(value, RedactEvent_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.event_id
	if value_1 ~= nil then fields.event_id = M.json_from_text(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.RedactEvent_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(RedactEvent_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.event_id)
	if value_1 == nil and M.is_not_null(fields.event_id) then return nil end
	return { event_id = value_1 }
end

function M.json_from_SendMessage_result(value)
	--: is(value, SendMessage_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.event_id = M.json_from_text(value.event_id)
	return { discriminator = "object", fields = fields }
end
function M.SendMessage_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(SendMessage_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.event_id)
	if value_1 == nil then return nil end
	return { event_id = value_1 }
end

function M.json_from_Sync_result_account_data_events_item(value)
	--: is(value, Sync_result_account_data_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_account_data_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { content = value_1, type = value_2 }
end

function M.json_from_List_of_Sync_result_account_data_events_item(value)
	--: is(value, List(Sync_result_account_data_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_account_data_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_account_data_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_account_data_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_account_data_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_account_data(value)
	--: is(value, Sync_result_account_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_account_data_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_account_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_account_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_account_data_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Map_of_number(value)
	--: is(value, Map(String, Number))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_number(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_number_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Number)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Number))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.number_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_presence_events_item(value)
	--: is(value, Sync_result_presence_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_presence_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_presence_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { content = value_1, type = value_2 }
end

function M.json_from_List_of_Sync_result_presence_events_item(value)
	--: is(value, List(Sync_result_presence_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_presence_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_presence_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_presence_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_presence_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_presence_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_presence(value)
	--: is(value, Sync_result_presence)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_presence_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_presence_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_presence))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_presence_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_invite_value_invite_state_events_item(value)
	--: is(value, Sync_result_rooms_invite_value_invite_state_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.sender = M.json_from_text(value.sender)
	fields.state_key = M.json_from_text(value.state_key)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_invite_value_invite_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_invite_value_invite_state_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.sender)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.state_key)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.type)
	if value_4 == nil then return nil end
	return { content = value_1, sender = value_2, state_key = value_3, type = value_4 }
end

function M.json_from_List_of_Sync_result_rooms_invite_value_invite_state_events_item(value)
	--: is(value, List(Sync_result_rooms_invite_value_invite_state_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_invite_value_invite_state_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_invite_value_invite_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_invite_value_invite_state_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_invite_value_invite_state_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_invite_value_invite_state_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_invite_value_invite_state(value)
	--: is(value, Sync_result_rooms_invite_value_invite_state)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_invite_value_invite_state_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_invite_value_invite_state_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_invite_value_invite_state))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_invite_value_invite_state_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_invite_value(value)
	--: is(value, Sync_result_rooms_invite_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.invite_state
	if value_1 ~= nil then fields.invite_state = M.json_from_Sync_result_rooms_invite_value_invite_state(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_invite_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_invite_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Sync_result_rooms_invite_value_invite_state_from_json(fields.invite_state)
	if value_1 == nil and M.is_not_null(fields.invite_state) then return nil end
	return { invite_state = value_1 }
end

function M.json_from_Map_of_Sync_result_rooms_invite_value(value)
	--: is(value, Map(String, Sync_result_rooms_invite_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Sync_result_rooms_invite_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Sync_result_rooms_invite_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Sync_result_rooms_invite_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Sync_result_rooms_invite_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Sync_result_rooms_invite_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_rooms_join_value_account_data_events_item(value)
	--: is(value, Sync_result_rooms_join_value_account_data_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_account_data_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { content = value_1, type = value_2 }
end

function M.json_from_List_of_Sync_result_rooms_join_value_account_data_events_item(value)
	--: is(value, List(Sync_result_rooms_join_value_account_data_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_join_value_account_data_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_join_value_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_join_value_account_data_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_join_value_account_data_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_join_value_account_data_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_join_value_account_data(value)
	--: is(value, Sync_result_rooms_join_value_account_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_join_value_account_data_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_account_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_account_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_join_value_account_data_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_join_value_ephemeral_events_item(value)
	--: is(value, Sync_result_rooms_join_value_ephemeral_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_ephemeral_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_ephemeral_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { content = value_1, type = value_2 }
end

function M.json_from_List_of_Sync_result_rooms_join_value_ephemeral_events_item(value)
	--: is(value, List(Sync_result_rooms_join_value_ephemeral_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_join_value_ephemeral_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_join_value_ephemeral_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_join_value_ephemeral_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_join_value_ephemeral_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_join_value_ephemeral_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_join_value_ephemeral(value)
	--: is(value, Sync_result_rooms_join_value_ephemeral)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_join_value_ephemeral_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_ephemeral_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_ephemeral))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_join_value_ephemeral_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_join_value_state_events_item_unsigned(value)
	--: is(value, Sync_result_rooms_join_value_state_events_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_state_events_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_state_events_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_Sync_result_rooms_join_value_state_events_item(value)
	--: is(value, Sync_result_rooms_join_value_state_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_Sync_result_rooms_join_value_state_events_item_unsigned(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_state_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.Sync_result_rooms_join_value_state_events_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7 }
end

function M.json_from_List_of_Sync_result_rooms_join_value_state_events_item(value)
	--: is(value, List(Sync_result_rooms_join_value_state_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_join_value_state_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_join_value_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_join_value_state_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_join_value_state_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_join_value_state_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_join_value_state(value)
	--: is(value, Sync_result_rooms_join_value_state)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_join_value_state_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_state_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_state))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_join_value_state_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_join_value_summary(value)
	--: is(value, Sync_result_rooms_join_value_summary)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value["m.heroes"]
	if value_1 ~= nil then fields["m.heroes"] = M.json_from_List_of_text(value_1) end
	local value_2 = value["m.invited_member_count"]
	if value_2 ~= nil then fields["m.invited_member_count"] = M.json_from_number(value_2) end
	local value_3 = value["m.joined_member_count"]
	if value_3 ~= nil then fields["m.joined_member_count"] = M.json_from_number(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_summary_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_summary))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_text_from_json(fields["m.heroes"])
	if value_1 == nil and M.is_not_null(fields["m.heroes"]) then return nil end
	local value_2 = M.number_from_json(fields["m.invited_member_count"])
	if value_2 == nil and M.is_not_null(fields["m.invited_member_count"]) then return nil end
	local value_3 = M.number_from_json(fields["m.joined_member_count"])
	if value_3 == nil and M.is_not_null(fields["m.joined_member_count"]) then return nil end
	return { ["m.heroes"] = value_1, ["m.invited_member_count"] = value_2, ["m.joined_member_count"] = value_3 }
end

function M.json_from_Sync_result_rooms_join_value_timeline_events_item_unsigned(value)
	--: is(value, Sync_result_rooms_join_value_timeline_events_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_timeline_events_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_timeline_events_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_Sync_result_rooms_join_value_timeline_events_item(value)
	--: is(value, Sync_result_rooms_join_value_timeline_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_Sync_result_rooms_join_value_timeline_events_item_unsigned(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_timeline_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_timeline_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.Sync_result_rooms_join_value_timeline_events_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7 }
end

function M.json_from_List_of_Sync_result_rooms_join_value_timeline_events_item(value)
	--: is(value, List(Sync_result_rooms_join_value_timeline_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_join_value_timeline_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_join_value_timeline_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_join_value_timeline_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_join_value_timeline_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_join_value_timeline_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_join_value_timeline(value)
	--: is(value, Sync_result_rooms_join_value_timeline)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.events = M.json_from_List_of_Sync_result_rooms_join_value_timeline_events_item(value.events)
	local value_2 = value.limited
	if value_2 ~= nil then fields.limited = M.json_from_boolean(value_2) end
	local value_3 = value.prev_batch
	if value_3 ~= nil then fields.prev_batch = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_timeline_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_timeline))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_join_value_timeline_events_item_from_json(fields.events)
	if value_1 == nil then return nil end
	local value_2 = M.boolean_from_json(fields.limited)
	if value_2 == nil and M.is_not_null(fields.limited) then return nil end
	local value_3 = M.text_from_json(fields.prev_batch)
	if value_3 == nil and M.is_not_null(fields.prev_batch) then return nil end
	return { events = value_1, limited = value_2, prev_batch = value_3 }
end

function M.json_from_Sync_result_rooms_join_value_unread_notifications(value)
	--: is(value, Sync_result_rooms_join_value_unread_notifications)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.highlight_count
	if value_1 ~= nil then fields.highlight_count = M.json_from_number(value_1) end
	local value_2 = value.notification_count
	if value_2 ~= nil then fields.notification_count = M.json_from_number(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_unread_notifications_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_unread_notifications))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.highlight_count)
	if value_1 == nil and M.is_not_null(fields.highlight_count) then return nil end
	local value_2 = M.number_from_json(fields.notification_count)
	if value_2 == nil and M.is_not_null(fields.notification_count) then return nil end
	return { highlight_count = value_1, notification_count = value_2 }
end

function M.json_from_Sync_result_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Sync_result_rooms_join_value_unread_thread_notifications_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.highlight_count
	if value_1 ~= nil then fields.highlight_count = M.json_from_number(value_1) end
	local value_2 = value.notification_count
	if value_2 ~= nil then fields.notification_count = M.json_from_number(value_2) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_unread_thread_notifications_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value_unread_thread_notifications_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.highlight_count)
	if value_1 == nil and M.is_not_null(fields.highlight_count) then return nil end
	local value_2 = M.number_from_json(fields.notification_count)
	if value_2 == nil and M.is_not_null(fields.notification_count) then return nil end
	return { highlight_count = value_1, notification_count = value_2 }
end

function M.json_from_Map_of_Sync_result_rooms_join_value_unread_thread_notifications_value(value)
	--: is(value, Map(String, Sync_result_rooms_join_value_unread_thread_notifications_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Sync_result_rooms_join_value_unread_thread_notifications_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Sync_result_rooms_join_value_unread_thread_notifications_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Sync_result_rooms_join_value_unread_thread_notifications_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Sync_result_rooms_join_value_unread_thread_notifications_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Sync_result_rooms_join_value_unread_thread_notifications_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_rooms_join_value(value)
	--: is(value, Sync_result_rooms_join_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.account_data
	if value_1 ~= nil then fields.account_data = M.json_from_Sync_result_rooms_join_value_account_data(value_1) end
	local value_2 = value.ephemeral
	if value_2 ~= nil then fields.ephemeral = M.json_from_Sync_result_rooms_join_value_ephemeral(value_2) end
	local value_3 = value.state
	if value_3 ~= nil then fields.state = M.json_from_Sync_result_rooms_join_value_state(value_3) end
	local value_4 = value.summary
	if value_4 ~= nil then fields.summary = M.json_from_Sync_result_rooms_join_value_summary(value_4) end
	local value_5 = value.timeline
	if value_5 ~= nil then fields.timeline = M.json_from_Sync_result_rooms_join_value_timeline(value_5) end
	local value_6 = value.unread_notifications
	if value_6 ~= nil then fields.unread_notifications = M.json_from_Sync_result_rooms_join_value_unread_notifications(value_6) end
	local value_7 = value.unread_thread_notifications
	if value_7 ~= nil then fields.unread_thread_notifications = M.json_from_Map_of_Sync_result_rooms_join_value_unread_thread_notifications_value(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_join_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_join_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Sync_result_rooms_join_value_account_data_from_json(fields.account_data)
	if value_1 == nil and M.is_not_null(fields.account_data) then return nil end
	local value_2 = M.Sync_result_rooms_join_value_ephemeral_from_json(fields.ephemeral)
	if value_2 == nil and M.is_not_null(fields.ephemeral) then return nil end
	local value_3 = M.Sync_result_rooms_join_value_state_from_json(fields.state)
	if value_3 == nil and M.is_not_null(fields.state) then return nil end
	local value_4 = M.Sync_result_rooms_join_value_summary_from_json(fields.summary)
	if value_4 == nil and M.is_not_null(fields.summary) then return nil end
	local value_5 = M.Sync_result_rooms_join_value_timeline_from_json(fields.timeline)
	if value_5 == nil and M.is_not_null(fields.timeline) then return nil end
	local value_6 = M.Sync_result_rooms_join_value_unread_notifications_from_json(fields.unread_notifications)
	if value_6 == nil and M.is_not_null(fields.unread_notifications) then return nil end
	local value_7 = M.Map_of_Sync_result_rooms_join_value_unread_thread_notifications_value_from_json(fields.unread_thread_notifications)
	if value_7 == nil and M.is_not_null(fields.unread_thread_notifications) then return nil end
	return { account_data = value_1, ephemeral = value_2, state = value_3, summary = value_4, timeline = value_5, unread_notifications = value_6, unread_thread_notifications = value_7 }
end

function M.json_from_Map_of_Sync_result_rooms_join_value(value)
	--: is(value, Map(String, Sync_result_rooms_join_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Sync_result_rooms_join_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Sync_result_rooms_join_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Sync_result_rooms_join_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Sync_result_rooms_join_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Sync_result_rooms_join_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_rooms_knock_value_knock_state_events_item(value)
	--: is(value, Sync_result_rooms_knock_value_knock_state_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.sender = M.json_from_text(value.sender)
	fields.state_key = M.json_from_text(value.state_key)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_knock_value_knock_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_knock_value_knock_state_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.sender)
	if value_2 == nil then return nil end
	local value_3 = M.text_from_json(fields.state_key)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.type)
	if value_4 == nil then return nil end
	return { content = value_1, sender = value_2, state_key = value_3, type = value_4 }
end

function M.json_from_List_of_Sync_result_rooms_knock_value_knock_state_events_item(value)
	--: is(value, List(Sync_result_rooms_knock_value_knock_state_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_knock_value_knock_state_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_knock_value_knock_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_knock_value_knock_state_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_knock_value_knock_state_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_knock_value_knock_state_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_knock_value_knock_state(value)
	--: is(value, Sync_result_rooms_knock_value_knock_state)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_knock_value_knock_state_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_knock_value_knock_state_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_knock_value_knock_state))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_knock_value_knock_state_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_knock_value(value)
	--: is(value, Sync_result_rooms_knock_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.knock_state
	if value_1 ~= nil then fields.knock_state = M.json_from_Sync_result_rooms_knock_value_knock_state(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_knock_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_knock_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Sync_result_rooms_knock_value_knock_state_from_json(fields.knock_state)
	if value_1 == nil and M.is_not_null(fields.knock_state) then return nil end
	return { knock_state = value_1 }
end

function M.json_from_Map_of_Sync_result_rooms_knock_value(value)
	--: is(value, Map(String, Sync_result_rooms_knock_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Sync_result_rooms_knock_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Sync_result_rooms_knock_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Sync_result_rooms_knock_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Sync_result_rooms_knock_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Sync_result_rooms_knock_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_rooms_leave_value_account_data_events_item(value)
	--: is(value, Sync_result_rooms_leave_value_account_data_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.type = M.json_from_text(value.type)
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_account_data_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.type)
	if value_2 == nil then return nil end
	return { content = value_1, type = value_2 }
end

function M.json_from_List_of_Sync_result_rooms_leave_value_account_data_events_item(value)
	--: is(value, List(Sync_result_rooms_leave_value_account_data_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_leave_value_account_data_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_leave_value_account_data_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_leave_value_account_data_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_leave_value_account_data_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_leave_value_account_data_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_leave_value_account_data(value)
	--: is(value, Sync_result_rooms_leave_value_account_data)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_leave_value_account_data_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_account_data_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_account_data))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_leave_value_account_data_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_leave_value_state_events_item_unsigned(value)
	--: is(value, Sync_result_rooms_leave_value_state_events_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_state_events_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_state_events_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_Sync_result_rooms_leave_value_state_events_item(value)
	--: is(value, Sync_result_rooms_leave_value_state_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_Sync_result_rooms_leave_value_state_events_item_unsigned(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_state_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.Sync_result_rooms_leave_value_state_events_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7 }
end

function M.json_from_List_of_Sync_result_rooms_leave_value_state_events_item(value)
	--: is(value, List(Sync_result_rooms_leave_value_state_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_leave_value_state_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_leave_value_state_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_leave_value_state_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_leave_value_state_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_leave_value_state_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_leave_value_state(value)
	--: is(value, Sync_result_rooms_leave_value_state)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.events
	if value_1 ~= nil then fields.events = M.json_from_List_of_Sync_result_rooms_leave_value_state_events_item(value_1) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_state_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_state))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_leave_value_state_events_item_from_json(fields.events)
	if value_1 == nil and M.is_not_null(fields.events) then return nil end
	return { events = value_1 }
end

function M.json_from_Sync_result_rooms_leave_value_timeline_events_item_unsigned(value)
	--: is(value, Sync_result_rooms_leave_value_timeline_events_item_unsigned)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.age
	if value_1 ~= nil then fields.age = M.json_from_number(value_1) end
	local value_2 = value.membership
	if value_2 ~= nil then fields.membership = M.json_from_text(value_2) end
	local value_3 = value.prev_content
	if value_3 ~= nil then fields.prev_content = M.json_from_Map_of_any(value_3) end
	local value_4 = value.redacted_because
	if value_4 ~= nil then fields.redacted_because = M.json_from_Map_of_any(value_4) end
	local value_5 = value.transaction_id
	if value_5 ~= nil then fields.transaction_id = M.json_from_text(value_5) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_timeline_events_item_unsigned_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_timeline_events_item_unsigned))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.number_from_json(fields.age)
	if value_1 == nil and M.is_not_null(fields.age) then return nil end
	local value_2 = M.text_from_json(fields.membership)
	if value_2 == nil and M.is_not_null(fields.membership) then return nil end
	local value_3 = M.Map_of_any_from_json(fields.prev_content)
	if value_3 == nil and M.is_not_null(fields.prev_content) then return nil end
	local value_4 = M.Map_of_any_from_json(fields.redacted_because)
	if value_4 == nil and M.is_not_null(fields.redacted_because) then return nil end
	local value_5 = M.text_from_json(fields.transaction_id)
	if value_5 == nil and M.is_not_null(fields.transaction_id) then return nil end
	return { age = value_1, membership = value_2, prev_content = value_3, redacted_because = value_4, transaction_id = value_5 }
end

function M.json_from_Sync_result_rooms_leave_value_timeline_events_item(value)
	--: is(value, Sync_result_rooms_leave_value_timeline_events_item)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content = M.json_from_Map_of_any(value.content)
	fields.event_id = M.json_from_text(value.event_id)
	fields.origin_server_ts = M.json_from_number(value.origin_server_ts)
	fields.sender = M.json_from_text(value.sender)
	local value_5 = value.state_key
	if value_5 ~= nil then fields.state_key = M.json_from_text(value_5) end
	fields.type = M.json_from_text(value.type)
	local value_7 = value.unsigned
	if value_7 ~= nil then fields.unsigned = M.json_from_Sync_result_rooms_leave_value_timeline_events_item_unsigned(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_timeline_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_timeline_events_item))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_any_from_json(fields.content)
	if value_1 == nil then return nil end
	local value_2 = M.text_from_json(fields.event_id)
	if value_2 == nil then return nil end
	local value_3 = M.number_from_json(fields.origin_server_ts)
	if value_3 == nil then return nil end
	local value_4 = M.text_from_json(fields.sender)
	if value_4 == nil then return nil end
	local value_5 = M.text_from_json(fields.state_key)
	if value_5 == nil and M.is_not_null(fields.state_key) then return nil end
	local value_6 = M.text_from_json(fields.type)
	if value_6 == nil then return nil end
	local value_7 = M.Sync_result_rooms_leave_value_timeline_events_item_unsigned_from_json(fields.unsigned)
	if value_7 == nil and M.is_not_null(fields.unsigned) then return nil end
	return { content = value_1, event_id = value_2, origin_server_ts = value_3, sender = value_4, state_key = value_5, type = value_6, unsigned = value_7 }
end

function M.json_from_List_of_Sync_result_rooms_leave_value_timeline_events_item(value)
	--: is(value, List(Sync_result_rooms_leave_value_timeline_events_item))
	--: returns(Json)
	local items = {}
	--: is(items, List(Json))
	for i, item in ipairs(value) do items[i] = M.json_from_Sync_result_rooms_leave_value_timeline_events_item(item) end
	return { discriminator = "list", items = items }
end
function M.List_of_Sync_result_rooms_leave_value_timeline_events_item_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(List(Sync_result_rooms_leave_value_timeline_events_item)))
	local items, list = schema.items_from_json(value), {}
	--: is(list, List(Sync_result_rooms_leave_value_timeline_events_item))
	if not items then return nil end
	for i, item in ipairs(items) do
		local item_value = M.Sync_result_rooms_leave_value_timeline_events_item_from_json(item)
		if item_value == nil then return nil end
		list[i] = item_value
	end
	return list
end

function M.json_from_Sync_result_rooms_leave_value_timeline(value)
	--: is(value, Sync_result_rooms_leave_value_timeline)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.events = M.json_from_List_of_Sync_result_rooms_leave_value_timeline_events_item(value.events)
	local value_2 = value.limited
	if value_2 ~= nil then fields.limited = M.json_from_boolean(value_2) end
	local value_3 = value.prev_batch
	if value_3 ~= nil then fields.prev_batch = M.json_from_text(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_timeline_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value_timeline))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.List_of_Sync_result_rooms_leave_value_timeline_events_item_from_json(fields.events)
	if value_1 == nil then return nil end
	local value_2 = M.boolean_from_json(fields.limited)
	if value_2 == nil and M.is_not_null(fields.limited) then return nil end
	local value_3 = M.text_from_json(fields.prev_batch)
	if value_3 == nil and M.is_not_null(fields.prev_batch) then return nil end
	return { events = value_1, limited = value_2, prev_batch = value_3 }
end

function M.json_from_Sync_result_rooms_leave_value(value)
	--: is(value, Sync_result_rooms_leave_value)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.account_data
	if value_1 ~= nil then fields.account_data = M.json_from_Sync_result_rooms_leave_value_account_data(value_1) end
	local value_2 = value.state
	if value_2 ~= nil then fields.state = M.json_from_Sync_result_rooms_leave_value_state(value_2) end
	local value_3 = value.timeline
	if value_3 ~= nil then fields.timeline = M.json_from_Sync_result_rooms_leave_value_timeline(value_3) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_leave_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms_leave_value))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Sync_result_rooms_leave_value_account_data_from_json(fields.account_data)
	if value_1 == nil and M.is_not_null(fields.account_data) then return nil end
	local value_2 = M.Sync_result_rooms_leave_value_state_from_json(fields.state)
	if value_2 == nil and M.is_not_null(fields.state) then return nil end
	local value_3 = M.Sync_result_rooms_leave_value_timeline_from_json(fields.timeline)
	if value_3 == nil and M.is_not_null(fields.timeline) then return nil end
	return { account_data = value_1, state = value_2, timeline = value_3 }
end

function M.json_from_Map_of_Sync_result_rooms_leave_value(value)
	--: is(value, Map(String, Sync_result_rooms_leave_value))
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	for name, field_value in pairs(value) do fields[name] = M.json_from_Sync_result_rooms_leave_value(field_value) end
	return { discriminator = "object", fields = fields }
end
function M.Map_of_Sync_result_rooms_leave_value_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Map(String, Sync_result_rooms_leave_value)))
	local fields, map = schema.fields_from_json(value), {}
	--: is(map, Map(String, Sync_result_rooms_leave_value))
	if not fields then return nil end
	for name, field in pairs(fields) do
		local field_value = M.Sync_result_rooms_leave_value_from_json(field)
		if field_value == nil then return nil end
		map[name] = field_value
	end
	return map
end

function M.json_from_Sync_result_rooms(value)
	--: is(value, Sync_result_rooms)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.invite
	if value_1 ~= nil then fields.invite = M.json_from_Map_of_Sync_result_rooms_invite_value(value_1) end
	local value_2 = value.join
	if value_2 ~= nil then fields.join = M.json_from_Map_of_Sync_result_rooms_join_value(value_2) end
	local value_3 = value.knock
	if value_3 ~= nil then fields.knock = M.json_from_Map_of_Sync_result_rooms_knock_value(value_3) end
	local value_4 = value.leave
	if value_4 ~= nil then fields.leave = M.json_from_Map_of_Sync_result_rooms_leave_value(value_4) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_rooms_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result_rooms))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Map_of_Sync_result_rooms_invite_value_from_json(fields.invite)
	if value_1 == nil and M.is_not_null(fields.invite) then return nil end
	local value_2 = M.Map_of_Sync_result_rooms_join_value_from_json(fields.join)
	if value_2 == nil and M.is_not_null(fields.join) then return nil end
	local value_3 = M.Map_of_Sync_result_rooms_knock_value_from_json(fields.knock)
	if value_3 == nil and M.is_not_null(fields.knock) then return nil end
	local value_4 = M.Map_of_Sync_result_rooms_leave_value_from_json(fields.leave)
	if value_4 == nil and M.is_not_null(fields.leave) then return nil end
	return { invite = value_1, join = value_2, knock = value_3, leave = value_4 }
end

function M.json_from_Sync_result(value)
	--: is(value, Sync_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	local value_1 = value.account_data
	if value_1 ~= nil then fields.account_data = M.json_from_Sync_result_account_data(value_1) end
	local value_2 = value.device_lists
	if value_2 ~= nil then fields.device_lists = M.json_from_Map_of_any(value_2) end
	local value_3 = value.device_one_time_keys_count
	if value_3 ~= nil then fields.device_one_time_keys_count = M.json_from_Map_of_number(value_3) end
	fields.next_batch = M.json_from_text(value.next_batch)
	local value_5 = value.presence
	if value_5 ~= nil then fields.presence = M.json_from_Sync_result_presence(value_5) end
	local value_6 = value.rooms
	if value_6 ~= nil then fields.rooms = M.json_from_Sync_result_rooms(value_6) end
	local value_7 = value.to_device
	if value_7 ~= nil then fields.to_device = M.json_from_Map_of_any(value_7) end
	return { discriminator = "object", fields = fields }
end
function M.Sync_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Sync_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.Sync_result_account_data_from_json(fields.account_data)
	if value_1 == nil and M.is_not_null(fields.account_data) then return nil end
	local value_2 = M.Map_of_any_from_json(fields.device_lists)
	if value_2 == nil and M.is_not_null(fields.device_lists) then return nil end
	local value_3 = M.Map_of_number_from_json(fields.device_one_time_keys_count)
	if value_3 == nil and M.is_not_null(fields.device_one_time_keys_count) then return nil end
	local value_4 = M.text_from_json(fields.next_batch)
	if value_4 == nil then return nil end
	local value_5 = M.Sync_result_presence_from_json(fields.presence)
	if value_5 == nil and M.is_not_null(fields.presence) then return nil end
	local value_6 = M.Sync_result_rooms_from_json(fields.rooms)
	if value_6 == nil and M.is_not_null(fields.rooms) then return nil end
	local value_7 = M.Map_of_any_from_json(fields.to_device)
	if value_7 == nil and M.is_not_null(fields.to_device) then return nil end
	return { account_data = value_1, device_lists = value_2, device_one_time_keys_count = value_3, next_batch = value_4, presence = value_5, rooms = value_6, to_device = value_7 }
end

function M.json_from_UploadContent_result(value)
	--: is(value, UploadContent_result)
	--: returns(Json)
	local fields = {}
	--: is(fields, schema.Fields)
	fields.content_uri = M.json_from_text(value.content_uri)
	return { discriminator = "object", fields = fields }
end
function M.UploadContent_result_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(UploadContent_result))
	local fields = schema.fields_from_json(value)
	if not fields then return nil end
	local value_1 = M.text_from_json(fields.content_uri)
	if value_1 == nil then return nil end
	return { content_uri = value_1 }
end

function M.getContentAuthed(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetContentAuthed_arguments)
	--: is(callback, Function({ Optional(String), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.serverName = M.json_from_text(arguments.serverName)
	argument_fields.mediaId = M.json_from_text(arguments.mediaId)
	local value_3 = arguments.timeout_ms
	if value_3 ~= nil then argument_fields.timeout_ms = M.json_from_number(value_3) end
	return connection.call("getContentAuthed", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.text_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getRelatingEventsWithRelType(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetRelatingEventsWithRelType_arguments)
	--: is(callback, Function({ Optional(GetRelatingEventsWithRelType_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	argument_fields.eventId = M.json_from_text(arguments.eventId)
	argument_fields.relType = M.json_from_text(arguments.relType)
	local value_4 = arguments.from
	if value_4 ~= nil then argument_fields.from = M.json_from_text(value_4) end
	local value_5 = arguments.to
	if value_5 ~= nil then argument_fields.to = M.json_from_text(value_5) end
	local value_6 = arguments.limit
	if value_6 ~= nil then argument_fields.limit = M.json_from_number(value_6) end
	local value_7 = arguments.dir
	if value_7 ~= nil then argument_fields.dir = M.json_from_text(value_7) end
	local value_8 = arguments.recurse
	if value_8 ~= nil then argument_fields.recurse = M.json_from_boolean(value_8) end
	return connection.call("getRelatingEventsWithRelType", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetRelatingEventsWithRelType_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.createRoom(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, CreateRoom_arguments)
	--: is(callback, Function({ Optional(CreateRoom_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.body = M.json_from_CreateRoom_body(arguments.body)
	return connection.call("createRoom", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.CreateRoom_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.joinRoom(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, JoinRoom_arguments)
	--: is(callback, Function({ Optional(JoinRoom_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomIdOrAlias = M.json_from_text(arguments.roomIdOrAlias)
	local value_2 = arguments.server_name
	if value_2 ~= nil then argument_fields.server_name = M.json_from_List_of_text(value_2) end
	argument_fields.body = M.json_from_JoinRoom_body(arguments.body)
	return connection.call("joinRoom", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.JoinRoom_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.register(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Register_arguments)
	--: is(callback, Function({ Optional(Register_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.kind
	if value_1 ~= nil then argument_fields.kind = M.json_from_text(value_1) end
	argument_fields.body = M.json_from_Register_body(arguments.body)
	return connection.call("register", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Register_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getOneRoomEvent(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetOneRoomEvent_arguments)
	--: is(callback, Function({ Optional(GetOneRoomEvent_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	argument_fields.eventId = M.json_from_text(arguments.eventId)
	return connection.call("getOneRoomEvent", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetOneRoomEvent_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getJoinedMembersByRoom(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetJoinedMembersByRoom_arguments)
	--: is(callback, Function({ Optional(GetJoinedMembersByRoom_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	return connection.call("getJoinedMembersByRoom", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetJoinedMembersByRoom_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.getRoomEvents(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, GetRoomEvents_arguments)
	--: is(callback, Function({ Optional(GetRoomEvents_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	local value_2 = arguments.from
	if value_2 ~= nil then argument_fields.from = M.json_from_text(value_2) end
	local value_3 = arguments.to
	if value_3 ~= nil then argument_fields.to = M.json_from_text(value_3) end
	argument_fields.dir = M.json_from_text(arguments.dir)
	local value_5 = arguments.limit
	if value_5 ~= nil then argument_fields.limit = M.json_from_number(value_5) end
	local value_6 = arguments.filter
	if value_6 ~= nil then argument_fields.filter = M.json_from_text(value_6) end
	return connection.call("getRoomEvents", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.GetRoomEvents_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.redactEvent(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, RedactEvent_arguments)
	--: is(callback, Function({ Optional(RedactEvent_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	argument_fields.eventId = M.json_from_text(arguments.eventId)
	argument_fields.txnId = M.json_from_text(arguments.txnId)
	argument_fields.body = M.json_from_RedactEvent_body(arguments.body)
	return connection.call("redactEvent", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.RedactEvent_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.sendMessage(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, SendMessage_arguments)
	--: is(callback, Function({ Optional(SendMessage_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	argument_fields.roomId = M.json_from_text(arguments.roomId)
	argument_fields.eventType = M.json_from_text(arguments.eventType)
	argument_fields.txnId = M.json_from_text(arguments.txnId)
	argument_fields.body = M.json_from_Map_of_any(arguments.body)
	return connection.call("sendMessage", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.SendMessage_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.sync(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, Sync_arguments)
	--: is(callback, Function({ Optional(Sync_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.filter
	if value_1 ~= nil then argument_fields.filter = M.json_from_text(value_1) end
	local value_2 = arguments.since
	if value_2 ~= nil then argument_fields.since = M.json_from_text(value_2) end
	local value_3 = arguments.full_state
	if value_3 ~= nil then argument_fields.full_state = M.json_from_boolean(value_3) end
	local value_4 = arguments.set_presence
	if value_4 ~= nil then argument_fields.set_presence = M.json_from_text(value_4) end
	local value_5 = arguments.timeout
	if value_5 ~= nil then argument_fields.timeout = M.json_from_number(value_5) end
	return connection.call("sync", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.Sync_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

function M.uploadContent(connection, arguments, callback, handlers)
	--: is(connection, services.Connection)
	--: is(arguments, UploadContent_arguments)
	--: is(callback, Function({ Optional(UploadContent_result), services.CallOutcome }, {}))
	--: is(handlers, Optional(services.ProgressHandlers))
	--: returns(results.Operation)
	local argument_fields = {}
	--: is(argument_fields, services.Arguments)
	local value_1 = arguments.filename
	if value_1 ~= nil then argument_fields.filename = M.json_from_text(value_1) end
	argument_fields.body = M.json_from_text(arguments.body)
	return connection.call("uploadContent", argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)
		if outcome.discriminator == "answer" then callback(M.UploadContent_result_from_json(outcome.value), outcome) else callback(nil, outcome) end
	end })
end

return M
