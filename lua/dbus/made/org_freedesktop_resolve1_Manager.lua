-- org.freedesktop.resolve1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.resolve1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: LLMNR MulticastDNS DNSOverTLS Domains TransactionStatistics CacheStatistics DNSSEC DNSSECStatistics DNSSECSupported DNSSECNegativeTrustAnchors DNSStubListener ResolvConfMode
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.resolve1.Manager"

--: Struct_iiay = { item1 = Number, item2 = Number, item3 = String }
--: ResolveHostnameAnswer = { addresses = List(Struct_iiay), canonical = String, flags = wire.Integer64 }
--: Struct_is = { item1 = Number, item2 = String }
--: ResolveAddressAnswer = { names = List(Struct_is), flags = wire.Integer64 }
--: Struct_iqqay = { item1 = Number, item2 = Number, item3 = Number, item4 = String }
--: ResolveRecordAnswer = { records = List(Struct_iqqay), flags = wire.Integer64 }
--: Struct_qqqsaSiiayEs = { item1 = Number, item2 = Number, item3 = Number, item4 = String, item5 = List(Struct_iiay), item6 = String }
--: ResolveServiceAnswer = { srv_data = List(Struct_qqqsaSiiayEs), txt_data = List(String), canonical_name = String, canonical_type = String, canonical_domain = String, flags = wire.Integer64 }
--: GetLinkAnswer = { path = String }
--: Struct_iay = { item1 = Number, item2 = String }
--: Struct_iayqs = { item1 = Number, item2 = String, item3 = Number, item4 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
--: RegisterServiceAnswer = { service_path = String }
--: GetDelegateAnswer = { path = String }
--: Struct_so = { item1 = String, item2 = String }
--: ListDelegatesAnswer = { delegates = List(Struct_so) }
--: Struct_iiayqs = { item1 = Number, item2 = Number, item3 = String, item4 = Number, item5 = String }
--: Struct_isb = { item1 = Number, item2 = String, item3 = Boolean }
--: Struct_tt = { item1 = wire.Integer64, item2 = wire.Integer64 }
--: Struct_ttt = { item1 = wire.Integer64, item2 = wire.Integer64, item3 = wire.Integer64 }
--: Struct_tttt = { item1 = wire.Integer64, item2 = wire.Integer64, item3 = wire.Integer64, item4 = wire.Integer64 }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { LLMNRHostname = Optional(String),
--:     LLMNR = Optional(String),
--:     MulticastDNS = Optional(String),
--:     DNSOverTLS = Optional(String),
--:     DNS = Optional(List(Struct_iiay)),
--:     DNSEx = Optional(List(Struct_iiayqs)),
--:     FallbackDNS = Optional(List(Struct_iiay)),
--:     FallbackDNSEx = Optional(List(Struct_iiayqs)),
--:     CurrentDNSServer = Optional(Struct_iiay),
--:     CurrentDNSServerEx = Optional(Struct_iiayqs),
--:     Domains = Optional(List(Struct_isb)),
--:     TransactionStatistics = Optional(Struct_tt),
--:     CacheStatistics = Optional(Struct_ttt),
--:     DNSSEC = Optional(String),
--:     DNSSECStatistics = Optional(Struct_tttt),
--:     DNSSECSupported = Optional(Boolean),
--:     DNSSECNegativeTrustAnchors = Optional(List(String)),
--:     DNSStubListener = Optional(String),
--:     ResolvConfMode = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SiiayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:ay() }
	--: is(struct, Struct_iiay)
	return struct
end

function reading.aSiiayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiay))
	local list = wire.items(from, 8, reading.SiiayE)
	--: is(list, List(Struct_iiay))
	return list
end

function reading.SisE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_is)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:s() }
	--: is(struct, Struct_is)
	return struct
end

function reading.aSisE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_is))
	local list = wire.items(from, 8, reading.SisE)
	--: is(list, List(Struct_is))
	return list
end

function reading.SiqqayE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iqqay)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:q(), item3 = from:q(), item4 = from:ay() }
	--: is(struct, Struct_iqqay)
	return struct
end

function reading.aSiqqayE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iqqay))
	local list = wire.items(from, 8, reading.SiqqayE)
	--: is(list, List(Struct_iqqay))
	return list
end

function reading.SqqqsaSiiayEsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_qqqsaSiiayEs)
	from:struct()
	local struct = { item1 = from:q(), item2 = from:q(), item3 = from:q(), item4 = from:s(), item5 = reading.aSiiayE(from), item6 = from:s() }
	--: is(struct, Struct_qqqsaSiiayEs)
	return struct
end

function reading.aSqqqsaSiiayEsE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_qqqsaSiiayEs))
	local list = wire.items(from, 8, reading.SqqqsaSiiayEsE)
	--: is(list, List(Struct_qqqsaSiiayEs))
	return list
end

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.ay)
	--: is(list, List(String))
	return list
end

function reading.SsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_so)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:o() }
	--: is(struct, Struct_so)
	return struct
end

function reading.aSsoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_so))
	local list = wire.items(from, 8, reading.SsoE)
	--: is(list, List(Struct_so))
	return list
end

function reading.SiiayqsE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iiayqs)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:i(), item3 = from:ay(), item4 = from:q(), item5 = from:s() }
	--: is(struct, Struct_iiayqs)
	return struct
end

function reading.aSiiayqsE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iiayqs))
	local list = wire.items(from, 8, reading.SiiayqsE)
	--: is(list, List(Struct_iiayqs))
	return list
end

function reading.SisbE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_isb)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:s(), item3 = from:b() }
	--: is(struct, Struct_isb)
	return struct
end

function reading.aSisbE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_isb))
	local list = wire.items(from, 8, reading.SisbE)
	--: is(list, List(Struct_isb))
	return list
end

function reading.SttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t() }
	--: is(struct, Struct_tt)
	return struct
end

function reading.StttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ttt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t(), item3 = from:t() }
	--: is(struct, Struct_ttt)
	return struct
end

function reading.SttttE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_tttt)
	from:struct()
	local struct = { item1 = from:t(), item2 = from:t(), item3 = from:t(), item4 = from:t() }
	--: is(struct, Struct_tttt)
	return struct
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

function writing.aDsayE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, String))
	--: returns()
	wire.write_map(to, value, calls.writing.s, calls.writing.ay)
end

function writing.aaDsayE(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(Map(String, String)))
	--: returns()
	wire.write_items(to, 4, value, writing.aDsayE)
end

function call.ResolveHostname(object, ifindex, name, family, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(name, String)
	--: is(family, Number)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveHostnameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveHostname", signature = "isit", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(name)
		to:i(family)
		to:t(flags)
	end }, "a(iiay)st", function(from)
		--: is(from, wire.Reader)
		local all = { addresses = reading.aSiiayE(from), canonical = from:s(), flags = from:t() }
		--: is(all, ResolveHostnameAnswer)
		return all
	end, done)
end

function call.ResolveAddress(object, ifindex, family, address, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(family, Number)
	--: is(address, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveAddressAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveAddress", signature = "iiayt", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:i(family)
		to:ay(address)
		to:t(flags)
	end }, "a(is)t", function(from)
		--: is(from, wire.Reader)
		local all = { names = reading.aSisE(from), flags = from:t() }
		--: is(all, ResolveAddressAnswer)
		return all
	end, done)
end

function call.ResolveRecord(object, ifindex, name, class, type_, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(name, String)
	--: is(class, Number)
	--: is(type_, Number)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveRecordAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveRecord", signature = "isqqt", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(name)
		to:q(class)
		to:q(type_)
		to:t(flags)
	end }, "a(iqqay)t", function(from)
		--: is(from, wire.Reader)
		local all = { records = reading.aSiqqayE(from), flags = from:t() }
		--: is(all, ResolveRecordAnswer)
		return all
	end, done)
end

function call.ResolveService(object, ifindex, name, type_, domain, family, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(family, Number)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveServiceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveService", signature = "isssit", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(name)
		to:s(type_)
		to:s(domain)
		to:i(family)
		to:t(flags)
	end }, "a(qqqsa(iiay)s)aayssst", function(from)
		--: is(from, wire.Reader)
		local all = { srv_data = reading.aSqqqsaSiiayEsE(from), txt_data = reading.aay(from), canonical_name = from:s(), canonical_type = from:s(), canonical_domain = from:s(), flags = from:t() }
		--: is(all, ResolveServiceAnswer)
		return all
	end, done)
end

function call.GetLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLinkAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, GetLinkAnswer)
		return all
	end, done)
end

function call.SetLinkDNS(object, ifindex, addresses, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(addresses, List(Struct_iay))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDNS", signature = "ia(iay)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		writing.aSiayE(to, addresses)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDNSEx(object, ifindex, addresses, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(addresses, List(Struct_iayqs))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDNSEx", signature = "ia(iayqs)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		writing.aSiayqsE(to, addresses)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDomains(object, ifindex, domains, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(domains, List(Struct_sb))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDomains", signature = "ia(sb)", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		writing.aSsbE(to, domains)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDefaultRoute(object, ifindex, enable, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(enable, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDefaultRoute", signature = "ib", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:b(enable)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkLLMNR(object, ifindex, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkLLMNR", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkMulticastDNS(object, ifindex, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkMulticastDNS", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDNSOverTLS(object, ifindex, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDNSOverTLS", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDNSSEC(object, ifindex, mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDNSSEC", signature = "is", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		to:s(mode)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLinkDNSSECNegativeTrustAnchors(object, ifindex, names, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(names, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkDNSSECNegativeTrustAnchors", signature = "ias", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		writing.as(to, names)
	end }, "", calls.read_empty_reply, done)
end

function call.RevertLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.RegisterService(object, id, name_template, type_, service_port, service_priority, service_weight, txt_datas, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(name_template, String)
	--: is(type_, String)
	--: is(service_port, Number)
	--: is(service_priority, Number)
	--: is(service_weight, Number)
	--: is(txt_datas, List(Map(String, String)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RegisterServiceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterService", signature = "sssqqqaa{say}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
		to:s(name_template)
		to:s(type_)
		to:q(service_port)
		to:q(service_priority)
		to:q(service_weight)
		writing.aaDsayE(to, txt_datas)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { service_path = from:o() }
		--: is(all, RegisterServiceAnswer)
		return all
	end, done)
end

function call.UnregisterService(object, service_path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(service_path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterService", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(service_path)
	end }, "", calls.read_empty_reply, done)
end

function call.ResetStatistics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetStatistics", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.FlushCaches(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "FlushCaches", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.ResetServerFeatures(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetServerFeatures", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.GetDelegate(object, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDelegateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDelegate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(id)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, GetDelegateAnswer)
		return all
	end, done)
end

function call.ListDelegates(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListDelegatesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListDelegates", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(so)", function(from)
		--: is(from, wire.Reader)
		local all = { delegates = reading.aSsoE(from) }
		--: is(all, ListDelegatesAnswer)
		return all
	end, done)
end

function read.LLMNRHostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LLMNRHostname", "s", calls.readers.s, options, done)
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

function read.DNS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNS", "a(iiay)", reading.aSiiayE, options, done)
end

function read.DNSEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiayqs)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSEx", "a(iiayqs)", reading.aSiiayqsE, options, done)
end

function read.FallbackDNS(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiay)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FallbackDNS", "a(iiay)", reading.aSiiayE, options, done)
end

function read.FallbackDNSEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_iiayqs)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "FallbackDNSEx", "a(iiayqs)", reading.aSiiayqsE, options, done)
end

function read.CurrentDNSServer(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_iiay), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentDNSServer", "(iiay)", reading.SiiayE, options, done)
end

function read.CurrentDNSServerEx(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_iiayqs), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CurrentDNSServerEx", "(iiayqs)", reading.SiiayqsE, options, done)
end

function read.Domains(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_isb)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Domains", "a(isb)", reading.aSisbE, options, done)
end

function read.TransactionStatistics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TransactionStatistics", "(tt)", reading.SttE, options, done)
end

function read.CacheStatistics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_ttt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CacheStatistics", "(ttt)", reading.StttE, options, done)
end

function read.DNSSEC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSEC", "s", calls.readers.s, options, done)
end

function read.DNSSECStatistics(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Struct_tttt), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSECStatistics", "(tttt)", reading.SttttE, options, done)
end

function read.DNSSECSupported(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSECSupported", "b", calls.readers.b, options, done)
end

function read.DNSSECNegativeTrustAnchors(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSSECNegativeTrustAnchors", "as", reading.as, options, done)
end

function read.DNSStubListener(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "DNSStubListener", "s", calls.readers.s, options, done)
end

function read.ResolvConfMode(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ResolvConfMode", "s", calls.readers.s, options, done)
end

local ROWS = {
	["LLMNRHostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LLMNRHostname = from:s()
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
	["DNS"] = { signature = "a(iiay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNS = reading.aSiiayE(from)
	end },
	["DNSEx"] = { signature = "a(iiayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSEx = reading.aSiiayqsE(from)
	end },
	["FallbackDNS"] = { signature = "a(iiay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FallbackDNS = reading.aSiiayE(from)
	end },
	["FallbackDNSEx"] = { signature = "a(iiayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.FallbackDNSEx = reading.aSiiayqsE(from)
	end },
	["CurrentDNSServer"] = { signature = "(iiay)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentDNSServer = reading.SiiayE(from)
	end },
	["CurrentDNSServerEx"] = { signature = "(iiayqs)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CurrentDNSServerEx = reading.SiiayqsE(from)
	end },
	["Domains"] = { signature = "a(isb)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Domains = reading.aSisbE(from)
	end },
	["TransactionStatistics"] = { signature = "(tt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TransactionStatistics = reading.SttE(from)
	end },
	["CacheStatistics"] = { signature = "(ttt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CacheStatistics = reading.StttE(from)
	end },
	["DNSSEC"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSEC = from:s()
	end },
	["DNSSECStatistics"] = { signature = "(tttt)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSECStatistics = reading.SttttE(from)
	end },
	["DNSSECSupported"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSECSupported = from:b()
	end },
	["DNSSECNegativeTrustAnchors"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSSECNegativeTrustAnchors = reading.as(from)
	end },
	["DNSStubListener"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.DNSStubListener = from:s()
	end },
	["ResolvConfMode"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ResolvConfMode = from:s()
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
		LLMNRHostname = calls.newer(all.LLMNRHostname, old.LLMNRHostname),
		LLMNR = calls.newer(all.LLMNR, old.LLMNR),
		MulticastDNS = calls.newer(all.MulticastDNS, old.MulticastDNS),
		DNSOverTLS = calls.newer(all.DNSOverTLS, old.DNSOverTLS),
		DNS = calls.newer(all.DNS, old.DNS),
		DNSEx = calls.newer(all.DNSEx, old.DNSEx),
		FallbackDNS = calls.newer(all.FallbackDNS, old.FallbackDNS),
		FallbackDNSEx = calls.newer(all.FallbackDNSEx, old.FallbackDNSEx),
		CurrentDNSServer = calls.newer(all.CurrentDNSServer, old.CurrentDNSServer),
		CurrentDNSServerEx = calls.newer(all.CurrentDNSServerEx, old.CurrentDNSServerEx),
		Domains = calls.newer(all.Domains, old.Domains),
		TransactionStatistics = calls.newer(all.TransactionStatistics, old.TransactionStatistics),
		CacheStatistics = calls.newer(all.CacheStatistics, old.CacheStatistics),
		DNSSEC = calls.newer(all.DNSSEC, old.DNSSEC),
		DNSSECStatistics = calls.newer(all.DNSSECStatistics, old.DNSSECStatistics),
		DNSSECSupported = calls.newer(all.DNSSECSupported, old.DNSSECSupported),
		DNSSECNegativeTrustAnchors = calls.newer(all.DNSSECNegativeTrustAnchors, old.DNSSECNegativeTrustAnchors),
		DNSStubListener = calls.newer(all.DNSStubListener, old.DNSStubListener),
		ResolvConfMode = calls.newer(all.ResolvConfMode, old.ResolvConfMode)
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
