-- org.freedesktop.Avahi.HostNameResolver, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.Avahi.HostNameResolver.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.Avahi.HostNameResolver"

--: FoundSignal = { interface = Number, protocol = Number, name = String, aprotocol = Number, address = String, flags = Number }
--: FailureSignal = { error = String }

local call = {}
local hear = {}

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
	return calls.hear(object, NAME, "Found", "iisisu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), aprotocol = from:i(), address = from:s(), flags = from:u() }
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
