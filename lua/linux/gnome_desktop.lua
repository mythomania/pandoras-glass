-- Asks GNOME Shell for what only an extension of it can do. Ours is data/gnome; without it, windows are opened where GNOME wants them.
--
--   gnome_desktop({ bus }) -> ask, for wayland.scripted. bus: dbus.service's Bus of the session
local scripted = require("wayland.scripted")
local services = require("dbus.service")

--: Options = { bus = services.Bus }

local function gnome_desktop(o)
	--: is(o, Options)
	-- The extension's name on the bus.
	local object = o.bus.service("everything.Pinning").object("/everything/Placing")
	return function(request, told)
		--: is(request, String); is(told, Function({ Optional(String), Optional(String) }, {}))
		object.call({ interface = "everything.Placing", member = "Ask", signature = "s", write = function(to) to:s(request) end }, function(got, problem)
			if got then return told(got.body:s(), nil) end
			told(nil, problem and problem.text)
		end)
	end
end
--: is_function(gnome_desktop, { Options }, { scripted.Ask })

return gnome_desktop
