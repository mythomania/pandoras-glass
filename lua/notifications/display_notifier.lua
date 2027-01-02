-- The notifier of one user, which shows its notifications on a notification display.
local coroutine_tasks = require("coroutine_tasks")
local condition_variables = require("condition_variable")
local failures = require("failures")
local notification_displays = require("notifications.notification_display")
local notifiers = require("notifications.notifier")

local M = {}

-- needs_no_withdrawal: it's gone, or it was kept. is_withdrawal_running: the display is removing it. withdrawal_end: tells when that has ended.
--: DisplayedNotificationState = { needs_no_withdrawal = Boolean, is_withdrawal_running = Boolean, withdrawal_end = condition_variables.ConditionVariable }
--: ShownNotificationOnDisplayDependencies = {
--:   notification_display = notification_displays.NotificationDisplay, displayed_notification = notification_displays.DisplayedNotification,
--:   displayed_notification_state = DisplayedNotificationState,
--: }
--: extends(ShownNotificationOnDisplayDependencies, notification_displays.NotificationDisplayDependency)
--: DisplayNotifierDependencies = {
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--:   notification_display = notification_displays.NotificationDisplay,
--:   create_shown_notification_on_display = Function({ ShownNotificationOnDisplayDependencies }, { notifiers.ShownNotification }),
--: }
--: is_data_type(DisplayNotifierDependencies)
--: extends(DisplayNotifierDependencies, notification_displays.NotificationDisplayDependency); extends(DisplayNotifierDependencies, condition_variables.ConditionVariableDependency)
--: WithdrawableNotification = { withdrawable_shown_notification = notifiers.ShownNotification, withdrawable_notification_state = DisplayedNotificationState }

local function await_response_and_note_end(await_display_response, displayed_notification, displayed_notification_state)
	--: is(await_display_response, Function({ notification_displays.DisplayedNotification }, { notifiers.NotificationResponse, Nil }, { Nil, notifiers.NotificationError }))
	--: is(displayed_notification, notification_displays.DisplayedNotification); is(displayed_notification_state, DisplayedNotificationState)
	--: returns(notifiers.NotificationResponse, Nil)
	--: returns(Nil, notifiers.NotificationError)
	local notification_response, response_error = await_display_response(displayed_notification)
	if not notification_response then return nil, response_error end
	displayed_notification_state.needs_no_withdrawal = true
	return notification_response, nil
end

function M.create_shown_notification_on_display(dependencies)
	--: is(dependencies, ShownNotificationOnDisplayDependencies)
	--: returns(notifiers.ShownNotification)
	local notification_display, displayed_notification, displayed_notification_state = dependencies.notification_display, dependencies.displayed_notification, dependencies.displayed_notification_state
	local await_display_response = notification_display.await_displayed_notification_response
	return {
		await_notification_response = await_display_response and function() return await_response_and_note_end(await_display_response, displayed_notification, displayed_notification_state) end or nil,
		withdraw_notification = function()
			while displayed_notification_state.is_withdrawal_running do displayed_notification_state.withdrawal_end.wait_for_change() end
			if displayed_notification_state.needs_no_withdrawal then return true, nil end
			displayed_notification_state.is_withdrawal_running = true
			local is_removed, removal_error = notification_display.remove_displayed_notification(displayed_notification)
			displayed_notification_state.is_withdrawal_running = false
			if is_removed then displayed_notification_state.needs_no_withdrawal = true end
			displayed_notification_state.withdrawal_end.resume_waiting_tasks()
			if not is_removed then return nil, removal_error end
			return true, nil
		end,
		keep_notification = function()
			displayed_notification_state.needs_no_withdrawal = true
			return true, nil
		end,
	}
end

function M.create_display_notifier(dependencies)
	--: is(dependencies, DisplayNotifierDependencies)
	--: returns(notifiers.ClosableNotifier)
	local notification_display = dependencies.notification_display
	local withdrawable_notifications, unfinished_call_count, is_notifier_closed, notifier_state_change = {}, 0, false, dependencies.create_condition_variable() --: is(withdrawable_notifications, List(WithdrawableNotification))

	local function start_withdrawal(shown_notification)
		--: is(shown_notification, notifiers.ShownNotification)
		--: returns()
		unfinished_call_count = unfinished_call_count + 1
		coroutine_tasks.start_task(function()
			shown_notification.withdraw_notification()
			unfinished_call_count = unfinished_call_count - 1
			notifier_state_change.resume_waiting_tasks()
		end)
	end
	local function track_withdrawable_notification(shown_notification, displayed_notification_state)
		--: is(shown_notification, notifiers.ShownNotification); is(displayed_notification_state, DisplayedNotificationState)
		--: returns()
		local unfinished_notifications = {} --: is(unfinished_notifications, List(WithdrawableNotification))
		for _, withdrawable_notification in ipairs(withdrawable_notifications) do
			if not withdrawable_notification.withdrawable_notification_state.needs_no_withdrawal then unfinished_notifications[#unfinished_notifications + 1] = withdrawable_notification end
		end
		unfinished_notifications[#unfinished_notifications + 1] = { withdrawable_shown_notification = shown_notification, withdrawable_notification_state = displayed_notification_state }
		withdrawable_notifications = unfinished_notifications
	end

	return {
		find_notifier_capabilities = function() return notification_display.find_notification_display_capabilities() end,
		show_notification = function(notification)
			if is_notifier_closed then return nil, failures.service_unavailable end
			unfinished_call_count = unfinished_call_count + 1
			local displayed_notification, display_error = notification_display.display_notification(notification)
			local shown_notification = nil --: is(shown_notification, Optional(notifiers.ShownNotification))
			if displayed_notification then
				local displayed_notification_state = { needs_no_withdrawal = false, is_withdrawal_running = false, withdrawal_end = dependencies.create_condition_variable() } --: is(displayed_notification_state, DisplayedNotificationState)
				shown_notification = dependencies.create_shown_notification_on_display({ notification_display = notification_display, displayed_notification = displayed_notification, displayed_notification_state = displayed_notification_state })
				if is_notifier_closed then start_withdrawal(shown_notification) else track_withdrawable_notification(shown_notification, displayed_notification_state) end
			end
			unfinished_call_count = unfinished_call_count - 1
			notifier_state_change.resume_waiting_tasks()
			if not displayed_notification then return nil, display_error end
			if is_notifier_closed or not shown_notification then return nil, failures.service_unavailable end
			return shown_notification, nil
		end,
		close_notifier = function()
			is_notifier_closed = true
			local unfinished_notifications = withdrawable_notifications
			withdrawable_notifications = {}
			for _, withdrawable_notification in ipairs(unfinished_notifications) do start_withdrawal(withdrawable_notification.withdrawable_shown_notification) end
			while unfinished_call_count > 0 do notifier_state_change.wait_for_change() end
			return true, nil
		end,
	}
end

return M
