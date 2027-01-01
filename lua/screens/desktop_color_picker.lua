-- Lets the user pick a color from the screen, with the desktop's own means: PickColor of org.freedesktop.portal.Screenshot
-- (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html). GNOME, KDE and Hyprland (with hyprpicker)
-- support it, xdg-desktop-portal-wlr doesn't.
local results_from_bus_calls = require("services.results_from_bus_calls")
local call_errors = require("dbus.call_errors")
local dbus_service = require("dbus.service")
local portal_request = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local screenshot_portal = require("dbus.made.org_freedesktop_portal_Screenshot")
local variant_values = require("dbus.variant_values")

local M = {}

local PORTAL_PATH = "/org/freedesktop/portal/desktop"
local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(CALL_OPTIONS, dbus_service.CallOptions)
-- Request's Response signal: 0 is success, 1 means that the user canceled, and 2 that it ended in another way.
local SUCCESS, CANCELED = 0, 1

-- portal_service: "org.freedesktop.portal.Desktop" on the session bus.
-- callback: gets the color as 0xffRRGGBB, or nil and an error message, or nil and nil if the user canceled.
function M.pick_color(portal_service, callback)
	--: is(portal_service, dbus_service.Service); is(callback, Function({ Optional(Number), Optional(String) }, {}))
	--: returns()
	local portal = portal_service.object(PORTAL_PATH)
	screenshot_portal.call.PickColor(portal, "", {}, CALL_OPTIONS, function(answer, call_error)
		--: is(answer, Optional(screenshot_portal.PickColorAnswer)); is(call_error, Optional(call_errors.Problem))
		if not answer then
			local reason = results.error_message_from_result(results_from_bus_calls.error_result_from_problem(call_error, false))
			return callback(nil, "The desktop can't pick colors: " .. reason)
		end
		local stop_listening = nil --: is(stop_listening, Optional(Function({}, {})))
		stop_listening = portal_request.hear.Response(portal.get_object(answer.handle), function(response_signal)
			if stop_listening then stop_listening() end
			if response_signal and response_signal.response == CANCELED then return callback(nil, nil) end
			local results_by_name = response_signal and response_signal.response == SUCCESS and response_signal.results or nil
			local color_value = results_by_name and variant_values.find_value(results_by_name, "color") or nil
			local channels = color_value and variant_values.as_items(color_value)
			if not channels then return callback(nil, "The desktop couldn't pick a color") end
			local color = 255
			for channel_index = 1, 3 do
				local channel = channels[channel_index]
				local fraction = channel and channel.discriminator == "number" and channel.number or 0
				color = color * 256 + math.max(0, math.min(255, math.floor(fraction * 255 + 0.5)))
			end
			callback(color, nil)
		end)
	end)
end

return M
