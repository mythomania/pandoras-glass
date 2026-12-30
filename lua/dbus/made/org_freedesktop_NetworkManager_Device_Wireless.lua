-- org.freedesktop.NetworkManager.Device.Wireless, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.NetworkManager.Device.Wireless.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.live")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.NetworkManager.Device.Wireless"

--: GetAccessPointsAnswer = { access_points = List(String) }
--: GetAllAccessPointsAnswer = { access_points = List(String) }
--: AccessPointAddedSignal = { access_point = String }
--: AccessPointRemovedSignal = { access_point = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { HwAddress = Optional(String),
--:     PermHwAddress = Optional(String),
--:     Mode = Optional(Number),
--:     Bitrate = Optional(Number),
--:     AccessPoints = Optional(List(String)),
--:     ActiveAccessPoint = Optional(String),
--:     WirelessCapabilities = Optional(Number),
--:     LastScan = Optional(wire.Whole) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.o)
	--: is(list, List(String))
	return list
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.GetAccessPoints(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetAccessPointsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAccessPoints", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { access_points = reading.ao(from) }
		--: is(all, GetAccessPointsAnswer)
		return all
	end, done)
end

function call.GetAllAccessPoints(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(GetAllAccessPointsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAllAccessPoints", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { access_points = reading.ao(from) }
		--: is(all, GetAllAccessPointsAnswer)
		return all
	end, done)
end

function call.RequestScan(object, options_, options, done)
	--: is(object, services.Object)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestScan", signature = "a{sv}", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, options_)
	end }, "", calls.nothing, done)
end

function hear.AccessPointAdded(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(AccessPointAddedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "AccessPointAdded", "o", function(from)
		--: is(from, wire.Reader)
		local all = { access_point = from:o() }
		--: is(all, AccessPointAddedSignal)
		return all
	end, heard)
end

function hear.AccessPointRemoved(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(AccessPointRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "AccessPointRemoved", "o", function(from)
		--: is(from, wire.Reader)
		local all = { access_point = from:o() }
		--: is(all, AccessPointRemovedSignal)
		return all
	end, heard)
end

function read.HwAddress(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "HwAddress", "s", calls.reading.s, options, done)
end

function read.PermHwAddress(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PermHwAddress", "s", calls.reading.s, options, done)
end

function read.Mode(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Mode", "u", calls.reading.u, options, done)
end

function read.Bitrate(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Bitrate", "u", calls.reading.u, options, done)
end

function read.AccessPoints(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AccessPoints", "ao", reading.ao, options, done)
end

function read.ActiveAccessPoint(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ActiveAccessPoint", "o", calls.reading.o, options, done)
end

function read.WirelessCapabilities(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "WirelessCapabilities", "u", calls.reading.u, options, done)
end

function read.LastScan(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(wire.Whole), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LastScan", "x", calls.reading.x, options, done)
end

local ROWS = {
	["HwAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.HwAddress = from:s()
	end },
	["PermHwAddress"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PermHwAddress = from:s()
	end },
	["Mode"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Mode = from:u()
	end },
	["Bitrate"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Bitrate = from:u()
	end },
	["AccessPoints"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AccessPoints = reading.ao(from)
	end },
	["ActiveAccessPoint"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ActiveAccessPoint = from:o()
	end },
	["WirelessCapabilities"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.WirelessCapabilities = from:u()
	end },
	["LastScan"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LastScan = from:x()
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
		HwAddress = calls.newer(all.HwAddress, old.HwAddress),
		PermHwAddress = calls.newer(all.PermHwAddress, old.PermHwAddress),
		Mode = calls.newer(all.Mode, old.Mode),
		Bitrate = calls.newer(all.Bitrate, old.Bitrate),
		AccessPoints = calls.newer(all.AccessPoints, old.AccessPoints),
		ActiveAccessPoint = calls.newer(all.ActiveAccessPoint, old.ActiveAccessPoint),
		WirelessCapabilities = calls.newer(all.WirelessCapabilities, old.WirelessCapabilities),
		LastScan = calls.newer(all.LastScan, old.LastScan)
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
