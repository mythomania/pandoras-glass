-- org.freedesktop.impl.portal.PermissionStore, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.impl.portal.PermissionStore.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.impl.portal.PermissionStore"

--: LookupAnswer = { permissions = Map(String, List(String)), data = values.Variant }
--: GetPermissionAnswer = { permissions = List(String) }
--: ListAnswer = { ids = List(String) }
--: ChangedSignal = { table = String, id = String, deleted = Boolean, data = values.Variant, permissions = Map(String, List(String)) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local hear = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function reading.aDsasE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, List(String)))
	local map = wire.map(from, calls.readers.s, reading.as)
	--: is(map, Map(String, List(String)))
	return map
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function writing.aDsasE(to, value)
	--: is(to, wire.Writer)
	--: is(value, Map(String, List(String)))
	--: returns()
	wire.write_map(to, value, calls.writing.s, writing.as)
end

function call.Lookup(object, table, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LookupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lookup", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:s(id)
	end }, "a{sas}v", function(from)
		--: is(from, wire.Reader)
		local all = { permissions = reading.aDsasE(from), data = values.read_variant(from) }
		--: is(all, LookupAnswer)
		return all
	end, done)
end

function call.Set(object, table, create, id, app_permissions, data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(create, Boolean)
	--: is(id, String)
	--: is(app_permissions, Map(String, List(String)))
	--: is(data, values.Variant)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Set", signature = "sbsa{sas}v", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:b(create)
		to:s(id)
		writing.aDsasE(to, app_permissions)
		values.write_variant(to, data)
	end }, "", calls.read_empty_reply, done)
end

function call.Delete(object, table, id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "ss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:s(id)
	end }, "", calls.read_empty_reply, done)
end

function call.SetValue(object, table, create, id, data, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(create, Boolean)
	--: is(id, String)
	--: is(data, values.Variant)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetValue", signature = "sbsv", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:b(create)
		to:s(id)
		values.write_variant(to, data)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPermission(object, table, create, id, app, permissions, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(create, Boolean)
	--: is(id, String)
	--: is(app, String)
	--: is(permissions, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPermission", signature = "sbssas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:b(create)
		to:s(id)
		to:s(app)
		writing.as(to, permissions)
	end }, "", calls.read_empty_reply, done)
end

function call.DeletePermission(object, table, id, app, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(id, String)
	--: is(app, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeletePermission", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:s(id)
		to:s(app)
	end }, "", calls.read_empty_reply, done)
end

function call.GetPermission(object, table, id, app, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(id, String)
	--: is(app, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetPermissionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetPermission", signature = "sss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
		to:s(id)
		to:s(app)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { permissions = reading.as(from) }
		--: is(all, GetPermissionAnswer)
		return all
	end, done)
end

function call.List(object, table, options, done)
	--: is(object, services.ObjectProxy)
	--: is(table, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(table)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { ids = reading.as(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function hear.Changed(object, heard)
	--: is(object, services.ObjectProxy)
	--: is(heard, Function({ Optional(ChangedSignal), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.subscribe_to_signal(object, NAME, "Changed", "ssbva{sas}", function(from)
		--: is(from, wire.Reader)
		local all = { table = from:s(), id = from:s(), deleted = from:b(), data = values.read_variant(from), permissions = reading.aDsasE(from) }
		--: is(all, ChangedSignal)
		return all
	end, heard)
end

function read.version(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Number), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "version", "u", calls.readers.u, options, done)
end

local ROWS = {
	["version"] = { signature = "u", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.version = from:u()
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
		version = calls.newer(all.version, old.version)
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
