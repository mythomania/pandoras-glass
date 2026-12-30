-- org.freedesktop.Secret.Prompt, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Secret.Prompt.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Secret.Prompt"

--: CompletedSignal = { dismissed = Boolean, result = values.Variant }

local call = {}
local hear = {}

function call.Prompt(object, window_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(window_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Prompt", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(window_id)
	end }, "", calls.read_empty_reply, done)
end

function call.Dismiss(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Dismiss", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.Completed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(CompletedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Completed", "bv", function(from)
		--: is(from, wire.Reader)
		local all = { dismissed = from:b(), result = values.read_variant(from) }
		--: is(all, CompletedSignal)
		return all
	end, heard)
end

return { call = call, hear = hear, NAME = NAME }
