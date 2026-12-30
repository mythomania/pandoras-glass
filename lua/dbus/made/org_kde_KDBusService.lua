-- org.kde.KDBusService, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.KDBusService.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.kde.KDBusService"

--: CommandLineAnswer = { exit_status = Number }

local call = {}
local writing = {}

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

function call.CommandLine(object, arguments, working_dir, platform_data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(arguments, List(String))
	--: is(working_dir, String)
	--: is(platform_data, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CommandLineAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CommandLine", signature = "assa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, arguments)
		to:s(working_dir)
		writing.aDsvE(to, platform_data)
	end }, "i", function(from)
		--: is(from, wire.Reader)
		local all = { exit_status = from:i() }
		--: is(all, CommandLineAnswer)
		return all
	end, done)
end

return { call = call, NAME = NAME }
