-- net.connman.iwd.AgentManager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/net.connman.iwd.AgentManager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "net.connman.iwd.AgentManager"

local call = {}

function call.RegisterAgent(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterAgent(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

function call.RegisterNetworkConfigurationAgent(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterNetworkConfigurationAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

function call.UnregisterNetworkConfigurationAgent(object, path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UnregisterNetworkConfigurationAgent", signature = "o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(path)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
