-- Whether somebody has their desktop dark, from the portal that GNOME, KDE, Hyprland and others have for it (org.freedesktop.portal.Settings, namespace org.freedesktop.appearance, key color-scheme:
-- 1 is dark, 2 light, 0 doesn't say).
--
--   desktop_shade(service, told) -> stop. service: "org.freedesktop.portal.Desktop" on the bus of the session. told(is_dark): once it's known, and whenever it's changed. Where nobody knows, nothing is told
local bus_outcomes = require("services.bus_outcomes")
local made = require("dbus.made.org_freedesktop_portal_Settings")
local services = require("dbus.service")
local values = require("dbus.values")

local PATH, NAMESPACE, KEY, DARK = "/org/freedesktop/portal/desktop", "org.freedesktop.appearance", "color-scheme", 1
local OPTIONS = { within = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.Options)

-- Before version 2 of the portal the value was in one variant more.
local function number_in(value)
	--: is(value, values.Value)
	if value.type == "variant" then return number_in(value.value) end
	return values.as_number(value)
end
--: is_function(number_in, { values.Value }, { Optional(Number) })

return function(service, told)
	--: is(service, services.Service)
	--: is(told, Function({ Boolean }, {}))
	local object, is_over = service.object(PATH), false
	local function tell(value)
		--: is(value, values.Value)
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
