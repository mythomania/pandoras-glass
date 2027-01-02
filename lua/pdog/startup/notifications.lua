-- Constructs the notifications: whoever wants to tell the person something gets a notifier that shows it where the person has chosen in the settings.
--
-- What exists once, such as the desktop's notification service, is handed in and only returns data. Everything above that is constructed here for
-- each user, with proxies that its own access revokes (lua/revocable_access.lua). Revoking doesn't withdraw what is shown, so a user's notifiers and
-- source are closed before.
local combined_notifier = require("notifications.combined_notifier")
local coroutine_tasks = require("coroutine_tasks")
local coroutine_condition_variable = require("coroutine_condition_variable")
local delay_timers = require("timers.delay_timer")
local desktop_notification_servers = require("notifications.desktop_notification_server")
local desktop_notification_source = require("notifications.desktop_notification_source")
local display_notifier = require("notifications.display_notifier")
local external_question_notifications = require("pdog.external_question_notifications")
local external_question_sources = require("pdog.external_question_source")
local failures = require("failures")
local http_clients = require("net.http_client")
local notification_displays = require("notifications.notification_display")
local notification_sources = require("notifications.notification_source")
local notifiers = require("notifications.notifier")
local ntfy_notification_display = require("notifications.ntfy_notification_display")
local ntfy_source = require("notifications.ntfy_source")
local http_ntfy_topic_client = require("notifications.http_ntfy_topic_client")
local ntfy_topic_clients = require("notifications.ntfy_topic_client")
local received_notifications = require("notifications.received_notifications")
local revocable_access = require("revocable_access")

local M = {}

-- These exist once.
-- desktop_notification_display, other_programs_notification_server: nil if the system has no notification service.
-- phone_http_client: nil without a network.
-- sent_ntfy_message_id_prefix: begins the IDs of this run's messages to the phone, so it has to be a new one in each run.
--: StartedNotificationsDependencies = {
--:   notifying_app_name = String, sent_ntfy_message_id_prefix = String, delay_timer = delay_timers.DelayTimer,
--:   external_question_source = external_question_sources.ExternalQuestionSource,
--:   notification_window_display = notification_displays.NotificationDisplay, desktop_notification_display = Optional(notification_displays.NotificationDisplay),
--:   other_programs_notification_server = Optional(desktop_notification_servers.DesktopNotificationServer), phone_http_client = Optional(http_clients.HttpClient),
--: }
--: extends(StartedNotificationsDependencies, delay_timers.DelayTimerDependency)
--: extends(StartedNotificationsDependencies, external_question_sources.ExternalQuestionSourceDependency)
--: PhoneNotificationTopic = { phone_server_url = String, phone_topic_name = String, phone_access_token = Optional(String) }
-- phone_notification_topic: nil if the phone isn't set up.
--: NotificationsSetup = {
--:   phone_notification_topic = Optional(PhoneNotificationTopic), sends_questions_to_phone = Boolean, sends_other_programs_to_phone = Boolean,
--:   shows_notifications_from_phone = Boolean, shows_notifications_from_other_programs = Boolean,
--: }
-- apply_notifications_setup(setup): What is shown already stays where it is, except where that is turned off.
-- close_notifications(): Withdraws everything and revokes all access. Waits until that is done.
--: StartedNotifications = { apply_notifications_setup = Function({ NotificationsSetup }, {}), close_notifications = Function({}, {}) }

-- The phone as a place of one user, with an access of its own, as the person can change or turn it off while the user goes on.
--: PhoneNotifierPart = { phone_notifier_access = revocable_access.RevocableAccess, phone_notifier = notifiers.ClosableNotifier, phone_notifier_topic = PhoneNotificationTopic }
-- A user of a notifier. user_notifier: what it was handed. Its implementation is replaced when the person chooses other places.
-- user_source: where it gets the notifications from, if it shows those of others
--: NotifierUser = {
--:   notifier_user_access = revocable_access.RevocableAccess, user_notifier = notifiers.Notifier, user_window_notifier = notifiers.ClosableNotifier,
--:   user_desktop_notifier = Optional(notifiers.ClosableNotifier), user_phone_part = Optional(PhoneNotifierPart),
--:   user_source = Optional(notification_sources.NotificationSource), user_source_topic = Optional(PhoneNotificationTopic),
--: }

local function is_same_topic(phone_topic, other_phone_topic)
	--: is(phone_topic, Optional(PhoneNotificationTopic)); is(other_phone_topic, Optional(PhoneNotificationTopic))
	--: returns(Boolean)
	if not phone_topic or not other_phone_topic then return phone_topic == other_phone_topic end
	return phone_topic.phone_server_url == other_phone_topic.phone_server_url and phone_topic.phone_topic_name == other_phone_topic.phone_topic_name and phone_topic.phone_access_token == other_phone_topic.phone_access_token
end

function M.start_notifications(dependencies)
	--: is(dependencies, StartedNotificationsDependencies)
	--: returns(StartedNotifications)
	local unfinished_closing_count, closing_change, are_notifications_closed, phone_notifier_count = 0, coroutine_condition_variable.create_condition_variable(), false, 0

	local function create_display_notifier(notifier_access, notification_display)
		--: is(notifier_access, revocable_access.RevocableAccess); is(notification_display, notification_displays.NotificationDisplay)
		--: returns(notifiers.ClosableNotifier)
		return revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, display_notifier.create_display_notifier)({
			notification_display = notification_display, create_condition_variable = coroutine_condition_variable.create_condition_variable,
			create_shown_notification_on_display = revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, display_notifier.create_shown_notification_on_display),
		})
	end
	local function create_combined_notifier(notifier_access, place_notifiers)
		--: is(notifier_access, revocable_access.RevocableAccess); is(place_notifiers, List(notifiers.Notifier))
		--: returns(notifiers.Notifier)
		return revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, combined_notifier.create_combined_notifier)({
			place_notifiers = place_notifiers, create_condition_variable = coroutine_condition_variable.create_condition_variable,
			create_combined_shown_notification = revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, combined_notifier.create_combined_shown_notification),
		})
	end
	local function create_topic_client(notifier_access, http_client, phone_topic)
		--: is(notifier_access, revocable_access.RevocableAccess); is(http_client, http_clients.HttpClient); is(phone_topic, PhoneNotificationTopic)
		--: returns(ntfy_topic_clients.NtfyTopicClient)
		return revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, http_ntfy_topic_client.create_http_ntfy_topic_client)({
			http_client = revocable_access.create_revocable_proxy(notifier_access, http_client), ntfy_server_url = phone_topic.phone_server_url,
			ntfy_topic_name = phone_topic.phone_topic_name, ntfy_access_token = phone_topic.phone_access_token,
		})
	end

	-- Runs close(), which can wait, and then revokes the access.
	local function close_and_revoke(notifier_access, close)
		--: is(notifier_access, revocable_access.RevocableAccess); is(close, Function({}, {}))
		--: returns()
		unfinished_closing_count = unfinished_closing_count + 1
		coroutine_tasks.start_task(function()
			close()
			revocable_access.revoke_access(notifier_access)
			unfinished_closing_count = unfinished_closing_count - 1
			closing_change.resume_waiting_tasks()
		end)
	end
	local function create_phone_notifier_part(http_client, phone_topic)
		--: is(http_client, http_clients.HttpClient); is(phone_topic, PhoneNotificationTopic)
		--: returns(PhoneNotifierPart)
		local notifier_access = revocable_access.create_revocable_access(failures.access_revoked)
		-- Two of them can send to the same topic.
		phone_notifier_count = phone_notifier_count + 1
		local notification_display = revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, ntfy_notification_display.create_ntfy_notification_display)({
			ntfy_topic_client = create_topic_client(notifier_access, http_client, phone_topic),
			ntfy_message_id_prefix = dependencies.sent_ntfy_message_id_prefix .. phone_notifier_count .. "-",
		})
		return { phone_notifier_access = notifier_access, phone_notifier = create_display_notifier(notifier_access, notification_display), phone_notifier_topic = phone_topic }
	end

	local function create_notifier_user()
		--: returns(NotifierUser)
		local notifier_access = revocable_access.create_revocable_access(failures.access_revoked)
		local window_notifier = create_display_notifier(notifier_access, revocable_access.create_revocable_proxy(notifier_access, dependencies.notification_window_display))
		local desktop_display = dependencies.desktop_notification_display
		return {
			notifier_user_access = notifier_access, user_window_notifier = window_notifier, user_notifier = create_combined_notifier(notifier_access, { window_notifier }),
			user_desktop_notifier = desktop_display and create_display_notifier(notifier_access, revocable_access.create_revocable_proxy(notifier_access, desktop_display)) or nil,
			user_phone_part = nil, user_source = nil, user_source_topic = nil,
		}
	end
	-- phone_topic: nil: not on the phone.
	local function choose_notifier_places(notifier_user, uses_desktop, phone_topic)
		--: is(notifier_user, NotifierUser); is(uses_desktop, Boolean); is(phone_topic, Optional(PhoneNotificationTopic))
		--: returns()
		local phone_notifier_part, http_client = notifier_user.user_phone_part, dependencies.phone_http_client
		local unwanted_phone_part = phone_notifier_part and not is_same_topic(phone_notifier_part.phone_notifier_topic, phone_topic) and phone_notifier_part or nil
		if unwanted_phone_part then phone_notifier_part = nil end
		if not phone_notifier_part and phone_topic and http_client then phone_notifier_part = create_phone_notifier_part(http_client, phone_topic) end
		notifier_user.user_phone_part = phone_notifier_part
		local place_notifiers = { uses_desktop and notifier_user.user_desktop_notifier or notifier_user.user_window_notifier } --: is(place_notifiers, List(notifiers.Notifier))
		if phone_notifier_part then place_notifiers[2] = phone_notifier_part.phone_notifier end
		local notifier_access = notifier_user.notifier_user_access
		assert(revocable_access.replace_proxied_implementation(notifier_access, notifier_user.user_notifier, create_combined_notifier(notifier_access, place_notifiers)), "the notifier can't be replaced")
		if unwanted_phone_part then close_and_revoke(unwanted_phone_part.phone_notifier_access, function() unwanted_phone_part.phone_notifier.close_notifier() end) end
	end
	local function end_notifier_user(notifier_user)
		--: is(notifier_user, NotifierUser)
		--: returns()
		local phone_notifier_part, desktop_notifier, notification_source = notifier_user.user_phone_part, notifier_user.user_desktop_notifier, notifier_user.user_source
		if phone_notifier_part then close_and_revoke(phone_notifier_part.phone_notifier_access, function() phone_notifier_part.phone_notifier.close_notifier() end) end
		close_and_revoke(notifier_user.notifier_user_access, function()
			if notification_source then notification_source.close_notification_source() end
			notifier_user.user_window_notifier.close_notifier()
			if desktop_notifier then desktop_notifier.close_notifier() end
		end)
	end

	local function start_showing_from_source(notifier_user, notification_source)
		--: is(notifier_user, NotifierUser); is(notification_source, notification_sources.NotificationSource)
		--: returns()
		notifier_user.user_source = notification_source
		received_notifications.start_showing_received_notifications({
			notification_source = notification_source, notifier = notifier_user.user_notifier, receiving_program_name = dependencies.notifying_app_name,
			delay_timer = revocable_access.create_revocable_proxy(notifier_user.notifier_user_access, dependencies.delay_timer),
		})
	end
	local function create_desktop_source(notifier_access, notification_server)
		--: is(notifier_access, revocable_access.RevocableAccess); is(notification_server, desktop_notification_servers.DesktopNotificationServer)
		--: returns(notification_sources.NotificationSource)
		return revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, desktop_notification_source.create_desktop_notification_source)({
			desktop_notification_server = revocable_access.create_revocable_proxy(notifier_access, notification_server),
			create_received_desktop_notification = revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, desktop_notification_source.create_received_desktop_notification),
		})
	end
	local function create_phone_source(notifier_access, http_client, phone_topic)
		--: is(notifier_access, revocable_access.RevocableAccess); is(http_client, http_clients.HttpClient); is(phone_topic, PhoneNotificationTopic)
		--: returns(notification_sources.NotificationSource)
		return revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, ntfy_source.create_ntfy_source)({
			ntfy_topic_client = create_topic_client(notifier_access, http_client, phone_topic), ntfy_sender_name = phone_topic.phone_topic_name, own_ntfy_message_id_prefix = dependencies.sent_ntfy_message_id_prefix,
			create_condition_variable = coroutine_condition_variable.create_condition_variable,
			create_received_ntfy_notification = revocable_access.wrap_constructor_with_revocable_proxy(notifier_access, ntfy_source.create_received_ntfy_notification),
		})
	end

	local question_user = create_notifier_user()
	local other_programs_user, phone_user = nil, nil --: is(other_programs_user, Optional(NotifierUser)); is(phone_user, Optional(NotifierUser))
	choose_notifier_places(question_user, true, nil)
	external_question_notifications.start_external_question_notifications({
		notifying_program_name = dependencies.notifying_app_name, notifier = question_user.user_notifier,
		delay_timer = revocable_access.create_revocable_proxy(question_user.notifier_user_access, dependencies.delay_timer),
		external_question_source = revocable_access.create_revocable_proxy(question_user.notifier_user_access, dependencies.external_question_source),
	})

	return {
		apply_notifications_setup = function(setup)
			if are_notifications_closed then return end
			local phone_topic, notification_server, http_client = setup.phone_notification_topic, dependencies.other_programs_notification_server, dependencies.phone_http_client
			local is_desktop_service = setup.shows_notifications_from_other_programs and notification_server ~= nil
			-- As the desktop's service, the app would only send to itself.
			choose_notifier_places(question_user, not is_desktop_service, setup.sends_questions_to_phone and phone_topic or nil)

			if other_programs_user and not is_desktop_service then
				end_notifier_user(other_programs_user)
				other_programs_user = nil
			end
			if notification_server and is_desktop_service then
				local notifier_user = other_programs_user or create_notifier_user()
				choose_notifier_places(notifier_user, false, setup.sends_other_programs_to_phone and phone_topic or nil)
				if not other_programs_user then
					other_programs_user = notifier_user
					start_showing_from_source(notifier_user, create_desktop_source(notifier_user.notifier_user_access, notification_server))
				end
			end

			local source_topic = setup.shows_notifications_from_phone and phone_topic or nil
			local earlier_phone_user = phone_user
			if earlier_phone_user and not is_same_topic(earlier_phone_user.user_source_topic, source_topic) then
				end_notifier_user(earlier_phone_user)
				phone_user = nil
			end
			if source_topic and http_client then
				local notifier_user = phone_user or create_notifier_user()
				choose_notifier_places(notifier_user, not is_desktop_service, nil)
				if not phone_user then
					phone_user, notifier_user.user_source_topic = notifier_user, source_topic
					start_showing_from_source(notifier_user, create_phone_source(notifier_user.notifier_user_access, http_client, source_topic))
				end
			end
		end,
		close_notifications = function()
			if not are_notifications_closed then
				are_notifications_closed = true
				end_notifier_user(question_user)
				if other_programs_user then end_notifier_user(other_programs_user) end
				if phone_user then end_notifier_user(phone_user) end
			end
			while unfinished_closing_count > 0 do closing_change.wait_for_change() end
		end,
	}
end

return M
