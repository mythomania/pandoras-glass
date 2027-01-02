-- Shows each notification in a small window of its own, at the top right of the screen if the desktop allows windows to be pinned there. The
-- windows of all users share that place, so this exists once and only returns data.
local bindings = require("ui.input_bindings")
local coroutine_tasks = require("coroutine_tasks")
local condition_variables = require("condition_variable")
local delay_timers = require("timers.delay_timer")
local elements = require("ui.elements")
local failures = require("failures")
local notification_displays = require("notifications.notification_display")
local notifiers = require("notifications.notifier")
local page_descriptions = require("ui.page_description")
local persistent_states = require("ui.persistent_state")
local themes = require("pdog.theme")
local ui_windows = require("ui.window")
local window_borders = require("ui.window_border")
local window_renderer = require("ui.window_renderer")
local window_roles = require("window.window_role")

local M = {}

-- get_notification_theme(): Returns the theme to draw with now. log_window_error(message): receives errors.
-- The other functions are constructors: as in ui.persistent_state, ui.window_renderer, ui.window_border and below.
--: NotificationWindowDisplayDependencies = {
--:   get_notification_theme = Function({}, { themes.Theme }), notification_windows = ui_windows.Windows,
--:   notification_user_preferences = elements.UserPreferences, delay_timer = delay_timers.DelayTimer, log_window_error = Function({ String }, {}),
--:   create_notification_window_ui_state = Function({ Optional(persistent_states.SavedUiState) }, { persistent_states.UiState }),
--:   create_notification_window_renderer = Function({ window_renderer.WindowRendererOptions }, { Function({ String }, { elements.Element }) }),
--:   create_notification_window_border_wrapper = Function({ window_borders.GetBorderFunction }, { window_borders.WrapInBorderFunction }),
--:   create_notification_window_key_handler = Function({ Function({}, {}) }, { ui_windows.WindowExtension }),
--:   create_condition_variable = Function({}, { condition_variables.ConditionVariable }),
--: }
--: extends(NotificationWindowDisplayDependencies, delay_timers.DelayTimerDependency); extends(NotificationWindowDisplayDependencies, condition_variables.ConditionVariableDependency)
-- dismiss_notification(): is called when the person presses a key that closes things.
--: NotificationWindowKeyHandlerDependencies = { notification_key_bindings = bindings.BindingIndex, dismiss_notification = Function({}, {}) }
-- In logical pixels from the top of the screen
--: OccupiedScreenArea = { area_top_px = Number, area_bottom_px = Number }
--: NotificationWindowState = {
--:   notification_window_response = Optional(notifiers.NotificationResponse), notification_window_handle = Optional(ui_windows.WindowContentHandle),
--:   notification_window_area = OccupiedScreenArea, notification_window_change = condition_variables.ConditionVariable,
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

-- The extension of a notification's window that closes it by key.
function M.create_notification_window_key_handler(dependencies)
	--: is(dependencies, NotificationWindowKeyHandlerDependencies)
	--: returns(ui_windows.WindowExtension)
	return {
		handle_event = function(event)
			if event.discriminator ~= "key" then return false end
			local input = bindings.input_from_key_event({ key_name = event.key_name, text = event.text, is_shift_pressed = event.is_shift_pressed, is_ctrl_pressed = event.is_ctrl_pressed, is_alt_pressed = event.is_alt_pressed,
				is_super_pressed = event.is_super_pressed, is_repeat = event.is_repeat or false, time_ms = event.time_ms })
			return input ~= nil and bindings.run_bound_command(dependencies.notification_key_bindings, { ["palette close"] = bindings.command_from_function(dependencies.dismiss_notification) }, "palette", input, true,
				{ pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil })
		end,
		on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end,
		get_focused_text_field = function() return nil, 0, 0, nil end,
	}
end

function M.create_notification_window_display(dependencies)
	--: is(dependencies, NotificationWindowDisplayDependencies)
	--: returns(notification_displays.NotificationDisplay)
	local windows, user_preferences = dependencies.notification_windows, dependencies.notification_user_preferences
	local occupied_areas, last_number = {}, 0 --: is(occupied_areas, List(OccupiedScreenArea))
	local state_by_displayed = weak_map() --: is(state_by_displayed, Map(notification_displays.DisplayedNotification, NotificationWindowState))

	local function occupy_screen_area(height)
		--: is(height, Number)
		--: returns(OccupiedScreenArea)
		local top, index = MARGIN, 1
		for _, occupied_area in ipairs(occupied_areas) do
			if occupied_area.area_top_px - top >= height + MARGIN then break end
			top, index = occupied_area.area_bottom_px + MARGIN, index + 1
		end
		local screen_area = { area_top_px = top, area_bottom_px = top + height } --: is(screen_area, OccupiedScreenArea)
		table.insert(occupied_areas, index, screen_area)
		return screen_area
	end
	local function release_screen_area(screen_area)
		--: is(screen_area, OccupiedScreenArea)
		--: returns()
		for index, occupied_area in ipairs(occupied_areas) do
			if occupied_area == screen_area then
				table.remove(occupied_areas, index)
				return
			end
		end
	end
	local function end_window_notification(notification_window_state, notification_response)
		--: is(notification_window_state, NotificationWindowState); is(notification_response, notifiers.NotificationResponse)
		--: returns()
		if notification_window_state.notification_window_response then return end
		notification_window_state.notification_window_response = notification_response
		release_screen_area(notification_window_state.notification_window_area)
		local window = notification_window_state.notification_window_handle
		if window then window.close() end
		notification_window_state.notification_window_change.resume_waiting_tasks()
	end

	local function create_notification_page(notification, notification_window_state)
		--: is(notification, notifiers.Notification); is(notification_window_state, NotificationWindowState)
		--: returns(page_descriptions.Page)
		local buttons = {} --: is(buttons, List(page_descriptions.PageElement))
		for index, label in ipairs(notification.notification_action_labels) do
			buttons[index] = { discriminator = "button", key = "action " .. index, text = label, press = function()
				local chosen = { discriminator = "action chosen", chosen_action_index = index } --: is(chosen, notifiers.NotificationActionChosen)
				end_window_notification(notification_window_state, chosen)
			end }
		end
		buttons[#buttons + 1] = { discriminator = "button", key = "close", text = "Close", press = function() end_window_notification(notification_window_state, notifiers.dismissed) end }
		local title, body = notification.notification_title, notification.notification_body
		local children = {
			{ discriminator = "text", key = "sender", text = notification.notification_sender_name },
			-- Pressing it is what other desktops have for a click on the notification itself.
			{ discriminator = "button", key = "open", text = body ~= "" and title .. "\n" .. body or title, press = function() end_window_notification(notification_window_state, notifiers.activated) end },
			{ discriminator = "group", key = "buttons", style_rule = { layout = { discriminator = "across", gap_rem = 0.5 } }, children = buttons },
		} --: is(children, List(page_descriptions.PageElement))
		return { title = title, style_sheet = dependencies.get_notification_theme().table(1), header_elements = {}, main_element = { discriminator = "group", key = "all",
			style_rule = { padding_inline_rem = 0.75, padding_block_rem = 0.75, layout = { discriminator = "down", gap_rem = 0.5 } }, children = children } }
	end

	local function open_notification_window(notification, notification_window_state)
		--: is(notification, notifiers.Notification); is(notification_window_state, NotificationWindowState)
		--: returns(Optional(ui_windows.WindowContentHandle), Optional(String))
		local screen_area = notification_window_state.notification_window_area
		local height = screen_area.area_bottom_px - screen_area.area_top_px
		local function dismiss() end_window_notification(notification_window_state, notifiers.dismissed) end
		local pinned = { discriminator = "pinned", level = "above all", edges = { top = true, right = true, bottom = false, left = false }, gaps = { top = screen_area.area_top_px, right = MARGIN, bottom = 0, left = 0 },
			width = WIDTH, height = height, reserved_space_mode = { discriminator = "stays out" }, screen = nil, keyboard_focus_mode = "when clicked" } --: is(pinned, window_roles.PinnedWindow)
		local role = windows:find_window_role_error(pinned) and window_roles.ORDINARY or pinned --: is(role, window_roles.WindowRole)
		local ui_state = dependencies.create_notification_window_ui_state(nil)
		return windows:open_window({ title = notification.notification_title, user_preferences = user_preferences, ui_state = ui_state, is_undecorated = true, prefers_floating = true,
			compute_size = function() return WIDTH, height end, min_width = WIDTH, min_height = MIN_HEIGHT,
			wrap_in_border = dependencies.create_notification_window_border_wrapper(function()
				local theme = dependencies.get_notification_theme()
				return theme.line, theme.corner_radii_px.window
			end), wrap_in_frame = function(root) return root end, on_focus_lost = function() end, log = dependencies.log_window_error,
			create_root_element = dependencies.create_notification_window_renderer({ user_preferences = user_preferences, ui_state = ui_state, get_page = function() return create_notification_page(notification, notification_window_state) end, find_picture = function() return nil end }),
			create_extension = function() return dependencies.create_notification_window_key_handler(dismiss) end, on_closed = dismiss }, role)
	end

	return {
		find_notification_display_capabilities = function() return { shows_notification_actions = true }, nil end,
		display_notification = function(notification)
			local notification_window_state = { notification_window_response = nil, notification_window_handle = nil, notification_window_area = occupy_screen_area(estimate_height(notification.notification_body)),
				notification_window_change = dependencies.create_condition_variable() } --: is(notification_window_state, NotificationWindowState)
			local window, window_error = open_notification_window(notification, notification_window_state)
			if not window then
				release_screen_area(notification_window_state.notification_window_area)
				dependencies.log_window_error("Can't show a notification: " .. (window_error or "there is no window"))
				return nil, failures.service_unavailable
			end
			notification_window_state.notification_window_handle = window
			local stays_until_seen = notification.notification_urgency == "critical"
			if not stays_until_seen then
				coroutine_tasks.start_task(function()
					dependencies.delay_timer.wait_for_duration(notification.display_duration_ms or DEFAULT_DISPLAY_DURATION_MS)
					end_window_notification(notification_window_state, notifiers.expired)
				end)
			end
			last_number = last_number + 1
			local displayed_notification = { displayed_notification_id = tostring(last_number) } --: is(displayed_notification, notification_displays.DisplayedNotification)
			state_by_displayed[displayed_notification] = notification_window_state
			return displayed_notification, nil
		end,
		await_displayed_notification_response = function(displayed_notification)
			local notification_window_state = state_by_displayed[displayed_notification]
			if not notification_window_state then return nil, failures.outcome_unknown end
			while not notification_window_state.notification_window_response do notification_window_state.notification_window_change.wait_for_change() end
			if notification_window_state.notification_window_response then return notification_window_state.notification_window_response, nil end
			return nil, failures.outcome_unknown
		end,
		remove_displayed_notification = function(displayed_notification)
			local notification_window_state = state_by_displayed[displayed_notification]
			if notification_window_state then end_window_notification(notification_window_state, notifiers.withdrawn) end
			return true, nil
		end,
	}
end

return M
