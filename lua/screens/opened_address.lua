-- Opens a web address in the person's browser, with org.freedesktop.portal.OpenURI (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.OpenURI.html).
--
--   opened_address(service, address, told): service: "org.freedesktop.portal.Desktop" on the session's bus. told(nil), or told(why). Not opening it when the desktop asks isn't a failure
local bus_outcomes = require("services.bus_outcomes")
local open_made = require("dbus.made.org_freedesktop_portal_OpenURI")
local problems = require("dbus.problems")
local request_made = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")
local services = require("dbus.service")

local PATH = "/org/freedesktop/portal/desktop"
local OPTIONS = { within = bus_outcomes.WITHIN_MS } --: is(OPTIONS, services.Options)

return function(service, address, told)
	--: is(service, services.Service); is(address, String)
	--: is(told, Function({ Optional(String) }, {}))
	local object = service.object(PATH)
	open_made.call.OpenURI(object, "", address, {}, OPTIONS, function(answer, problem)
		--: is(answer, Optional(open_made.OpenURIAnswer)); is(problem, Optional(problems.Problem))
		if not answer then return told("Can't open the link: " .. results.why(bus_outcomes.trouble(problem, false))) end
		local stop = nil --: is(stop, Optional(Function({}, {})))
		stop = request_made.hear.Response(object.at(answer.handle), function(got)
			if stop then stop() end
			told((not got or got.response > 1) and "Can't open the link: no application for it was found" or nil)
		end)
	end)
end
