-- org.freedesktop.ModemManager1.Bearer, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Bearer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Bearer"

--: Struct_ss = { item1 = String, item2 = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Interface = Optional(String),
--:     Connected = Optional(Boolean),
--:     ConnectionError = Optional(Struct_ss),
--:     Suspended = Optional(Boolean),
--:     Multiplexed = Optional(Boolean),
--:     Ip4Config = Optional(Map(String, values.Variant)),
--:     Ip6Config = Optional(Map(String, values.Variant)),
--:     Stats = Optional(Map(String, values.Variant)),
--:     ReloadStatsSupported = Optional(Boolean),
--:     IpTimeout = Optional(Number),
--:     BearerType = Optional(Number),
--:     ProfileId = Optional(Number),
--:     Properties = Optional(Map(String, values.Variant)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.SssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s() }
	--: is(struct, Struct_ss)
	return struct
end

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function call.Connect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Connect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Disconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.Interface(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Interface", "s", calls.readers.s, options, done)
end

function read.Connected(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connected", "b", calls.readers.b, options, done)
end

function read.ConnectionError(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_ss), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectionError", "(ss)", reading.SssE, options, done)
end

function read.Suspended(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Suspended", "b", calls.readers.b, options, done)
end

function read.Multiplexed(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Multiplexed", "b", calls.readers.b, options, done)
end

function read.Ip4Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip4Config", "a{sv}", reading.aDsvE, options, done)
end

function read.Ip6Config(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Ip6Config", "a{sv}", reading.aDsvE, options, done)
end

function read.Stats(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Stats", "a{sv}", reading.aDsvE, options, done)
end

function read.ReloadStatsSupported(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReloadStatsSupported", "b", calls.readers.b, options, done)
end

function read.IpTimeout(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IpTimeout", "u", calls.readers.u, options, done)
end

function read.BearerType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BearerType", "u", calls.readers.u, options, done)
end

function read.ProfileId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProfileId", "i", calls.readers.i, options, done)
end

function read.Properties(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Map(String, values.Variant)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Properties", "a{sv}", reading.aDsvE, options, done)
end

local ROWS = {
	["Interface"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Interface = from:s()
	end },
	["Connected"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connected = from:b()
	end },
	["ConnectionError"] = { signature = "(ss)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectionError = reading.SssE(from)
	end },
	["Suspended"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Suspended = from:b()
	end },
	["Multiplexed"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Multiplexed = from:b()
	end },
	["Ip4Config"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip4Config = reading.aDsvE(from)
	end },
	["Ip6Config"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Ip6Config = reading.aDsvE(from)
	end },
	["Stats"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Stats = reading.aDsvE(from)
	end },
	["ReloadStatsSupported"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReloadStatsSupported = from:b()
	end },
	["IpTimeout"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IpTimeout = from:u()
	end },
	["BearerType"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BearerType = from:u()
	end },
	["ProfileId"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProfileId = from:i()
	end },
	["Properties"] = { signature = "a{sv}", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Properties = reading.aDsvE(from)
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
		Interface = calls.newer(all.Interface, old.Interface),
		Connected = calls.newer(all.Connected, old.Connected),
		ConnectionError = calls.newer(all.ConnectionError, old.ConnectionError),
		Suspended = calls.newer(all.Suspended, old.Suspended),
		Multiplexed = calls.newer(all.Multiplexed, old.Multiplexed),
		Ip4Config = calls.newer(all.Ip4Config, old.Ip4Config),
		Ip6Config = calls.newer(all.Ip6Config, old.Ip6Config),
		Stats = calls.newer(all.Stats, old.Stats),
		ReloadStatsSupported = calls.newer(all.ReloadStatsSupported, old.ReloadStatsSupported),
		IpTimeout = calls.newer(all.IpTimeout, old.IpTimeout),
		BearerType = calls.newer(all.BearerType, old.BearerType),
		ProfileId = calls.newer(all.ProfileId, old.ProfileId),
		Properties = calls.newer(all.Properties, old.Properties)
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
