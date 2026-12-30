-- org.kde.JobViewV2, made by lua/dbus/from_descriptions/write.lua from data/dbus/org.kde.JobViewV2.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local problems = require("dbus.problems")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local NAME = "org.kde.JobViewV2"

--: setDescriptionFieldAnswer = { res = Boolean }

local call = {}
local hear = {}

function call.terminate(object, errorMessage, options, done)
	--: is(object, services.Object)
	--: is(errorMessage, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "terminate", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:s(errorMessage)
	end }, "", calls.nothing, done)
end

function call.setSuspended(object, suspended, options, done)
	--: is(object, services.Object)
	--: is(suspended, Boolean)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setSuspended", signature = "b", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:b(suspended)
	end }, "", calls.nothing, done)
end

function call.setTotalAmount(object, amount, unit, options, done)
	--: is(object, services.Object)
	--: is(amount, wire.Whole)
	--: is(unit, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setTotalAmount", signature = "ts", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(amount)
		to:s(unit)
	end }, "", calls.nothing, done)
end

function call.setProcessedAmount(object, amount, unit, options, done)
	--: is(object, services.Object)
	--: is(amount, wire.Whole)
	--: is(unit, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setProcessedAmount", signature = "ts", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(amount)
		to:s(unit)
	end }, "", calls.nothing, done)
end

function call.setPercent(object, percent, options, done)
	--: is(object, services.Object)
	--: is(percent, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setPercent", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(percent)
	end }, "", calls.nothing, done)
end

function call.setSpeed(object, bytesPerSecond, options, done)
	--: is(object, services.Object)
	--: is(bytesPerSecond, wire.Whole)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setSpeed", signature = "t", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(bytesPerSecond)
	end }, "", calls.nothing, done)
end

function call.setElapsedTime(object, elapsedTime, options, done)
	--: is(object, services.Object)
	--: is(elapsedTime, wire.Whole)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setElapsedTime", signature = "t", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:t(elapsedTime)
	end }, "", calls.nothing, done)
end

function call.setInfoMessage(object, message, options, done)
	--: is(object, services.Object)
	--: is(message, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setInfoMessage", signature = "s", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:s(message)
	end }, "", calls.nothing, done)
end

function call.setDescriptionField(object, number, name, value, options, done)
	--: is(object, services.Object)
	--: is(number, Number)
	--: is(name, String)
	--: is(value, String)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(setDescriptionFieldAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setDescriptionField", signature = "uss", within = options.within, no_start = options.no_start,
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
	--: is(object, services.Object)
	--: is(number, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "clearDescriptionField", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(number)
	end }, "", calls.nothing, done)
end

function call.setDestUrl(object, destUrl, options, done)
	--: is(object, services.Object)
	--: is(destUrl, values.Variant)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setDestUrl", signature = "v", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		values.write_variant(to, destUrl)
	end }, "", calls.nothing, done)
end

function call.setError(object, errorCode, options, done)
	--: is(object, services.Object)
	--: is(errorCode, Number)
	--: is(options, services.Options)
	--: is(done, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "setError", signature = "u", within = options.within, no_start = options.no_start,
		may_ask = options.may_ask, silent = true, write = function(to)
		--: is(to, wire.Writer)
		to:u(errorCode)
	end }, "", calls.nothing, done)
end

function hear.suspendRequested(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "suspendRequested", "", calls.nothing, heard)
end

function hear.resumeRequested(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "resumeRequested", "", calls.nothing, heard)
end

function hear.cancelRequested(object, heard)
	--: is(object, services.Object)
	--: is(heard, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.hear(object, NAME, "cancelRequested", "", calls.nothing, heard)
end

return { call = call, hear = hear, NAME = NAME }
