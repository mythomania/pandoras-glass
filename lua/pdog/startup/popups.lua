-- How what is beside a window is shown, from the settings to the system (docs/program.md, "Controls next to the thing").
--
--   popups(select_popup_mode, app_settings): from now on, the popup mode follows `desktop.controls_beside_windows`. select_popup_mode: that of the
--   system's popup_mode_selector; nil where the system has no choice, and then nothing is done
local declared_settings = require("pdog.settings_schema")
local own_settings = require("pdog.settings")

return function(select_popup_mode, app_settings)
	--: is(select_popup_mode, Optional(Function({ String }, {}))); is(app_settings, own_settings.Settings)
	if not select_popup_mode then return end
	app_settings.follow(function(now)
		--: is(now, declared_settings.Settings)
		select_popup_mode(now.desktop.controls_beside_windows.value)
		return {}
	end)
end
