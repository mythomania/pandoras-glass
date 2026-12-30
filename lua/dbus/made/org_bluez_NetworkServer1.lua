-- org.bluez.NetworkServer1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.NetworkServer1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.NetworkServer1"

local call = {}

function call.Register(object, uuid, bridge, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uuid, String)
	--: is(bridge, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Register", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
		to:s(bridge)
	end }, "", calls.read_empty_reply, done)
end

function call.Unregister(object, uuid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uuid, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unregister", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
