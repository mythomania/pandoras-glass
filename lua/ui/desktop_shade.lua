-- Whether the desktop uses a dark theme, from the portal that GNOME, KDE, Hyprland and others provide (org.freedesktop.portal.Settings, namespace org.freedesktop.appearance, key color-scheme:
-- 1 is dark, 2 is light, 0 is no preference).
--
--   desktop_shade(service, told) -> stop. service: "org.freedesktop.portal.Desktop" on the session bus. told(is_dark): called once it's known, and after each change. Never called if the portal is missing; no preference counts as light
local results_from_bus_calls = require("services.results_from_bus_calls")
local made = require("dbus.made.org_freedesktop_portal_Settings")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local PATH, NAMESPACE, KEY, DARK = "/org/freedesktop/portal/desktop", "org.freedesktop.appearance", "color-scheme", 1
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(OPTIONS, services.CallOptions)

-- Before version 2 of the portal, the value was wrapped in an additional variant.
local function number_in(value)
	--: is(value, values.Value)
	--: returns(Optional(Number))
	if value.discriminator == "variant" then return number_in(value.value) end
	return values.as_number(value)
end

return function(service, told)
	--: is(service, services.Service)
	--: is(told, Function({ Boolean }, {}))
	local object, is_over = service.object(PATH), false
	local function tell(value)
		--: is(value, values.Value)
		--: returns()
		local number = number_in(value)
		if number and not is_over then told(number == DARK) end
	end
	local stop = made.hear.SettingChanged(object, function(got)
		if got and got.namespace == NAMESPACE and got.key == KEY then tell(got.value) end
	end)
	made.call.Read(object, NAMESPACE, KEY, OPTIONS, function(got) if got then tell(got.value) end end)
	return function()
		is_over = true
		stop()
	end
end
