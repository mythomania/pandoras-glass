-- org.bluez.NetworkServer1, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.bluez.NetworkServer1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.bluez.NetworkServer1"

local call = {}

function call.Register(object, uuid, bridge, options, done)
	--: is(object, services.Object)
	--: is(uuid, String)
	--: is(bridge, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Register", signature = "ss", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
		to:s(bridge)
	end }, "", calls.nothing, done)
end

function call.Unregister(object, uuid, options, done)
	--: is(object, services.Object)
	--: is(uuid, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unregister", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
	end }, "", calls.nothing, done)
end

return { call = call, NAME = NAME }
