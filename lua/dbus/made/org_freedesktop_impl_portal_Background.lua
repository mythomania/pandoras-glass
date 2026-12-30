-- org.freedesktop.impl.portal.Background, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Background.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Background"

--: GetAppStateAnswer = { apps = Map(String, values.Variant) }
--: NotifyBackgroundAnswer = { response = Number, results = Map(String, values.Variant) }
--: EnableAutostartAnswer = { result = Boolean }

local call = {}
local hear = {}
local reading = {}
local writing = {}

function reading.aDsvE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, values.Variant))
	local map = wire.map(from, calls.readers.s, values.read_variant)
	--: is(map, Map(String, values.Variant))
	return map
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetAppState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAppStateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAppState", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { apps = reading.aDsvE(from) }
		--: is(all, GetAppStateAnswer)
		return all
	end, done)
end

function call.NotifyBackground(object, handle, app_id, name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(NotifyBackgroundAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NotifyBackground", signature = "oss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(name)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, NotifyBackgroundAnswer)
		return all
	end, done)
end

function call.EnableAutostart(object, app_id, enable, commandline, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(app_id, String)
	--: is(enable, Boolean)
	--: is(commandline, List(String))
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(EnableAutostartAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnableAutostart", signature = "sbasu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(app_id)
		to:b(enable)
		writing.as(to, commandline)
		to:u(flags)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { result = from:b() }
		--: is(all, EnableAutostartAnswer)
		return all
	end, done)
end

function hear.RunningApplicationsChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "RunningApplicationsChanged", "", calls.read_empty_reply, heard)
end

return { call = call, hear = hear, NAME = NAME }
