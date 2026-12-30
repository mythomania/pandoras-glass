-- org.bluez.BatteryProviderManager1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.BatteryProviderManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.BatteryProviderManager1"

local call = {}

function call.RegisterBatteryProvider(object, provider, options, done)
	--: is(object, services.ObjectProxy)
	--: is(provider, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterBatteryProvider", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(provider)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterBatteryProvider(object, provider, options, done)
	--: is(object, services.ObjectProxy)
	--: is(provider, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterBatteryProvider", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(provider)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
