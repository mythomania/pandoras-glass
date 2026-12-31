-- Lets the desktop pick a color from the screen, with org.freedesktop.portal.Screenshot's PickColor (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html). GNOME, KDE and
-- Hyprland (with hyprpicker installed) have it; xdg-desktop-portal-wlr doesn't.
--
--   picked_color(service, told): service: "org.freedesktop.portal.Desktop" on the session's bus. told(color): 0xffRRGGBB, as mixed on the screen; or told(nil, why). told(nil, nil): the user canceled it
local bus_outcomes = require("services.bus_outcomes")
local call_errors = require("dbus.call_errors")
local portal_request = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local screenshot_portal = require("dbus.made.org_freedesktop_portal_Screenshot")
local dbus_service = require("dbus.service")
local variant_values = require("dbus.variant_values")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, dbus_service.CallOptions)

return function(service, callback)
	--: is(service, dbus_service.Service)
	--: is(callback, Function({ Optional(Number), Optional(String) }, {}))
	local object = service.object(PATH)
	screenshot_portal.call.PickColor(object, "", {}, OPTIONS, function(answer, problem)
		--: is(answer, Optional(screenshot_portal.PickColorAnswer)); is(problem, Optional(call_errors.Problem))
		if not answer then return callback(nil, "The desktop can't pick colors: " .. results.error_message_from_result(bus_outcomes.error_result_from_problem(problem, false))) end
		local stop_listening = nil --: is(stop_listening, Optional(Function({}, {})))
		stop_listening = portal_request.hear.Response(object.get_object(answer.handle), function(response_signal)
			if stop_listening then stop_listening() end
			if not response_signal or response_signal.response > 1 then return callback(nil, "The desktop couldn't pick a color") end
			local color_value = response_signal.response == 0 and variant_values.find_value(response_signal.results, "color") or nil
			local channels = color_value and variant_values.as_items(color_value)
			if not channels then return callback(nil, nil) end
			local color = 255
			for index = 1, 3 do
				local channel = channels[index]
				local share = channel and channel.discriminator == "number" and channel.number or 0
				color = color * 256 + math.max(0, math.min(255, math.floor(share * 255 + 0.5)))
			end
			callback(color, nil)
		end)
	end)
end
