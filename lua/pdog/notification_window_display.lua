-- Shows each notification in a small window of its own, one below the other. The windows of all users share that place, so this exists once and
-- only returns data.
local condition_variables = require("condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local delay_timers = require("timers.delay_timer")
local failures = require("failures")
local notification_displays = require("notifications.notification_display")
local notification_windows = require("pdog.notification_window")
local notifiers = require("notifications.notifier")
local page_descriptions = require("ui.page_description")

local M = {}

-- log_notification_display_error(message): receives errors.
--: NotificationWindowDisplayDependencies = {
--:   create_notification_window = notification_windows.CreateNotificationWindow, delay_timer = delay_timers.DelayTimer,
--:   log_notification_display_error = Function({ String }, {}), create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: is_data_type(NotificationWindowDisplayDependencies)
--: extends(NotificationWindowDisplayDependencies, delay_timers.DelayTimerDependency); extends(NotificationWindowDisplayDependencies, condition_variables.ConditionVariableDependency)
-- notification_window: nil while it's being opened, and while it waits for space on the screen
-- open_notification_window(top_px): opens the window and starts its time on screen. Returns why it can't be opened, or nil.
--: NotificationWindowState = {
--:   notification_window_response = Optional(notifiers.NotificationResponse), notification_window = Optional(notification_windows.NotificationWindow),
--:   stacked_window_height_px = Number, notification_window_change = condition_variables.ConditionVariable,
--:   open_notification_window = Function({ Number }, { Optional(String) }), could_not_open_notification_window = Boolean,
--: }

-- In logical pixels
local WIDTH, MIN_HEIGHT, MAX_HEIGHT, LINE_HEIGHT, FIXED_HEIGHT, MARGIN = 400, 120, 420, 26, 130, 12
-- The usual average width of a letter, for how many lines a text takes
local LETTER_WIDTH = 8.5
local DEFAULT_DISPLAY_DURATION_MS = 10000

local function estimate_height(text)
	--: is(text, String)
	--: returns(Number)
	local line_count = 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do line_count = line_count + math.max(1, math.ceil(#line * LETTER_WIDTH / (WIDTH - 4 * MARGIN))) end
	return math.max(MIN_HEIGHT, math.min(MAX_HEIGHT, FIXED_HEIGHT + line_count * LINE_HEIGHT))
end

-- respond(response): is called when the person presses one of the buttons.
local function create_notification_content(notification, respond)
	--: is(notification, notifiers.Notification); is(respond, Function({ notifiers.NotificationResponse }, {}))
	--: returns(page_descriptions.PageElement)
	local buttons = {} --: is(buttons, List(page_descriptions.PageElement))
	for index, label in ipairs(notification.notification_action_labels) do
		buttons[index] = { discriminator = "button", key = "action " .. index, text = label, press = function()
			local chosen = { discriminator = "action chosen", chosen_action_index = index } --: is(chosen, notifiers.NotificationActionChosen)
			respond(chosen)
		end }
	end
	buttons[#buttons + 1] = { discriminator = "button", key = "close", text = "Close", press = function() respond(notifiers.dismissed) end }
	local title, body = notification.notification_title, notification.notification_body
	local content_elements = {
		{ discriminator = "text", key = "sender", text = notification.notification_sender_name },
		-- Pressing it is what other desktops have for a click on the notification itself.
		{ discriminator = "button", key = "open", text = body ~= "" and title .. "\n" .. body or title, press = function() respond(notifiers.activated) end },
		{ discriminator = "group", key = "buttons", style_rule = { layout = { discriminator = "across", gap_rem = 0.5 } }, children = buttons },
	} --: is(content_elements, List(page_descriptions.PageElement))
	return { discriminator = "group", key = "all", style_rule = { padding_inline_rem = 0.75, padding_block_rem = 0.75, layout = { discriminator = "down", gap_rem = 0.5 } }, children = content_elements }
end

-- Returns nil if the notification stays until the person closes it.
local function find_expiry_delay_ms(notification)
	--: is(notification, notifiers.Notification)
	--: returns(Optional(Number))
	local display_duration = notification.notification_display_duration
	if notification.notification_urgency == "critical" then return nil end
	if type(display_duration) == "number" then return display_duration end
	if display_duration == "decided by notifier" then return DEFAULT_DISPLAY_DURATION_MS end
	return nil
end

function M.create_notification_window_display(dependencies)
	--: is(dependencies, NotificationWindowDisplayDependencies)
	--: returns(notification_displays.NotificationDisplay)
	local stacked_window_states, last_notification_number = {}, 0 --: is(stacked_window_states, List(NotificationWindowState))
	-- Those that didn't fit on the screen, oldest first. Their windows aren't open, so their time on screen hasn't begun.
	local notification_window_states_waiting_for_screen_space = {} --: is(notification_window_states_waiting_for_screen_space, List(NotificationWindowState))
	local state_by_displayed = weak_map() --: is(state_by_displayed, Map(notification_displays.DisplayedNotification, NotificationWindowState))

	-- The windows below move up, which makes space at the bottom.
	local function remove_from_stack(removed_window_state)
		--: is(removed_window_state, NotificationWindowState)
		--: returns()
		local remaining_window_states, top_px, has_moved = {}, MARGIN, false --: is(remaining_window_states, List(NotificationWindowState))
		for _, notification_window_state in ipairs(stacked_window_states) do
			if notification_window_state == removed_window_state then
				has_moved = true
			else
				local notification_window = notification_window_state.notification_window
				if has_moved and notification_window then notification_window.move_notification_window(top_px) end
				remaining_window_states[#remaining_window_states + 1] = notification_window_state
				top_px = top_px + notification_window_state.stacked_window_height_px + MARGIN
			end
		end
		stacked_window_states = remaining_window_states
	end
	local function find_top_of_next_notification_window_px()
		--: returns(Number)
		local top_px = MARGIN
		for _, stacked_window_state in ipairs(stacked_window_states) do top_px = top_px + stacked_window_state.stacked_window_height_px + MARGIN end
		return top_px
	end
	-- The first window always fits, as there is no better place for it.
	local function notification_window_fits_on_screen(window_height_px)
		--: is(window_height_px, Number)
		--: returns(Boolean)
		local first_stacked_notification_window_state = stacked_window_states[1]
		local first_stacked_notification_window = first_stacked_notification_window_state and first_stacked_notification_window_state.notification_window
		local screen_height_for_notification_windows_px = first_stacked_notification_window and first_stacked_notification_window.find_screen_height_for_notification_windows_px()
		return not screen_height_for_notification_windows_px or find_top_of_next_notification_window_px() + window_height_px <= screen_height_for_notification_windows_px
	end
	local function open_waiting_notification_windows()
		--: returns()
		while true do
			local waiting_notification_window_state = notification_window_states_waiting_for_screen_space[1]
			if not waiting_notification_window_state or not notification_window_fits_on_screen(waiting_notification_window_state.stacked_window_height_px) then return end
			table.remove(notification_window_states_waiting_for_screen_space, 1)
			local notification_window_error = waiting_notification_window_state.open_notification_window(find_top_of_next_notification_window_px())
			if notification_window_error then
				dependencies.log_notification_display_error("Can't show a notification: " .. notification_window_error)
				waiting_notification_window_state.could_not_open_notification_window = true
				waiting_notification_window_state.notification_window_change.resume_waiting_tasks()
			end
		end
	end
	local function end_window_notification(notification_window_state, notification_response)
		--: is(notification_window_state, NotificationWindowState); is(notification_response, notifiers.NotificationResponse)
		--: returns()
		if notification_window_state.notification_window_response then return end
		notification_window_state.notification_window_response = notification_response
		local notification_window = notification_window_state.notification_window
		if notification_window then notification_window.close_notification_window() end
		remove_from_stack(notification_window_state)
		for index, waiting_notification_window_state in ipairs(notification_window_states_waiting_for_screen_space) do
			if waiting_notification_window_state == notification_window_state then
				table.remove(notification_window_states_waiting_for_screen_space, index)
				break
			end
		end
		open_waiting_notification_windows()
		notification_window_state.notification_window_change.resume_waiting_tasks()
	end

	return {
		find_notification_display_capabilities = function() return { shows_notification_actions = true }, nil end,
		display_notification = function(notification)
			local notification_window_state = { notification_window_response = nil, notification_window = nil, stacked_window_height_px = estimate_height(notification.notification_body),
				notification_window_change = dependencies.create_condition_variable(), open_notification_window = function() return nil end, could_not_open_notification_window = false } --: is(notification_window_state, NotificationWindowState)
			notification_window_state.open_notification_window = function(top_px)
				--: is(top_px, Number)
				--: returns(Optional(String))
				local notification_window, notification_window_error = dependencies.create_notification_window({
					notification_window_title = notification.notification_title, notification_window_top_px = top_px, notification_window_width_px = WIDTH,
					notification_window_height_px = notification_window_state.stacked_window_height_px,
					notification_window_content = create_notification_content(notification, function(notification_response) end_window_notification(notification_window_state, notification_response) end),
					on_notification_window_dismissed = function() end_window_notification(notification_window_state, notifiers.dismissed) end,
				})
				if not notification_window then return notification_window_error end
				notification_window_state.notification_window = notification_window
				if not notification_window_state.notification_window_response then stacked_window_states[#stacked_window_states + 1] = notification_window_state end
				local expiry_delay_ms = find_expiry_delay_ms(notification)
				if expiry_delay_ms then
					coroutine_tasks.start_task(function()
						dependencies.delay_timer.wait_for_duration(expiry_delay_ms)
						end_window_notification(notification_window_state, notifiers.expired)
					end)
				end
				return nil
			end
			if notification_window_states_waiting_for_screen_space[1] or not notification_window_fits_on_screen(notification_window_state.stacked_window_height_px) then
				notification_window_states_waiting_for_screen_space[#notification_window_states_waiting_for_screen_space + 1] = notification_window_state
			else
				local notification_window_error = notification_window_state.open_notification_window(find_top_of_next_notification_window_px())
				if notification_window_error then
					dependencies.log_notification_display_error("Can't show a notification: " .. notification_window_error)
					return nil, failures.service_unavailable
				end
			end
			last_notification_number = last_notification_number + 1
			local displayed_notification = { displayed_notification_id = tostring(last_notification_number) } --: is(displayed_notification, notification_displays.DisplayedNotification)
			state_by_displayed[displayed_notification] = notification_window_state
			return displayed_notification, nil
		end,
		await_displayed_notification_response = function(displayed_notification)
			local notification_window_state = state_by_displayed[displayed_notification]
			if not notification_window_state then return nil, failures.outcome_unknown end
			while not notification_window_state.notification_window_response and not notification_window_state.could_not_open_notification_window do
				notification_window_state.notification_window_change.wait_for_change()
			end
			if notification_window_state.notification_window_response then return notification_window_state.notification_window_response, nil end
			return nil, failures.service_unavailable
		end,
		remove_displayed_notification = function(displayed_notification)
			local notification_window_state = state_by_displayed[displayed_notification]
			if notification_window_state then end_window_notification(notification_window_state, notifiers.withdrawn) end
			return true, nil
		end,
	}
end

return M
