-- Has a notifier show what comes from a source, and tells the source what became of it.
local coroutine_tasks = require("coroutine_tasks")
local delay_timers = require("timers.delay_timer")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")

local M = {}

-- receiving_program_name: who tells the person that nothing can be received.
--: ReceivedNotificationsDependencies = { notification_source = notification_sources.NotificationSource, notifier = notifiers.Notifier, delay_timer = delay_timers.DelayTimer, receiving_program_name = String }
--: extends(ReceivedNotificationsDependencies, notifiers.NotifierDependency); extends(ReceivedNotificationsDependencies, delay_timers.DelayTimerDependency)

local RETRY_DELAY_MS = 2000

-- Returns at once, and goes on until its access is revoked.
function M.start_showing_received_notifications(dependencies)
	--: is(dependencies, ReceivedNotificationsDependencies)
	--: returns()
	local notification_source, notifier = dependencies.notification_source, dependencies.notifier
	local function show_received_notification(received_notification)
		--: is(received_notification, notification_sources.ReceivedNotification)
		--: returns()
		local shown_notification = notifier.show_notification(received_notification.received_notification)
		if not shown_notification then
			received_notification.send_notification_response(notifiers.withdrawn)
			return
		end
		coroutine_tasks.start_task(function() if received_notification.await_sender_withdrawal() then shown_notification.withdraw_notification() end end)
		local await_response = shown_notification.await_notification_response
		if not await_response then return end
		local notification_response = await_response()
		local has_expired = notification_response ~= nil and notification_response.discriminator == "expired"
		-- The person may not have seen it, so it stays where it still can be.
		if has_expired then shown_notification.keep_notification() end
		received_notification.send_notification_response(notification_response or notifiers.withdrawn)
	end
	-- Returns why it ended.
	local function receive_until_failure()
		--: returns(notification_sources.NotificationSourceError)
		while true do
			local received_notification, receive_error = notification_source.await_received_notification()
			if not received_notification then return receive_error end
			coroutine_tasks.start_task(function() show_received_notification(received_notification) end)
		end
	end
	local function notify_person_of_receive_failure(receive_failure)
		--: is(receive_failure, notification_sources.NotificationSourceError)
		--: returns()
		local body = receive_failure.discriminator == "other receiver exists" and "Another app receives them already." or receive_failure.discriminator == "permission denied" and "It isn't allowed." or "The server refuses it."
		coroutine_tasks.start_task(function()
			notifier.show_notification({ notification_sender_name = dependencies.receiving_program_name, notification_title = "Can't receive_until_failure notifications", notification_body = body,
				notification_urgency = "normal", notification_action_labels = {}, notification_display_duration = "decided by notifier" })
		end)
	end
	coroutine_tasks.start_task(function()
		local was_person_notified = false
		while true do
			local receive_failure = receive_until_failure()
			if receive_failure.discriminator == "access revoked" then return end
			local is_temporary = receive_failure.discriminator == "service unavailable" or receive_failure.discriminator == "outcome unknown"
			if not is_temporary and not was_person_notified then
				was_person_notified = true
				notify_person_of_receive_failure(receive_failure)
			end
			if not dependencies.delay_timer.wait_for_duration(RETRY_DELAY_MS) then return end
		end
	end)
end

return M
