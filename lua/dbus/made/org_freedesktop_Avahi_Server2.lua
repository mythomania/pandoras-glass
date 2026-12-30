-- org.freedesktop.Avahi.Server2, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Avahi.Server2.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Avahi.Server2"

--: GetVersionStringAnswer = { version = String }
--: GetAPIVersionAnswer = { version = Number }
--: GetHostNameAnswer = { name = String }
--: GetHostNameFqdnAnswer = { name = String }
--: GetDomainNameAnswer = { name = String }
--: IsNSSSupportAvailableAnswer = { yes = Boolean }
--: GetStateAnswer = { state = Number }
--: GetLocalServiceCookieAnswer = { cookie = Number }
--: GetAlternativeHostNameAnswer = { name = String }
--: GetAlternativeServiceNameAnswer = { name = String }
--: GetNetworkInterfaceNameByIndexAnswer = { name = String }
--: GetNetworkInterfaceIndexByNameAnswer = { index = Number }
--: ResolveHostNameAnswer = { interface = Number, protocol = Number, name = String, aprotocol = Number, address = String, flags = Number }
--: ResolveAddressAnswer = { interface = Number, protocol = Number, aprotocol = Number, address = String, name = String, flags = Number }
--: ResolveServiceAnswer = { interface = Number, protocol = Number, name = String, type_ = String, domain = String, host = String, aprotocol = Number, address = String, port = Number, txt = List(String), flags = Number }
--: EntryGroupNewAnswer = { path = String }
--: DomainBrowserPrepareAnswer = { path = String }
--: ServiceTypeBrowserPrepareAnswer = { path = String }
--: ServiceBrowserPrepareAnswer = { path = String }
--: ServiceResolverPrepareAnswer = { path = String }
--: HostNameResolverPrepareAnswer = { path = String }
--: AddressResolverPrepareAnswer = { path = String }
--: RecordBrowserPrepareAnswer = { path = String }
--: StateChangedSignal = { state = Number, error = String }

local call = {}
local hear = {}
local reading = {}

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.ay)
	--: is(list, List(String))
	return list
end

function call.GetVersionString(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetVersionStringAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetVersionString", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { version = from:s() }
		--: is(all, GetVersionStringAnswer)
		return all
	end, done)
end

function call.GetAPIVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAPIVersionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAPIVersion", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { version = from:u() }
		--: is(all, GetAPIVersionAnswer)
		return all
	end, done)
end

function call.GetHostName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHostNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostName", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetHostNameAnswer)
		return all
	end, done)
end

function call.SetHostName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetHostName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "", calls.read_empty_reply, done)
end

function call.GetHostNameFqdn(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHostNameFqdnAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostNameFqdn", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetHostNameFqdnAnswer)
		return all
	end, done)
end

function call.GetDomainName(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetDomainNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetDomainName", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetDomainNameAnswer)
		return all
	end, done)
end

function call.IsNSSSupportAvailable(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(IsNSSSupportAvailableAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "IsNSSSupportAvailable", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { yes = from:b() }
		--: is(all, IsNSSSupportAvailableAnswer)
		return all
	end, done)
end

function call.GetState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetStateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetState", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:i() }
		--: is(all, GetStateAnswer)
		return all
	end, done)
end

function call.GetLocalServiceCookie(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetLocalServiceCookieAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetLocalServiceCookie", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { cookie = from:u() }
		--: is(all, GetLocalServiceCookieAnswer)
		return all
	end, done)
end

function call.GetAlternativeHostName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAlternativeHostNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAlternativeHostName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetAlternativeHostNameAnswer)
		return all
	end, done)
end

function call.GetAlternativeServiceName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAlternativeServiceNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAlternativeServiceName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetAlternativeServiceNameAnswer)
		return all
	end, done)
end

function call.GetNetworkInterfaceNameByIndex(object, index, options, done)
	--: is(object, services.ObjectProxy)
	--: is(index, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetNetworkInterfaceNameByIndexAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetNetworkInterfaceNameByIndex", signature = "i", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(index)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { name = from:s() }
		--: is(all, GetNetworkInterfaceNameByIndexAnswer)
		return all
	end, done)
end

function call.GetNetworkInterfaceIndexByName(object, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetNetworkInterfaceIndexByNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetNetworkInterfaceIndexByName", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(name)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { index = from:i() }
		--: is(all, GetNetworkInterfaceIndexByNameAnswer)
		return all
	end, done)
end

function call.ResolveHostName(object, interface, protocol, name, aprotocol, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(name, String)
	--: is(aprotocol, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveHostNameAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveHostName", signature = "iisiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(name)
		to:i(aprotocol)
		to:u(flags)
	end }, "iisisu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), aprotocol = from:i(), address = from:s(), flags = from:u() }
		--: is(all, ResolveHostNameAnswer)
		return all
	end, done)
end

function call.ResolveAddress(object, interface, protocol, address, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(address, String)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveAddressAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveAddress", signature = "iisu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(address)
		to:u(flags)
	end }, "iiissu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), aprotocol = from:i(), address = from:s(), name = from:s(), flags = from:u() }
		--: is(all, ResolveAddressAnswer)
		return all
	end, done)
end

function call.ResolveService(object, interface, protocol, name, type_, domain, aprotocol, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(aprotocol, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ResolveServiceAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResolveService", signature = "iisssiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(name)
		to:s(type_)
		to:s(domain)
		to:i(aprotocol)
		to:u(flags)
	end }, "iissssisqaayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), type_ = from:s(), domain = from:s(), host = from:s(), aprotocol = from:i(), address = from:s(), port = from:q(), txt = reading.aay(from), flags = from:u() }
		--: is(all, ResolveServiceAnswer)
		return all
	end, done)
end

function call.EntryGroupNew(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EntryGroupNewAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EntryGroupNew", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, EntryGroupNewAnswer)
		return all
	end, done)
end

function call.DomainBrowserPrepare(object, interface, protocol, domain, btype, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(domain, String)
	--: is(btype, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DomainBrowserPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DomainBrowserPrepare", signature = "iisiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(domain)
		to:i(btype)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, DomainBrowserPrepareAnswer)
		return all
	end, done)
end

function call.ServiceTypeBrowserPrepare(object, interface, protocol, domain, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(domain, String)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ServiceTypeBrowserPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ServiceTypeBrowserPrepare", signature = "iisu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(domain)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, ServiceTypeBrowserPrepareAnswer)
		return all
	end, done)
end

function call.ServiceBrowserPrepare(object, interface, protocol, type_, domain, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(type_, String)
	--: is(domain, String)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ServiceBrowserPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ServiceBrowserPrepare", signature = "iissu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(type_)
		to:s(domain)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, ServiceBrowserPrepareAnswer)
		return all
	end, done)
end

function call.ServiceResolverPrepare(object, interface, protocol, name, type_, domain, aprotocol, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(aprotocol, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ServiceResolverPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ServiceResolverPrepare", signature = "iisssiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(name)
		to:s(type_)
		to:s(domain)
		to:i(aprotocol)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, ServiceResolverPrepareAnswer)
		return all
	end, done)
end

function call.HostNameResolverPrepare(object, interface, protocol, name, aprotocol, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(name, String)
	--: is(aprotocol, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(HostNameResolverPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "HostNameResolverPrepare", signature = "iisiu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(name)
		to:i(aprotocol)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, HostNameResolverPrepareAnswer)
		return all
	end, done)
end

function call.AddressResolverPrepare(object, interface, protocol, address, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(address, String)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddressResolverPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddressResolverPrepare", signature = "iisu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(address)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, AddressResolverPrepareAnswer)
		return all
	end, done)
end

function call.RecordBrowserPrepare(object, interface, protocol, name, clazz, type_, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(name, String)
	--: is(clazz, Number)
	--: is(type_, Number)
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RecordBrowserPrepareAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RecordBrowserPrepare", signature = "iisqqu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:s(name)
		to:q(clazz)
		to:q(type_)
		to:u(flags)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, RecordBrowserPrepareAnswer)
		return all
	end, done)
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "is", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:i(), error = from:s() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
