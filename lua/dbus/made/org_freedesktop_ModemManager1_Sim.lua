-- org.freedesktop.ModemManager1.Sim, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Sim.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Sim"

--: Struct_su = { item1 = String, item2 = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Active = Optional(Boolean),
--:     SimIdentifier = Optional(String),
--:     Imsi = Optional(String),
--:     Eid = Optional(String),
--:     OperatorIdentifier = Optional(String),
--:     OperatorName = Optional(String),
--:     EmergencyNumbers = Optional(List(String)),
--:     PreferredNetworks = Optional(List(Struct_su)),
--:     Gid1 = Optional(String),
--:     Gid2 = Optional(String),
--:     SimType = Optional(Number),
--:     EsimStatus = Optional(Number),
--:     Removability = Optional(Number) }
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

function reading.SsuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_su)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:u() }
	--: is(struct, Struct_su)
	return struct
end

function reading.aSsuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_su))
	local list = wire.items(from, 8, reading.SsuE)
	--: is(list, List(Struct_su))
	return list
end

function writing.SsuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_su)
	--: returns()
	to:struct()
	to:s(value.item1)
	to:u(value.item2)
end

function writing.aSsuE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_su))
	--: returns()
	wire.write_items(to, 8, value, writing.SsuE)
end

function call.SendPin(object, pin, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pin, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SendPin", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(pin)
	end }, "", calls.read_empty_reply, done)
end

function call.SendPuk(object, puk, pin, options, done)
	--: is(object, services.ObjectProxy)
	--: is(puk, String)
	--: is(pin, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SendPuk", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(puk)
		to:s(pin)
	end }, "", calls.read_empty_reply, done)
end

function call.EnablePin(object, pin, enabled, options, done)
	--: is(object, services.ObjectProxy)
	--: is(pin, String)
	--: is(enabled, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnablePin", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(pin)
		to:b(enabled)
	end }, "", calls.read_empty_reply, done)
end

function call.ChangePin(object, old_pin, new_pin, options, done)
	--: is(object, services.ObjectProxy)
	--: is(old_pin, String)
	--: is(new_pin, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ChangePin", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(old_pin)
		to:s(new_pin)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPreferredNetworks(object, preferred_networks, options, done)
	--: is(object, services.ObjectProxy)
	--: is(preferred_networks, List(Struct_su))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPreferredNetworks", signature = "a(su)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSsuE(to, preferred_networks)
	end }, "", calls.read_empty_reply, done)
end

function read.Active(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Active", "b", calls.readers.b, options, done)
end

function read.SimIdentifier(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SimIdentifier", "s", calls.readers.s, options, done)
end

function read.Imsi(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Imsi", "s", calls.readers.s, options, done)
end

function read.Eid(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Eid", "s", calls.readers.s, options, done)
end

function read.OperatorIdentifier(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatorIdentifier", "s", calls.readers.s, options, done)
end

function read.OperatorName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperatorName", "s", calls.readers.s, options, done)
end

function read.EmergencyNumbers(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EmergencyNumbers", "as", reading.as, options, done)
end

function read.PreferredNetworks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_su)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PreferredNetworks", "a(su)", reading.aSsuE, options, done)
end

function read.Gid1(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Gid1", "ay", calls.readers.ay, options, done)
end

function read.Gid2(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Gid2", "ay", calls.readers.ay, options, done)
end

function read.SimType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SimType", "u", calls.readers.u, options, done)
end

function read.EsimStatus(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "EsimStatus", "u", calls.readers.u, options, done)
end

function read.Removability(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Removability", "u", calls.readers.u, options, done)
end

local ROWS = {
	["Active"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Active = from:b()
	end },
	["SimIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SimIdentifier = from:s()
	end },
	["Imsi"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Imsi = from:s()
	end },
	["Eid"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Eid = from:s()
	end },
	["OperatorIdentifier"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatorIdentifier = from:s()
	end },
	["OperatorName"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperatorName = from:s()
	end },
	["EmergencyNumbers"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EmergencyNumbers = reading.as(from)
	end },
	["PreferredNetworks"] = { signature = "a(su)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PreferredNetworks = reading.aSsuE(from)
	end },
	["Gid1"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Gid1 = from:ay()
	end },
	["Gid2"] = { signature = "ay", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Gid2 = from:ay()
	end },
	["SimType"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SimType = from:u()
	end },
	["EsimStatus"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.EsimStatus = from:u()
	end },
	["Removability"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Removability = from:u()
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
		Active = calls.newer(all.Active, old.Active),
		SimIdentifier = calls.newer(all.SimIdentifier, old.SimIdentifier),
		Imsi = calls.newer(all.Imsi, old.Imsi),
		Eid = calls.newer(all.Eid, old.Eid),
		OperatorIdentifier = calls.newer(all.OperatorIdentifier, old.OperatorIdentifier),
		OperatorName = calls.newer(all.OperatorName, old.OperatorName),
		EmergencyNumbers = calls.newer(all.EmergencyNumbers, old.EmergencyNumbers),
		PreferredNetworks = calls.newer(all.PreferredNetworks, old.PreferredNetworks),
		Gid1 = calls.newer(all.Gid1, old.Gid1),
		Gid2 = calls.newer(all.Gid2, old.Gid2),
		SimType = calls.newer(all.SimType, old.SimType),
		EsimStatus = calls.newer(all.EsimStatus, old.EsimStatus),
		Removability = calls.newer(all.Removability, old.Removability)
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
