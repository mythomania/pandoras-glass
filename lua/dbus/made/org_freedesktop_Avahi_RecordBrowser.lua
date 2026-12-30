-- org.freedesktop.Avahi.RecordBrowser, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Avahi.RecordBrowser.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Avahi.RecordBrowser"

--: ItemNewSignal = { interface = Number, protocol = Number, name = String, clazz = Number, type_ = Number, rdata = String, flags = Number }
--: ItemRemoveSignal = { interface = Number, protocol = Number, name = String, clazz = Number, type_ = Number, rdata = String, flags = Number }
--: FailureSignal = { error = String }

local call = {}
local hear = {}

function call.Free(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Free", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Start(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.ItemNew(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemNew", "iisqqayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), clazz = from:q(), type_ = from:q(), rdata = from:ay(), flags = from:u() }
		--: is(all, ItemNewSignal)
		return all
	end, heard)
end

function hear.ItemRemove(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ItemRemoveSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ItemRemove", "iisqqayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), clazz = from:q(), type_ = from:q(), rdata = from:ay(), flags = from:u() }
		--: is(all, ItemRemoveSignal)
		return all
	end, heard)
end

function hear.Failure(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(FailureSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Failure", "s", function(from)
		--: is(from, wire.Reader)
		local all = { error = from:s() }
		--: is(all, FailureSignal)
		return all
	end, heard)
end

function hear.AllForNow(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "AllForNow", "", calls.read_empty_reply, heard)
end

function hear.CacheExhausted(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "CacheExhausted", "", calls.read_empty_reply, heard)
end

return { call = call, hear = hear, NAME = NAME }
