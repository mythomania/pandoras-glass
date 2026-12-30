-- org.freedesktop.ModemManager1.Modem.Simple, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Simple.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Simple"

--: ConnectAnswer = { bearer = String }
--: GetStatusAnswer = { properties = Map(String, values.Variant) }

local call = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.Connect(object, properties, options, done)
	--: is(object, services.ObjectProxy)
	--: is(properties, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ConnectAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Connect", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, properties)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { bearer = from:o() }
		--: is(all, ConnectAnswer)
		return all
	end, done)
end

function call.Disconnect(object, bearer, options, done)
	--: is(object, services.ObjectProxy)
	--: is(bearer, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(bearer)
	end }, "", calls.read_empty_reply, done)
end

function call.GetStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetStatusAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetStatus", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { properties = reading.aDsvE(from) }
		--: is(all, GetStatusAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
