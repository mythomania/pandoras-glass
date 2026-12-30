-- org.freedesktop.Avahi.ServiceResolver, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.Avahi.ServiceResolver.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.Avahi.ServiceResolver"

--: FoundSignal = { interface = Number, protocol = Number, name = String, type_ = String, domain = String, host = String, aprotocol = Number, address = String, port = Number, txt = List(String), flags = Number }
--: FailureSignal = { error = String }

local call = {}
local hear = {}
local reading = {}

function reading.aay(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.ay)
	--: is(list, List(String))
	return list
end

function call.Free(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Free", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.Start(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Start", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function hear.Found(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(FoundSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "Found", "iissssisqaayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), type_ = from:s(), domain = from:s(), host = from:s(), aprotocol = from:i(), address = from:s(), port = from:q(), txt = reading.aay(from), flags = from:u() }
		--: is(all, FoundSignal)
		return all
	end, heard)
end

function hear.Failure(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(FailureSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "Failure", "s", function(from)
		--: is(from, wire.Reader)
		local all = { error = from:s() }
		--: is(all, FailureSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
