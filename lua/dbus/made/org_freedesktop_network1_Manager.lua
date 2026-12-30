-- org.freedesktop.network1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.network1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: NamespaceNSID
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.network1.Manager"

--: Struct_iso = { item1 = Number, item2 = String, item3 = String }
--: ListLinksAnswer = { links = List(Struct_iso) }
--: GetLinkByNameAnswer = { ifindex = Number, path = String }
--: GetLinkByIndexAnswer = { name = String, path = String }
--: Struct_iay = { item1 = Number, item2 = String }
--: Struct_iayqs = { item1 = Number, item2 = String, item3 = Number, item4 = String }
--: Struct_sb = { item1 = String, item2 = Boolean }
--: DescribeLinkAnswer = { json = String }
--: DescribeAnswer = { json = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { OperationalState = Optional(String),
--:     CarrierState = Optional(String),
--:     AddressState = Optional(String),
--:     IPv4AddressState = Optional(String),
--:     IPv6AddressState = Optional(String),
--:     OnlineState = Optional(String),
--:     NamespaceId = Optional(wire.Integer64),
--:     NamespaceNSID = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SisoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_iso)
	from:struct()
	local struct = { item1 = from:i(), item2 = from:s(), item3 = from:o() }
	--: is(struct, Struct_iso)
	return struct
end

function reading.aSisoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_iso))
	local list = wire.items(from, 8, reading.SisoE)
	--: is(list, List(Struct_iso))
	return list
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

function call.ListLinks(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListLinksAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListLinks", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(iso)", function(from)
		--: is(from, wire.Reader)
		local all = { links = reading.aSisoE(from) }
		--: is(all, ListLinksAnswer)
		return all
	end, done)
end

function call.GetLinkByName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLinkByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLinkByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "io", function(from)
		--: is(from, wire.Reader)
		local all = { ifindex = from:i(), path = from:o() }
		--: is(all, GetLinkByNameAnswer)
		return all
	end, done)
end

function call.GetLinkByIndex(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLinkByIndexAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLinkByIndex", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "so", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s(), path = from:o() }
		--: is(all, GetLinkByIndexAnswer)
		return all
	end, done)
end

function call.SetLinkNTP(object, ifindex, servers, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(servers, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLinkNTP", signature = "ias", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
		writing.as(to, servers)
	end }, "", calls.read_empty_reply, done)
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

function call.RevertLinkNTP(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertLinkNTP", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.RevertLinkDNS(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevertLinkDNS", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.RenewLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RenewLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.ForceRenewLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ForceRenewLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.ReconfigureLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReconfigureLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "", calls.read_empty_reply, done)
end

function call.Reload(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reload", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.DescribeLink(object, ifindex, options, done)
	--: is(object, services.ObjectProxy)
	--: is(ifindex, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DescribeLinkAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DescribeLink", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(ifindex)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { json = from:s() }
		--: is(all, DescribeLinkAnswer)
		return all
	end, done)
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

function read.NamespaceId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NamespaceId", "t", calls.readers.t, options, done)
end

function read.NamespaceNSID(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NamespaceNSID", "u", calls.readers.u, options, done)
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
	["NamespaceId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NamespaceId = from:t()
	end },
	["NamespaceNSID"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NamespaceNSID = from:u()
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
		NamespaceId = calls.newer(all.NamespaceId, old.NamespaceId),
		NamespaceNSID = calls.newer(all.NamespaceNSID, old.NamespaceNSID)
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
