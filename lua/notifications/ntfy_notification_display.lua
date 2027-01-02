-- Notifications on the phones and in the browsers that are subscribed to a topic of an ntfy server (https://docs.ntfy.sh/publish/). Whoever
-- runs the server can read them, and for a topic without access control, so can everyone who knows its name.
local failures = require("failures")
local notification_displays = require("notifications.notification_display")
local notifiers = require("notifications.notifier")
local ntfy_topic_clients = require("notifications.ntfy_topic_client")

local M = {}

-- ntfy_message_id_prefix: begins the ID of each message that it sends. No one else who sends to the topic may have the same one.
--: NtfyNotificationDisplayDependencies = { ntfy_topic_client = ntfy_topic_clients.NtfyTopicClient, ntfy_message_id_prefix = String }
--: extends(NtfyNotificationDisplayDependencies, ntfy_topic_clients.NtfyTopicClientDependency)

-- The server turns a longer message into an attachment.
local MAX_MESSAGE_BYTES = 4096
local PRIORITY_BY_URGENCY = { low = 2, normal = 3, critical = 5 } --: is(PRIORITY_BY_URGENCY, Map(String, Number))
local NORMAL_PRIORITY = 3

function M.create_ntfy_notification_display(dependencies)
	--: is(dependencies, NtfyNotificationDisplayDependencies)
	--: returns(notification_displays.NotificationDisplay)
	local topic_client, last_message_number = dependencies.ntfy_topic_client, 0
	return {
		-- ntfy has buttons, but they can only send a request to a server.
		find_notification_display_capabilities = function() return { shows_notification_actions = false }, nil end,
		display_notification = function(notification)
			local sender_name, title, body = notification.notification_sender_name, notification.notification_title, notification.notification_body
			if sender_name ~= "" then title = sender_name .. ": " .. title end
			if #title + #body > MAX_MESSAGE_BYTES then
				local too_long = { discriminator = "notification too long", max_notification_bytes = MAX_MESSAGE_BYTES } --: is(too_long, notifiers.NotificationTooLong)
				return nil, too_long
			end
			last_message_number = last_message_number + 1
			local message_id = dependencies.ntfy_message_id_prefix .. last_message_number
			-- The server replaces an empty message with a text of its own.
			local has_body = body ~= ""
			local is_sent, send_error = topic_client.publish_ntfy_message({ ntfy_message_id = message_id, ntfy_message_title = has_body and title or nil, ntfy_message_text = has_body and body or title,
				ntfy_priority = PRIORITY_BY_URGENCY[notification.notification_urgency] or NORMAL_PRIORITY })
			if not is_sent then
				-- It can have arrived all the same.
				local is_outcome_unknown = send_error.discriminator == "outcome unknown"
				if is_outcome_unknown then topic_client.delete_ntfy_message(message_id) end
				return nil, send_error
			end
			local displayed_notification = { displayed_notification_id = message_id } --: is(displayed_notification, notification_displays.DisplayedNotification)
			return displayed_notification, nil
		end,
		await_displayed_notification_response = nil,
		remove_displayed_notification = function(displayed_notification) return topic_client.delete_ntfy_message(displayed_notification.displayed_notification_id) end,
	}
end

return M
