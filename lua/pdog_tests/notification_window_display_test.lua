-- Notifications in windows of the app (pdog.notification_window_display), with its theme, on the tests' own compositor.
local handed = require("pdog_tests.handed")
local condition_variables = require("condition_variable")
local coroutine_tasks = require("coroutine_tasks")
local appearances = require("pdog.appearance")
local own_settings = require("pdog.settings")
local persistent_states = require("ui.persistent_state")
local persons = require("ui.user_preferences")
local shipped = require("pdog.default_configuration")
local shows = require("ui.window")
local notification_window_display = require("pdog.notification_window_display")
local window_borders = require("ui.window_border")
local window_renderer = require("ui.window_renderer")
local wire = require("wayland.wire_format")

local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

local u32 = wire.u32

-- Shows a notification, does one step per frame, and returns what became of it: the response, or nil if it's still shown after the last step.
-- create_steps(press, expire, remove) -> the steps
local function respond(urgency, create_steps)
	local comp = support.compositor.new({ globals = { wl_seat = 8 } })
	local response, displayed, continue_timer, duration_ms, window_role, display = nil, nil, nil, nil, nil, nil
	local function press(x, y)
		comp:event(comp:id("wl_pointer"), 2, u32(0) .. u32(x * 256) .. u32(y * 256))
		comp:event(comp:id("wl_pointer"), 5, "")
		for down = 1, 0, -1 do
			comp:event(comp:id("wl_pointer"), 3, u32(42) .. u32(0) .. u32(0x110) .. u32(down))
			comp:event(comp:id("wl_pointer"), 5, "")
		end
	end
	local steps = create_steps(press, function() if continue_timer then continue_timer(true) end end, function() coroutine_tasks.start_task(function() display.remove_displayed_notification(displayed) end) end)
	local at, still_shown = 0, {}
	comp.waiting = function()
		comp:frame()
		comp:release()
		at = at + 1
		if at == 1 then comp:event(comp:id("wl_seat"), 0, u32(1))
		elseif at == 2 then comp:event(comp:id("wl_pointer"), 0, u32(7) .. u32(comp.surface) .. u32(0) .. u32(0))
		elseif steps[at - 2] then steps[at - 2]()
		elseif at > #steps + 6 then error(still_shown, 0) end
		return true
	end
	local windows = shows.new({ now_ms = function() return comp.now end, find_window_role_error = function() return nil end, open_window = function(options, role)
		window_role = role
		return comp:open({ width = options.width, height = options.height }), nil
	end })
	local function nothing() end
	local settings = own_settings.new({ description = { names = {}, initially_expanded_paths = {}, has_all = true }, now_ms = function() return 0 end, wake = nothing, told = nothing, problem = nothing,
		read = function() return "" end, write = nothing })
	local look = appearances.new({ first = shipped.default_appearance, settings = settings, usual_font = support.style(16).fonts })
	display = notification_window_display.create_notification_window_display({ get_notification_theme = function() return look.get_theme(nil, nil) end, notification_windows = windows,
		create_notification_window_ui_state = persistent_states.new, create_notification_window_renderer = window_renderer.new, create_notification_window_border_wrapper = window_borders.create_border_wrapper,
		create_notification_window_key_handler = function(dismiss) return notification_window_display.create_notification_window_key_handler({ notification_key_bindings = {}, dismiss_notification = dismiss }) end,
		create_condition_variable = condition_variables.create_condition_variable,
		notification_user_preferences = persons.new(support.style(16).fonts, 1, false), log_window_error = function(message) error(message, 0) end,
		delay_timer = { wait_for_duration = function(ms)
			duration_ms = ms
			return coroutine_tasks.await(function(continue) continue_timer = continue end), nil
		end } })
	coroutine_tasks.start_task(function()
		displayed = display.display_notification({ notification_sender_name = "Mail", notification_title = "Title", notification_body = "Two\nlines", notification_urgency = urgency, notification_action_labels = { "Yes", "No" } })
		response = display.await_displayed_notification_response(displayed)
	end)
	local ok, why = pcall(windows.run, windows)
	if not ok and why ~= still_shown then error(why, 0) end
	return response, duration_ms, window_role
end

-- Where the buttons are depends on the font, so these press upward from the window's lower edge until one is hit.
local function press_upward(x)
	return function(press)
		local steps = {}
		for y = 205, 110, -8 do steps[#steps + 1] = function() press(x, y) end end
		return steps
	end
end

local T = {}

function T.a_press_on_the_text_activates_it_and_the_window_is_pinned()
	local response, _, window_role = respond("critical", function(press)
		local steps = {}
		for y = 50, 100, 12 do steps[#steps + 1] = function() press(60, y) end end
		return steps
	end)
	assert(response and response.discriminator == "activated")
	assert(window_role.discriminator == "pinned" and window_role.keyboard_focus_mode == "when clicked")
end

function T.its_buttons_choose_an_action_or_dismiss_it()
	local found = {}
	for x = 40, 340, 20 do
		local response = respond("critical", press_upward(x))
		if response and response.discriminator == "action chosen" then found[response.chosen_action_index] = true end
		if response and response.discriminator == "dismissed" then found.dismissed = true end
	end
	assert(found[1] and found[2] and found.dismissed)
end

function T.only_one_that_is_not_critical_expires()
	local function expire_it(_, expire) return { expire } end
	local response, duration_ms = respond("normal", expire_it)
	assert(response and response.discriminator == "expired" and duration_ms == 10000)
	response, duration_ms = respond("critical", expire_it)
	assert(response == nil and duration_ms == nil)
end

function T.it_can_be_removed()
	local response = respond("critical", function(_, _, remove) return { remove } end)
	assert(response and response.discriminator == "withdrawn")
end

return T
