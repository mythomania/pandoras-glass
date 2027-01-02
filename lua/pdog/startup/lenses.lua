-- The lenses over windows, as tools and as what they're called in the search. Another lens (lens.lens) is another line in KINDS.
--
--   lenses({ sys, windows, person, settings, log }) -> tools, people
local abilities = require("computer.platform_interface")
local desktop_presentation = require("pdog.desktop_presentation")
local elements = require("ui.elements")
local own_settings = require("pdog.settings")
local shipped = require("pdog.default_configuration")
local ui_windows = require("ui.window")
local fisheye, glass, gravity, magnifier = require("lens.lens_types.fisheye").lens_type, require("lens.lens_types.glass").lens_type, require("lens.lens_types.gravity").lens_type, require("lens.lens_types.magnifier").lens_type
local lenses = require("lens.lens")
local over_windows = require("lens.desktop_lens")

local KINDS = { magnifier, fisheye, glass, gravity }

--: Options = { sys = abilities.Computer, windows = ui_windows.Windows, person = elements.UserPreferences, settings = own_settings.Settings, log = Function({ String }, {}) }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local sys, person, settings, tools, people = o.sys, o.person, o.settings, {}, {} --: is(tools, List(desktop_presentation.Tool)); is(people, Map(String, shipped.Person))
	for i, kind in ipairs(KINDS) do
		people[kind.id] = { label = kind.label, words = kind.keywords, is_here = true }
		local lens = over_windows({ windows = o.windows, get_desktop_window_service = sys.get_desktop_window_service, person = person, now_ms = sys.now_ms, schedule = sys.schedule, log = o.log, get_lens_options = function()
			local own, set = { fonts = person.get_text_style(16).fonts, amount_range = nil }, settings.now().magnifier --: is(own, lenses.LensOptions)
			if kind == magnifier then own.amount_range = { default_amount = set.initial_magnification.value, min_amount = kind.amount_range.min_amount, max_amount = set.max_magnification.value, step_factor = set.magnification_step.value } end
			return own
		end }, kind)
		tools[i] = { id = lens.id, run = function(inside) lens.run(inside) end }
	end
	return tools, people
end
