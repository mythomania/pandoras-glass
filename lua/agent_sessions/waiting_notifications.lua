-- Telling a person that a session with a coding agent waits for them, wherever their Notifier shows it.
--
--   waiting.notify(options) -> a Running: until it's stopped, each thing that the session waits for is shown once, and taken away when it doesn't wait for that any more. options:
--     tools, session, notifier
--     permissions: nil: what it wants to be allowed is shown, but can't be answered there. "Allow" is only offered where all that would be done can be read in the notification
--     also_when_done: whether it's also shown that it has done its work, and waits to be told something
--     hear_trouble(why): something couldn't be shown, answered or followed. It goes on with the rest
--   Closing a notification answers nothing: the session goes on waiting.
local notifiers = require("notifications.notifier")
local coroutine_tasks = require("coroutine_tasks")
local results = require("results")
local sessions = require("agent_sessions.session")

local M = {}

--: Options = { tools = results.EventLoop, session = sessions.Session, notifier = notifiers.Notifier, permissions = Optional(sessions.Permissions), also_when_done = Boolean, hear_trouble = Function({ String }, {}) }
--: extends(Options, notifiers.NotifierDependency)
--: Shown = { take_away = Function({}, {}) }

-- What a phone shows of a notification without opening it, about.
local MOST_BYTES, MOST_LINES = 240, 5

-- Whether a person reads all of it, and as it is: nothing cut off, and no character that isn't seen or that changes the order of others.
local function can_be_read(text)
	--: is(text, String)
	--: returns(Boolean)
	local _, lines = text:gsub("\n", "")
	if #text > MOST_BYTES or lines >= MOST_LINES then return false end
	return not text:find("[%z\1-\8\11-\31\127]") and not text:find("\226\128[\139-\143\168-\174]") and not text:find("\226\129[\160-\175]") and not text:find("\239\187\191")
end

function M.notify(options)
	--: is(options, Options)
	--: returns(results.Operation)
	local tools, notifier, session = options.tools, options.notifier, options.session
	local is_over, running, shown = false, {}, {}
	--: is(running, List(results.Operation)); is(shown, Map(String, Shown))
	local name = session.about.title or session.about.program_name

	local function hear_answer(result)
		--: is(result, results.Result(results.NoValue))
		if result.discriminator == "done" then return end
		options.hear_trouble("the answer didn't arrive: " .. results.error_message_from_result(result))
	end
	--: is(hear_answer, results.ResultCallback(results.NoValue))

	-- choose(i): the person chose this answer.
	local function show(title, text, answers, choose)
		--: is(title, String)
		--: is(text, String)
		--: is(answers, List(String))
		--: is(choose, Function({ Number }, {}))
		--: returns(Shown)
		local is_gone, shown_notification = false, nil --: is(shown_notification, Optional(notifiers.ShownNotification))
		coroutine_tasks.start_task(function()
			local capabilities = notifier.find_notifier_capabilities()
			if is_gone then return end
			local action_labels = {} --: is(action_labels, List(String))
			if capabilities and capabilities.shows_notification_actions then action_labels = answers end
			local shown_now = notifier.show_notification({ notification_sender_name = session.about.program_name, notification_title = title, notification_body = text, notification_urgency = "normal",
				notification_action_labels = action_labels, notification_display_duration = "decided by notifier" })
			if not shown_now then
				if not is_gone then options.hear_trouble("the notification couldn't be shown") end
				return
			end
			if is_gone then
				shown_now.withdraw_notification()
				return
			end
			shown_notification = shown_now
			local await_response = shown_now.await_notification_response
			if not await_response then return end
			local response = await_response()
			if is_gone or not response then return end
			local chosen_action_index = response.discriminator == "action chosen" and response.chosen_action_index
			if chosen_action_index then choose(chosen_action_index) end
		end)
		return { take_away = function()
			if is_gone then return end
			is_gone = true
			local unneeded_notification = shown_notification
			if unneeded_notification then coroutine_tasks.start_task(function() unneeded_notification.withdraw_notification() end) end
		end }
	end

	local asked = {}
	--: is(asked, List({ request = sessions.Request, shown = Shown }))
	local function show_request(request)
		--: is(request, sessions.Request)
		--: returns(Shown)
		local text, answers = sessions.describe(request.does), { "Refuse" }
		--: is(answers, List(String))
		-- Only if there's one way for just this, as nobody chooses for the person how much is allowed.
		local once, count = nil, 0
		--: is(once, Optional(sessions.WayToAllow))
		for _, way in ipairs(request.ways_to_allow) do if way.is_only_once then once, count = way, count + 1 end end
		local only = count == 1 and once or nil
		if only and only.allows_what ~= "" then text = text .. "\nAllow: " .. only.allows_what end
		if only and can_be_read(text) then answers[2] = "Allow" end
		if request.who_asks then text = text .. "\nIt was asked by " .. request.who_asks end
		return show(name .. " asks to be allowed", text, answers, function(answer)
			if answer == 2 and answers[2] and only then only.allow_it(hear_answer) elseif answer == 1 then request.refuse("", hear_answer) end
		end)
	end

	local permissions, follow = options.permissions, session.follow
	if permissions then
		running[#running + 1] = permissions.follow_requests({ on_started = function() end, on_interrupted = options.hear_trouble, on_event = function(happening)
			--: is(happening, sessions.Asking)
			if is_over then return end
			if happening.discriminator == "asked" then
				asked[#asked + 1] = { request = happening.request, shown = show_request(happening.request) }
				return
			end
			for i = #asked, 1, -1 do
				local one = asked[i]
				if one and one.request.is_same_as(happening.request) then
					table.remove(asked, i)
					one.shown.take_away()
				end
			end
		end })
	end

	local function show_question(wait)
		--: is(wait, sessions.WaitForAnswer)
		--: returns(Shown)
		local texts, answers, only, answer = {}, {}, wait.questions[1], wait.answer
		--: is(texts, List(String)); is(answers, List(String))
		for _, one in ipairs(wait.questions) do texts[#texts + 1] = one.text end
		if only and #wait.questions == 1 and answer and not only.can_choose_several then for _, choice in ipairs(only.choices) do answers[#answers + 1] = choice.text end end
		return show(name .. " asks something", table.concat(texts, "\n"), answers, function(i)
			local chosen = { text = answers[i] or "" } --: is(chosen, sessions.Chosen)
			if answer and answers[i] then answer({ { chosen } }, hear_answer) end
		end)
	end

	local was_working = false
	local function hear_state(state)
		--: is(state, sessions.State)
		--: returns()
		local before = shown
		shown = {}
		-- The same wait is told again with each change of the state.
		local function keep(key, make)
			--: is(key, String)
			--: is(make, Function({}, { Shown }))
			--: returns()
			while shown[key] do key = key .. " again" end
			shown[key], before[key] = before[key] or make(), nil
		end
		local none = {} --: is(none, List(sessions.Wait))
		for _, wait in ipairs(state.discriminator == "waiting" and state.waits_for or none) do
			local question, permission = wait.discriminator == "question" and wait, wait.discriminator == "permission" and wait
			if question then
				local texts = { "question" }
				--: is(texts, List(String))
				for _, one in ipairs(question.questions) do texts[#texts + 1] = one.text end
				keep(table.concat(texts, "\n"), function() return show_question(question) end)
			end
			if permission and not permissions then
				local text = sessions.describe(permission.does)
				keep("permission\n" .. text, function() return show(name .. " asks to be allowed", text, {}, function() end) end)
			end
		end
		local ended = state.discriminator == "ended" and state
		if ended and was_working then keep("ended", function() return show(name .. " has ended", ended.why, {}, function() end) end) end
		local is_idle = state.discriminator == "idle"
		if is_idle and was_working and options.also_when_done then keep("done", function() return show(name .. " is done", "", {}, function() end) end) end
		was_working = state.discriminator == "working" or state.discriminator == "waiting"
		for _, one in pairs(before) do one.take_away() end
	end
	if follow then
		running[#running + 1] = follow({ on_started = function() end, on_interrupted = options.hear_trouble, on_event = function(happening)
			--: is(happening, sessions.Happening)
			local change = happening.discriminator == "state" and happening
			if change and not is_over then hear_state(change.state) end
		end })
	end
	return { cancel = function()
		if is_over then return end
		is_over = true
		for _, one in ipairs(running) do one.cancel() end
		for _, one in ipairs(asked) do one.shown.take_away() end
		for _, one in pairs(shown) do one.take_away() end
	end }
end

return M
