-- org.freedesktop.NetworkManager.AgentManager, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.freedesktop.NetworkManager.AgentManager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.freedesktop.NetworkManager.AgentManager"

local call = {}

function call.Register(object, identifier, options, done)
	--: is(object, services.Object)
	--: is(identifier, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Register", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(identifier)
	end }, "", calls.nothing, done)
end

function call.RegisterWithCapabilities(object, identifier, capabilities, options, done)
	--: is(object, services.Object)
	--: is(identifier, String)
	--: is(capabilities, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterWithCapabilities", signature = "su", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(identifier)
		to:u(capabilities)
	end }, "", calls.nothing, done)
end

function call.Unregister(object, options, done)
	--: is(object, services.Object)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Unregister", signature = "", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.nothing, done)
end

return { call = call, NAME = NAME }
