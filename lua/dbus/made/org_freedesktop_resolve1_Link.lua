-- org.freedesktop.resolve1.Link, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.resolve1.Link.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: ScopesMask DNS DNSEx CurrentDNSServer CurrentDNSServerEx Domains DefaultRoute LLMNR MulticastDNS DNSOverTLS DNSSEC DNSSECNegativeTrustAnchors DNSSECSupported
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.resolve1.Link"

--: Struct_iay = { item1 = Number, item2 = String }
--: Struct_iayqs = { item1 = Number, item2 = String, item3 = Number, item4 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { ScopesMask = Optional(wire.Integer64),
--:     DNS = Optional(List(Struct_iay)),
--:     DNSEx = Optional(List(Struct_iayqs)),
--:     CurrentDNSServer = Optional(Struct_iay),
--:     CurrentDNSServerEx = Optional(Struct_iayqs),
--:     Domains = Optional(List(Struct_sb)),
--:     DefaultRoute = Optional(Boolean),
--:     LLMNR = Optional(String),
--:     MulticastDNS = Optional(String),
--:     DNSOverTLS = Optional(String),
--:     DNSSEC = Optional(String),
--:     DNSSECNegativeTrustAnchors = Optional(List(String)),
--:     DNSSECSupported = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SiayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay() }
	--: is(struct, Struct_iay)
	return struct
end

function reading.aSiayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iay))
	local list = wire.items(from, 8, reading.SiayE)
	--: is(list, List(Struct_iay))
	return list
end

function reading.SiayqsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iayqs)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:ay(), item3 = from:q(), item4 = from:s() }
	--: is(struct, Struct_iayqs)
	return struct
end

function reading.aSiayqsE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iayqs))
	local list = wire.items(from, 8, reading.SiayqsE)
	--: is(list, List(Struct_iayqs))
	return list
end

function reading.SsbE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sb)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:b() }
	--: is(struct, Struct_sb)
	return struct
end

function reading.aSsbE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sb))
	local list = wire.items(from, 8, reading.SsbE)
	--: is(list, List(Struct_sb))
	return list
end

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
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

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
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

function call.Revert(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Revert", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.ScopesMask(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ScopesMask", "t", calls.readers.t, options, done)
end

function read.DNS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNS", "a(iay)", reading.aSiayE, options, done)
end

function read.DNSEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iayqs)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSEx", "a(iayqs)", reading.aSiayqsE, options, done)
end

function read.CurrentDNSServer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_iay), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentDNSServer", "(iay)", reading.SiayE, options, done)
end

function read.CurrentDNSServerEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_iayqs), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentDNSServerEx", "(iayqs)", reading.SiayqsE, options, done)
end

function read.Domains(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_sb)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Domains", "a(sb)", reading.aSsbE, options, done)
end

function read.DefaultRoute(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DefaultRoute", "b", calls.readers.b, options, done)
end

function read.LLMNR(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LLMNR", "s", calls.readers.s, options, done)
end

function read.MulticastDNS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MulticastDNS", "s", calls.readers.s, options, done)
end

function read.DNSOverTLS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSOverTLS", "s", calls.readers.s, options, done)
end

function read.DNSSEC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSEC", "s", calls.readers.s, options, done)
end

function read.DNSSECNegativeTrustAnchors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSECNegativeTrustAnchors", "as", reading.as, options, done)
end

function read.DNSSECSupported(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSECSupported", "b", calls.readers.b, options, done)
end

local ROWS = {
	["ScopesMask"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ScopesMask = from:t()
	end },
	["DNS"] = { signature = "a(iay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNS = reading.aSiayE(from)
	end },
	["DNSEx"] = { signature = "a(iayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSEx = reading.aSiayqsE(from)
	end },
	["CurrentDNSServer"] = { signature = "(iay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentDNSServer = reading.SiayE(from)
	end },
	["CurrentDNSServerEx"] = { signature = "(iayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentDNSServerEx = reading.SiayqsE(from)
	end },
	["Domains"] = { signature = "a(sb)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Domains = reading.aSsbE(from)
	end },
	["DefaultRoute"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DefaultRoute = from:b()
	end },
	["LLMNR"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LLMNR = from:s()
	end },
	["MulticastDNS"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MulticastDNS = from:s()
	end },
	["DNSOverTLS"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSOverTLS = from:s()
	end },
	["DNSSEC"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSEC = from:s()
	end },
	["DNSSECNegativeTrustAnchors"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSECNegativeTrustAnchors = reading.as(from)
	end },
	["DNSSECSupported"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSECSupported = from:b()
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
		ScopesMask = calls.newer(all.ScopesMask, old.ScopesMask),
		DNS = calls.newer(all.DNS, old.DNS),
		DNSEx = calls.newer(all.DNSEx, old.DNSEx),
		CurrentDNSServer = calls.newer(all.CurrentDNSServer, old.CurrentDNSServer),
		CurrentDNSServerEx = calls.newer(all.CurrentDNSServerEx, old.CurrentDNSServerEx),
		Domains = calls.newer(all.Domains, old.Domains),
		DefaultRoute = calls.newer(all.DefaultRoute, old.DefaultRoute),
		LLMNR = calls.newer(all.LLMNR, old.LLMNR),
		MulticastDNS = calls.newer(all.MulticastDNS, old.MulticastDNS),
		DNSOverTLS = calls.newer(all.DNSOverTLS, old.DNSOverTLS),
		DNSSEC = calls.newer(all.DNSSEC, old.DNSSEC),
		DNSSECNegativeTrustAnchors = calls.newer(all.DNSSECNegativeTrustAnchors, old.DNSSECNegativeTrustAnchors),
		DNSSECSupported = calls.newer(all.DNSSECSupported, old.DNSSECSupported)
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
