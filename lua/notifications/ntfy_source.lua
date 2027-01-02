-- Receives the notifications that others send to a topic of an ntfy server (https://docs.ntfy.sh/subscribe/api/).
local condition_variables = require("condition_variable")
local failures = require("failures")
local http_clients = require("net.http_client")
local json = require("web.json")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")
local ntfy_topic_clients = require("notifications.ntfy_topic_client")
local schema = require("net.json_schema")

local M = {}

--: ReceivedNtfyMessageState = { is_ntfy_message_gone = Boolean, ntfy_message_change = condition_variables.ConditionVariable }
--: ReceivedNtfyNotificationDependencies = {
--:   ntfy_topic_client = ntfy_topic_clients.NtfyTopicClient, received_ntfy_message_id = String, notification_from_ntfy = notifiers.Notification,
--:   received_ntfy_message_state = ReceivedNtfyMessageState,
--: }
-- own_ntfy_message_id_prefix: begins the IDs of the messages that this program sends to the topic itself, which aren't received.
--: NtfySourceDependencies = {
--:   ntfy_topic_client = ntfy_topic_clients.NtfyTopicClient, ntfy_sender_name = String, own_ntfy_message_id_prefix = String,
--:   create_received_ntfy_notification = Function({ ReceivedNtfyNotificationDependencies }, { notification_sources.ReceivedNotification }),
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(NtfySourceDependencies)
--: extends(ReceivedNtfyNotificationDependencies, ntfy_topic_clients.NtfyTopicClientDependency)
--: extends(NtfySourceDependencies, ntfy_topic_clients.NtfyTopicClientDependency); extends(NtfySourceDependencies, condition_variables.ConditionVariableDependency)

local URGENCY_BY_PRIORITY = { "low", "low", "normal", "normal", "critical" } --: is(URGENCY_BY_PRIORITY, List(notifiers.NotificationUrgency))
local NORMAL_PRIORITY = 3

local function end_received_ntfy_message(message_state)
	--: is(message_state, ReceivedNtfyMessageState)
	--: returns()
	message_state.is_ntfy_message_gone = true
	message_state.ntfy_message_change.resume_waiting_tasks()
end

function M.create_received_ntfy_notification(dependencies)
	--: is(dependencies, ReceivedNtfyNotificationDependencies)
	--: returns(notification_sources.ReceivedNotification)
	local message_state = dependencies.received_ntfy_message_state
	return {
		received_notification = dependencies.notification_from_ntfy,
		await_sender_withdrawal = function()
			while not message_state.is_ntfy_message_gone do message_state.ntfy_message_change.wait_for_change() end
			return true, nil
		end,
		send_notification_response = function(response)
			if message_state.is_ntfy_message_gone then return true, nil end
			end_received_ntfy_message(message_state)
			-- Nobody has seen it then, so it stays unread on the phone.
			if response.discriminator == "expired" or response.discriminator == "withdrawn" then return true, nil end
			return dependencies.ntfy_topic_client.clear_ntfy_message(dependencies.received_ntfy_message_id)
		end,
	}
end

function M.create_ntfy_source(dependencies)
	--: is(dependencies, NtfySourceDependencies)
	--: returns(notification_sources.NotificationSource)
	local topic_client, own_id_prefix = dependencies.ntfy_topic_client, dependencies.own_ntfy_message_id_prefix
	local state_by_message_id, arrived_notifications, is_source_closed = {}, {}, false
	--: is(state_by_message_id, Map(String, ReceivedNtfyMessageState)); is(arrived_notifications, List(notification_sources.ReceivedNotification))
	local ntfy_stream, unread_text, last_event_id = nil, "", nil --: is(ntfy_stream, Optional(http_clients.StartedHttpResponse)); is(last_event_id, Optional(String))

	local function receive_ntfy_event(line)
		--: is(line, String)
		--: returns()
		local fields = schema.fields_from_json((json.parse(line)))
		local event, event_id = schema.text_from_json(fields and fields.event), schema.text_from_json(fields and fields.id)
		if not fields or not event_id or event ~= "message" and event ~= "message_delete" and event ~= "message_clear" then return end
		last_event_id = event_id
		local message_id = schema.text_from_json(fields.sequence_id) or event_id
		if message_id:sub(1, #own_id_prefix) == own_id_prefix then return end
		-- A message with the ID of an earlier one replaces that.
		local earlier_message_state = state_by_message_id[message_id]
		if earlier_message_state then end_received_ntfy_message(earlier_message_state) end
		local remaining_message_states = {} --: is(remaining_message_states, Map(String, ReceivedNtfyMessageState))
		for id, message_state in pairs(state_by_message_id) do if not message_state.is_ntfy_message_gone then remaining_message_states[id] = message_state end end
		state_by_message_id = remaining_message_states
		if event ~= "message" then return end
		local message_state = { is_ntfy_message_gone = false, ntfy_message_change = dependencies.create_condition_variable() } --: is(message_state, ReceivedNtfyMessageState)
		state_by_message_id[message_id] = message_state
		local title, text = schema.text_from_json(fields.title), schema.text_from_json(fields.message) or ""
		arrived_notifications[#arrived_notifications + 1] = dependencies.create_received_ntfy_notification({ ntfy_topic_client = topic_client, received_ntfy_message_id = message_id, received_ntfy_message_state = message_state, notification_from_ntfy = {
			notification_sender_name = dependencies.ntfy_sender_name, notification_title = title or text, notification_body = title and text or "",
			notification_urgency = URGENCY_BY_PRIORITY[schema.number_from_json(fields.priority) or NORMAL_PRIORITY] or "normal", notification_action_labels = {}, notification_display_duration = "decided by notifier",
		} })
	end

	return {
		await_received_notification = function()
			while true do
				if is_source_closed then return nil, failures.service_unavailable end
				local received_notification = table.remove(arrived_notifications, 1)
				if received_notification then return received_notification, nil end
				local open_stream = ntfy_stream
				if not open_stream then
					local new_stream, open_error = topic_client.open_ntfy_stream(last_event_id)
					if not new_stream then return nil, open_error end
					open_stream, ntfy_stream, unread_text = new_stream, new_stream, ""
					if is_source_closed then topic_client.close_ntfy_stream(new_stream) end
				end
				local piece, read_error = topic_client.read_ntfy_stream(open_stream)
				if not piece then
					ntfy_stream = nil
					return nil, read_error
				end
				unread_text = unread_text .. piece
				for line in unread_text:gmatch("([^\n]*)\n") do receive_ntfy_event(line) end
				unread_text = unread_text:match("[^\n]*$") or ""
			end
		end,
		close_notification_source = function()
			is_source_closed, arrived_notifications = true, {}
			for _, message_state in pairs(state_by_message_id) do end_received_ntfy_message(message_state) end
			if ntfy_stream then return topic_client.close_ntfy_stream(ntfy_stream) end
			return true, nil
		end,
	}
end

return M
