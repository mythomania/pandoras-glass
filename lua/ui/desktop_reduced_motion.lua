-- Watches whether the user has reduced the animations of the desktop, with the settings portal that GNOME, KDE and others provide
-- (org.freedesktop.portal.Settings).
local results_from_bus_calls = require("services.results_from_bus_calls")
local settings_portal = require("dbus.made.org_freedesktop_portal_Settings")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local M = {}

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(OPTIONS, services.CallOptions)

--: Source = { namespace = String, key = String, is_still = Function({ values.Value }, { Boolean }) }
-- The setting for all desktops is newer than the others, which are specific to a desktop and passed on unchanged by the portal. One of them
-- is enough.
local SOURCES = {
	{ namespace = "org.freedesktop.appearance", key = "reduced-motion", is_still = function(value) return values.as_number(value) == 1 end },
	{ namespace = "org.gnome.desktop.interface", key = "enable-animations", is_still = function(value) return values.as_flag(value) == false end },
	-- The duration of animations as text.
	{ namespace = "org.kde.kdeglobals.KDE", key = "AnimationDurationFactor", is_still = function(value) return tonumber(values.as_text(value) or "") == 0 end },
}
--: is(SOURCES, List(Source))

-- Before version 2 of the portal, the value was wrapped in an additional variant.
local function unwrap_variant(value)
	--: is(value, values.Value)
	--: returns(values.Value)
	if value.discriminator == "variant" then return unwrap_variant(value.value) end
	return value
end

-- callback(is_reduced): called when the value changes. Until the first call, assume false.
-- portal_service: "org.freedesktop.portal.Desktop" on the session bus.
-- Returns a function that stops watching.
function M.watch_reduced_motion_preference(portal_service, callback)
	--: is(portal_service, services.Service)
	--: is(callback, Function({ Boolean }, {}))
	--: returns(Function({}, {}))
	local object, is_over, was_reduced, is_still_by_source = portal_service.object(PATH), false, false, {}
	--: is(is_still_by_source, Map(Number, Boolean))
	local function set_source_value(index, source, value)
		--: is(index, Number); is(source, Source); is(value, values.Value)
		--: returns()
		if is_over then return end
		is_still_by_source[index] = source.is_still(unwrap_variant(value))
		local is_reduced = false
		for _, is_still in pairs(is_still_by_source) do is_reduced = is_reduced or is_still end
		if is_reduced == was_reduced then return end
		was_reduced = is_reduced
		callback(is_reduced)
	end
	local stop = settings_portal.hear.SettingChanged(object, function(setting_changed_signal)
		for index, source in ipairs(SOURCES) do
			if setting_changed_signal and setting_changed_signal.namespace == source.namespace and setting_changed_signal.key == source.key then set_source_value(index, source, setting_changed_signal.value) end
		end
	end)
	for index, source in ipairs(SOURCES) do
		settings_portal.call.Read(object, source.namespace, source.key, OPTIONS, function(read_answer) if read_answer then set_source_value(index, source, read_answer.value) end end)
	end
	return function()
		is_over = true
		stop()
	end
end

return M
