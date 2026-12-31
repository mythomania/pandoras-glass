-- Opens a web address in the person's browser, with org.freedesktop.portal.OpenURI (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.OpenURI.html).
--
--   opened_address(service, address, told): service: "org.freedesktop.portal.Desktop" on the session's bus. told(nil), or told(why). Not opening it when the desktop asks isn't a failure
local bus_outcomes = require("services.bus_outcomes")
local open_made = require("dbus.made.org_freedesktop_portal_OpenURI")
local problems = require("dbus.call_errors")
local request_made = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local services = require("dbus.service")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.CallOptions)

return function(service, address, callback)
	--: is(service, services.Service); is(address, String)
	--: is(callback, Function({ Optional(String) }, {}))
	local object = service.object(PATH)
	open_made.call.OpenURI(object, "", address, {}, OPTIONS, function(answer, problem)
		--: is(answer, Optional(open_made.OpenURIAnswer)); is(problem, Optional(problems.Problem))
		if not answer then return callback("Can't open the link: " .. results.error_message_from_result(bus_outcomes.error_result_from_problem(problem, false))) end
		local stop = nil --: is(stop, Optional(Function({}, {})))
		stop = request_made.hear.Response(object.get_object(answer.handle), function(response_signal)
			if stop then stop() end
			callback((not response_signal or response_signal.response > 1) and "Can't open the link: no app opens it" or nil)
		end)
	end)
end
