-- Sends requests to our GNOME Shell extension (data/gnome), which positions windows. Without the extension, each request fails.
local desktop_script_positions = require("wayland.desktop_script_positions")
local services = require("dbus.service")

local M = {}

function M.create_gnome_script_request_function(session_bus)
	--: is(session_bus, services.Bus)
	--: returns(desktop_script_positions.DesktopScriptRequestFunction)
	local extension_object = session_bus.service("pdog.Pinning").object("/pdog/Placing")
	return function(request, callback)
		--: is(request, String); is(callback, Function({ Optional(String), Optional(String) }, {}))
		extension_object.call({ interface = "pdog.Placing", member = "Ask", signature = "s", write = function(writer) writer:s(request) end }, function(reply, error_result)
			if reply then return callback(reply.body:s(), nil) end
			callback(nil, error_result and error_result.text)
		end)
	end
end

return M
