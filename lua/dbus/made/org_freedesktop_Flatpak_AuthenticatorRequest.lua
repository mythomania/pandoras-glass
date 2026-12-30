-- org.freedesktop.Flatpak.AuthenticatorRequest, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Flatpak.AuthenticatorRequest.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Flatpak.AuthenticatorRequest"

--: WebflowSignal = { uri = String, options_ = Map(String, values.Variant) }
--: WebflowDoneSignal = { options_ = Map(String, values.Variant) }
--: BasicAuthSignal = { realm = String, options_ = Map(String, values.Variant) }
--: ResponseSignal = { response = Number, results = Map(String, values.Variant) }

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

function call.BasicAuthReply(object, user, password, options_, options, done)
	--: is(object, services.ObjectProxy)
	--: is(user, String)
	--: is(password, String)
	--: is(options_, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "BasicAuthReply", signature = "ssa{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(user)
		to:s(password)
		writing.aDsvE(to, options_)
	end }, "", calls.read_empty_reply, done)
end

function hear.Webflow(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(WebflowSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Webflow", "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { uri = from:s(), options_ = reading.aDsvE(from) }
		--: is(all, WebflowSignal)
		return all
	end, heard)
end

function hear.WebflowDone(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(WebflowDoneSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "WebflowDone", "a{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { options_ = reading.aDsvE(from) }
		--: is(all, WebflowDoneSignal)
		return all
	end, heard)
end

function hear.BasicAuth(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(BasicAuthSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "BasicAuth", "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { realm = from:s(), options_ = reading.aDsvE(from) }
		--: is(all, BasicAuthSignal)
		return all
	end, heard)
end

function hear.Response(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ResponseSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Response", "ua{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { response = from:u(), results = reading.aDsvE(from) }
		--: is(all, ResponseSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
