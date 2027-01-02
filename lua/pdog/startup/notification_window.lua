-- Puts a pdog.notification_window together from the constructors of the UI. It's at the top right of the screen if the desktop allows windows to be
-- pinned there.
local elements = require("ui.elements")
local input_bindings = require("ui.input_bindings")
local notification_windows = require("pdog.notification_window")
local persistent_states = require("ui.persistent_state")
local themes = require("pdog.theme")
local ui_windows = require("ui.window")
local window_borders = require("ui.window_border")
local window_renderer = require("ui.window_renderer")
local window_roles = require("window.window_role")

local M = {}

-- get_notification_theme(): Returns the theme to draw with now. log_notification_window_error(message): receives errors.
--: PinnedNotificationWindowDependencies = {
--:   app_windows = ui_windows.Windows, notification_user_preferences = elements.UserPreferences, notification_key_bindings = input_bindings.BindingIndex,
--:   get_notification_theme = Function({}, { themes.Theme }), log_notification_window_error = Function({ String }, {}),
--: }
--: is_data_type(PinnedNotificationWindowDependencies)

local RIGHT_GAP_PX = 12

-- Closes the window by key.
local function create_dismissal_key_extension(key_bindings, dismiss_notification)
	--: is(key_bindings, input_bindings.BindingIndex); is(dismiss_notification, Function({}, {}))
	--: returns(ui_windows.WindowExtension)
	return {
		handle_event = function(event)
			if event.discriminator ~= "key" then return false end
			local input = input_bindings.input_from_key_event({ key_name = event.key_name, text = event.text, is_shift_pressed = event.is_shift_pressed, is_ctrl_pressed = event.is_ctrl_pressed,
				is_alt_pressed = event.is_alt_pressed, is_super_pressed = event.is_super_pressed, is_repeat = event.is_repeat or false, time_ms = event.time_ms })
			return input ~= nil and input_bindings.run_bound_command(key_bindings, { ["palette close"] = input_bindings.command_from_function(dismiss_notification) }, "palette", input, true,
				{ pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil })
		end,
		on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end,
		get_focused_text_field = function() return nil, 0, 0, nil end,
	}
end

function M.create_pinned_notification_window(dependencies, description)
	--: is(dependencies, PinnedNotificationWindowDependencies); is(description, notification_windows.NotificationWindowDescription)
	--: returns(notification_windows.NotificationWindow, Nil)
	--: returns(Nil, String)
	local app_windows, width, height = dependencies.app_windows, description.notification_window_width_px, description.notification_window_height_px
	local function create_pinned_role(top_px)
		--: is(top_px, Number)
		--: returns(window_roles.PinnedWindow)
		return { discriminator = "pinned", level = "above all", edges = { top = true, right = true, bottom = false, left = false }, gaps = { top = top_px, right = RIGHT_GAP_PX, bottom = 0, left = 0 },
			width = width, height = height, reserved_space_mode = { discriminator = "stays out" }, screen = nil, keyboard_focus_mode = "when clicked" }
	end
	local pinned_role = create_pinned_role(description.notification_window_top_px)
	local is_pinned = app_windows:find_window_role_error(pinned_role) == nil
	local window_role = is_pinned and pinned_role or window_roles.ORDINARY --: is(window_role, window_roles.WindowRole)
	local ui_state = persistent_states.new(nil)
	local screen_height_for_notification_windows_px = nil --: is(screen_height_for_notification_windows_px, Optional(Number))
	local window_handle, window_error = app_windows:open_window({
		title = description.notification_window_title, user_preferences = dependencies.notification_user_preferences, ui_state = ui_state, is_undecorated = true, prefers_floating = true,
		compute_size = function(_, available_screen_height_px)
			screen_height_for_notification_windows_px = available_screen_height_px or screen_height_for_notification_windows_px
			return width, height
		end, min_width = width, min_height = height,
		wrap_in_border = window_borders.create_border_wrapper(function()
			local theme = dependencies.get_notification_theme()
			return theme.line, theme.corner_radii_px.window
		end),
		wrap_in_frame = function(root_element) return root_element end, on_focus_lost = function() end, log = dependencies.log_notification_window_error,
		create_root_element = window_renderer.new({
			user_preferences = dependencies.notification_user_preferences, ui_state = ui_state, find_picture = function() return nil end,
			get_page = function()
				return { title = description.notification_window_title, style_sheet = dependencies.get_notification_theme().table(1), header_elements = {}, main_element = description.notification_window_content }
			end,
		}),
		create_extension = function() return create_dismissal_key_extension(dependencies.notification_key_bindings, description.on_notification_window_dismissed) end,
		on_closed = description.on_notification_window_dismissed,
	}, window_role)
	if not window_handle then return nil, window_error or "the window can't be opened" end
	return {
		move_notification_window = function(top_px) if is_pinned then window_handle.set_window_role(create_pinned_role(top_px)) end end,
		find_screen_height_for_notification_windows_px = function() return is_pinned and screen_height_for_notification_windows_px or nil end,
		close_notification_window = window_handle.close,
	}, nil
end

return M
