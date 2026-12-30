-- org.freedesktop.Avahi.EntryGroup, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Avahi.EntryGroup.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Avahi.EntryGroup"

--: GetStateAnswer = { state = Number }
--: IsEmptyAnswer = { empty = Boolean }
--: StateChangedSignal = { state = Number, error = String }

local call = {}
local hear = {}
local writing = {}

function writing.aay(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.ay)
end

function call.Free(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Free", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Commit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Commit", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Reset(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reset", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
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

function call.IsEmpty(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(IsEmptyAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "IsEmpty", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { empty = from:b() }
		--: is(all, IsEmptyAnswer)
		return all
	end, done)
end

function call.AddService(object, interface, protocol, flags, name, type_, domain, host, port, txt, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(flags, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(host, String)
	--: is(port, Number)
	--: is(txt, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddService", signature = "iiussssqaay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:u(flags)
		to:s(name)
		to:s(type_)
		to:s(domain)
		to:s(host)
		to:q(port)
		writing.aay(to, txt)
	end }, "", calls.read_empty_reply, done)
end

function call.AddServiceSubtype(object, interface, protocol, flags, name, type_, domain, subtype, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(flags, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(subtype, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddServiceSubtype", signature = "iiussss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:u(flags)
		to:s(name)
		to:s(type_)
		to:s(domain)
		to:s(subtype)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateServiceTxt(object, interface, protocol, flags, name, type_, domain, txt, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(flags, Number)
	--: is(name, String)
	--: is(type_, String)
	--: is(domain, String)
	--: is(txt, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateServiceTxt", signature = "iiusssaay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:u(flags)
		to:s(name)
		to:s(type_)
		to:s(domain)
		writing.aay(to, txt)
	end }, "", calls.read_empty_reply, done)
end

function call.AddAddress(object, interface, protocol, flags, name, address, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(flags, Number)
	--: is(name, String)
	--: is(address, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddAddress", signature = "iiuss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:u(flags)
		to:s(name)
		to:s(address)
	end }, "", calls.read_empty_reply, done)
end

function call.AddRecord(object, interface, protocol, flags, name, clazz, type_, ttl, rdata, options, done)
	--: is(object, services.ObjectProxy)
	--: is(interface, Number)
	--: is(protocol, Number)
	--: is(flags, Number)
	--: is(name, String)
	--: is(clazz, Number)
	--: is(type_, Number)
	--: is(ttl, Number)
	--: is(rdata, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddRecord", signature = "iiusqquay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:i(interface)
		to:i(protocol)
		to:u(flags)
		to:s(name)
		to:q(clazz)
		to:q(type_)
		to:u(ttl)
		to:ay(rdata)
	end }, "", calls.read_empty_reply, done)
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
