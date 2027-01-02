-- Shows each notification in several places. The first response counts, and the notification is withdrawn from the other places.
local coroutine_tasks = require("coroutine_tasks")
local condition_variables = require("condition_variable")
local failures = require("failures")
local notifiers = require("notifications.notifier")

local M = {}

-- notifications_in_places: where it was shown so far. pending_place_count: places that it's still being handed to.
-- awaited_place_count: places whose response is awaited. person_response: what the person did, in the first place where they did something.
-- disappearance_response: it has expired or was withdrawn in a place, where it can't be seen any more.
--: CombinedNotificationState = {
--:   notifications_in_places = List(notifiers.ShownNotification), pending_place_count = Number, awaited_place_count = Number,
--:   person_response = Optional(notifiers.NotificationResponse), disappearance_response = Optional(notifiers.NotificationResponse),
--:   place_show_error = Optional(notifiers.NotificationError), place_response_error = Optional(notifiers.NotificationError), is_combined_notification_withdrawn = Boolean,
--:   combined_notification_change = condition_variables.ConditionVariable,
--: }
--: CombinedShownNotificationDependencies = { combined_notification_state = CombinedNotificationState }
--: CombinedNotifierDependencies = {
--:   place_notifiers = List(notifiers.Notifier),
--:   create_combined_shown_notification = Function({ CombinedShownNotificationDependencies }, { notifiers.ShownNotification }),
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(CombinedNotifierDependencies)
--: extends(CombinedNotifierDependencies, condition_variables.ConditionVariableDependency)

function M.create_combined_shown_notification(dependencies)
	--: is(dependencies, CombinedShownNotificationDependencies)
	--: returns(notifiers.ShownNotification)
	local combined_notification_state = dependencies.combined_notification_state
	return {
		await_notification_response = function()
			while not combined_notification_state.person_response and (combined_notification_state.awaited_place_count > 0 or combined_notification_state.pending_place_count > 0) do combined_notification_state.combined_notification_change.wait_for_change() end
			local notification_response = combined_notification_state.person_response or combined_notification_state.disappearance_response
			if notification_response then return notification_response, nil end
			return nil, combined_notification_state.place_response_error or failures.outcome_unknown
		end,
		withdraw_notification = function()
			combined_notification_state.is_combined_notification_withdrawn = true
			local withdrawal_error = nil --: is(withdrawal_error, Optional(notifiers.NotificationError))
			for _, shown_notification in ipairs(combined_notification_state.notifications_in_places) do
				local is_withdrawn, place_error = shown_notification.withdraw_notification()
				if not is_withdrawn then withdrawal_error = place_error end
			end
			if withdrawal_error then return nil, withdrawal_error end
			return true, nil
		end,
		keep_notification = function()
			for _, shown_notification in ipairs(combined_notification_state.notifications_in_places) do shown_notification.keep_notification() end
			return true, nil
		end,
	}
end

function M.create_combined_notifier(dependencies)
	--: is(dependencies, CombinedNotifierDependencies)
	--: returns(notifiers.Notifier)
	local place_notifiers = dependencies.place_notifiers

	local function await_response_in_place(combined_notification_state, shown_notification, await_response)
		--: is(combined_notification_state, CombinedNotificationState); is(shown_notification, notifiers.ShownNotification)
		--: is(await_response, Function({}, { notifiers.NotificationResponse, Nil }, { Nil, notifiers.NotificationError }))
		--: returns()
		combined_notification_state.awaited_place_count = combined_notification_state.awaited_place_count + 1
		local notification_response, response_error = await_response()
		combined_notification_state.awaited_place_count = combined_notification_state.awaited_place_count - 1
		local has_disappeared = notification_response ~= nil and (notification_response.discriminator == "expired" or notification_response.discriminator == "withdrawn")
		if not notification_response then
			combined_notification_state.place_response_error = response_error
		elseif has_disappeared then
			combined_notification_state.disappearance_response = notification_response
		else
			combined_notification_state.person_response = combined_notification_state.person_response or notification_response
			for _, other_shown_notification in ipairs(combined_notification_state.notifications_in_places) do if other_shown_notification ~= shown_notification then coroutine_tasks.start_task(function() other_shown_notification.withdraw_notification() end) end end
		end
		combined_notification_state.combined_notification_change.resume_waiting_tasks()
	end

	local function show_in_place(combined_notification_state, place_notifier, notification)
		--: is(combined_notification_state, CombinedNotificationState); is(place_notifier, notifiers.Notifier); is(notification, notifiers.Notification)
		--: returns()
		local shown_notification, show_error = place_notifier.show_notification(notification)
		combined_notification_state.pending_place_count = combined_notification_state.pending_place_count - 1
		if not shown_notification then
			combined_notification_state.place_show_error = show_error
		else
			combined_notification_state.notifications_in_places[#combined_notification_state.notifications_in_places + 1] = shown_notification
			if combined_notification_state.person_response or combined_notification_state.is_combined_notification_withdrawn then coroutine_tasks.start_task(function() shown_notification.withdraw_notification() end) end
			local await_response = shown_notification.await_notification_response
			if await_response then coroutine_tasks.start_task(function() await_response_in_place(combined_notification_state, shown_notification, await_response) end) end
		end
		combined_notification_state.combined_notification_change.resume_waiting_tasks()
	end

	return {
		find_notifier_capabilities = function()
			local capabilities, first_error = nil, nil --: is(capabilities, Optional(notifiers.NotifierCapabilities)); is(first_error, Optional(notifiers.NotificationError))
			for _, place_notifier in ipairs(place_notifiers) do
				local place_capabilities, place_error = place_notifier.find_notifier_capabilities()
				if place_capabilities then capabilities = { shows_notification_actions = place_capabilities.shows_notification_actions or capabilities ~= nil and capabilities.shows_notification_actions }
				else first_error = first_error or place_error end
			end
			if capabilities then return capabilities, nil end
			return nil, first_error or failures.service_unavailable
		end,
		show_notification = function(notification)
			local combined_notification_state = { notifications_in_places = {}, pending_place_count = #place_notifiers, awaited_place_count = 0, person_response = nil, disappearance_response = nil,
				place_show_error = nil, place_response_error = nil, is_combined_notification_withdrawn = false, combined_notification_change = dependencies.create_condition_variable() } --: is(combined_notification_state, CombinedNotificationState)
			for _, place_notifier in ipairs(place_notifiers) do coroutine_tasks.start_task(function() show_in_place(combined_notification_state, place_notifier, notification) end) end
			while #combined_notification_state.notifications_in_places == 0 and combined_notification_state.pending_place_count > 0 do combined_notification_state.combined_notification_change.wait_for_change() end
			if #combined_notification_state.notifications_in_places == 0 then return nil, combined_notification_state.place_show_error or failures.service_unavailable end
			return dependencies.create_combined_shown_notification({ combined_notification_state = combined_notification_state }), nil
		end,
	}
end

return M
