-- net.connman.iwd.StationDiagnostic, made by lua/dbus/from_descriptions/write.lua from data/dbus/net.connman.iwd.StationDiagnostic.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "net.connman.iwd.StationDiagnostic"

--: GetDiagnosticsAnswer = { diagnostics = Map(String, values.Variant) }

local call = {}
local reading = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	local map = wire.map(from, calls.reading.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end
--: is_function(reading.aDsvE, { wire.Reader }, { Map(String, values.Variant) })

function call.GetDiagnostics(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetDiagnosticsAnswer), Optional(problems.Problem) }, {}))
	return calls.call(object, { interface = NAME, member = "GetDiagnostics", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { diagnostics = reading.aDsvE(from) }
		--: is(all, GetDiagnosticsAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
