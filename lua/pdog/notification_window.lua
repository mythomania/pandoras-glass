-- A window of the app that shows one notification.
local page_descriptions = require("ui.page_description")

-- notification_window_top_px: the distance from the top of the screen. All sizes are in logical pixels.
-- on_notification_window_dismissed(): The person closed the window, or it's gone for another reason.
--: NotificationWindowDescription = {
--:   notification_window_title = String, notification_window_content = page_descriptions.PageElement,
--:   notification_window_top_px = Number, notification_window_width_px = Number, notification_window_height_px = Number,
--:   on_notification_window_dismissed = Function({}, {}),
--: }
--: is_data_type(NotificationWindowDescription)
-- move_notification_window(top_px): Does nothing if the desktop decides where the window is.
local NotificationWindow = {} --: is_interface(NotificationWindow)
function NotificationWindow.move_notification_window(notification_window_top_px)
	--: is(notification_window_top_px, Number)
	--: returns()
end
function NotificationWindow.close_notification_window()
	--: returns()
end
-- Returns nil and the reason if the window can't be opened.
--: CreateNotificationWindow = Function({ NotificationWindowDescription }, { NotificationWindow, Nil }, { Nil, String })

return { NotificationWindow = NotificationWindow }
