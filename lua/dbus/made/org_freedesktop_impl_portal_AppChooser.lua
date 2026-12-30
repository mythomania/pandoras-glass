-- org.freedesktop.impl.portal.AppChooser, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.AppChooser.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.AppChooser"

--: ChooseApplicationAnswer = { response = Number, results = Map(String, values.Variant) }

local call = {}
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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.ChooseApplication(object, handle, app_id, parent_window, choices, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(choices, List(String))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ChooseApplicationAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ChooseApplication", signature = "ossasa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		writing.as(to, choices)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, ChooseApplicationAnswer)
		return all
	end, done)
end

function call.UpdateChoices(object, handle, choices, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(choices, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateChoices", signature = "oas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		writing.as(to, choices)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
