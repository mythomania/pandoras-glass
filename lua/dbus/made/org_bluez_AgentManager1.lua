-- org.bluez.AgentManager1, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.bluez.AgentManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local wire = require("dbus.wire")

local NAME = "org.bluez.AgentManager1"

local call = {}

function call.RegisterAgent(object, agent, capability, options, done)
	--: is(object, services.Object)
	--: is(agent, String)
	--: is(capability, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterAgent", signature = "os", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
		to:s(capability)
	end }, "", calls.nothing, done)
end

function call.UnregisterAgent(object, agent, options, done)
	--: is(object, services.Object)
	--: is(agent, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterAgent", signature = "o", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
	end }, "", calls.nothing, done)
end

function call.RequestDefaultAgent(object, agent, options, done)
	--: is(object, services.Object)
	--: is(agent, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestDefaultAgent", signature = "o", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
	end }, "", calls.nothing, done)
end

return { call = call, NAME = NAME }
