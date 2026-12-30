-- org.freedesktop.impl.portal.Print, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.Print.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.Print"

--: PreparePrintAnswer = { response = Number, results = Map(String, values.Variant) }
--: PrintAnswer = { response = Number, results = Map(String, values.Variant) }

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

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function call.PreparePrint(object, handle, app_id, parent_window, title, settings, page_setup, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(settings, Map(String, values.Variant))
	--: is(page_setup, Map(String, values.Variant))
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PreparePrintAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PreparePrint", signature = "osssa{sv}a{sv}a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(title)
		writing.aDsvE(to, settings)
		writing.aDsvE(to, page_setup)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, PreparePrintAnswer)
		return all
	end, done)
end

function call.Print(object, handle, app_id, parent_window, title, fd, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(handle, String)
	--: is(app_id, String)
	--: is(parent_window, String)
	--: is(title, String)
	--: is(fd, libc.Descriptor)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(PrintAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Print", signature = "osssha{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(handle)
		to:s(app_id)
		to:s(parent_window)
		to:s(title)
		to:h(fd)
		writing.aDsvE(to, options_)
	end }, "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, PrintAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
