-- net.connman.iwd.Station, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/net.connman.iwd.Station.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "net.connman.iwd.Station"

--: Struct_on = { item1 = String, item2 = Number }
--: GetOrderedNetworksAnswer = { networks = List(Struct_on) }
--: Struct_sns = { item1 = String, item2 = Number, item3 = String }
--: GetHiddenAccessPointsAnswer = { accesspoints = List(Struct_sns) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { ConnectedNetwork = Optional(String),
--:     ConnectedAccessPoint = Optional(String),
--:     Scanning = Optional(Boolean),
--:     State = Optional(String),
--:     Affinities = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local write = {}
local reading = {}
local writing = {}

function reading.SonE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_on)
	from:struct()
	local struct = { item1 = from:o(), item2 = from:n() }
	--: is(struct, Struct_on)
	return struct
end

function reading.aSonE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_on))
	local list = wire.items(from, 8, reading.SonE)
	--: is(list, List(Struct_on))
	return list
end

function reading.SsnsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sns)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:n(), item3 = from:s() }
	--: is(struct, Struct_sns)
	return struct
end

function reading.aSsnsE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sns))
	local list = wire.items(from, 8, reading.SsnsE)
	--: is(list, List(Struct_sns))
	return list
end

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
	--: is(list, List(String))
	return list
end

function writing.an(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Number))
	--: returns()
	wire.write_items(to, 2, value, calls.writing.n)
end

function writing.ao(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.o)
end

function call.ConnectHiddenNetwork(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectHiddenNetwork", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.Disconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.GetOrderedNetworks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetOrderedNetworksAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetOrderedNetworks", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(on)", function(from)
		--: is(from, wire.Reader)
		local all = { networks = reading.aSonE(from) }
		--: is(all, GetOrderedNetworksAnswer)
		return all
	end, done)
end

function call.GetHiddenAccessPoints(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHiddenAccessPointsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHiddenAccessPoints", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(sns)", function(from)
		--: is(from, wire.Reader)
		local all = { accesspoints = reading.aSsnsE(from) }
		--: is(all, GetHiddenAccessPointsAnswer)
		return all
	end, done)
end

function call.Scan(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Scan", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.RegisterSignalLevelAgent(object, path, levels, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(levels, List(Number))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterSignalLevelAgent", signature = "oan", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
		writing.an(to, levels)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterSignalLevelAgent(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterSignalLevelAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

function read.ConnectedNetwork(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectedNetwork", "o", calls.readers.o, options, done)
end

function read.ConnectedAccessPoint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ConnectedAccessPoint", "o", calls.readers.o, options, done)
end

function read.Scanning(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Scanning", "b", calls.readers.b, options, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "s", calls.readers.s, options, done)
end

function read.Affinities(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Affinities", "ao", reading.ao, options, done)
end

function write.Affinities(object, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(value, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.write(object, NAME, "Affinities", "ao", function(to)
		--: is(to, wire.Writer)
		writing.ao(to, value)
	end, options, done)
end

local ROWS = {
	["ConnectedNetwork"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectedNetwork = from:o()
	end },
	["ConnectedAccessPoint"] = { signature = "o", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ConnectedAccessPoint = from:o()
	end },
	["Scanning"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Scanning = from:b()
	end },
	["State"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:s()
	end },
	["Affinities"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Affinities = reading.ao(from)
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
		ConnectedNetwork = calls.newer(all.ConnectedNetwork, old.ConnectedNetwork),
		ConnectedAccessPoint = calls.newer(all.ConnectedAccessPoint, old.ConnectedAccessPoint),
		Scanning = calls.newer(all.Scanning, old.Scanning),
		State = calls.newer(all.State, old.State),
		Affinities = calls.newer(all.Affinities, old.Affinities)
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

return { call = call, read = read, write = write, NAME = NAME, follow = follow }
