-- Whether the user has set the desktop to show fewer animations, from the settings portal that GNOME, KDE and others provide (org.freedesktop.portal.Settings).
--
--   desktop_stillness(service, told) -> stop. service: "org.freedesktop.portal.Desktop" on the session bus. told(is_still): called when the value changes; initially, assume false
local bus_outcomes = require("services.bus_outcomes")
local made = require("dbus.made.org_freedesktop_portal_Settings")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local M = {}

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.CallOptions)

--: Source = { namespace = String, key = String, is_still = Function({ values.Value }, { Boolean }) }
-- The cross-desktop setting is newer than the other ones, which are specific to a desktop and passed on unchanged. One of them is enough.
local SOURCES = {
	{ namespace = "org.freedesktop.appearance", key = "reduced-motion", is_still = function(value) return values.as_number(value) == 1 end },
	{ namespace = "org.gnome.desktop.interface", key = "enable-animations", is_still = function(value) return values.as_flag(value) == false end },
	-- The duration of animations, as text.
	{ namespace = "org.kde.kdeglobals.KDE", key = "AnimationDurationFactor", is_still = function(value) return tonumber(values.as_text(value) or "") == 0 end },
}
--: is(SOURCES, List(Source))

-- Before version 2 of the portal, the value was wrapped in an additional variant.
local function inside(value)
	--: is(value, values.Value)
	--: returns(values.Value)
	if value.discriminator == "variant" then return inside(value.value) end
	return value
end

function M.watch_reduced_motion_preference(portal_service, callback)
	--: is(portal_service, services.Service)
	--: is(callback, Function({ Boolean }, {}))
	--: returns(Function({}, {}))
	local object, is_over, was, said = portal_service.object(PATH), false, false, {}
	--: is(said, Map(Number, Boolean))
	local function take(index, source, value)
		--: is(index, Number); is(source, Source); is(value, values.Value)
		--: returns()
		if is_over then return end
		said[index] = source.is_still(inside(value))
		local now = false
		for _, one in pairs(said) do now = now or one end
		if now == was then return end
		was = now
		callback(now)
	end
	local stop = made.hear.SettingChanged(object, function(setting_changed_signal)
		for index, source in ipairs(SOURCES) do
			if setting_changed_signal and setting_changed_signal.namespace == source.namespace and setting_changed_signal.key == source.key then take(index, source, setting_changed_signal.value) end
		end
	end)
	for index, source in ipairs(SOURCES) do
		made.call.Read(object, source.namespace, source.key, OPTIONS, function(read_answer) if read_answer then take(index, source, read_answer.value) end end)
	end
	return function()
		is_over = true
		stop()
	end
end

return M
