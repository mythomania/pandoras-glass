-- How what is beside a window is shown, from the settings to the system (docs/program.md, "Controls next to the thing").
--
--   popups({ sys, settings }): from now on, sys.popups follows `desktop.controls_beside_windows`. Nothing where the system has no choice
local abilities = require("computer.abilities")
local declared_settings = require("everything.declared_settings")
local own_settings = require("everything.settings")

--: Options = {
--:   sys = abilities.Computer,
--:   settings = own_settings.Settings,
--: }

return function(o)
	--: is(o, Options)
	local popups = o.sys.popups
	if not popups then return end
	o.settings.follow(function(now)
		--: is(now, declared_settings.Settings)
		popups.choose(now.desktop.controls_beside_windows.value)
		return {}
	end)
end
