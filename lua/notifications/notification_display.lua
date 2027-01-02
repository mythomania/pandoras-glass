-- A place where notifications appear, such as the desktop's notification service. Its functions only return data, so that several users can
-- share a place that exists once: what stands for a notification there is a record, which only its own functions can do something with.
local notifiers = require("notifications.notifier")

-- Each has its own record, which nobody else can make up.
--: DisplayedNotification = { displayed_notification_id = String }
-- await_displayed_notification_response, remove_displayed_notification: as the functions of notifications.notifier's ShownNotification
--: NotificationDisplay = {
--:   find_notification_display_capabilities = Function({}, { notifiers.NotifierCapabilities, Nil }, { Nil, notifiers.NotificationError }),
--:   display_notification = Function({ notifiers.Notification }, { DisplayedNotification, Nil }, { Nil, notifiers.NotificationError }),
--:   await_displayed_notification_response = Optional(Function({ DisplayedNotification }, { notifiers.NotificationResponse, Nil }, { Nil, notifiers.NotificationError })),
--:   remove_displayed_notification = Function({ DisplayedNotification }, { True, Nil }, { Nil, notifiers.NotificationError }),
--: }
-- What a constructor needs to be given to show notifications there.
--: NotificationDisplayDependency = { notification_display = NotificationDisplay }

return {}
