-- org.freedesktop.timedate1, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.timedate1.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: CanNTP NTPSynchronized TimeUSec RTCTimeUSec
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.timedate1"

--: ListTimezonesAnswer = { timezones = List(String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Timezone = Optional(String),
--:     LocalRTC = Optional(Boolean),
--:     CanNTP = Optional(Boolean),
--:     NTP = Optional(Boolean),
--:     NTPSynchronized = Optional(Boolean),
--:     TimeUSec = Optional(wire.Integer64),
--:     RTCTimeUSec = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.SetTime(object, usec_utc, relative, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(usec_utc, wire.Integer64)
	--: is(relative, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetTime", signature = "xbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:x(usec_utc)
		to:b(relative)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetTimezone(object, timezone, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(timezone, String)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetTimezone", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(timezone)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLocalRTC(object, local_rtc, fix_system, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(local_rtc, Boolean)
	--: is(fix_system, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLocalRTC", signature = "bbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(local_rtc)
		to:b(fix_system)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.SetNTP(object, use_ntp, interactive, options, done)
	--: is(object, services.ObjectProxy)
	--: is(use_ntp, Boolean)
	--: is(interactive, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetNTP", signature = "bb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(use_ntp)
		to:b(interactive)
	end }, "", calls.read_empty_reply, done)
end

function call.ListTimezones(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListTimezonesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListTimezones", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { timezones = reading.as(from) }
		--: is(all, ListTimezonesAnswer)
		return all
	end, done)
end

function read.Timezone(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Timezone", "s", calls.readers.s, options, done)
end

function read.LocalRTC(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LocalRTC", "b", calls.readers.b, options, done)
end

function read.CanNTP(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanNTP", "b", calls.readers.b, options, done)
end

function read.NTP(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NTP", "b", calls.readers.b, options, done)
end

function read.NTPSynchronized(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NTPSynchronized", "b", calls.readers.b, options, done)
end

function read.TimeUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "TimeUSec", "t", calls.readers.t, options, done)
end

function read.RTCTimeUSec(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RTCTimeUSec", "t", calls.readers.t, options, done)
end

local ROWS = {
	["Timezone"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Timezone = from:s()
	end },
	["LocalRTC"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LocalRTC = from:b()
	end },
	["CanNTP"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanNTP = from:b()
	end },
	["NTP"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NTP = from:b()
	end },
	["NTPSynchronized"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NTPSynchronized = from:b()
	end },
	["TimeUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.TimeUSec = from:t()
	end },
	["RTCTimeUSec"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RTCTimeUSec = from:t()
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
		Timezone = calls.newer(all.Timezone, old.Timezone),
		LocalRTC = calls.newer(all.LocalRTC, old.LocalRTC),
		CanNTP = calls.newer(all.CanNTP, old.CanNTP),
		NTP = calls.newer(all.NTP, old.NTP),
		NTPSynchronized = calls.newer(all.NTPSynchronized, old.NTPSynchronized),
		TimeUSec = calls.newer(all.TimeUSec, old.TimeUSec),
		RTCTimeUSec = calls.newer(all.RTCTimeUSec, old.RTCTimeUSec)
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
