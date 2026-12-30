-- ca.desrt.dconf.Writer, made by lua/dbus/from_descriptions/write.lua from data/dbus/ca.desrt.dconf.Writer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "ca.desrt.dconf.Writer"

--: ChangeAnswer = { tag = String }
--: NotifySignal = { prefix = String, changes = List(String), tag = String }

local call = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.reading.s)
	--: is(list, List(String))
	return list
end

function call.Init(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Init", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

function call.Change(object, blob, options, done)
	--: is(object, services.Object)
	--: is(blob, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(ChangeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Change", signature = "ay", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(blob)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { tag = from:s() }
		--: is(all, ChangeAnswer)
		return all
	end, done)
end

function hear.Notify(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(NotifySignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "Notify", "sass", function(from)
		--: is(from, wire.Reader)
		local all = { prefix = from:s(), changes = reading.as(from), tag = from:s() }
		--: is(all, NotifySignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
