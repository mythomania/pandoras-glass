-- org.freedesktop.impl.portal.Inhibit, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Inhibit.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Inhibit"

--: CreateMonitorAnswer = { response = Number }
--: StateChangedSignal = { session_handle = String, state = Map(String, values.Variant) }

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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.Inhibit(object, handle, app_id, window, flags, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(window, String)
	--: is(flags, Number)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Inhibit", signature = "ossua{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(window)
		to:u(flags)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function call.CreateMonitor(object, handle, session_handle, app_id, window, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(session_handle, String)
	--: is(app_id, String)
	--: is(window, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CreateMonitorAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CreateMonitor", signature = "ooss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:o(session_handle)
		to:s(app_id)
		to:s(window)
	end }, "u", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u() }
		--: is(all, CreateMonitorAnswer)
		return all
	end, done)
end

function call.QueryEndResponse(object, session_handle, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_handle, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "QueryEndResponse", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(session_handle)
	end }, "", calls.read_empty_reply, done)
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { session_handle = from:o(), state = reading.aDsvE(from) }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
