-- Opens web addresses in the user's browser with org.freedesktop.portal.OpenURI
-- (https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.OpenURI.html).
local results_from_bus_calls = require("services.results_from_bus_calls")
local call_errors = require("dbus.call_errors")
local dbus_service = require("dbus.service")
local open_uri_portal = require("dbus.made.org_freedesktop_portal_OpenURI")
local portal_request = require("dbus.made.org_freedesktop_portal_Request")
local results = require("results")

local M = {}

local PORTAL_PATH = "/org/freedesktop/portal/desktop"
local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(CALL_OPTIONS, dbus_service.CallOptions)
-- Request's Response signal: 1 means that the user canceled. Everything above is a failure.
local CANCELED = 1

-- portal_service: "org.freedesktop.portal.Desktop" on the session bus.
-- callback: gets an error message, or nil if the address was opened or the user canceled.
function M.open_web_address(portal_service, address, callback)
	--: is(portal_service, dbus_service.Service); is(address, String); is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local portal = portal_service.object(PORTAL_PATH)
	open_uri_portal.call.OpenURI(portal, "", address, {}, CALL_OPTIONS, function(answer, call_error)
		--: is(answer, Optional(open_uri_portal.OpenURIAnswer)); is(call_error, Optional(call_errors.Problem))
		if not answer then
			local reason = results.error_message_from_result(results_from_bus_calls.error_result_from_problem(call_error, false))
			return callback("Can't open the link: " .. reason)
		end
		local stop_listening = nil --: is(stop_listening, Optional(Function({}, {})))
		stop_listening = portal_request.hear.Response(portal.get_object(answer.handle), function(response_signal)
			if stop_listening then stop_listening() end
			local has_failed = not response_signal or response_signal.response > CANCELED
			callback(has_failed and "Can't open the link: no app opens it" or nil)
		end)
	end)
end

return M
