-- org.freedesktop.ModemManager1.Modem.Modem3gpp.Ussd, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.ModemManager1.Modem.Modem3gpp.Ussd.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.ModemManager1.Modem.Modem3gpp.Ussd"

--: InitiateAnswer = { reply = String }
--: RespondAnswer = { reply = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { State = Optional(Number),
--:     NetworkNotification = Optional(String),
--:     NetworkRequest = Optional(String) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}

function call.Initiate(object, command, options, done)
	--: is(object, services.ObjectProxy)
	--: is(command, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InitiateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Initiate", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(command)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { reply = from:s() }
		--: is(all, InitiateAnswer)
		return all
	end, done)
end

function call.Respond(object, response, options, done)
	--: is(object, services.ObjectProxy)
	--: is(response, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(RespondAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Respond", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(response)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { reply = from:s() }
		--: is(all, RespondAnswer)
		return all
	end, done)
end

function call.Cancel(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Cancel", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function read.State(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "State", "u", calls.readers.u, options, done)
end

function read.NetworkNotification(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkNotification", "s", calls.readers.s, options, done)
end

function read.NetworkRequest(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "NetworkRequest", "s", calls.readers.s, options, done)
end

local ROWS = {
	["State"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.State = from:u()
	end },
	["NetworkNotification"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkNotification = from:s()
	end },
	["NetworkRequest"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.NetworkRequest = from:s()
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
		State = calls.newer(all.State, old.State),
		NetworkNotification = calls.newer(all.NetworkNotification, old.NetworkNotification),
		NetworkRequest = calls.newer(all.NetworkRequest, old.NetworkRequest)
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
