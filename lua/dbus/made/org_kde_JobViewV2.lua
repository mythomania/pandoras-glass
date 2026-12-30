-- org.kde.JobViewV2, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.JobViewV2.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.kde.JobViewV2"

--: setDescriptionFieldAnswer = { res = Boolean }

local call = {}
local hear = {}

function call.terminate(object, errorMessage, options, done)
	--: is(object, services.ObjectProxy)
	--: is(errorMessage, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "terminate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:s(errorMessage)
	end }, "", calls.read_empty_reply, done)
end

function call.setSuspended(object, suspended, options, done)
	--: is(object, services.ObjectProxy)
	--: is(suspended, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setSuspended", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:b(suspended)
	end }, "", calls.read_empty_reply, done)
end

function call.setTotalAmount(object, amount, unit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(amount, wire.Integer64)
	--: is(unit, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setTotalAmount", signature = "ts", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(amount)
		to:s(unit)
	end }, "", calls.read_empty_reply, done)
end

function call.setProcessedAmount(object, amount, unit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(amount, wire.Integer64)
	--: is(unit, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setProcessedAmount", signature = "ts", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(amount)
		to:s(unit)
	end }, "", calls.read_empty_reply, done)
end

function call.setPercent(object, percent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(percent, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setPercent", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(percent)
	end }, "", calls.read_empty_reply, done)
end

function call.setSpeed(object, bytesPerSecond, options, done)
	--: is(object, services.ObjectProxy)
	--: is(bytesPerSecond, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setSpeed", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(bytesPerSecond)
	end }, "", calls.read_empty_reply, done)
end

function call.setElapsedTime(object, elapsedTime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(elapsedTime, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setElapsedTime", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(elapsedTime)
	end }, "", calls.read_empty_reply, done)
end

function call.setInfoMessage(object, message, options, done)
	--: is(object, services.ObjectProxy)
	--: is(message, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setInfoMessage", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:s(message)
	end }, "", calls.read_empty_reply, done)
end

function call.setDescriptionField(object, number, name, value, options, done)
	--: is(object, services.ObjectProxy)
	--: is(number, Number)
	--: is(name, String)
	--: is(value, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(setDescriptionFieldAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setDescriptionField", signature = "uss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(number)
		to:s(name)
		to:s(value)
	end }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { res = from:b() }
		--: is(all, setDescriptionFieldAnswer)
		return all
	end, done)
end

function call.clearDescriptionField(object, number, options, done)
	--: is(object, services.ObjectProxy)
	--: is(number, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "clearDescriptionField", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(number)
	end }, "", calls.read_empty_reply, done)
end

function call.setDestUrl(object, destUrl, options, done)
	--: is(object, services.ObjectProxy)
	--: is(destUrl, values.Variant)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setDestUrl", signature = "v", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		values.write_variant(to, destUrl)
	end }, "", calls.read_empty_reply, done)
end

function call.setError(object, errorCode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(errorCode, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setError", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(errorCode)
	end }, "", calls.read_empty_reply, done)
end

function hear.suspendRequested(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "suspendRequested", "", calls.read_empty_reply, heard)
end

function hear.resumeRequested(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "resumeRequested", "", calls.read_empty_reply, heard)
end

function hear.cancelRequested(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "cancelRequested", "", calls.read_empty_reply, heard)
end

return { call = call, hear = hear, NAME = NAME }
