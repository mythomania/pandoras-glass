-- org.freedesktop.NetworkManager.SecretAgent, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.SecretAgent.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.SecretAgent"

--: GetSecretsAnswer = { secrets = Map(String, Map(String, values.Variant)) }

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

function reading.aDsaDsvEE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, Map(String, values.Variant)))
	local map = wire.map(from, calls.readers.s, reading.aDsvE)
	--: is(map, Map(String, Map(String, values.Variant)))
	return map
end

function writing.aDsvE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, values.Variant))
	--: returns()
	wire.write_map(to, value, calls.writing.s, values.write_variant)
end

function writing.aDsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, Map(String, values.Variant)))
	--: returns()
	wire.write_map(to, value, calls.writing.s, writing.aDsvE)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetSecrets(object, connection, connection_path, setting_name, hints, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(connection_path, String)
	--: is(setting_name, String)
	--: is(hints, List(String))
	--: is(flags, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetSecretsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetSecrets", signature = "a{sa{sv}}osasu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:o(connection_path)
		to:s(setting_name)
		writing.as(to, hints)
		to:u(flags)
	end }, "a{sa{sv}}", function(from)
		--: is(from, wire.Reader)
		local all = { secrets = reading.aDsaDsvEE(from) }
		--: is(all, GetSecretsAnswer)
		return all
	end, done)
end

function call.CancelGetSecrets(object, connection_path, setting_name, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection_path, String)
	--: is(setting_name, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelGetSecrets", signature = "os", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:o(connection_path)
		to:s(setting_name)
	end }, "", calls.read_empty_reply, done)
end

function call.SaveSecrets(object, connection, connection_path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(connection_path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SaveSecrets", signature = "a{sa{sv}}o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:o(connection_path)
	end }, "", calls.read_empty_reply, done)
end

function call.DeleteSecrets(object, connection, connection_path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(connection_path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeleteSecrets", signature = "a{sa{sv}}o", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		to:o(connection_path)
	end }, "", calls.read_empty_reply, done)
end

return { call = call, NAME = NAME }
