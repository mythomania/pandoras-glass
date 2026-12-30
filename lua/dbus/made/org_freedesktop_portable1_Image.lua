-- org.freedesktop.portable1.Image, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portable1.Image.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: Name Path Type ReadOnly CreationTimestamp ModificationTimestamp Usage Limit UsageExclusive LimitExclusive
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portable1.Image"

--: GetOSReleaseAnswer = { os_release = Map(String, String) }
--: GetMetadataAnswer = { image = String, os_release = String, units = Map(String, String) }
--: GetMetadataWithExtensionsAnswer = { image = String, os_release = String, extensions = Map(String, String), units = Map(String, String) }
--: GetStateAnswer = { state = String }
--: GetStateWithExtensionsAnswer = { state = String }
--: Struct_sss = { item1 = String, item2 = String, item3 = String }
--: AttachAnswer = { changes = List(Struct_sss) }
--: AttachWithExtensionsAnswer = { changes = List(Struct_sss) }
--: DetachAnswer = { changes = List(Struct_sss) }
--: DetachWithExtensionsAnswer = { changes = List(Struct_sss) }
--: ReattachAnswer = { changes_removed = List(Struct_sss), changes_updated = List(Struct_sss) }
--: ReattachWithExtensionsAnswer = { changes_removed = List(Struct_sss), changes_updated = List(Struct_sss) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Name = Optional(String),
--:     Path = Optional(String),
--:     Type = Optional(String),
--:     ReadOnly = Optional(Boolean),
--:     CreationTimestamp = Optional(wire.Integer64),
--:     ModificationTimestamp = Optional(wire.Integer64),
--:     Usage = Optional(wire.Integer64),
--:     Limit = Optional(wire.Integer64),
--:     UsageExclusive = Optional(wire.Integer64),
--:     LimitExclusive = Optional(wire.Integer64) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.aDssE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.s)
	--: is(map, Map(String, String))
	return map
end

function reading.aDsayE(from)
	--: is(from, wire.Reader)
	--: returns(Map(String, String))
	local map = wire.map(from, calls.readers.s, calls.readers.ay)
	--: is(map, Map(String, String))
	return map
end

function reading.SsssE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_sss)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:s() }
	--: is(struct, Struct_sss)
	return struct
end

function reading.aSsssE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_sss))
	local list = wire.items(from, 8, reading.SsssE)
	--: is(list, List(Struct_sss))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetOSRelease(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetOSRelease", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { os_release = reading.aDssE(from) }
		--: is(all, GetOSReleaseAnswer)
		return all
	end, done)
end

function call.GetMetadata(object, matches, options, done)
	--: is(object, services.ObjectProxy)
	--: is(matches, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMetadataAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMetadata", signature = "as", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, matches)
	end }, "saya{say}", function(from)
		--: is(from, wire.Reader)
		local all = { image = from:s(), os_release = from:ay(), units = reading.aDsayE(from) }
		--: is(all, GetMetadataAnswer)
		return all
	end, done)
end

function call.GetMetadataWithExtensions(object, extensions, matches, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetMetadataWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetMetadataWithExtensions", signature = "asast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:t(flags)
	end }, "saya{say}a{say}", function(from)
		--: is(from, wire.Reader)
		local all = { image = from:s(), os_release = from:ay(), extensions = reading.aDsayE(from), units = reading.aDsayE(from) }
		--: is(all, GetMetadataWithExtensionsAnswer)
		return all
	end, done)
end

function call.GetState(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetStateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetState", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:s() }
		--: is(all, GetStateAnswer)
		return all
	end, done)
end

function call.GetStateWithExtensions(object, extensions, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(extensions, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetStateWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetStateWithExtensions", signature = "ast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, extensions)
		to:t(flags)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:s() }
		--: is(all, GetStateWithExtensionsAnswer)
		return all
	end, done)
end

function call.Attach(object, matches, profile, runtime, copy_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(runtime, Boolean)
	--: is(copy_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AttachAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Attach", signature = "assbs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, matches)
		to:s(profile)
		to:b(runtime)
		to:s(copy_mode)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, AttachAnswer)
		return all
	end, done)
end

function call.AttachWithExtensions(object, extensions, matches, profile, copy_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(copy_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AttachWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachWithExtensions", signature = "asassst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:s(profile)
		to:s(copy_mode)
		to:t(flags)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, AttachWithExtensionsAnswer)
		return all
	end, done)
end

function call.Detach(object, runtime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(runtime, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DetachAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Detach", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(runtime)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DetachAnswer)
		return all
	end, done)
end

function call.DetachWithExtensions(object, extensions, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(extensions, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DetachWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DetachWithExtensions", signature = "ast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, extensions)
		to:t(flags)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DetachWithExtensionsAnswer)
		return all
	end, done)
end

function call.Reattach(object, matches, profile, runtime, copy_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(runtime, Boolean)
	--: is(copy_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReattachAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Reattach", signature = "assbs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, matches)
		to:s(profile)
		to:b(runtime)
		to:s(copy_mode)
	end }, "a(sss)a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes_removed = reading.aSsssE(from), changes_updated = reading.aSsssE(from) }
		--: is(all, ReattachAnswer)
		return all
	end, done)
end

function call.ReattachWithExtensions(object, extensions, matches, profile, copy_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(copy_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReattachWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReattachWithExtensions", signature = "asassst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:s(profile)
		to:s(copy_mode)
		to:t(flags)
	end }, "a(sss)a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes_removed = reading.aSsssE(from), changes_updated = reading.aSsssE(from) }
		--: is(all, ReattachWithExtensionsAnswer)
		return all
	end, done)
end

function call.Remove(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Remove", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "", calls.read_empty_reply, done)
end

function call.MarkReadOnly(object, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MarkReadOnly", signature = "b", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:b(read_only)
	end }, "", calls.read_empty_reply, done)
end

function call.SetLimit(object, limit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(limit, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetLimit", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(limit)
	end }, "", calls.read_empty_reply, done)
end

function read.Name(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Name", "s", calls.readers.s, options, done)
end

function read.Path(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Path", "s", calls.readers.s, options, done)
end

function read.Type(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Type", "s", calls.readers.s, options, done)
end

function read.ReadOnly(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(Boolean), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ReadOnly", "b", calls.readers.b, options, done)
end

function read.CreationTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "CreationTimestamp", "t", calls.readers.t, options, done)
end

function read.ModificationTimestamp(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "ModificationTimestamp", "t", calls.readers.t, options, done)
end

function read.Usage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Usage", "t", calls.readers.t, options, done)
end

function read.Limit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Limit", "t", calls.readers.t, options, done)
end

function read.UsageExclusive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "UsageExclusive", "t", calls.readers.t, options, done)
end

function read.LimitExclusive(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "LimitExclusive", "t", calls.readers.t, options, done)
end

local ROWS = {
	["Name"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Name = from:s()
	end },
	["Path"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Path = from:s()
	end },
	["Type"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Type = from:s()
	end },
	["ReadOnly"] = { signature = "b", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ReadOnly = from:b()
	end },
	["CreationTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.CreationTimestamp = from:t()
	end },
	["ModificationTimestamp"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.ModificationTimestamp = from:t()
	end },
	["Usage"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Usage = from:t()
	end },
	["Limit"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Limit = from:t()
	end },
	["UsageExclusive"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.UsageExclusive = from:t()
	end },
	["LimitExclusive"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.LimitExclusive = from:t()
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
		Name = calls.newer(all.Name, old.Name),
		Path = calls.newer(all.Path, old.Path),
		Type = calls.newer(all.Type, old.Type),
		ReadOnly = calls.newer(all.ReadOnly, old.ReadOnly),
		CreationTimestamp = calls.newer(all.CreationTimestamp, old.CreationTimestamp),
		ModificationTimestamp = calls.newer(all.ModificationTimestamp, old.ModificationTimestamp),
		Usage = calls.newer(all.Usage, old.Usage),
		Limit = calls.newer(all.Limit, old.Limit),
		UsageExclusive = calls.newer(all.UsageExclusive, old.UsageExclusive),
		LimitExclusive = calls.newer(all.LimitExclusive, old.LimitExclusive)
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
