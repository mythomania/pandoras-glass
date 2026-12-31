-- Lets the desktop pick a color from the screen, with org.freedesktop.portal.Screenshot's PickColor (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html). GNOME, KDE and
-- Hyprland (with hyprpicker installed) have it; xdg-desktop-portal-wlr doesn't.
--
--   picked_color(service, told): service: "org.freedesktop.portal.Desktop" on the session's bus. told(color): 0xffRRGGBB, as mixed on the screen; or told(nil, why). told(nil, nil): the user canceled it
local bus_outcomes = require("services.bus_outcomes")
local problems = require("dbus.call_errors")
local request_made = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local screenshot_made = require("dbus.made.org_freedesktop_portal_Screenshot")
local services = require("dbus.service")
local values = require("dbus.variant_values")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.CallOptions)

return function(service, callback)
	--: is(service, services.Service)
	--: is(callback, Function({ Optional(Number), Optional(String) }, {}))
	local object = service.object(PATH)
	screenshot_made.call.PickColor(object, "", {}, OPTIONS, function(answer, problem)
		--: is(answer, Optional(screenshot_made.PickColorAnswer)); is(problem, Optional(problems.Problem))
		if not answer then return callback(nil, "The desktop can't pick colors: " .. results.error_message_from_result(bus_outcomes.error_result_from_problem(problem, false))) end
		local stop = nil --: is(stop, Optional(Function({}, {})))
		stop = request_made.hear.Response(object.get_object(answer.handle), function(response_signal)
			if stop then stop() end
			if not response_signal or response_signal.response > 1 then return callback(nil, "The desktop couldn't pick a color") end
			local found = response_signal.response == 0 and values.find_value(response_signal.results, "color") or nil
			local parts = found and values.as_items(found)
			if not parts then return callback(nil, nil) end
			local color = 255
			for i = 1, 3 do
				local one = parts[i]
				local part = one and one.discriminator == "number" and one.number or 0
				color = color * 256 + math.max(0, math.min(255, math.floor(part * 255 + 0.5)))
			end
			callback(color, nil)
		end)
	end)
end
