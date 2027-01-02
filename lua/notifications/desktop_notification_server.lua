-- Makes this program the desktop's notification service, to which other programs send their notifications. Only one program on a desktop can be
-- that, so this exists once and only returns data.
local failures = require("failures")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")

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

return {}
