-- Makes this program the desktop's notification service, to which other programs send their notifications. Only one program on a desktop can be
-- that, so this exists once and only returns data.
local failures = require("failures")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")

-- Each has its own record, by which the other functions know it.
--: ReceivedDesktopNotification = { desktop_sender_notification = notifiers.Notification }

local DesktopNotificationServer = {} --: is_interface(DesktopNotificationServer)
-- Returns once this program is the service. It stays that until the connection is lost.
function DesktopNotificationServer.start_receiving_desktop_notifications()
	--: returns(True, Nil)
	--: returns(Nil, notification_sources.NotificationSourceError)
end
-- Returns ServiceUnavailable once this program isn't the service any more.
function DesktopNotificationServer.await_received_desktop_notification()
	--: returns(ReceivedDesktopNotification, Nil)
	--: returns(Nil, notification_sources.NotificationSourceError)
end
-- This and respond_to_desktop_notification() do what the functions of notifications.notification_source's ReceivedNotification do.
function DesktopNotificationServer.await_desktop_notification_end(received_desktop_notification)
	--: is(received_desktop_notification, ReceivedDesktopNotification)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
function DesktopNotificationServer.respond_to_desktop_notification(received_desktop_notification, notification_response)
	--: is(received_desktop_notification, ReceivedDesktopNotification); is(notification_response, notifiers.NotificationResponse)
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end
-- Tells the senders that their notifications are closed, and lets another program be the service.
function DesktopNotificationServer.stop_receiving_desktop_notifications()
	--: returns(True, Nil)
	--: returns(Nil, failures.AccessRevoked)
end

-- What a constructor needs to be given to receive what other programs send.
--: DesktopNotificationServerDependency = { desktop_notification_server = DesktopNotificationServer }

return { DesktopNotificationServer = DesktopNotificationServer }
