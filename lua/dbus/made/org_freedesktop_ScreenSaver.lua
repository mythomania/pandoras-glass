-- org.freedesktop.ScreenSaver, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ScreenSaver.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ScreenSaver"

--: GetActiveAnswer = { item1 = Boolean }
--: InhibitAnswer = { item1 = Number }
--: ActiveChangedSignal = { item1 = Boolean }

local call = {}
local hear = {}

function call.GetActive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetActiveAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetActive", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, GetActiveAnswer)
		return all
	end, done)
end

function call.Inhibit(object, item1, item2, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, String)
	--: is(item2, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InhibitAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Inhibit", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(item1)
		to:s(item2)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:u() }
		--: is(all, InhibitAnswer)
		return all
	end, done)
end

function call.UnInhibit(object, item1, options, done)
	--: is(object, services.ObjectProxy)
	--: is(item1, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnInhibit", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(item1)
	end }, "", calls.read_empty_reply, done)
end

function hear.ActiveChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ActiveChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ActiveChanged", "b", function(from)
		--: is(from, wire.Reader)
		local all = { item1 = from:b() }
		--: is(all, ActiveChangedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
