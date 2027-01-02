-- The lenses over windows, as tools and as what they're called in the search. Another lens (lens.lens) is another line in KINDS.
--
--   lenses(get_desktop_window_service, event_loop, app_windows, user_preferences, app_settings, log_message) -> tools, people
local desktop_window_positions = require("window.desktop_window_positions")
local desktop_presentation = require("pdog.desktop_presentation")
local elements = require("ui.elements")
local own_settings = require("pdog.settings")
local results = require("results")
local shipped = require("pdog.default_configuration")
local ui_windows = require("ui.window")
local fisheye, glass, gravity, magnifier = require("lens.lens_types.fisheye").lens_type, require("lens.lens_types.glass").lens_type, require("lens.lens_types.gravity").lens_type, require("lens.lens_types.magnifier").lens_type
local lenses = require("lens.lens")
local over_windows = require("lens.desktop_lens")

local KINDS = { magnifier, fisheye, glass, gravity }

return function(get_desktop_window_service, event_loop, app_windows, user_preferences, app_settings, log_message)
	--: is(get_desktop_window_service, Function({}, { Optional(desktop_window_positions.DesktopWindowService) })); is(event_loop, results.EventLoop); is(app_windows, ui_windows.Windows); is(user_preferences, elements.UserPreferences); is(app_settings, own_settings.Settings); is(log_message, Function({ String }, {}))
	local tools, people = {}, {} --: is(tools, List(desktop_presentation.Tool)); is(people, Map(String, shipped.Person))
	for i, kind in ipairs(KINDS) do
		people[kind.id] = { label = kind.label, words = kind.keywords, is_here = true }
		local lens = over_windows({ windows = app_windows, get_desktop_window_service = get_desktop_window_service, person = user_preferences, now_ms = event_loop.now_ms, schedule = event_loop.schedule, log = log_message, get_lens_options = function()
			local own, set = { fonts = user_preferences.get_text_style(16).fonts, amount_range = nil }, app_settings.now().magnifier --: is(own, lenses.LensOptions)
			if kind == magnifier then own.amount_range = { default_amount = set.initial_magnification.value, min_amount = kind.amount_range.min_amount, max_amount = set.max_magnification.value, step_factor = set.magnification_step.value } end
			return own
		end }, kind)
		tools[i] = { id = lens.id, run = function(inside) lens.run(inside) end }
	end
	return tools, people
end
