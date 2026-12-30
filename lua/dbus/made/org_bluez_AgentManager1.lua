-- org.bluez.AgentManager1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.bluez.AgentManager1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.bluez.AgentManager1"

local call = {}

function call.RegisterAgent(object, agent, capability, options, done)
	--: is(object, services.ObjectProxy)
	--: is(agent, String)
	--: is(capability, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterAgent", signature = "os", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
		to:s(capability)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterAgent(object, agent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(agent, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
	end }, "", calls.read_empty_reply, done)
end

function call.RequestDefaultAgent(object, agent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(agent, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RequestDefaultAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(agent)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
