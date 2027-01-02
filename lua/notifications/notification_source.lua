-- Receives the notifications that others want to tell the person something with, wherever they come from. The other end of notifications.notifier.
local failures = require("failures")
local notifiers = require("notifications.notifier")

local M = {}

-- Another program receives them already, and only one can.
--: OtherNotificationReceiverExists = { discriminator = "other receiver exists" }
M.other_receiver_exists = { discriminator = "other receiver exists" } --: is(M.other_receiver_exists, OtherNotificationReceiverExists)
--: NotificationSourceError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected, OtherNotificationReceiverExists)

-- await_sender_withdrawal(): Returns once it's gone: the sender has withdrawn or replaced it, or send_notification_response() was called.
-- send_notification_response(response): Tells the sender what became of it.
--: ReceivedNotification = {
--:   received_notification = notifiers.Notification,
--:   await_sender_withdrawal = Function({}, { True, Nil }, { Nil, NotificationSourceError }),
--:   send_notification_response = Function({ notifiers.NotificationResponse }, { True, Nil }, { Nil, NotificationSourceError }),
--: }
-- await_received_notification(): Waits for the next one. Begins to receive if it doesn't yet, and also after an error.
-- close_notification_source(): Ends receiving, for good. Notifications that were received are gone then. A call that waits for the next one
-- returns ServiceUnavailable, as later calls do.
--: NotificationSource = {
--:   await_received_notification = Function({}, { ReceivedNotification, Nil }, { Nil, NotificationSourceError }),
--:   close_notification_source = Function({}, { True, Nil }, { Nil, NotificationSourceError }),
--: }

return M
