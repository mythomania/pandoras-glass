-- org.freedesktop.GeoClue2.Client, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.GeoClue2.Client.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.GeoClue2.Client"

--: LocationUpdatedSignal = { old = String, new = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Location = Optional(String),
--:     DistanceThreshold = Optional(Number),
--:     TimeThreshold = Optional(Number),
--:     DesktopId = Optional(String),
--:     RequestedAccuracyLevel = Optional(Number),
--:     Active = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local hear = {}

function call.Start(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Stop(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Stop", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.LocationUpdated(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(LocationUpdatedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "LocationUpdated", "oo", function(from)
		--: is(from, wire.Reader)
		local all = { old = from:o(), new = from:o() }
		--: is(all, LocationUpdatedSignal)
		return all
	end, heard)
end

function read.Location(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Location", "o", calls.readers.o, options, done)
end

function read.DistanceThreshold(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DistanceThreshold", "u", calls.readers.u, options, done)
end

function write.DistanceThreshold(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "DistanceThreshold", "u", function(to)
		--: is(to, wire.Writer)
		to:u(value)
	end, options, done)
end

function read.TimeThreshold(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeThreshold", "u", calls.readers.u, options, done)
end

function write.TimeThreshold(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "TimeThreshold", "u", function(to)
		--: is(to, wire.Writer)
		to:u(value)
	end, options, done)
end

function read.DesktopId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DesktopId", "s", calls.readers.s, options, done)
end

function write.DesktopId(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "DesktopId", "s", function(to)
		--: is(to, wire.Writer)
		to:s(value)
	end, options, done)
end

function read.RequestedAccuracyLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RequestedAccuracyLevel", "u", calls.readers.u, options, done)
end

function write.RequestedAccuracyLevel(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "RequestedAccuracyLevel", "u", function(to)
		--: is(to, wire.Writer)
		to:u(value)
	end, options, done)
end

function read.Active(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Active", "b", calls.readers.b, options, done)
end

local ROWS = {
	["Location"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Location = from:o()
	end },
	["DistanceThreshold"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DistanceThreshold = from:u()
	end },
	["TimeThreshold"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeThreshold = from:u()
	end },
	["DesktopId"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DesktopId = from:s()
	end },
	["RequestedAccuracyLevel"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RequestedAccuracyLevel = from:u()
	end },
	["Active"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Active = from:b()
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
		Location = calls.newer(all.Location, old.Location),
		DistanceThreshold = calls.newer(all.DistanceThreshold, old.DistanceThreshold),
		TimeThreshold = calls.newer(all.TimeThreshold, old.TimeThreshold),
		DesktopId = calls.newer(all.DesktopId, old.DesktopId),
		RequestedAccuracyLevel = calls.newer(all.RequestedAccuracyLevel, old.RequestedAccuracyLevel),
		Active = calls.newer(all.Active, old.Active)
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

return { call = call, read = read, write = write, hear = hear, NAME = NAME, follow = follow }
