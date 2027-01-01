-- Watches whether the desktop uses a dark theme, with the settings portal that GNOME, KDE, Hyprland and others provide
-- (org.freedesktop.portal.Settings). The key color-scheme is 1 for dark, 2 for light, and 0 for no preference.
local results_from_bus_calls = require("services.results_from_bus_calls")
local settings_portal = require("dbus.made.org_freedesktop_portal_Settings")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local M = {}

local PATH, NAMESPACE, KEY, DARK = "/org/freedesktop/portal/desktop", "org.freedesktop.appearance", "color-scheme", 1
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(OPTIONS, services.CallOptions)

-- Before version 2 of the portal, the value was wrapped in an additional variant.
local function number_in(value)
	--: is(value, values.Value)
	--: returns(Optional(Number))
	if value.discriminator == "variant" then return number_in(value.value) end
	return values.as_number(value)
end

-- callback(is_dark): called when the value is known, and after each change. No preference counts as light. If there is no portal, it's
-- never called.
-- portal_service: "org.freedesktop.portal.Desktop" on the session bus.
-- Returns a function that stops watching.
function M.watch_dark_color_preference(portal_service, callback)
	--: is(portal_service, services.Service)
	--: is(callback, Function({ Boolean }, {}))
	--: returns(Function({}, {}))
	local object, is_over = portal_service.object(PATH), false
	local function report_value(value)
		--: is(value, values.Value)
		--: returns()
		local number = number_in(value)
		if number and not is_over then callback(number == DARK) end
	end
	local stop = settings_portal.hear.SettingChanged(object, function(setting_changed_signal)
		if setting_changed_signal and setting_changed_signal.namespace == NAMESPACE and setting_changed_signal.key == KEY then report_value(setting_changed_signal.value) end
	end)
	settings_portal.call.Read(object, NAMESPACE, KEY, OPTIONS, function(read_answer) if read_answer then report_value(read_answer.value) end end)
	return function()
		is_over = true
		stop()
	end
end

return M
