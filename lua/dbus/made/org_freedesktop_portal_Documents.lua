-- org.freedesktop.portal.Documents, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portal.Documents.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portal.Documents"

--: GetMountPointAnswer = { path = String }
--: AddAnswer = { doc_id = String }
--: AddNamedAnswer = { doc_id = String }
--: AddFullAnswer = { doc_ids = List(String), extra_out = Map(String, values.Variant) }
--: AddNamedFullAnswer = { doc_id = String, extra_out = Map(String, values.Variant) }
--: LookupAnswer = { doc_id = String }
--: InfoAnswer = { path = String, apps = Map(String, List(String)) }
--: ListAnswer = { docs = Map(String, String) }
--: GetHostPathsAnswer = { paths = Map(String, String) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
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

function reading.aDsasE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, List(String)))
	local map = wire.map(from, calls.readers.s, reading.as)
	--: is(map, Map(String, List(String)))
	return map
end

function reading.aDsayE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.ay)
	--: is(map, Map(String, String))
	return map
end

function writing.ah(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(libc.Descriptor))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.h)
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetMountPoint(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMountPointAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMountPoint", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "ay", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:ay() }
		--: is(all, GetMountPointAnswer)
		return all
	end, done)
end

function call.Add(object, o_path_fd, reuse_existing, persistent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(o_path_fd, libc.Descriptor)
	--: is(reuse_existing, Boolean)
	--: is(persistent, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Add", signature = "hbb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(o_path_fd)
		to:b(reuse_existing)
		to:b(persistent)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { doc_id = from:s() }
		--: is(all, AddAnswer)
		return all
	end, done)
end

function call.AddNamed(object, o_path_parent_fd, filename, reuse_existing, persistent, options, done)
	--: is(object, services.ObjectProxy)
	--: is(o_path_parent_fd, libc.Descriptor)
	--: is(filename, String)
	--: is(reuse_existing, Boolean)
	--: is(persistent, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddNamedAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddNamed", signature = "haybb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(o_path_parent_fd)
		to:ay(filename)
		to:b(reuse_existing)
		to:b(persistent)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { doc_id = from:s() }
		--: is(all, AddNamedAnswer)
		return all
	end, done)
end

function call.AddFull(object, o_path_fds, flags, app_id, permissions, options, done)
	--: is(object, services.ObjectProxy)
	--: is(o_path_fds, List(libc.Descriptor))
	--: is(flags, Number)
	--: is(app_id, String)
	--: is(permissions, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddFullAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddFull", signature = "ahusas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.ah(to, o_path_fds)
		to:u(flags)
		to:s(app_id)
		writing.as(to, permissions)
	end }, "asa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { doc_ids = reading.as(from), extra_out = reading.aDsvE(from) }
		--: is(all, AddFullAnswer)
		return all
	end, done)
end

function call.AddNamedFull(object, o_path_fd, filename, flags, app_id, permissions, options, done)
	--: is(object, services.ObjectProxy)
	--: is(o_path_fd, libc.Descriptor)
	--: is(filename, String)
	--: is(flags, Number)
	--: is(app_id, String)
	--: is(permissions, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AddNamedFullAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AddNamedFull", signature = "hayusas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:h(o_path_fd)
		to:ay(filename)
		to:u(flags)
		to:s(app_id)
		writing.as(to, permissions)
	end }, "sa{sv}", function(from)
		--: is(from, wire.Reader)
		local all = { doc_id = from:s(), extra_out = reading.aDsvE(from) }
		--: is(all, AddNamedFullAnswer)
		return all
	end, done)
end

function call.GrantPermissions(object, doc_id, app_id, permissions, options, done)
	--: is(object, services.ObjectProxy)
	--: is(doc_id, String)
	--: is(app_id, String)
	--: is(permissions, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GrantPermissions", signature = "ssas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(doc_id)
		to:s(app_id)
		writing.as(to, permissions)
	end }, "", calls.read_empty_reply, done)
end

function call.RevokePermissions(object, doc_id, app_id, permissions, options, done)
	--: is(object, services.ObjectProxy)
	--: is(doc_id, String)
	--: is(app_id, String)
	--: is(permissions, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RevokePermissions", signature = "ssas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(doc_id)
		to:s(app_id)
		writing.as(to, permissions)
	end }, "", calls.read_empty_reply, done)
end

function call.Delete(object, doc_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(doc_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Delete", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(doc_id)
	end }, "", calls.read_empty_reply, done)
end

function call.Lookup(object, filename, options, done)
	--: is(object, services.ObjectProxy)
	--: is(filename, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(LookupAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Lookup", signature = "ay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(filename)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { doc_id = from:s() }
		--: is(all, LookupAnswer)
		return all
	end, done)
end

function call.Info(object, doc_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(doc_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InfoAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Info", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(doc_id)
	end }, "aya{sas}", function(from)
		--: is(from, wire.Reader)
		local all = { path = from:ay(), apps = reading.aDsasE(from) }
		--: is(all, InfoAnswer)
		return all
	end, done)
end

function call.List(object, app_id, options, done)
	--: is(object, services.ObjectProxy)
	--: is(app_id, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(app_id)
	end }, "a{say}", function(from)
		--: is(from, wire.Reader)
		local all = { docs = reading.aDsayE(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function call.GetHostPaths(object, doc_ids, options, done)
	--: is(object, services.ObjectProxy)
	--: is(doc_ids, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetHostPathsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetHostPaths", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, doc_ids)
	end }, "a{say}", function(from)
		--: is(from, wire.Reader)
		local all = { paths = reading.aDsayE(from) }
		--: is(all, GetHostPathsAnswer)
		return all
	end, done)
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

return { call = call, read = read, NAME = NAME, follow = follow }
