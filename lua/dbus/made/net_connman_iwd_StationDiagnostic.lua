-- net.connman.iwd.StationDiagnostic, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/net.connman.iwd.StationDiagnostic.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "net.connman.iwd.StationDiagnostic"

--: GetDiagnosticsAnswer = { diagnostics = Map(String, values.Variant) }

local call = {}
local reading = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function call.GetDiagnostics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDiagnosticsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDiagnostics", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { diagnostics = reading.aDsvE(from) }
		--: is(all, GetDiagnosticsAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
