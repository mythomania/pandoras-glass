-- org.freedesktop.Avahi.RecordBrowser, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.Avahi.RecordBrowser.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.Avahi.RecordBrowser"

--: ItemNewSignal = { interface = Number, protocol = Number, name = String, clazz = Number, type_ = Number, rdata = String, flags = Number }
--: ItemRemoveSignal = { interface = Number, protocol = Number, name = String, clazz = Number, type_ = Number, rdata = String, flags = Number }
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

function hear.ItemNew(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(ItemNewSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "ItemNew", "iisqqayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), clazz = from:q(), type_ = from:q(), rdata = from:ay(), flags = from:u() }
		--: is(all, ItemNewSignal)
		return all
	end, heard)
end

function hear.ItemRemove(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(ItemRemoveSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "ItemRemove", "iisqqayu", function(from)
		--: is(from, wire.Reader)
		local all = { interface = from:i(), protocol = from:i(), name = from:s(), clazz = from:q(), type_ = from:q(), rdata = from:ay(), flags = from:u() }
		--: is(all, ItemRemoveSignal)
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

function hear.AllForNow(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "AllForNow", "", calls.nothing, heard)
end

function hear.CacheExhausted(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "CacheExhausted", "", calls.nothing, heard)
end

return { call = call, hear = hear, NAME = NAME }
