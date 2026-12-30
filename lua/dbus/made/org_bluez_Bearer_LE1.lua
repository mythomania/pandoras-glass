-- org.bluez.Bearer.LE1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.Bearer.LE1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.Bearer.LE1"

--: DisconnectedSignal = { name = String, message = String }

local hear = {}

function hear.Disconnected(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(DisconnectedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Disconnected", "ss", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s(), message = from:s() }
		--: is(all, DisconnectedSignal)
		return all
	end, heard)
end

return { hear = hear, NAME = NAME }
