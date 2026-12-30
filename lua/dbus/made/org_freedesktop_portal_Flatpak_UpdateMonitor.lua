-- org.freedesktop.portal.Flatpak.UpdateMonitor, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Flatpak.UpdateMonitor.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Flatpak.UpdateMonitor"

--: UpdateAvailableSignal = { update_info = Map(String, values.Variant) }
--: ProgressSignal = { info = Map(String, values.Variant) }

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

function call.Close(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Close", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Update(object, parent_window, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(parent_window, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Update", signature = "sa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(parent_window)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function hear.UpdateAvailable(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(UpdateAvailableSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "UpdateAvailable", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { update_info = reading.aDsvE(from) }
		--: is(all, UpdateAvailableSignal)
		return all
	end, heard)
end

function hear.Progress(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ProgressSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Progress", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { info = reading.aDsvE(from) }
		--: is(all, ProgressSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
