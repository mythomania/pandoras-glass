-- The notifications that other programs send to the desktop's notification service, for one user.
local desktop_notification_servers = require("notifications.desktop_notification_server")
local failures = require("failures")
local notification_sources = require("notifications.notification_source")

local M = {}

--: ReceivedDesktopNotificationDependencies = {
--:   desktop_notification_server = desktop_notification_servers.DesktopNotificationServer,
--:   received_desktop_notification = desktop_notification_servers.ReceivedDesktopNotification,
--: }
--: DesktopNotificationSourceDependencies = {
--:   desktop_notification_server = desktop_notification_servers.DesktopNotificationServer,
--:   create_received_desktop_notification = Function({ ReceivedDesktopNotificationDependencies }, { notification_sources.ReceivedNotification }),
--: }
--: is_data_type(DesktopNotificationSourceDependencies)
--: extends(ReceivedDesktopNotificationDependencies, desktop_notification_servers.DesktopNotificationServerDependency)
--: extends(DesktopNotificationSourceDependencies, desktop_notification_servers.DesktopNotificationServerDependency)

function M.create_received_desktop_notification(dependencies)
	--: is(dependencies, ReceivedDesktopNotificationDependencies)
	--: returns(notification_sources.ReceivedNotification)
	local desktop_notification_server, received_desktop_notification = dependencies.desktop_notification_server, dependencies.received_desktop_notification
	return {
		received_notification = received_desktop_notification.desktop_sender_notification,
		await_sender_withdrawal = function() return desktop_notification_server.await_desktop_notification_end(received_desktop_notification) end,
		send_notification_response = function(response) return desktop_notification_server.respond_to_desktop_notification(received_desktop_notification, response) end,
	}
end

function M.create_desktop_notification_source(dependencies)
	--: is(dependencies, DesktopNotificationSourceDependencies)
	--: returns(notification_sources.NotificationSource)
	local desktop_notification_server, is_source_closed = dependencies.desktop_notification_server, false
	return {
		await_received_notification = function()
			if is_source_closed then return nil, failures.service_unavailable end
			local is_receiving, start_error = desktop_notification_server.start_receiving_desktop_notifications()
			if not is_receiving then return nil, start_error end
			local received_desktop_notification, receive_error = desktop_notification_server.await_received_desktop_notification()
			if not received_desktop_notification then return nil, receive_error end
			return dependencies.create_received_desktop_notification({ desktop_notification_server = desktop_notification_server, received_desktop_notification = received_desktop_notification }), nil
		end,
		close_notification_source = function()
			is_source_closed = true
			return desktop_notification_server.stop_receiving_desktop_notifications()
		end,
	}
end

return M
