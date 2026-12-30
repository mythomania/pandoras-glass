-- org.freedesktop.portal.NetworkMonitor, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.portal.NetworkMonitor.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.portal.NetworkMonitor"

--: GetAvailableAnswer = { available = Boolean }
--: GetMeteredAnswer = { metered = Boolean }
--: GetConnectivityAnswer = { connectivity = Number }
--: GetStatusAnswer = { status = Map(String, values.Variant) }
--: CanReachAnswer = { reachable = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.reading.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function call.GetAvailable(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetAvailableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAvailable", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { available = from:b() }
		--: is(all, GetAvailableAnswer)
		return all
	end, done)
end

function call.GetMetered(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetMeteredAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMetered", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { metered = from:b() }
		--: is(all, GetMeteredAnswer)
		return all
	end, done)
end

function call.GetConnectivity(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetConnectivityAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetConnectivity", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { connectivity = from:u() }
		--: is(all, GetConnectivityAnswer)
		return all
	end, done)
end

function call.GetStatus(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetStatusAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetStatus", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { status = reading.aDsvE(from) }
		--: is(all, GetStatusAnswer)
		return all
	end, done)
end

function call.CanReach(object, hostname, port, options, done)
	--: is(object, services.Object)
	--: is(hostname, String)
	--: is(port, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(CanReachAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CanReach", signature = "su", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(hostname)
		to:u(port)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { reachable = from:b() }
		--: is(all, CanReachAnswer)
		return all
	end, done)
end

function hear.changed(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "changed", "", calls.nothing, heard)
end

function read.version(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.reading.u, options, done)
end

local ROWS = {
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		version = calls.newer(all.version, old.version)
	}
end

-- All of its properties, now and whenever some change (dbus.live).
local function follow(object, options, tell)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.Live)
	local none = {}
	--: is(none, Properties)
	return live.kept(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
