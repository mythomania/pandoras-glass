-- Notifies the person that another program asks them something (pdog.external_questions), unless they have its window in front of them anyway.
-- What a program only shows causes no notification. The notification is withdrawn when the question is answered, when whoever asked is gone, and
-- when its window has been in front.
local coroutine_tasks = require("coroutine_tasks")
local delay_timers = require("timers.delay_timer")
local failures = require("failures")
local notifiers = require("notifications.notifier")

local M = {}

-- external_question_id: Each question has its own record.
--: ExternalQuestionId = { external_question_number = Number }
-- asker_description: who asks, as a line of text. question_text: nil if the program only wants the thing to be looked at.
-- questioned_thing_name: what it asks about. was_question_window_in_front: whether the person has seen it.
-- only_shows_thing: whoever asked doesn't wait for the person.
--: ListedExternalQuestion = {
--:   external_question_id = ExternalQuestionId, asker_description = String, question_text = Optional(String), questioned_thing_name = String,
--:   was_question_window_in_front = Boolean, only_shows_thing = Boolean,
--: }
--: ExternalQuestionList = { question_list_version = Number, listed_external_questions = List(ListedExternalQuestion) }
-- await_external_questions(known_version): Returns those that wait for the person, once the version isn't this one. nil: at once.
-- open_external_question(id): Brings its window to the front.
--: ExternalQuestionSource = {
--:   await_external_questions = Function({ Optional(Number) }, { ExternalQuestionList, Nil }, { Nil, failures.AccessRevoked }),
--:   open_external_question = Function({ ExternalQuestionId }, { True, Nil }, { Nil, failures.AccessRevoked }),
--: }
-- What a constructor needs to be given to follow these questions.
--: ExternalQuestionSourceDependency = { external_question_source = ExternalQuestionSource }
--: ExternalQuestionNotificationsDependencies = {
--:   notifying_program_name = String, notifier = notifiers.Notifier, delay_timer = delay_timers.DelayTimer, external_question_source = ExternalQuestionSource,
--: }
--: extends(ExternalQuestionNotificationsDependencies, notifiers.NotifierDependency)
--: extends(ExternalQuestionNotificationsDependencies, delay_timers.DelayTimerDependency)
--: extends(ExternalQuestionNotificationsDependencies, ExternalQuestionSourceDependency)

-- A new window usually comes to the front by itself. Only after this time the person is notified of one that didn't.
local DELAY_MS = 1000

-- Returns at once, and goes on until its access is revoked.
function M.start_external_question_notifications(dependencies)
	--: is(dependencies, ExternalQuestionNotificationsDependencies)
	--: returns()
	local question_source, notifier = dependencies.external_question_source, dependencies.notifier
	-- notified_questions: each question causes at most one notification.
	local questions_by_id, shown_by_id, notified_questions = {}, {}, {}
	--: is(questions_by_id, Map(ExternalQuestionId, ListedExternalQuestion)); is(shown_by_id, Map(ExternalQuestionId, notifiers.ShownNotification)); is(notified_questions, Set(ExternalQuestionId))
	local function needs_notification(question_id)
		--: is(question_id, ExternalQuestionId)
		--: returns(Boolean)
		local question = questions_by_id[question_id]
		return question ~= nil and not question.was_question_window_in_front
	end
	local function notify_person_of_question(question)
		--: is(question, ListedExternalQuestion)
		--: returns()
		local question_id, question_text = question.external_question_id, question.question_text
		if not dependencies.delay_timer.wait_for_duration(DELAY_MS) or not needs_notification(question_id) then return end
		-- If it can't be shown, the question still waits in the list of questions.
		local shown_notification = notifier.show_notification({
			notification_sender_name = dependencies.notifying_program_name, notification_title = question.asker_description,
			notification_body = question_text and question_text .. "\n" .. question.questioned_thing_name or question.questioned_thing_name,
			notification_urgency = "normal", notification_action_labels = {}, display_duration_ms = nil,
		})
		if not shown_notification then return end
		if not needs_notification(question_id) then
			shown_notification.withdraw_notification()
			return
		end
		shown_by_id[question_id] = shown_notification
		local await_response = shown_notification.await_notification_response
		local notification_response = await_response and await_response()
		local is_activated = notification_response ~= nil and notification_response.discriminator == "activated"
		if is_activated then question_source.open_external_question(question_id) end
	end
	local function receive_open_questions(questions)
		--: is(questions, List(ListedExternalQuestion))
		--: returns()
		questions_by_id = {}
		for _, question in ipairs(questions) do questions_by_id[question.external_question_id] = question end
		for _, question in ipairs(questions) do
			local question_id = question.external_question_id
			if not notified_questions[question_id] and not question.was_question_window_in_front and not question.only_shows_thing then
				notified_questions[question_id] = true
				coroutine_tasks.start_task(function() notify_person_of_question(question) end)
			end
		end
		for question_id in pairs(notified_questions) do if not questions_by_id[question_id] then notified_questions[question_id] = nil end end
		local unneeded = {} --: is(unneeded, List(ExternalQuestionId))
		for question_id in pairs(shown_by_id) do if not needs_notification(question_id) then unneeded[#unneeded + 1] = question_id end end
		for _, question_id in ipairs(unneeded) do
			local shown_notification = shown_by_id[question_id]
			shown_by_id[question_id] = nil
			if shown_notification then coroutine_tasks.start_task(function() shown_notification.withdraw_notification() end) end
		end
	end
	coroutine_tasks.start_task(function()
		local known_version = nil --: is(known_version, Optional(Number))
		while true do
			local question_list = question_source.await_external_questions(known_version)
			if not question_list then return end
			known_version = question_list.question_list_version
			receive_open_questions(question_list.listed_external_questions)
		end
	end)
end

return M
