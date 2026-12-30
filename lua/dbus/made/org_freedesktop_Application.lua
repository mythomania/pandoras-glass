-- org.freedesktop.Application, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Application.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Application"

local call = {}
local writing = {}

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.av(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(values.Variant))
	--: returns()
	wire.write_items(to, 1, value, values.write_variant)
end

function call.Activate(object, platform_data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Activate", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, platform_data)
	end }, "", calls.read_empty_reply, done)
end

function call.Open(object, uris, platform_data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uris, List(String))
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Open", signature = "asa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, uris)
		writing.aDsvE(to, platform_data)
	end }, "", calls.read_empty_reply, done)
end

function call.ActivateAction(object, action_name, parameter, platform_data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(action_name, String)
	--: is(parameter, List(values.Variant))
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ActivateAction", signature = "sava{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(action_name)
		writing.av(to, parameter)
		writing.aDsvE(to, platform_data)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
