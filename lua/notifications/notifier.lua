-- Shows notifications to a person, wherever that is: on the screen, or on a phone.
local failures = require("failures")
local results = require("results")

local M = {}

-- The content is longer than what can be shown or sent. max_notification_bytes: for the title and the body together.
--: NotificationTooLong = { discriminator = "notification too long", max_notification_bytes = Number }
--: NotificationError = OneOf(failures.AccessRevoked, failures.ServiceUnavailable, failures.OutcomeUnknown, failures.PermissionDenied, failures.RequestRejected, NotificationTooLong)

-- "low": can be left out. "critical": stays until the person has seen it, even if they don't want to be disturbed.
--: NotificationUrgency = OneOf("low", "normal", "critical")
-- "until closed": it doesn't expire, and stays until the person closes it or it's withdrawn. Number: in ms
--: NotificationDisplayDuration = OneOf("decided by notifier", "until closed", Number)
-- notification_sender_name: the program that it's from, for display. notification_body: "" for none.
-- notification_action_labels: what the person can choose, for display.
--: Notification = {
--:   notification_sender_name = String, notification_title = results.Content(String), notification_body = results.Content(String),
--:   notification_urgency = NotificationUrgency, notification_action_labels = List(String), notification_display_duration = NotificationDisplayDuration,
--: }

-- What became of a notification.
-- "activated": the notification itself was clicked, and not one of its actions. "expired": it disappeared without the person doing anything.
-- "withdrawn": the program that showed it has removed it.
--: NotificationActionChosen = { discriminator = "action chosen", chosen_action_index = Number }
--: NotificationActivated = { discriminator = "activated" }
--: NotificationDismissed = { discriminator = "dismissed" }
--: NotificationExpired = { discriminator = "expired" }
--: NotificationWithdrawn = { discriminator = "withdrawn" }
--: NotificationResponse = OneOf(NotificationActionChosen, NotificationActivated, NotificationDismissed, NotificationExpired, NotificationWithdrawn)
M.activated = { discriminator = "activated" } --: is(M.activated, NotificationActivated)
M.dismissed = { discriminator = "dismissed" } --: is(M.dismissed, NotificationDismissed)
M.expired = { discriminator = "expired" } --: is(M.expired, NotificationExpired)
M.withdrawn = { discriminator = "withdrawn" } --: is(M.withdrawn, NotificationWithdrawn)

local ShownNotification = {} --: is_interface(ShownNotification)
-- Returns once the person has responded, or the notification is gone. nil if that is never known, as with a phone.
ShownNotification.await_notification_response = {} --: is_interface_field(ShownNotification.await_notification_response, Optional(Function({}, { NotificationResponse, Nil }, { Nil, NotificationError })))
-- Removes the notification from where it's shown. Returns true, also if it's gone already.
function ShownNotification.withdraw_notification()
	--: returns(True, Nil)
	--: returns(Nil, NotificationError)
end
-- Leaves it where it can still be seen, such as on a phone: neither withdraw_notification() nor close_notifier() removes it after that.
function ShownNotification.keep_notification()
	--: returns(True, Nil)
	--: returns(Nil, NotificationError)
end

-- shows_notification_actions: Whether the person can choose one of the actions. Otherwise they are left out without an error.
--: NotifierCapabilities = { shows_notification_actions = Boolean }

local Notifier = {} --: is_interface(Notifier)
function Notifier.find_notifier_capabilities()
	--: returns(NotifierCapabilities, Nil)
	--: returns(Nil, NotificationError)
end
-- Returns once the notification was handed over. Whether the person has seen it isn't known then.
function Notifier.show_notification(notification)
	--: is(notification, Notification)
	--: returns(ShownNotification, Nil)
	--: returns(Nil, NotificationError)
end

-- For whoever creates a notifier and ends it.
local ClosableNotifier = {} --: is_interface(ClosableNotifier); extends(ClosableNotifier, Notifier)
ClosableNotifier.find_notifier_capabilities = Notifier.find_notifier_capabilities
ClosableNotifier.show_notification = Notifier.show_notification
-- Withdraws all notifications that it still shows, and returns once that is done or has failed. It shows no more after that:
-- show_notification() returns ServiceUnavailable. Revoking access withdraws nothing, so call this before.
function ClosableNotifier.close_notifier()
	--: returns(True, Nil)
	--: returns(Nil, NotificationError)
end

-- What a constructor needs to be given to show notifications.
--: NotifierDependency = { notifier = Notifier }

M.ShownNotification, M.Notifier, M.ClosableNotifier = ShownNotification, Notifier, ClosableNotifier
M.notifier_function_effects = {
	[ShownNotification.await_notification_response] = { changes_nothing_observable = true },
	[ShownNotification.withdraw_notification] = { is_safe_to_repeat = true },
	[ShownNotification.keep_notification] = { is_safe_to_repeat = true },
	[Notifier.find_notifier_capabilities] = { changes_nothing_observable = true },
	[ClosableNotifier.close_notifier] = { is_safe_to_repeat = true },
}
--: is(M.notifier_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
