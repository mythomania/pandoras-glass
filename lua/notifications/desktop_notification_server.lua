-- Makes this program the desktop's notification service (Desktop Notifications Specification 1.3), to which other programs send their
-- notifications. Only one program on a desktop can be that, so this exists once and only returns data.
local call_errors = require("dbus.call_errors")
local connections = require("dbus.connection")
local condition_variables = require("condition_variable")
local failures = require("failures")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")
local services = require("dbus.service")
local variant_values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local M = {}

-- Each has its own record, by which the other functions know it.
--: ReceivedDesktopNotification = { desktop_sender_notification = notifiers.Notification }
-- start_receiving_desktop_notifications(): Returns once this program is the service. It stays that until the connection is lost.
-- await_received_desktop_notification(): Returns ServiceUnavailable once this program isn't the service any more.
-- await_desktop_notification_end(received), respond_to_desktop_notification(received, response): as in notifications.notification_source
-- stop_receiving_desktop_notifications(): Tells the senders that their notifications are closed, and lets another program be the service.
--: DesktopNotificationServer = {
--:   start_receiving_desktop_notifications = Function({}, { True, Nil }, { Nil, notification_sources.NotificationSourceError }),
--:   await_received_desktop_notification = Function({}, { ReceivedDesktopNotification, Nil }, { Nil, notification_sources.NotificationSourceError }),
--:   await_desktop_notification_end = Function({ ReceivedDesktopNotification }, { True, Nil }, { Nil, failures.AccessRevoked }),
--:   respond_to_desktop_notification = Function({ ReceivedDesktopNotification, notifiers.NotificationResponse }, { True, Nil }, { Nil, failures.AccessRevoked }),
--:   stop_receiving_desktop_notifications = Function({}, { True, Nil }, { Nil, failures.AccessRevoked }),
--: }
-- What a constructor needs to be given to receive what other programs send.
--: DesktopNotificationServerDependency = { desktop_notification_server = DesktopNotificationServer }
-- connect_to_desktop_bus(): Returns a new connection. notification_server_name: for display
--: DesktopNotificationServerDependencies = {
--:   connect_to_desktop_bus = Function({}, { services.Bus }), notification_server_name = String,
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: extends(DesktopNotificationServerDependencies, condition_variables.ConditionVariableDependency)
-- notification_action_keys: in the order of the labels
--: ReceivedDesktopNotificationState = { received_notification_id = Number, is_received_notification_gone = Boolean, notification_action_keys = List(String), has_default_notification_action = Boolean }
-- is_desktop_service: whether the bus has confirmed the name
--: DesktopServiceSession = { desktop_service_bus = services.Bus, is_desktop_service = Boolean, end_desktop_service = Function({}, {}) }

M.BUS_NAME = "org.freedesktop.Notifications"
local BUS_NAME, OBJECT_PATH = M.BUS_NAME, "/org/freedesktop/Notifications"
local VENDOR, VERSION, SPECIFICATION_VERSION = "pdog", "1", "1.3"
-- The reasons of the signal NotificationClosed.
local REASON_EXPIRED, REASON_DISMISSED, REASON_CLOSED_BY_CALL, REASON_UNDEFINED = 1, 2, 3, 4
local URGENCIES_BY_LEVEL = { [0] = "low", [1] = "normal", [2] = "critical" } --: is(URGENCIES_BY_LEVEL, Map(Number, notifiers.NotificationUrgency))
-- The action of clicking the notification itself
local DEFAULT_ACTION_KEY = "default"
local MAX_ID = 0xffffffff

local function source_error_from_problem(problem)
	--: is(problem, call_errors.Problem)
	--: returns(notification_sources.NotificationSourceError)
	if problem.discriminator == "not_now" then return notification_sources.other_receiver_exists end
	if problem.discriminator == "not_allowed" then return failures.permission_denied end
	return failures.service_unavailable
end

-- Returns the notification of a Notify call, the ID of the one that it replaces (0: none), its action keys, and whether it can be clicked.
local function read_notify_arguments(body)
	--: is(body, wire.Reader)
	--: returns(notifiers.Notification, Number, List(String), Boolean)
	local sender_name, replaced_id, _, title, text = body:s(), body:u(), body:s(), body:s(), body:s()
	local keys_and_labels = wire.items(body, 4, function(reader) return reader:s() end)
	local hints = wire.map(body, function(reader) return reader:s() end, variant_values.read_variant)
	local expire_timeout_ms = body:i()
	local action_keys, action_labels, has_default_action = {}, {}, false --: is(action_keys, List(String)); is(action_labels, List(String))
	for index = 1, #keys_and_labels - 1, 2 do
		local key, label = keys_and_labels[index], keys_and_labels[index + 1]
		if key == DEFAULT_ACTION_KEY then
			has_default_action = true
		elseif key and label then
			action_keys[#action_keys + 1], action_labels[#action_labels + 1] = key, label
		end
	end
	local urgency_value = variant_values.find_value(hints, "urgency")
	return {
		notification_sender_name = sender_name, notification_title = title, notification_body = text, notification_action_labels = action_labels,
		notification_urgency = URGENCIES_BY_LEVEL[urgency_value and variant_values.as_number(urgency_value) or 1] or "normal",
		-- -1: the service decides. 0: it doesn't expire, which a notifier can't be told.
		display_duration_ms = expire_timeout_ms > 0 and expire_timeout_ms or nil,
	}, replaced_id, action_keys, has_default_action
end

function M.create_desktop_notification_server(dependencies)
	--: is(dependencies, DesktopNotificationServerDependencies)
	--: returns(DesktopNotificationServer)
	local service_session, session_error = nil, failures.service_unavailable --: is(service_session, Optional(DesktopServiceSession)); is(session_error, notification_sources.NotificationSourceError)
	local received_by_id, last_notification_id, undelivered_notifications, server_state_change = {}, 0, {}, dependencies.create_condition_variable()
	--: is(received_by_id, Map(Number, ReceivedDesktopNotification)); is(undelivered_notifications, List(ReceivedDesktopNotification))
	local state_by_received = weak_map() --: is(state_by_received, Map(ReceivedDesktopNotification, ReceivedDesktopNotificationState))

	local function send_service_signal(member, signature, write)
		--: is(member, String); is(signature, String); is(write, Function({ wire.Writer }, {}))
		--: returns()
		if service_session then service_session.desktop_service_bus.signal(OBJECT_PATH, BUS_NAME, member, signature, write) end
	end
	-- reason: nil: the sender isn't told, as it has replaced the notification.
	local function end_received_notification(received_notification_state, reason)
		--: is(received_notification_state, ReceivedDesktopNotificationState); is(reason, Optional(Number))
		--: returns()
		if received_notification_state.is_received_notification_gone then return end
		received_notification_state.is_received_notification_gone, received_by_id[received_notification_state.received_notification_id] = true, nil
		if reason then
			send_service_signal("NotificationClosed", "uu", function(to)
				to:u(received_notification_state.received_notification_id)
				to:u(reason)
			end)
		end
		server_state_change.resume_waiting_tasks()
	end
	local function send_action_invoked_signal(received_notification_state, key)
		--: is(received_notification_state, ReceivedDesktopNotificationState); is(key, String)
		--: returns()
		send_service_signal("ActionInvoked", "us", function(to)
			to:u(received_notification_state.received_notification_id)
			to:s(key)
		end)
	end
	local function end_service_session(reason)
		--: is(reason, notification_sources.NotificationSourceError)
		--: returns()
		local ended_service_session = service_session
		if not ended_service_session then return end
		local remaining_notification_states = {} --: is(remaining_notification_states, List(ReceivedDesktopNotificationState))
		for _, received_desktop_notification in pairs(received_by_id) do
			local received_notification_state = state_by_received[received_desktop_notification]
			if received_notification_state then remaining_notification_states[#remaining_notification_states + 1] = received_notification_state end
		end
		for _, received_notification_state in ipairs(remaining_notification_states) do end_received_notification(received_notification_state, REASON_UNDEFINED) end
		service_session, session_error, undelivered_notifications = nil, reason, {}
		ended_service_session.end_desktop_service()
		server_state_change.resume_waiting_tasks()
	end

	local function answer_notify_call(call)
		--: is(call, connections.Call)
		--: returns()
		local notification, replaced_id, action_keys, has_default_action = read_notify_arguments(call.body)
		local replaced_notification = received_by_id[replaced_id]
		local replaced_state = replaced_notification and state_by_received[replaced_notification]
		local id = replaced_id
		if replaced_state then
			end_received_notification(replaced_state, nil)
		else
			repeat last_notification_id = last_notification_id % MAX_ID + 1 until not received_by_id[last_notification_id]
			id = last_notification_id
		end
		local received_desktop_notification = { desktop_sender_notification = notification } --: is(received_desktop_notification, ReceivedDesktopNotification)
		state_by_received[received_desktop_notification] = { received_notification_id = id, is_received_notification_gone = false, notification_action_keys = action_keys, has_default_notification_action = has_default_action }
		received_by_id[id], undelivered_notifications[#undelivered_notifications + 1] = received_desktop_notification, received_desktop_notification
		call.reply("u", function(to) to:u(id) end)
		server_state_change.resume_waiting_tasks()
	end
	local function answer_service_call(call)
		--: is(call, connections.Call)
		local member, signature = call.message.member, call.message.signature
		if member == "Notify" and signature == "susssasa{sv}i" then return answer_notify_call(call) end
		if member == "CloseNotification" and signature == "u" then
			local received_desktop_notification = received_by_id[call.body:u()]
			local received_notification_state = received_desktop_notification and state_by_received[received_desktop_notification]
			call.reply("", function() end)
			if received_notification_state then end_received_notification(received_notification_state, REASON_CLOSED_BY_CALL) end
			return
		end
		if member == "GetCapabilities" then
			return call.reply("as", function(to)
				to:array(4, function()
					to:s("actions")
					to:s("body")
				end)
			end)
		end
		if member == "GetServerInformation" then
			return call.reply("ssss", function(to) for _, text in ipairs({ dependencies.notification_server_name, VENDOR, VERSION, SPECIFICATION_VERSION }) do to:s(text) end end)
		end
		call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "There is no method " .. (member or ""))
	end
	--: is(answer_service_call, connections.Serve)

	return {
		start_receiving_desktop_notifications = function()
			if not service_session then
				local bus = dependencies.connect_to_desktop_bus()
				local new_service_session = { desktop_service_bus = bus, is_desktop_service = false, end_desktop_service = function() end } --: is(new_service_session, DesktopServiceSession)
				service_session = new_service_session
				local stop_listening = bus.state(function(connection_state) if connection_state == "lost" and service_session == new_service_session then end_service_session(failures.service_unavailable) end end)
				local release_name = bus.offer(BUS_NAME, answer_service_call, function(problem)
					if service_session ~= new_service_session then return end
					if problem then return end_service_session(source_error_from_problem(problem)) end
					new_service_session.is_desktop_service = true
					server_state_change.resume_waiting_tasks()
				end)
				new_service_session.end_desktop_service = function()
					stop_listening()
					release_name()
					bus.close()
				end
			end
			while service_session and not service_session.is_desktop_service do server_state_change.wait_for_change() end
			if service_session then return true, nil end
			return nil, session_error
		end,
		await_received_desktop_notification = function()
			while true do
				local received_desktop_notification = table.remove(undelivered_notifications, 1)
				if received_desktop_notification then return received_desktop_notification, nil end
				if not service_session then return nil, session_error end
				server_state_change.wait_for_change()
			end
		end,
		await_desktop_notification_end = function(received_desktop_notification)
			local received_notification_state = state_by_received[received_desktop_notification]
			while received_notification_state and not received_notification_state.is_received_notification_gone do server_state_change.wait_for_change() end
			return true, nil
		end,
		respond_to_desktop_notification = function(received_desktop_notification, response)
			local received_notification_state = state_by_received[received_desktop_notification]
			if not received_notification_state or received_notification_state.is_received_notification_gone then return true, nil end
			if response.discriminator == "action chosen" then
				local key = received_notification_state.notification_action_keys[response.chosen_action_index]
				if key then send_action_invoked_signal(received_notification_state, key) end
				end_received_notification(received_notification_state, REASON_DISMISSED)
			elseif response.discriminator == "activated" then
				if received_notification_state.has_default_notification_action then send_action_invoked_signal(received_notification_state, DEFAULT_ACTION_KEY) end
				end_received_notification(received_notification_state, REASON_DISMISSED)
			else
				end_received_notification(received_notification_state, response.discriminator == "dismissed" and REASON_DISMISSED or response.discriminator == "expired" and REASON_EXPIRED or REASON_UNDEFINED)
			end
			return true, nil
		end,
		stop_receiving_desktop_notifications = function()
			end_service_session(failures.service_unavailable)
			return true, nil
		end,
	}
end

return M
