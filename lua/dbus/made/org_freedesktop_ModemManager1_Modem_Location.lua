-- org.freedesktop.ModemManager1.Modem.Location, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Location.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Location"

--: GetLocationAnswer = { Location = Map(Number, values.Variant) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Capabilities = Optional(Number),
--:     SupportedAssistanceData = Optional(Number),
--:     Enabled = Optional(Number),
--:     SignalsLocation = Optional(Boolean),
--:     Location = Optional(Map(Number, values.Variant)),
--:     SuplServer = Optional(String),
--:     AssistanceDataServers = Optional(List(String)),
--:     GpsRefreshRate = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.aDuvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(Number, values.Variant))
	local map = wire.map(from, calls.readers.u, values.read_variant)
	--: is(map, Map(Number, values.Variant))
	return map
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.Setup(object, sources, signal_location, options, done)
	--: is(object, services.ObjectProxy)
	--: is(sources, Number)
	--: is(signal_location, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Setup", signature = "ub", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(sources)
		to:b(signal_location)
	end }, "", calls.read_empty_reply, done)
end

function call.GetLocation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLocationAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLocation", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{uv}", function(from)
		--: is(from, wire.Reader)
		local all = { Location = reading.aDuvE(from) }
		--: is(all, GetLocationAnswer)
		return all
	end, done)
end

function call.SetSuplServer(object, supl, options, done)
	--: is(object, services.ObjectProxy)
	--: is(supl, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetSuplServer", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(supl)
	end }, "", calls.read_empty_reply, done)
end

function call.InjectAssistanceData(object, data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(data, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "InjectAssistanceData", signature = "ay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(data)
	end }, "", calls.read_empty_reply, done)
end

function call.SetGpsRefreshRate(object, rate, options, done)
	--: is(object, services.ObjectProxy)
	--: is(rate, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetGpsRefreshRate", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(rate)
	end }, "", calls.read_empty_reply, done)
end

function read.Capabilities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Capabilities", "u", calls.readers.u, options, done)
end

function read.SupportedAssistanceData(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SupportedAssistanceData", "u", calls.readers.u, options, done)
end

function read.Enabled(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Enabled", "u", calls.readers.u, options, done)
end

function read.SignalsLocation(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SignalsLocation", "b", calls.readers.b, options, done)
end

function read.Location(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(Number, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Location", "a{uv}", reading.aDuvE, options, done)
end

function read.SuplServer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SuplServer", "s", calls.readers.s, options, done)
end

function read.AssistanceDataServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AssistanceDataServers", "as", reading.as, options, done)
end

function read.GpsRefreshRate(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "GpsRefreshRate", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Capabilities"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Capabilities = from:u()
	end },
	["SupportedAssistanceData"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SupportedAssistanceData = from:u()
	end },
	["Enabled"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Enabled = from:u()
	end },
	["SignalsLocation"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SignalsLocation = from:b()
	end },
	["Location"] = { signature = "a{uv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Location = reading.aDuvE(from)
	end },
	["SuplServer"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SuplServer = from:s()
	end },
	["AssistanceDataServers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AssistanceDataServers = reading.as(from)
	end },
	["GpsRefreshRate"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.GpsRefreshRate = from:u()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		Capabilities = calls.newer(all.Capabilities, old.Capabilities),
		SupportedAssistanceData = calls.newer(all.SupportedAssistanceData, old.SupportedAssistanceData),
		Enabled = calls.newer(all.Enabled, old.Enabled),
		SignalsLocation = calls.newer(all.SignalsLocation, old.SignalsLocation),
		Location = calls.newer(all.Location, old.Location),
		SuplServer = calls.newer(all.SuplServer, old.SuplServer),
		AssistanceDataServers = calls.newer(all.AssistanceDataServers, old.AssistanceDataServers),
		GpsRefreshRate = calls.newer(all.GpsRefreshRate, old.GpsRefreshRate)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, NAME = NAME, follow = follow }
