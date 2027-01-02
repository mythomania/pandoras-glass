-- Receives the notifications that others want to tell the person something with, wherever they come from. The other end of notifications.notifier.
local failures = require("failures")
local notifiers = require("notifications.notifier")

local M = {}

-- Another program receives them already, and only one can.
--: OtherNotificationReceiverExists = { discriminator = "other receiver exists" }
M.other_receiver_exists = { discriminator = "other receiver exists" } --: is(M.other_receiver_exists, OtherNotificationReceiverExists)
--: NotificationSourceError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected, OtherNotificationReceiverExists)

local ReceivedNotification = {} --: is_interface(ReceivedNotification)
ReceivedNotification.received_notification = {} --: is_interface_field(ReceivedNotification.received_notification, notifiers.Notification)
-- Returns once it's gone: the sender has withdrawn or replaced it, or send_notification_response() was called.
function ReceivedNotification.await_sender_withdrawal()
	--: returns(True, Nil)
	--: returns(Nil, NotificationSourceError)
end
-- Tells the sender what became of it.
function ReceivedNotification.send_notification_response(notification_response)
	--: is(notification_response, notifiers.NotificationResponse)
	--: returns(True, Nil)
	--: returns(Nil, NotificationSourceError)
end

local NotificationSource = {} --: is_interface(NotificationSource)
-- Waits for the next one. Begins to receive if it doesn't yet, and also after an error.
function NotificationSource.await_received_notification()
	--: returns(ReceivedNotification, Nil)
	--: returns(Nil, NotificationSourceError)
end
-- Ends receiving, for good. Notifications that were received are gone then. A call that waits for the next one returns ServiceUnavailable, as
-- later calls do.
function NotificationSource.close_notification_source()
	--: returns(True, Nil)
	--: returns(Nil, NotificationSourceError)
end

M.ReceivedNotification, M.NotificationSource = ReceivedNotification, NotificationSource

return M
