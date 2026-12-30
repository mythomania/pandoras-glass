-- org.freedesktop.NetworkManager.Settings, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.NetworkManager.Settings.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.NetworkManager.Settings"

--: ListConnectionsAnswer = { connections = List(String) }
--: GetConnectionByUuidAnswer = { connection = String }
--: AddConnectionAnswer = { path = String }
--: AddConnectionUnsavedAnswer = { path = String }
--: AddConnection2Answer = { path = String, result = Map(String, values.Variant) }
--: LoadConnectionsAnswer = { status = Boolean, failures = List(String) }
--: ReloadConnectionsAnswer = { status = Boolean }
--: NewConnectionSignal = { connection = String }
--: ConnectionRemovedSignal = { connection = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Connections = Optional(List(String)),
--:     Hostname = Optional(String),
--:     CanModify = Optional(Boolean),
--:     VersionId = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.ao(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.o)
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

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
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

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.ListConnections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListConnectionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListConnections", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ao", function(from)
		--: is(from, wire.Reader)
		local all = { connections = reading.ao(from) }
		--: is(all, ListConnectionsAnswer)
		return all
	end, done)
end

function call.GetConnectionByUuid(object, uuid, options, done)
	--: is(object, services.ObjectProxy)
	--: is(uuid, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetConnectionByUuidAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetConnectionByUuid", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(uuid)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { connection = from:o() }
		--: is(all, GetConnectionByUuidAnswer)
		return all
	end, done)
end

function call.AddConnection(object, connection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddConnectionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddConnection", signature = "a{sa{sv}}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, AddConnectionAnswer)
		return all
	end, done)
end

function call.AddConnectionUnsaved(object, connection, options, done)
	--: is(object, services.ObjectProxy)
	--: is(connection, Map(String, Map(String, values.Variant)))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddConnectionUnsavedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddConnectionUnsaved", signature = "a{sa{sv}}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, connection)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o() }
		--: is(all, AddConnectionUnsavedAnswer)
		return all
	end, done)
end

function call.AddConnection2(object, settings, flags, args, options, done)
	--: is(object, services.ObjectProxy)
	--: is(settings, Map(String, Map(String, values.Variant)))
	--: is(flags, Number)
	--: is(args, Map(String, values.Variant))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddConnection2Answer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddConnection2", signature = "a{sa{sv}}ua{sv}", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.aDsaDsvEE(to, settings)
		to:u(flags)
		writing.aDsvE(to, args)
	end }, "oa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:o(), result = reading.aDsvE(from) }
		--: is(all, AddConnection2Answer)
		return all
	end, done)
end

function call.LoadConnections(object, filenames, options, done)
	--: is(object, services.ObjectProxy)
	--: is(filenames, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LoadConnectionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "LoadConnections", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, filenames)
	end }, "bas", function(from)
		--: is(from, wire.Reader)
		local all = { status = from:b(), failures = reading.as(from) }
		--: is(all, LoadConnectionsAnswer)
		return all
	end, done)
end

function call.ReloadConnections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReloadConnectionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReloadConnections", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "b", function(from)
		--: is(from, wire.Reader)
		local all = { status = from:b() }
		--: is(all, ReloadConnectionsAnswer)
		return all
	end, done)
end

function call.SaveHostname(object, hostname, options, done)
	--: is(object, services.ObjectProxy)
	--: is(hostname, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SaveHostname", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(hostname)
	end }, "", calls.read_empty_reply, done)
end

function hear.NewConnection(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(NewConnectionSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "NewConnection", "o", function(from)
		--: is(from, wire.Reader)
		local all = { connection = from:o() }
		--: is(all, NewConnectionSignal)
		return all
	end, heard)
end

function hear.ConnectionRemoved(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ConnectionRemovedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "ConnectionRemoved", "o", function(from)
		--: is(from, wire.Reader)
		local all = { connection = from:o() }
		--: is(all, ConnectionRemovedSignal)
		return all
	end, heard)
end

function read.Connections(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Connections", "ao", reading.ao, options, done)
end

function read.Hostname(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Hostname", "s", calls.readers.s, options, done)
end

function read.CanModify(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CanModify", "b", calls.readers.b, options, done)
end

function read.VersionId(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "VersionId", "t", calls.readers.t, options, done)
end

local ROWS = {
	["Connections"] = { signature = "ao", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Connections = reading.ao(from)
	end },
	["Hostname"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Hostname = from:s()
	end },
	["CanModify"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CanModify = from:b()
	end },
	["VersionId"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.VersionId = from:t()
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
		Connections = calls.newer(all.Connections, old.Connections),
		Hostname = calls.newer(all.Hostname, old.Hostname),
		CanModify = calls.newer(all.CanModify, old.CanModify),
		VersionId = calls.newer(all.VersionId, old.VersionId)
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
