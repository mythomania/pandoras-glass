-- org.kde.StatusNotifierWatcher, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.kde.StatusNotifierWatcher.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.kde.StatusNotifierWatcher"

--: StatusNotifierItemRegisteredSignal = { service = String }
--: StatusNotifierItemUnregisteredSignal = { service = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { ProtocolVersion = Optional(Number),
--:     RegisteredStatusNotifierItems = Optional(List(String)),
--:     IsStatusNotifierHostRegistered = Optional(Boolean) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function call.RegisterStatusNotifierItem(object, service, options, done)
	--: is(object, services.ObjectProxy)
	--: is(service, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterStatusNotifierItem", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(service)
	end }, "", calls.read_empty_reply, done)
end

function call.RegisterStatusNotifierHost(object, service, options, done)
	--: is(object, services.ObjectProxy)
	--: is(service, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RegisterStatusNotifierHost", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(service)
	end }, "", calls.read_empty_reply, done)
end

function hear.StatusNotifierItemRegistered(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StatusNotifierItemRegisteredSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StatusNotifierItemRegistered", "s", function(from)
		--: is(from, wire.Reader)
		local all = { service = from:s() }
		--: is(all, StatusNotifierItemRegisteredSignal)
		return all
	end, heard)
end

function hear.StatusNotifierItemUnregistered(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(StatusNotifierItemUnregisteredSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StatusNotifierItemUnregistered", "s", function(from)
		--: is(from, wire.Reader)
		local all = { service = from:s() }
		--: is(all, StatusNotifierItemUnregisteredSignal)
		return all
	end, heard)
end

function hear.StatusNotifierHostRegistered(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StatusNotifierHostRegistered", "", calls.read_empty_reply, heard)
end

function hear.StatusNotifierHostUnregistered(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "StatusNotifierHostUnregistered", "", calls.read_empty_reply, heard)
end

function read.ProtocolVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ProtocolVersion", "i", calls.readers.i, options, done)
end

function read.RegisteredStatusNotifierItems(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "RegisteredStatusNotifierItems", "as", reading.as, options, done)
end

function read.IsStatusNotifierHostRegistered(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "IsStatusNotifierHostRegistered", "b", calls.readers.b, options, done)
end

local ROWS = {
	["ProtocolVersion"] = { signature = "i", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ProtocolVersion = from:i()
	end },
	["RegisteredStatusNotifierItems"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.RegisteredStatusNotifierItems = reading.as(from)
	end },
	["IsStatusNotifierHostRegistered"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.IsStatusNotifierHostRegistered = from:b()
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
		ProtocolVersion = calls.newer(all.ProtocolVersion, old.ProtocolVersion),
		RegisteredStatusNotifierItems = calls.newer(all.RegisteredStatusNotifierItems, old.RegisteredStatusNotifierItems),
		IsStatusNotifierHostRegistered = calls.newer(all.IsStatusNotifierHostRegistered, old.IsStatusNotifierHostRegistered)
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
