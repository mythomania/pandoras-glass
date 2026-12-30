-- org.freedesktop.network1.Link, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.network1.Link.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: BitRates
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.network1.Link"

--: Struct_iay = { item1 = Number, item2 = String }
--: Struct_iayqs = { item1 = Number, item2 = String, item3 = Number, item4 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
--: DescribeAnswer = { json = String }
--: Struct_tt = { item1 = wire.Integer64, item2 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { OperationalState = Optional(String),
--:     CarrierState = Optional(String),
--:     AddressState = Optional(String),
--:     IPv4AddressState = Optional(String),
--:     IPv6AddressState = Optional(String),
--:     OnlineState = Optional(String),
--:     AdministrativeState = Optional(String),
--:     BitRates = Optional(Struct_tt) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t() }
	--: is(struct, Struct_tt)
	return struct
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.SiayE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_iay)
	--: returns()
	to:struct()
	to:i(value.item1)
	to:ay(value.item2)
end

function writing.aSiayE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_iay))
	--: returns()
	wire.write_items(to, 8, value, writing.SiayE)
end

function writing.SiayqsE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_iayqs)
	--: returns()
	to:struct()
	to:i(value.item1)
	to:ay(value.item2)
	to:q(value.item3)
	to:s(value.item4)
end

function writing.aSiayqsE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_iayqs))
	--: returns()
	wire.write_items(to, 8, value, writing.SiayqsE)
end

function writing.SsbE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Struct_sb)
	--: returns()
	to:struct()
	to:s(value.item1)
	to:b(value.item2)
end

function writing.aSsbE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Struct_sb))
	--: returns()
	wire.write_items(to, 8, value, writing.SsbE)
end

function call.SetNTP(object, servers, options, done)
	--: is(object, services.ObjectProxy)
	--: is(servers, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetNTP", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, servers)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDNS(object, addresses, options, done)
	--: is(object, services.ObjectProxy)
	--: is(addresses, List(Struct_iay))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDNS", signature = "a(iay)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSiayE(to, addresses)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDNSEx(object, addresses, options, done)
	--: is(object, services.ObjectProxy)
	--: is(addresses, List(Struct_iayqs))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDNSEx", signature = "a(iayqs)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSiayqsE(to, addresses)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDomains(object, domains, options, done)
	--: is(object, services.ObjectProxy)
	--: is(domains, List(Struct_sb))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDomains", signature = "a(sb)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aSsbE(to, domains)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDefaultRoute(object, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDefaultRoute", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLLMNR(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLLMNR", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetMulticastDNS(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetMulticastDNS", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDNSOverTLS(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDNSOverTLS", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDNSSEC(object, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDNSSEC", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetDNSSECNegativeTrustAnchors(object, names, options, done)
	--: is(object, services.ObjectProxy)
	--: is(names, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetDNSSECNegativeTrustAnchors", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, names)
	end }, "", calls.read_empty_reply, done)
end

function call.RevertNTP(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertNTP", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.RevertDNS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertDNS", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Renew(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Renew", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.ForceRenew(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ForceRenew", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Reconfigure(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reconfigure", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Describe(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DescribeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Describe", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { json = from:s() }
		--: is(all, DescribeAnswer)
		return all
	end, done)
end

function read.OperationalState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OperationalState", "s", calls.readers.s, options, done)
end

function read.CarrierState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CarrierState", "s", calls.readers.s, options, done)
end

function read.AddressState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AddressState", "s", calls.readers.s, options, done)
end

function read.IPv4AddressState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPv4AddressState", "s", calls.readers.s, options, done)
end

function read.IPv6AddressState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IPv6AddressState", "s", calls.readers.s, options, done)
end

function read.OnlineState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "OnlineState", "s", calls.readers.s, options, done)
end

function read.AdministrativeState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "AdministrativeState", "s", calls.readers.s, options, done)
end

function read.BitRates(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "BitRates", "(tt)", reading.SttE, options, done)
end

local ROWS = {
	["OperationalState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OperationalState = from:s()
	end },
	["CarrierState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CarrierState = from:s()
	end },
	["AddressState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AddressState = from:s()
	end },
	["IPv4AddressState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPv4AddressState = from:s()
	end },
	["IPv6AddressState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IPv6AddressState = from:s()
	end },
	["OnlineState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.OnlineState = from:s()
	end },
	["AdministrativeState"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.AdministrativeState = from:s()
	end },
	["BitRates"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.BitRates = reading.SttE(from)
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
		OperationalState = calls.newer(all.OperationalState, old.OperationalState),
		CarrierState = calls.newer(all.CarrierState, old.CarrierState),
		AddressState = calls.newer(all.AddressState, old.AddressState),
		IPv4AddressState = calls.newer(all.IPv4AddressState, old.IPv4AddressState),
		IPv6AddressState = calls.newer(all.IPv6AddressState, old.IPv6AddressState),
		OnlineState = calls.newer(all.OnlineState, old.OnlineState),
		AdministrativeState = calls.newer(all.AdministrativeState, old.AdministrativeState),
		BitRates = calls.newer(all.BitRates, old.BitRates)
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
