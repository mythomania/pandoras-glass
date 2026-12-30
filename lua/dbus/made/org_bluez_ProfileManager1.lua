-- org.bluez.ProfileManager1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.ProfileManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.ProfileManager1"

local call = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.RegisterProfile(object, profile, UUID, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(profile, String)
	--: is(UUID, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterProfile", signature = "osa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(profile)
		to:s(UUID)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterProfile(object, profile, options, done)
	--: is(object, services.ObjectProxy)
	--: is(profile, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterProfile", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(profile)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
