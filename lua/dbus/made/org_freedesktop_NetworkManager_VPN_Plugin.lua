-- org.freedesktop.NetworkManager.VPN.Plugin, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.VPN.Plugin.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.VPN.Plugin"

--: NeedSecretsAnswer = { setting_name = String }
--: StateChangedSignal = { state = Number }
--: SecretsRequiredSignal = { message = String, secrets = List(String) }
--: ConfigSignal = { config = Map(String, values.Variant) }
--: Ip4ConfigSignal = { ip4config = Map(String, values.Variant) }
--: Ip6ConfigSignal = { ip6config = Map(String, values.Variant) }
--: LoginBannerSignal = { banner = String }
--: FailureSignal = { reason = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { State = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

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

function writing.aDsaDsvEE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, Map(String, values.Variant)))
	--: returns()
	wire.write_map(to, value, calls.writing.s, writing.aDsvE)
end

function call.Connect(object, connection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Connect", signature = "a{sa{sv}}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
	end }, "", calls.read_empty_reply, done)
end

function call.ConnectInteractive(object, connection, details, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(details, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConnectInteractive", signature = "a{sa{sv}}a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
		writing.aDsvE(to, details)
	end }, "", calls.read_empty_reply, done)
end

function call.NeedSecrets(object, settings, options, done)
	--: is(object, services.ObjectProxy)
	--: is(settings, Map(String, Map(String, values.Variant)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(NeedSecretsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NeedSecrets", signature = "a{sa{sv}}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, settings)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { setting_name = from:s() }
		--: is(all, NeedSecretsAnswer)
		return all
	end, done)
end

function call.Disconnect(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Disconnect", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.SetConfig(object, config, options, done)
	--: is(object, services.ObjectProxy)
	--: is(config, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetConfig", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, config)
	end }, "", calls.read_empty_reply, done)
end

function call.SetIp4Config(object, config, options, done)
	--: is(object, services.ObjectProxy)
	--: is(config, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetIp4Config", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, config)
	end }, "", calls.read_empty_reply, done)
end

function call.SetIp6Config(object, config, options, done)
	--: is(object, services.ObjectProxy)
	--: is(config, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetIp6Config", signature = "a{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsvE(to, config)
	end }, "", calls.read_empty_reply, done)
end

function call.SetFailure(object, reason, options, done)
	--: is(object, services.ObjectProxy)
	--: is(reason, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetFailure", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(reason)
	end }, "", calls.read_empty_reply, done)
end

function call.NewSecrets(object, connection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "NewSecrets", signature = "a{sa{sv}}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
	end }, "", calls.read_empty_reply, done)
end

function hear.StateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StateChanged", "u", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:u() }
		--: is(all, StateChangedSignal)
		return all
	end, heard)
end

function hear.SecretsRequired(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SecretsRequiredSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SecretsRequired", "sas", function(from)
		--: is(from, wire.Reader)
		local all = { message = from:s(), secrets = reading.as(from) }
		--: is(all, SecretsRequiredSignal)
		return all
	end, heard)
end

function hear.Config(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ConfigSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Config", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { config = reading.aDsvE(from) }
		--: is(all, ConfigSignal)
		return all
	end, heard)
end

function hear.Ip4Config(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(Ip4ConfigSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Ip4Config", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { ip4config = reading.aDsvE(from) }
		--: is(all, Ip4ConfigSignal)
		return all
	end, heard)
end

function hear.Ip6Config(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(Ip6ConfigSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Ip6Config", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { ip6config = reading.aDsvE(from) }
		--: is(all, Ip6ConfigSignal)
		return all
	end, heard)
end

function hear.LoginBanner(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(LoginBannerSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "LoginBanner", "s", function(from)
		--: is(from, wire.Reader)
		local all = { banner = from:s() }
		--: is(all, LoginBannerSignal)
		return all
	end, heard)
end

function hear.Failure(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(FailureSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Failure", "u", function(from)
		--: is(from, wire.Reader)
		local all = { reason = from:u() }
		--: is(all, FailureSignal)
		return all
	end, heard)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

local ROWS = {
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
}
--: is(ROWS, Map(String, Row))

local function read_onto(old, from)
	--: is(old, Properties)
	--: is(from, wire.Reader)
	--: returns(Properties)
	local all = {}
	--: is(all, Properties)
	calls.each_property(from, function(name, signature)
		local row = ROWS[name]
		if not row or row.signature ~= signature then return false end
		row.read(from, all)
		return true
	end)
	return {
		State = calls.newer(all.State, old.State)
	}
end

-- All of its properties, now and whenever some change (dbus.mirrored_objects).
local function follow(object, options, tell)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(tell, Function({ Optional(Properties), Optional(problems.Problem) }, {}))
	--: returns(live.MirrorSubscription)
	local none = {}
	--: is(none, Properties)
	return live.mirror_typed_properties(object, NAME, options, none, read_onto, tell)
end

return { call = call, read = read, hear = hear, NAME = NAME, follow = follow }
