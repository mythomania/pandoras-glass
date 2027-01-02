-- The notifications as the app constructs them (pdog.startup.notifications), with a made-up ntfy server, a made-up desktop and made-up windows.
local support = ...
local coroutine_tasks = require("coroutine_tasks")
local coroutine_condition_variable = require("coroutine_condition_variable")
local failures = require("failures")
local notifiers = require("notifications.notifier")
local starting_notifications = require("pdog.startup.notifications")

local eq = support.eq
local TOPIC = { phone_server_url = "https://ntfy.example", phone_topic_name = "topic" }

local function create_display()
	local display, entries, change = {}, {}, coroutine_condition_variable.create_condition_variable()
	local entry_by_displayed = {}
	local function respond(entry, response)
		entry.response = entry.response or response
		change.resume_waiting_tasks()
	end
	display.display = {
		find_notification_display_capabilities = function() return { shows_notification_actions = true }, nil end,
		display_notification = function(notification)
			local entry, displayed = { title = notification.notification_title }, { displayed_notification_id = "" }
			entries[#entries + 1], entry_by_displayed[displayed] = entry, entry
			return displayed, nil
		end,
		await_displayed_notification_response = function(displayed)
			while not entry_by_displayed[displayed].response do change.wait_for_change() end
			return entry_by_displayed[displayed].response, nil
		end,
		remove_displayed_notification = function(displayed) respond(entry_by_displayed[displayed], notifiers.withdrawn) return true, nil end,
	}
	function display.list_shown()
		local titles = {}
		for _, entry in ipairs(entries) do if not entry.response then titles[#titles + 1] = entry.title end end
		return table.concat(titles, ", ")
	end
	function display.respond(title, response) for _, entry in ipairs(entries) do if not entry.response and entry.title == title then respond(entry, response) end end end
	return display
end

-- requests: "METHOD URL" of each but the streams, without the server. stream_count: how many are open. is_slow: requests wait until finish_requests().
local function create_phone_server()
	local server, answers = { requests = {}, bodies = {}, stream_count = 0, is_slow = false }, coroutine_condition_variable.create_condition_variable()
	local streams, change = {}, coroutine_condition_variable.create_condition_variable()
	server.client = {
		find_url_problem = function() return "", nil end,
		send_http_request = function(request)
			local response = { status_code = 200 }
			if request.request_method == "GET" then
				streams[response], server.stream_count = {}, server.stream_count + 1
				return response, nil
			end
			server.requests[#server.requests + 1], server.bodies[#server.bodies + 1] = request.request_method .. " " .. request.http_request_url:gsub("^https://[^/]*", ""), request.http_request_body
			while server.is_slow do answers.wait_for_change() end
			return response, nil
		end,
		read_http_response = function(response)
			local lines = streams[response]
			if not lines then return "", nil end
			while #lines == 0 and not lines.is_closed do change.wait_for_change() end
			if lines.is_closed then return nil, failures.outcome_unknown end
			return table.remove(lines, 1), nil
		end,
		close_http_response = function(response)
			streams[response].is_closed, server.stream_count = true, server.stream_count - 1
			change.resume_waiting_tasks()
			return true, nil
		end,
	}
	function server.finish_requests() server.is_slow = false answers.resume_waiting_tasks() end
	-- Sent in two pieces, as a line can arrive in parts.
	function server.send(line)
		for _, lines in pairs(streams) do lines[#lines + 1], lines[#lines + 2] = line:sub(1, 9), line:sub(10) .. "\n" end
		change.resume_waiting_tasks()
	end
	function server.take_requests() local text = table.concat(server.requests, ", ") server.requests = {} return (text:gsub("run%-", "")) end
	return server
end

-- desktop_server: the notifications that other programs send to the app as the desktop's service. responses: what these programs were told
local function create_desktop_server()
	local desktop_server, unread, change, is_receiving = { responses = {} }, {}, coroutine_condition_variable.create_condition_variable(), false
	local is_gone = {}
	desktop_server.server = {
		start_receiving_desktop_notifications = function() is_receiving = true return true, nil end,
		await_received_desktop_notification = function()
			while #unread == 0 and is_receiving do change.wait_for_change() end
			if not is_receiving then return nil, failures.service_unavailable end
			return table.remove(unread, 1), nil
		end,
		await_desktop_notification_end = function(received) while not is_gone[received] do change.wait_for_change() end return true, nil end,
		respond_to_desktop_notification = function(received, response)
			if is_gone[received] then return true, nil end
			is_gone[received], desktop_server.responses[#desktop_server.responses + 1] = true, response.discriminator
			change.resume_waiting_tasks()
			return true, nil
		end,
		stop_receiving_desktop_notifications = function() is_receiving = false change.resume_waiting_tasks() return true, nil end,
	}
	function desktop_server.send(title)
		unread[#unread + 1] = { desktop_sender_notification = { notification_sender_name = "Mail", notification_title = title, notification_body = "", notification_urgency = "normal", notification_action_labels = {},
			notification_display_duration = "decided by notifier" } }
		change.resume_waiting_tasks()
	end
	function desktop_server.is_receiving() return is_receiving end
	return desktop_server
end

local function create_app()
	local app = { window = create_display(), desktop = create_display(), phone = create_phone_server(), other_programs = create_desktop_server(), opened = {} }
	local list, change = { question_list_version = 0, listed_external_questions = {} }, coroutine_condition_variable.create_condition_variable()
	local notifications = starting_notifications.start_notifications({
		notifying_app_name = "App", sent_ntfy_message_id_prefix = "run-", notification_window_display = app.window.display, desktop_notification_display = app.desktop.display,
		other_programs_notification_server = app.other_programs.server, phone_http_client = app.phone.client, delay_timer = { wait_for_duration = function(duration_ms)
			-- The delay before a notification about a question is over at once. Any other, before receiving is tried again, never is.
			if duration_ms ~= 1000 then coroutine_tasks.await(function() end) end
			return true, nil
		end },
		external_question_source = { await_external_questions = function(known_version)
			while known_version == list.question_list_version do change.wait_for_change() end
			return list, nil
		end, open_external_question = function(id) app.opened[#app.opened + 1] = id.external_question_number return true, nil end },
	})
	function app.set_up(setup)
		notifications.apply_notifications_setup({ phone_notification_topic = setup.topic, sends_questions_to_phone = setup.sends_questions or false, sends_other_programs_to_phone = setup.sends_other_programs or false,
			shows_notifications_from_phone = setup.shows_phone or false, shows_notifications_from_other_programs = setup.shows_other_programs or false })
	end
	function app.close()
		local closing = {}
		coroutine_tasks.start_task(function() notifications.close_notifications() closing.is_finished = true end)
		return closing
	end
	local ids = {}
	function app.ask(...)
		local questions = {}
		for index, asker in ipairs({ ... }) do
			ids[asker] = ids[asker] or { external_question_number = index }
			questions[index] = { external_question_id = ids[asker], asker_description = asker, questioned_thing_name = "thing", was_question_window_in_front = false, only_shows_thing = false }
		end
		list = { question_list_version = list.question_list_version + 1, listed_external_questions = questions }
		change.resume_waiting_tasks()
	end
	return app
end

local T = {}

function T.nothing_reaches_the_phone_until_it_is_chosen()
	local app = create_app()
	app.set_up({ topic = TOPIC })
	app.ask("Somebody")
	eq(app.desktop.list_shown(), "Somebody") eq(app.phone.take_requests(), "") eq(app.phone.stream_count, 0)
end

function T.a_question_goes_to_both_places_until_it_is_answered()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_questions = true })
	app.ask("Somebody")
	eq(app.desktop.list_shown(), "Somebody") eq(app.phone.take_requests(), "POST /")
	app.desktop.respond("Somebody", notifiers.activated)
	eq(app.opened[1], 1) eq(app.phone.take_requests(), "DELETE /topic/1-1")
end

function T.one_that_expired_here_stays_on_the_phone_until_the_question_is_gone()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_questions = true })
	app.ask("Somebody")
	app.desktop.respond("Somebody", notifiers.expired)
	eq(app.phone.take_requests(), "POST /")
	app.ask()
	eq(app.phone.take_requests(), "DELETE /topic/1-1")
end

function T.what_others_send_to_the_phone_is_shown_and_follows_them()
	local app = create_app()
	app.set_up({ topic = TOPIC, shows_phone = true })
	app.phone.send('{"event":"open","id":"a"}')
	app.phone.send('{"event":"message","id":"b","sequence_id":"run-1-1","message":"mine"}')
	app.phone.send('{"event":"message","id":"c","message":"first"}')
	eq(app.desktop.list_shown(), "first")
	app.phone.send('{"event":"message","id":"d","sequence_id":"c","message":"changed"}')
	eq(app.desktop.list_shown(), "changed")
	app.phone.send('{"event":"message_delete","id":"e","sequence_id":"c"}')
	eq(app.desktop.list_shown(), "") eq(app.phone.take_requests(), "")
	app.phone.send('{"event":"message","id":"f","message":"second"}')
	app.desktop.respond("second", notifiers.dismissed)
	eq(app.phone.take_requests(), "PUT /topic/f/clear")
end

function T.choosing_other_places_leaves_what_is_shown()
	local app = create_app()
	app.ask("Somebody")
	app.set_up({ topic = TOPIC, sends_questions = true })
	eq(app.desktop.list_shown(), "Somebody") eq(app.phone.take_requests(), "")
	app.ask("Somebody", "Another one")
	eq(app.desktop.list_shown(), "Somebody, Another one") eq(app.phone.take_requests(), "POST /")
	app.desktop.respond("Somebody", notifiers.activated)
	eq(app.opened[1], 1)
end

function T.turning_the_phone_off_ends_what_was_open_through_it_and_nothing_else()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_questions = true, shows_phone = true })
	app.ask("Somebody")
	app.phone.send('{"event":"message","id":"c","message":"from the phone"}')
	eq(app.desktop.list_shown(), "Somebody, from the phone") eq(app.phone.stream_count, 1) eq(app.phone.take_requests(), "POST /")
	app.set_up({ sends_questions = true, shows_phone = true })
	eq(app.desktop.list_shown(), "Somebody") eq(app.phone.stream_count, 0) eq(app.phone.take_requests(), "DELETE /topic/1-1")
	app.desktop.respond("Somebody", notifiers.activated)
	eq(app.opened[1], 1) eq(app.phone.take_requests(), "")
end

function T.another_topic_gets_ids_of_its_own()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_questions = true })
	app.ask("Somebody")
	app.set_up({ topic = { phone_server_url = "https://ntfy.example", phone_topic_name = "other" }, sends_questions = true })
	eq(app.phone.take_requests(), "POST /, DELETE /topic/1-1")
	app.ask("Somebody", "Another one")
	app.ask()
	eq(app.phone.take_requests(), "POST /, DELETE /other/2-1")
end

function T.as_the_desktops_service_it_shows_windows_and_tells_the_sender()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_other_programs = true, shows_other_programs = true })
	app.other_programs.send("Mail 1")
	app.ask("Somebody")
	eq(app.window.list_shown(), "Mail 1, Somebody") eq(app.desktop.list_shown(), "") eq(app.phone.take_requests(), "POST /")
	-- It stays on the phone, as the person may not have seen it.
	app.window.respond("Mail 1", notifiers.expired)
	eq(app.other_programs.responses[1], "expired") eq(app.phone.take_requests(), "")
	app.other_programs.send("Mail 2")
	app.set_up({ topic = TOPIC, sends_other_programs = true })
	eq(app.other_programs.is_receiving(), false) eq(app.window.list_shown(), "Somebody") eq(app.phone.take_requests(), "POST /, DELETE /topic/1-2")
end

function T.closing_withdraws_everything_and_what_is_on_its_way()
	local app = create_app()
	app.set_up({ topic = TOPIC, sends_questions = true, shows_phone = true })
	app.phone.is_slow = true
	app.ask("Somebody")
	eq(app.desktop.list_shown(), "Somebody") eq(app.phone.take_requests(), "POST /")
	local closing = app.close()
	eq(app.desktop.list_shown(), "") eq(app.phone.stream_count, 0) eq(closing.is_finished, nil)
	app.phone.finish_requests()
	eq(app.phone.take_requests(), "DELETE /topic/1-1") eq(closing.is_finished, true)
	app.ask("Somebody", "Another one")
	app.set_up({ topic = TOPIC, sends_questions = true })
	eq(app.desktop.list_shown(), "") eq(app.phone.take_requests(), "")
end

return T
