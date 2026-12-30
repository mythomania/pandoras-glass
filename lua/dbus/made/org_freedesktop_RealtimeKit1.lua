-- org.freedesktop.RealtimeKit1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.RealtimeKit1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.RealtimeKit1"

-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { RTTimeUSecMax = Optional(wire.Integer64),
--:     MaxRealtimePriority = Optional(Number),
--:     MinNiceLevel = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}

function call.MakeThreadRealtime(object, thread, priority, options, done)
	--: is(object, services.ObjectProxy)
	--: is(thread, wire.Integer64)
	--: is(priority, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MakeThreadRealtime", signature = "tu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(thread)
		to:u(priority)
	end }, "", calls.read_empty_reply, done)
end

function call.MakeThreadRealtimeWithPID(object, process, thread, priority, options, done)
	--: is(object, services.ObjectProxy)
	--: is(process, wire.Integer64)
	--: is(thread, wire.Integer64)
	--: is(priority, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MakeThreadRealtimeWithPID", signature = "ttu", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(process)
		to:t(thread)
		to:u(priority)
	end }, "", calls.read_empty_reply, done)
end

function call.MakeThreadHighPriority(object, thread, nice_level, options, done)
	--: is(object, services.ObjectProxy)
	--: is(thread, wire.Integer64)
	--: is(nice_level, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MakeThreadHighPriority", signature = "ti", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(thread)
		to:i(nice_level)
	end }, "", calls.read_empty_reply, done)
end

function call.MakeThreadHighPriorityWithPID(object, process, thread, nice_level, options, done)
	--: is(object, services.ObjectProxy)
	--: is(process, wire.Integer64)
	--: is(thread, wire.Integer64)
	--: is(nice_level, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MakeThreadHighPriorityWithPID", signature = "tti", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(process)
		to:t(thread)
		to:i(nice_level)
	end }, "", calls.read_empty_reply, done)
end

function call.ResetKnown(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetKnown", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.ResetAll(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ResetAll", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Suspend(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Suspend", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Resume(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Resume", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.Exit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Exit", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.RTTimeUSecMax(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RTTimeUSecMax", "x", calls.readers.x, options, done)
end

function read.MaxRealtimePriority(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MaxRealtimePriority", "i", calls.readers.i, options, done)
end

function read.MinNiceLevel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "MinNiceLevel", "i", calls.readers.i, options, done)
end

local ROWS = {
	["RTTimeUSecMax"] = { signature = "x", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RTTimeUSecMax = from:x()
	end },
	["MaxRealtimePriority"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MaxRealtimePriority = from:i()
	end },
	["MinNiceLevel"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.MinNiceLevel = from:i()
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
		RTTimeUSecMax = calls.newer(all.RTTimeUSecMax, old.RTTimeUSecMax),
		MaxRealtimePriority = calls.newer(all.MaxRealtimePriority, old.MaxRealtimePriority),
		MinNiceLevel = calls.newer(all.MinNiceLevel, old.MinNiceLevel)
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

return { call = call, read = read, NAME = NAME, follow = follow }
