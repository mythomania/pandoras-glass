-- A place where notifications appear, such as the desktop's notification service. Its functions only return data, so that several users can
-- share a place that exists once: what stands for a notification there is a record, which only its own functions can do something with.
local notifiers = require("notifications.notifier")

-- Each has its own record, which nobody else can make up.
--: DisplayedNotification = { displayed_notification_id = String }

-- Its functions for a displayed notification do what those of notifications.notifier's ShownNotification do.
local NotificationDisplay = {} --: is_interface(NotificationDisplay)
function NotificationDisplay.find_notification_display_capabilities()
	--: returns(notifiers.NotifierCapabilities, Nil)
	--: returns(Nil, notifiers.NotificationError)
end
function NotificationDisplay.display_notification(notification)
	--: is(notification, notifiers.Notification)
	--: returns(DisplayedNotification, Nil)
	--: returns(Nil, notifiers.NotificationError)
end
-- nil if the response is never known.
NotificationDisplay.await_displayed_notification_response = {}
--: is_interface_field(NotificationDisplay.await_displayed_notification_response, Optional(Function({ DisplayedNotification }, { notifiers.NotificationResponse, Nil }, { Nil, notifiers.NotificationError })))
function NotificationDisplay.remove_displayed_notification(displayed_notification)
	--: is(displayed_notification, DisplayedNotification)
	--: returns(True, Nil)
	--: returns(Nil, notifiers.NotificationError)
end

-- What a constructor needs to be given to show notifications there.
--: NotificationDisplayDependency = { notification_display = NotificationDisplay }

return { NotificationDisplay = NotificationDisplay }
