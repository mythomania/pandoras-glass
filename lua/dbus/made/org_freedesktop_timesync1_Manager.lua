-- org.freedesktop.timesync1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.timesync1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: ServerName ServerAddress PollIntervalUSec Frequency
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.timesync1.Manager"

--: Struct_iay = { item1 = Number, item2 = String }
--: Struct_uuuuittayttttbtt = { item1 = Number, item2 = Number, item3 = Number, item4 = Number, item5 = Number, item6 = wire.Integer64, item7 = wire.Integer64, item8 = String, item9 = wire.Integer64, item10 = wire.Integer64, item11 = wire.Integer64, item12 = wire.Integer64, item13 = Boolean, item14 = wire.Integer64, item15 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { LinkNTPServers = Optional(List(String)),
--:     SystemNTPServers = Optional(List(String)),
--:     RuntimeNTPServers = Optional(List(String)),
--:     FallbackNTPServers = Optional(List(String)),
--:     ServerName = Optional(String),
--:     ServerAddress = Optional(Struct_iay),
--:     RootDistanceMaxUSec = Optional(wire.Integer64),
--:     PollIntervalMinUSec = Optional(wire.Integer64),
--:     PollIntervalMaxUSec = Optional(wire.Integer64),
--:     PollIntervalUSec = Optional(wire.Integer64),
--:     NTPMessage = Optional(Struct_uuuuittayttttbtt),
--:     Frequency = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.SiayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay() }
	--: is(struct, Struct_iay)
	return struct
end

function reading.SuuuuittayttttbttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uuuuittayttttbtt)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:u(), item3 = from:u(), item4 = from:u(), item5 = from:i(), item6 = from:t(), item7 = from:t(), item8 = from:ay(), item9 = from:t(), item10 = from:t(), item11 = from:t(), item12 = from:t(), item13 = from:b(), item14 = from:t(), item15 = from:t() }
	--: is(struct, Struct_uuuuittayttttbtt)
	return struct
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.SetRuntimeNTPServers(object, runtime_servers, options, done)
	--: is(object, services.ObjectProxy)
	--: is(runtime_servers, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetRuntimeNTPServers", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, runtime_servers)
	end }, "", calls.read_empty_reply, done)
end

function read.LinkNTPServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LinkNTPServers", "as", reading.as, options, done)
end

function read.SystemNTPServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SystemNTPServers", "as", reading.as, options, done)
end

function read.RuntimeNTPServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RuntimeNTPServers", "as", reading.as, options, done)
end

function read.FallbackNTPServers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FallbackNTPServers", "as", reading.as, options, done)
end

function read.ServerName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServerName", "s", calls.readers.s, options, done)
end

function read.ServerAddress(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_iay), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ServerAddress", "(iay)", reading.SiayE, options, done)
end

function read.RootDistanceMaxUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RootDistanceMaxUSec", "t", calls.readers.t, options, done)
end

function read.PollIntervalMinUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PollIntervalMinUSec", "t", calls.readers.t, options, done)
end

function read.PollIntervalMaxUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PollIntervalMaxUSec", "t", calls.readers.t, options, done)
end

function read.PollIntervalUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PollIntervalUSec", "t", calls.readers.t, options, done)
end

function read.NTPMessage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_uuuuittayttttbtt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NTPMessage", "(uuuuittayttttbtt)", reading.SuuuuittayttttbttE, options, done)
end

function read.Frequency(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Frequency", "x", calls.readers.x, options, done)
end

local ROWS = {
	["LinkNTPServers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LinkNTPServers = reading.as(from)
	end },
	["SystemNTPServers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SystemNTPServers = reading.as(from)
	end },
	["RuntimeNTPServers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RuntimeNTPServers = reading.as(from)
	end },
	["FallbackNTPServers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FallbackNTPServers = reading.as(from)
	end },
	["ServerName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServerName = from:s()
	end },
	["ServerAddress"] = { signature = "(iay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ServerAddress = reading.SiayE(from)
	end },
	["RootDistanceMaxUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RootDistanceMaxUSec = from:t()
	end },
	["PollIntervalMinUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PollIntervalMinUSec = from:t()
	end },
	["PollIntervalMaxUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PollIntervalMaxUSec = from:t()
	end },
	["PollIntervalUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PollIntervalUSec = from:t()
	end },
	["NTPMessage"] = { signature = "(uuuuittayttttbtt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NTPMessage = reading.SuuuuittayttttbttE(from)
	end },
	["Frequency"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Frequency = from:x()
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
		LinkNTPServers = calls.newer(all.LinkNTPServers, old.LinkNTPServers),
		SystemNTPServers = calls.newer(all.SystemNTPServers, old.SystemNTPServers),
		RuntimeNTPServers = calls.newer(all.RuntimeNTPServers, old.RuntimeNTPServers),
		FallbackNTPServers = calls.newer(all.FallbackNTPServers, old.FallbackNTPServers),
		ServerName = calls.newer(all.ServerName, old.ServerName),
		ServerAddress = calls.newer(all.ServerAddress, old.ServerAddress),
		RootDistanceMaxUSec = calls.newer(all.RootDistanceMaxUSec, old.RootDistanceMaxUSec),
		PollIntervalMinUSec = calls.newer(all.PollIntervalMinUSec, old.PollIntervalMinUSec),
		PollIntervalMaxUSec = calls.newer(all.PollIntervalMaxUSec, old.PollIntervalMaxUSec),
		PollIntervalUSec = calls.newer(all.PollIntervalUSec, old.PollIntervalUSec),
		NTPMessage = calls.newer(all.NTPMessage, old.NTPMessage),
		Frequency = calls.newer(all.Frequency, old.Frequency)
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
