-- ca.desrt.dconf.Writer, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/ca.desrt.dconf.Writer.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "ca.desrt.dconf.Writer"

--: ChangeAnswer = { tag = String }
--: NotifySignal = { prefix = String, changes = List(String), tag = String }

local call = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.Init(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Init", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Change(object, blob, options, done)
	--: is(object, services.ObjectProxy)
	--: is(blob, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ChangeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Change", signature = "ay", timeout_ms = options.timeout_ms, no_start = options.no_start,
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
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(NotifySignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Notify", "sass", function(from)
		--: is(from, wire.Reader)
		local all = { prefix = from:s(), changes = reading.as(from), tag = from:s() }
		--: is(all, NotifySignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
