-- The desktop's notification service, which shows notifications (Desktop Notifications Specification 1.3). It exists once for each desktop.
local call_errors = require("dbus.call_errors")
local coroutine_tasks = require("coroutine_tasks")
local condition_variables = require("condition_variable")
local failures = require("failures")
local notification_displays = require("notifications.notification_display")
local notifications_bus = require("dbus.made.org_freedesktop_Notifications")
local notifiers = require("notifications.notifier")
local services = require("dbus.service")
local variant_values = require("dbus.variant_values")

local M = {}

-- notification_service_timeout_ms: How long the service may take to answer a call. It doesn't limit how long a notification is shown.
--: DesktopNotificationDisplayDependencies = {
--:   desktop_notification_service = services.Service, notification_service_timeout_ms = Number,
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(DesktopNotificationDisplayDependencies)
--: extends(DesktopNotificationDisplayDependencies, condition_variables.ConditionVariableDependency)
-- desktop_notification_id: nil until the service has answered. One of desktop_response and desktop_response_error says what became of it.
-- unassigned_desktop_responses: by ID, as the service can send signals about the notification before its answer with the ID.
--: DesktopNotificationState = {
--:   desktop_notification_id = Optional(Number), desktop_response = Optional(notifiers.NotificationResponse), desktop_response_error = Optional(notifiers.NotificationError),
--:   unassigned_desktop_responses = Map(Number, notifiers.NotificationResponse), signal_unsubscribe_functions = List(Function({}, {})),
--:   desktop_notification_change = condition_variables.ConditionVariable,
--: }
--: function DesktopCallOutcome(T) return { desktop_call_answer = Optional(T), desktop_call_error = notifiers.NotificationError } end

local OBJECT_PATH = "/org/freedesktop/Notifications"
local URGENCY_LEVELS = { low = 0, normal = 1, critical = 2 } --: is(URGENCY_LEVELS, Map(String, Number))
-- The specification's name for the action of clicking the notification itself.
local DEFAULT_ACTION_KEY = "default"
-- Values of expire_timeout: the service decides how long the notification is shown, and it never expires.
local EXPIRE_TIMEOUT_DECIDED_BY_SERVICE, EXPIRE_TIMEOUT_NEVER = -1, 0
-- The reasons of the signal NotificationClosed.
local RESPONSES_BY_REASON = { notifiers.expired, notifiers.dismissed, notifiers.withdrawn } --: is(RESPONSES_BY_REASON, List(notifiers.NotificationResponse))
local ENTITIES_BY_CHARACTER = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }

local function notification_error_from_problem(problem)
	--: is(problem, Optional(call_errors.Problem))
	--: returns(notifiers.NotificationError)
	if not problem then return failures.outcome_unknown end
	local kind = problem.discriminator
	if kind == "absent" or kind == "not_now" then return failures.service_unavailable end
	if kind == "not_allowed" or kind == "must_ask" then return failures.permission_denied end
	if problem.execution_status == "unknown" and kind ~= "failed" then return failures.outcome_unknown end
	local rejected = { discriminator = "request rejected", rejection_message = problem.name or problem.text } --: is(rejected, failures.RequestRejected)
	return rejected
end

local function expire_timeout_from_display_duration(display_duration)
	--: is(display_duration, notifiers.NotificationDisplayDuration)
	--: returns(Number)
	if display_duration == "decided by notifier" then return EXPIRE_TIMEOUT_DECIDED_BY_SERVICE end
	if type(display_duration) == "number" then return math.max(1, math.floor(display_duration)) end
	return EXPIRE_TIMEOUT_NEVER
end

-- start_call(callback): as the functions in dbus/made start a call.
local function await_desktop_call(start_call)
	--: is(start_call, Function({ Function({ Optional(T), Optional(call_errors.Problem) }, {}) }, { Function({}, {}) }))
	--: returns(DesktopCallOutcome(T))
	return coroutine_tasks.await(function(continue)
		start_call(function(desktop_call_answer, problem)
			local desktop_call_outcome = { desktop_call_answer = desktop_call_answer, desktop_call_error = notification_error_from_problem(problem) } --: is(desktop_call_outcome, DesktopCallOutcome(T))
			continue(desktop_call_outcome)
		end)
	end)
end

function M.create_desktop_notification_display(dependencies)
	--: is(dependencies, DesktopNotificationDisplayDependencies)
	--: returns(notification_displays.NotificationDisplay)
	local service_object = dependencies.desktop_notification_service.object(OBJECT_PATH)
	local call_options = { timeout_ms = dependencies.notification_service_timeout_ms, no_start = nil, may_ask = nil } --: is(call_options, services.CallOptions)
	local state_by_displayed = weak_map() --: is(state_by_displayed, Map(notification_displays.DisplayedNotification, DesktopNotificationState))

	local function find_service_capabilities()
		--: returns(Set(String), Nil)
		--: returns(Nil, notifiers.NotificationError)
		local desktop_call_outcome = await_desktop_call(function(callback) return notifications_bus.call.GetCapabilities(service_object, call_options, callback) end)
		local desktop_call_answer, capability_names = desktop_call_outcome.desktop_call_answer, {} --: is(capability_names, Set(String))
		if not desktop_call_answer then return nil, desktop_call_outcome.desktop_call_error end
		for _, name in ipairs(desktop_call_answer.capabilities) do capability_names[name] = true end
		return capability_names, nil
	end

	local function end_desktop_notification(desktop_notification_state, response, response_error)
		--: is(desktop_notification_state, DesktopNotificationState); is(response, Optional(notifiers.NotificationResponse)); is(response_error, Optional(notifiers.NotificationError))
		--: returns()
		if desktop_notification_state.desktop_response or desktop_notification_state.desktop_response_error then return end
		desktop_notification_state.desktop_response, desktop_notification_state.desktop_response_error = response, response_error
		for _, unsubscribe in ipairs(desktop_notification_state.signal_unsubscribe_functions) do unsubscribe() end
		desktop_notification_state.signal_unsubscribe_functions = {}
		desktop_notification_state.desktop_notification_change.resume_waiting_tasks()
	end
	local function receive_desktop_response(desktop_notification_state, id, response)
		--: is(desktop_notification_state, DesktopNotificationState); is(id, Number); is(response, notifiers.NotificationResponse)
		--: returns()
		if not desktop_notification_state.desktop_notification_id then
			desktop_notification_state.unassigned_desktop_responses[id] = desktop_notification_state.unassigned_desktop_responses[id] or response
		elseif id == desktop_notification_state.desktop_notification_id then
			end_desktop_notification(desktop_notification_state, response, nil)
		end
	end
	local function subscribe_to_signals(desktop_notification_state)
		--: is(desktop_notification_state, DesktopNotificationState)
		--: returns()
		local unsubscribe_functions = desktop_notification_state.signal_unsubscribe_functions
		unsubscribe_functions[1] = notifications_bus.hear.ActionInvoked(service_object, function(signal, problem)
			if not signal then return end_desktop_notification(desktop_notification_state, nil, notification_error_from_problem(problem)) end
			if signal.actionKey == DEFAULT_ACTION_KEY then return receive_desktop_response(desktop_notification_state, signal.id, notifiers.activated) end
			local action_index = tonumber(signal.actionKey)
			if not action_index then return end
			local chosen = { discriminator = "action chosen", chosen_action_index = action_index } --: is(chosen, notifiers.NotificationActionChosen)
			receive_desktop_response(desktop_notification_state, signal.id, chosen)
		end)
		unsubscribe_functions[2] = notifications_bus.hear.NotificationClosed(service_object, function(signal, problem)
			if not signal then return end_desktop_notification(desktop_notification_state, nil, notification_error_from_problem(problem)) end
			local response = RESPONSES_BY_REASON[signal.reason]
			if response then receive_desktop_response(desktop_notification_state, signal.id, response)
			elseif signal.id == desktop_notification_state.desktop_notification_id then end_desktop_notification(desktop_notification_state, nil, failures.outcome_unknown) end
		end)
		-- A service that ends takes its notifications with it and says nothing about them.
		unsubscribe_functions[3] = service_object.subscribe_to_availability(function(is_available) if not is_available then end_desktop_notification(desktop_notification_state, nil, failures.outcome_unknown) end end)
	end

	local function display_notification(notification)
		--: is(notification, notifiers.Notification)
		--: returns(notification_displays.DisplayedNotification, Nil)
		--: returns(Nil, notifiers.NotificationError)
		local capabilities, capabilities_error = find_service_capabilities()
		if not capabilities then return nil, capabilities_error end
		local desktop_notification_state = { desktop_notification_id = nil, desktop_response = nil, desktop_response_error = nil, unassigned_desktop_responses = {}, signal_unsubscribe_functions = {},
			desktop_notification_change = dependencies.create_condition_variable() } --: is(desktop_notification_state, DesktopNotificationState)
		subscribe_to_signals(desktop_notification_state)

		local action_keys_and_labels = {} --: is(action_keys_and_labels, List(String))
		if capabilities.actions then
			action_keys_and_labels = { DEFAULT_ACTION_KEY, "" }
			for index, label in ipairs(notification.notification_action_labels) do
				action_keys_and_labels[#action_keys_and_labels + 1] = tostring(index)
				action_keys_and_labels[#action_keys_and_labels + 1] = label
			end
		end
		local notification_markup = notification.notification_body
		if capabilities["body-markup"] then notification_markup = notification_markup:gsub("[&<>]", ENTITIES_BY_CHARACTER) end
		local hints = { urgency = variant_values.variant("y", variant_values.number(URGENCY_LEVELS[notification.notification_urgency] or 1)) }
		local desktop_call_outcome = await_desktop_call(function(callback)
			return notifications_bus.call.Notify(service_object, notification.notification_sender_name, 0, "", notification.notification_title, notification_markup, action_keys_and_labels, hints,
				expire_timeout_from_display_duration(notification.notification_display_duration), call_options, callback)
		end)
		local desktop_call_answer = desktop_call_outcome.desktop_call_answer
		if not desktop_call_answer then
			end_desktop_notification(desktop_notification_state, nil, desktop_call_outcome.desktop_call_error)
			return nil, desktop_call_outcome.desktop_call_error
		end
		desktop_notification_state.desktop_notification_id = desktop_call_answer.id
		local early_response = desktop_notification_state.unassigned_desktop_responses[desktop_call_answer.id]
		desktop_notification_state.unassigned_desktop_responses = {}
		if early_response then end_desktop_notification(desktop_notification_state, early_response, nil) end
		local displayed_notification = { displayed_notification_id = tostring(desktop_call_answer.id) } --: is(displayed_notification, notification_displays.DisplayedNotification)
		state_by_displayed[displayed_notification] = desktop_notification_state
		return displayed_notification, nil
	end

	return {
		find_notification_display_capabilities = function()
			local capabilities, capabilities_error = find_service_capabilities()
			if not capabilities then return nil, capabilities_error end
			return { shows_notification_actions = capabilities.actions == true }, nil
		end,
		display_notification = display_notification,
		await_displayed_notification_response = function(displayed_notification)
			local desktop_notification_state = state_by_displayed[displayed_notification]
			if not desktop_notification_state then return nil, failures.outcome_unknown end
			while not desktop_notification_state.desktop_response and not desktop_notification_state.desktop_response_error do desktop_notification_state.desktop_notification_change.wait_for_change() end
			if desktop_notification_state.desktop_response then return desktop_notification_state.desktop_response, nil end
			return nil, desktop_notification_state.desktop_response_error or failures.outcome_unknown
		end,
		remove_displayed_notification = function(displayed_notification)
			local desktop_notification_state = state_by_displayed[displayed_notification]
			local id = desktop_notification_state and desktop_notification_state.desktop_notification_id
			if not desktop_notification_state or not id or desktop_notification_state.desktop_response or desktop_notification_state.desktop_response_error then return true, nil end
			local desktop_call_outcome = await_desktop_call(function(callback) return notifications_bus.call.CloseNotification(service_object, id, call_options, callback) end)
			if not desktop_call_outcome.desktop_call_answer then return nil, desktop_call_outcome.desktop_call_error end
			end_desktop_notification(desktop_notification_state, notifiers.withdrawn, nil)
			return true, nil
		end,
	}
end

return M
