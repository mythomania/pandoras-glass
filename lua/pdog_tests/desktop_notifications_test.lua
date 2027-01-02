-- Notifications over D-Bus with a made-up bus: shown by the desktop's notification service (notifications.desktop_notification_display), and received
-- as that service (notifications.dbus_desktop_notification_server).
local support = ...
local call_errors = require("dbus.call_errors")
local coroutine_condition_variable = require("coroutine_condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local desktop_notification_display = require("notifications.desktop_notification_display")
local dbus_desktop_notification_server = require("notifications.dbus_desktop_notification_server")
local display_notifier = require("notifications.display_notifier")
local failures = require("failures")
local notifiers = require("notifications.notifier")
local revocable_access = require("revocable_access")
local variant_values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local eq, memory = support.eq, support.memory
local NOTIFICATION = { notification_sender_name = "Sender", notification_title = "Title", notification_body = "1 < 2", notification_urgency = "critical", notification_action_labels = { "Yes", "No" },
	notification_display_duration = "decided by notifier" }

local function create_message(signature, write)
	local writer = wire.writer(memory)
	write(writer)
	return { message = { signature = signature }, body = wire.reader(memory, writer:bytes(), true, {}) }
end
local function read_string(reader) return reader:s() end

-- calls: those that wait for an answer, oldest first. subscription_count: how many signals are subscribed to now.
local function create_service(capabilities)
	local service = { calls = {}, sent = {}, subscription_count = 0 }
	local handlers = {}
	local function subscribe(name, handler)
		local subscription = { name = name, handler = handler }
		handlers[subscription], service.subscription_count = true, service.subscription_count + 1
		return function()
			if not handlers[subscription] then return end
			handlers[subscription], service.subscription_count = nil, service.subscription_count - 1
		end
	end
	-- As dbus.connection does it, each handler reads the message from its start.
	local function send(name, received)
		local subscribed = {}
		for subscription in pairs(handlers) do if subscription.name == name then subscribed[#subscribed + 1] = subscription end end
		for _, subscription in ipairs(subscribed) do
			if received then received.body.at = 0 end
			subscription.handler(received)
		end
	end
	service.bus_service = { object = function()
		return {
			call = function(ask, done)
				local writer = wire.writer(memory)
				ask.write(writer)
				service.sent[#service.sent + 1] = { member = ask.member, body = wire.reader(memory, writer:bytes(), true, {}) }
				service.calls[#service.calls + 1] = { member = ask.member, done = done }
				return function() end
			end,
			hear = function(_, member, handler) return subscribe(member, handler) end,
			subscribe_to_availability = function(handler) return subscribe("availability", handler) end,
		}
	end }
	function service.answer(member, signature, write)
		local call = table.remove(service.calls, 1)
		eq(call.member, member)
		call.done(create_message(signature, write))
	end
	function service.fail(kind) table.remove(service.calls, 1).done(nil, call_errors.new(kind, "")) end
	function service.answer_capabilities()
		service.answer("GetCapabilities", "as", function(writer) writer:array(4, function() for _, name in ipairs(capabilities or { "actions", "body-markup" }) do writer:s(name) end end) end)
	end
	function service.answer_id(id) service.answer("Notify", "u", function(writer) writer:u(id) end) end
	function service.choose(id, key) send("ActionInvoked", create_message("us", function(writer) writer:u(id) writer:s(key) end)) end
	function service.close(id, reason) send("NotificationClosed", create_message("uu", function(writer) writer:u(id) writer:u(reason) end)) end
	function service.stop() send("availability", false) end
	return service
end
local function create_display(service)
	return desktop_notification_display.create_desktop_notification_display({ desktop_notification_service = service.bus_service, notification_service_timeout_ms = 1000, create_condition_variable = coroutine_condition_variable.create_condition_variable })
end
-- A notifier as the composition root constructs it for one user.
local function create_notifier(display)
	local access = revocable_access.create_revocable_access(failures.access_revoked)
	return revocable_access.wrap_constructor_with_revocable_proxy(access, display_notifier.create_display_notifier)({
		create_condition_variable = coroutine_condition_variable.create_condition_variable, notification_display = revocable_access.create_revocable_proxy(access, display),
		create_shown_notification_on_display = revocable_access.wrap_constructor_with_revocable_proxy(access, display_notifier.create_shown_notification_on_display),
	}), access
end

-- Shows a notification. outcome: shown or show_error once it was handed over, then response or response_error.
local function show(notifier, notification)
	local outcome = {}
	coroutine_tasks.start_task(function()
		outcome.shown, outcome.show_error = notifier.show_notification(notification or NOTIFICATION)
		if outcome.shown then outcome.response, outcome.response_error = outcome.shown.await_notification_response() end
	end)
	return outcome
end
local function show_with_id(notifier, service, id)
	local outcome = show(notifier)
	service.answer_capabilities()
	service.answer_id(id)
	return outcome
end
local function start(body)
	local outcome = {}
	coroutine_tasks.start_task(function() outcome.value, outcome.failure = body() end)
	return outcome
end

local T = {}

function T.what_is_sent_is_what_the_specification_says()
	local service = create_service()
	show_with_id(create_notifier(create_display(service)), service, 7)
	local body = service.sent[2].body
	eq(body:s(), "Sender") eq(body:u(), 0) eq(body:s(), "") eq(body:s(), "Title") eq(body:s(), "1 &lt; 2")
	eq(table.concat(wire.items(body, 4, read_string), ","), "default,,1,Yes,2,No")
end

function T.without_markup_or_actions_the_text_stays_and_actions_are_left_out()
	local service = create_service({ "body" })
	show_with_id(create_notifier(create_display(service)), service, 7)
	local body = service.sent[2].body
	body:s() body:u() body:s() body:s()
	eq(body:s(), "1 < 2") eq(#wire.items(body, 4, read_string), 0)
end

function T.the_display_duration_is_sent_as_the_specification_has_it()
	for display_duration, expected in pairs({ ["decided by notifier"] = -1, ["until closed"] = 0, [5000] = 5000, [0.5] = 1 }) do
		local service, notification = create_service(), { notification_display_duration = display_duration }
		for field, value in pairs(NOTIFICATION) do if notification[field] == nil then notification[field] = value end end
		show(create_notifier(create_display(service)), notification)
		service.answer_capabilities()
		local body = service.sent[2].body
		body:s() body:u() body:s() body:s() body:s()
		wire.items(body, 4, read_string)
		wire.map(body, read_string, variant_values.read_variant)
		eq(body:i(), expected)
	end
end

function T.the_response_is_returned_and_ends_the_subscriptions()
	for _, case in ipairs({ { "choose", "2", "action chosen" }, { "choose", "default", "activated" }, { "close", 1, "expired" }, { "close", 2, "dismissed" }, { "close", 3, "withdrawn" } }) do
		local service = create_service()
		local outcome = show_with_id(create_notifier(create_display(service)), service, 7)
		service[case[1]](8, case[2])
		eq(outcome.response, nil) eq(service.subscription_count, 3)
		service[case[1]](7, case[2])
		eq(outcome.response.discriminator, case[3]) eq(service.subscription_count, 0)
		if case[2] == "2" then eq(outcome.response.chosen_action_index, 2) end
	end
end

function T.a_response_before_the_id_counts()
	local service = create_service()
	local outcome = show((create_notifier(create_display(service))))
	service.answer_capabilities()
	service.close(7, 2)
	service.answer_id(7)
	eq(outcome.response.discriminator, "dismissed")
end

function T.failures_say_what_happened()
	for kind, expected in pairs({ absent = "service unavailable", not_allowed = "permission denied", late = "outcome unknown", failed = "request rejected" }) do
		local service = create_service()
		local outcome = show((create_notifier(create_display(service))))
		service.answer_capabilities()
		service.fail(kind)
		eq(outcome.shown, nil) eq(outcome.show_error.discriminator, expected) eq(service.subscription_count, 0)
	end
	local service = create_service()
	local outcome = show_with_id(create_notifier(create_display(service)), service, 7)
	service.stop()
	eq(outcome.response, nil) eq(outcome.response_error, failures.outcome_unknown)
end

function T.withdrawing_closes_it_once()
	local service = create_service()
	local outcome = show_with_id(create_notifier(create_display(service)), service, 7)
	local withdrawal = start(function() return outcome.shown.withdraw_notification() end)
	service.answer("CloseNotification", "", function() end)
	eq(withdrawal.value, true) eq(outcome.response.discriminator, "withdrawn") eq(service.subscription_count, 0)
	eq(start(function() return outcome.shown.withdraw_notification() end).value, true) eq(#service.calls, 0)
end

function T.a_second_withdrawal_waits_for_the_first()
	local service = create_service()
	local outcome = show_with_id(create_notifier(create_display(service)), service, 7)
	local withdrawal = start(function() return outcome.shown.withdraw_notification() end)
	local second_withdrawal = start(function() return outcome.shown.withdraw_notification() end)
	eq(#service.calls, 1) eq(second_withdrawal.value, nil)
	service.answer("CloseNotification", "", function() end)
	eq(withdrawal.value, true) eq(second_withdrawal.value, true) eq(#service.calls, 0)
end

function T.closing_withdraws_only_what_this_user_shows_and_has_not_kept()
	local service = create_service()
	local display = create_display(service)
	local notifier, other_notifier = create_notifier(display), create_notifier(display)
	local outcome, kept, other = show_with_id(notifier, service, 7), show_with_id(notifier, service, 8), show_with_id(other_notifier, service, 9)
	kept.shown.keep_notification()
	local closing = start(function() return notifier.close_notifier() end)
	eq(#service.calls, 1) eq(service.sent[#service.sent].body:u(), 7) eq(closing.value, nil)
	service.answer("CloseNotification", "", function() end)
	eq(closing.value, true) eq(outcome.response.discriminator, "withdrawn")
	eq(show(notifier).show_error, failures.service_unavailable)
	service.choose(9, "1")
	eq(other.response.chosen_action_index, 1)
end

function T.closing_waits_for_one_that_is_just_being_shown()
	local service = create_service()
	local notifier = create_notifier(create_display(service))
	local outcome = show(notifier)
	service.answer_capabilities()
	local closing = start(function() return notifier.close_notifier() end)
	service.answer_id(7)
	eq(service.sent[#service.sent].body:u(), 7) eq(closing.value, nil)
	service.answer("CloseNotification", "", function() end)
	eq(closing.value, true) eq(outcome.show_error, failures.service_unavailable) eq(service.subscription_count, 0)
end

function T.revoking_ends_what_was_obtained_through_it_and_lets_waiting_calls_wait()
	local service = create_service()
	local display = create_display(service)
	local notifier, access = create_notifier(display)
	local outcome, other = show_with_id(notifier, service, 7), show_with_id((create_notifier(display)), service, 8)
	revocable_access.revoke_access(access)
	eq(outcome.response_error, nil)
	eq(select(2, outcome.shown.withdraw_notification()), failures.access_revoked) eq(select(2, notifier.show_notification(NOTIFICATION)), failures.access_revoked)
	eq(#service.calls, 0)
	service.close(7, 2)
	eq(outcome.response, nil) eq(outcome.response_error, failures.access_revoked)
	service.choose(8, "1")
	eq(other.response.chosen_action_index, 1)
end

-- A bus on which the server offers its name. signals: those that it sent, as text
local function create_server_bus()
	local bus = { signals = {}, connection_count = 0 }
	local serve, report, tell_state
	bus.dependencies = { create_condition_variable = coroutine_condition_variable.create_condition_variable, notification_server_name = "App", connect_to_desktop_bus = function()
		bus.connection_count = bus.connection_count + 1
		return {
			state = function(tell) tell_state = tell return function() tell_state = nil end end,
			offer = function(_, new_serve, done) serve, report = new_serve, done return function() serve = nil end end,
			close = function() bus.connection_count = bus.connection_count - 1 end,
			signal = function(_, _, member, _, write)
				local body = create_message("", write).body
				local id = body:u()
				bus.signals[#bus.signals + 1] = ("%s %d %s"):format(member, id, member == "ActionInvoked" and body:s() or tostring(body:u()))
			end,
		}
	end }
	function bus.report_name(problem) report(problem) end
	function bus.lose() tell_state("lost") end
	local function call(member, signature, write)
		local answer
		local received = create_message(signature, write)
		received.message.member = member
		received.reply = function(_, write_answer) answer = create_message("", write_answer).body end
		received.refuse = function(name) error(name) end
		serve(received)
		return answer
	end
	function bus.notify(replaced_id, title, expire_timeout_ms)
		return call("Notify", "susssasa{sv}i", function(writer)
			writer:s("Mail") writer:u(replaced_id) writer:s("") writer:s(title) writer:s("Body")
			wire.write_items(writer, 4, { "default", "", "reply", "Reply" }, function(to, text) to:s(text) end)
			wire.write_map(writer, { urgency = variant_values.variant("y", variant_values.number(2)) }, function(to, text) to:s(text) end, variant_values.write_variant)
			writer:i(expire_timeout_ms or -1)
		end):u()
	end
	function bus.close_notification(id) call("CloseNotification", "u", function(writer) writer:u(id) end) end
	return bus
end

function T.as_the_service_it_receives_and_answers()
	local bus = create_server_bus()
	local server = dbus_desktop_notification_server.create_dbus_desktop_notification_server(bus.dependencies)
	local starting = start(server.start_receiving_desktop_notifications)
	eq(starting.value, nil)
	bus.report_name(nil)
	eq(starting.value, true)
	local arrival = start(server.await_received_desktop_notification)
	local first_id = bus.notify(0, "First")
	local notification = arrival.value.desktop_sender_notification
	eq(notification.notification_title, "First") eq(notification.notification_sender_name, "Mail") eq(notification.notification_urgency, "critical")
	eq(table.concat(notification.notification_action_labels, ","), "Reply") eq(notification.notification_display_duration, "decided by notifier")
	-- A replacement has the same ID, and the sender isn't told that the first one is gone.
	local first_end = start(function() return server.await_desktop_notification_end(arrival.value) end)
	eq(bus.notify(first_id, "Second"), first_id) eq(first_end.value, true) eq(#bus.signals, 0)
	local second = start(server.await_received_desktop_notification).value
	server.respond_to_desktop_notification(second, { discriminator = "action chosen", chosen_action_index = 1 })
	eq(table.concat(bus.signals, ", "), ("ActionInvoked %d reply, NotificationClosed %d 2"):format(first_id, first_id))
	local third_id = bus.notify(0, "Third")
	local third = start(server.await_received_desktop_notification).value
	local third_end = start(function() return server.await_desktop_notification_end(third) end)
	bus.close_notification(third_id)
	eq(third_end.value, true) eq(bus.signals[3], ("NotificationClosed %d 3"):format(third_id))
	server.respond_to_desktop_notification(third, notifiers.dismissed)
	eq(#bus.signals, 3)
end

function T.as_the_service_it_receives_how_long_to_show_a_notification()
	local bus = create_server_bus()
	local server = dbus_desktop_notification_server.create_dbus_desktop_notification_server(bus.dependencies)
	start(server.start_receiving_desktop_notifications)
	bus.report_name(nil)
	for expire_timeout_ms, expected in pairs({ [-1] = "decided by notifier", [0] = "until closed", [5000] = 5000 }) do
		bus.notify(0, "Title", expire_timeout_ms)
		eq(start(server.await_received_desktop_notification).value.desktop_sender_notification.notification_display_duration, expected)
	end
end

function T.as_the_service_it_can_end_and_begin_again()
	local bus = create_server_bus()
	local server = dbus_desktop_notification_server.create_dbus_desktop_notification_server(bus.dependencies)
	local starting = start(server.start_receiving_desktop_notifications)
	bus.report_name(call_errors.new("not_now", ""))
	eq(starting.failure.discriminator, "other receiver exists") eq(bus.connection_count, 0)
	start(server.start_receiving_desktop_notifications)
	bus.report_name(nil)
	local id = bus.notify(0, "First")
	start(server.await_received_desktop_notification)
	local waiting = start(server.await_received_desktop_notification)
	server.stop_receiving_desktop_notifications()
	eq(bus.signals[1], ("NotificationClosed %d 4"):format(id)) eq(waiting.failure, failures.service_unavailable) eq(bus.connection_count, 0)
	start(server.start_receiving_desktop_notifications)
	bus.report_name(nil)
	waiting = start(server.await_received_desktop_notification)
	bus.lose()
	eq(waiting.failure, failures.service_unavailable) eq(bus.connection_count, 0)
end

return T
