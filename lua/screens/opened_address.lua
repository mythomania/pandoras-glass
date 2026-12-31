-- Opens a web address in the person's browser, with org.freedesktop.portal.OpenURI (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.OpenURI.html).
--
--   opened_address(service, address, told): service: "org.freedesktop.portal.Desktop" on the session's bus. told(nil), or told(why). Not opening it when the desktop asks isn't a failure
local bus_outcomes = require("services.bus_outcomes")
local open_uri_portal = require("dbus.made.org_freedesktop_portal_OpenURI")
local call_errors = require("dbus.call_errors")
local portal_request = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local dbus_service = require("dbus.service")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, dbus_service.CallOptions)

return function(service, address, callback)
	--: is(service, dbus_service.Service); is(address, String)
	--: is(callback, Function({ Optional(String) }, {}))
	local object = service.object(PATH)
	open_uri_portal.call.OpenURI(object, "", address, {}, OPTIONS, function(answer, problem)
		--: is(answer, Optional(open_uri_portal.OpenURIAnswer)); is(problem, Optional(call_errors.Problem))
		if not answer then return callback("Can't open the link: " .. results.error_message_from_result(bus_outcomes.error_result_from_problem(problem, false))) end
		local stop_listening = nil --: is(stop_listening, Optional(Function({}, {})))
		stop_listening = portal_request.hear.Response(object.get_object(answer.handle), function(response_signal)
			if stop_listening then stop_listening() end
			callback((not response_signal or response_signal.response > 1) and "Can't open the link: no app opens it" or nil)
		end)
	end)
end
