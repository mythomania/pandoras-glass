-- org.freedesktop.ModemManager1.Modem.Oma, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Oma.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Oma"

--: SessionStateChangedSignal = { old_session_state = Number, new_session_state = Number, session_state_failed_reason = Number }
--: Struct_uu = { item1 = Number, item2 = Number }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Features = Optional(Number),
--:     PendingNetworkInitiatedSessions = Optional(List(Struct_uu)),
--:     SessionType = Optional(Number),
--:     SessionState = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.SuuE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_uu)
	from:struct()
	local struct = { item1 = from:u(), item2 = from:u() }
	--: is(struct, Struct_uu)
	return struct
end

function reading.aSuuE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_uu))
	local list = wire.items(from, 8, reading.SuuE)
	--: is(list, List(Struct_uu))
	return list
end

function call.Setup(object, features, options, done)
	--: is(object, services.ObjectProxy)
	--: is(features, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Setup", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(features)
	end }, "", calls.read_empty_reply, done)
end

function call.StartClientInitiatedSession(object, session_type, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_type, Number)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "StartClientInitiatedSession", signature = "u", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(session_type)
	end }, "", calls.read_empty_reply, done)
end

function call.AcceptNetworkInitiatedSession(object, session_id, accept, options, done)
	--: is(object, services.ObjectProxy)
	--: is(session_id, Number)
	--: is(accept, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AcceptNetworkInitiatedSession", signature = "ub", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(session_id)
		to:b(accept)
	end }, "", calls.read_empty_reply, done)
end

function call.CancelSession(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelSession", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function hear.SessionStateChanged(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(SessionStateChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "SessionStateChanged", "iiu", function(from)
		--: is(from, wire.Reader)
		local all = { old_session_state = from:i(), new_session_state = from:i(), session_state_failed_reason = from:u() }
		--: is(all, SessionStateChangedSignal)
		return all
	end, heard)
end

function read.Features(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Features", "u", calls.readers.u, options, done)
end

function read.PendingNetworkInitiatedSessions(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(Struct_uu)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PendingNetworkInitiatedSessions", "a(uu)", reading.aSuuE, options, done)
end

function read.SessionType(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SessionType", "u", calls.readers.u, options, done)
end

function read.SessionState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "SessionState", "i", calls.readers.i, options, done)
end

local ROWS = {
	["Features"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Features = from:u()
	end },
	["PendingNetworkInitiatedSessions"] = { signature = "a(uu)", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PendingNetworkInitiatedSessions = reading.aSuuE(from)
	end },
	["SessionType"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SessionType = from:u()
	end },
	["SessionState"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.SessionState = from:i()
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
		Features = calls.newer(all.Features, old.Features),
		PendingNetworkInitiatedSessions = calls.newer(all.PendingNetworkInitiatedSessions, old.PendingNetworkInitiatedSessions),
		SessionType = calls.newer(all.SessionType, old.SessionType),
		SessionState = calls.newer(all.SessionState, old.SessionState)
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
