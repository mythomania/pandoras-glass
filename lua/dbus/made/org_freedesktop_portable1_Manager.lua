-- org.freedesktop.portable1.Manager, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.portable1.Manager.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
-- Nobody is told when these properties change: PoolPath PoolUsage PoolLimit Profiles
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.portable1.Manager"

--: GetImageAnswer = { object_ = String }
--: Struct_ssbtttso = { item1 = String, item2 = String, item3 = Boolean, item4 = wire.Integer64, item5 = wire.Integer64, item6 = wire.Integer64, item7 = String, item8 = String }
--: ListImagesAnswer = { images = List(Struct_ssbtttso) }
--: GetImageOSReleaseAnswer = { os_release = Map(String, String) }
--: GetImageMetadataAnswer = { image = String, os_release = String, units = Map(String, String) }
--: GetImageMetadataWithExtensionsAnswer = { image = String, os_release = String, extensions = Map(String, String), units = Map(String, String) }
--: GetImageStateAnswer = { state = String }
--: GetImageStateWithExtensionsAnswer = { state = String }
--: Struct_sss = { item1 = String, item2 = String, item3 = String }
--: AttachImageAnswer = { changes = List(Struct_sss) }
--: AttachImageWithExtensionsAnswer = { changes = List(Struct_sss) }
--: DetachImageAnswer = { changes = List(Struct_sss) }
--: DetachImageWithExtensionsAnswer = { changes = List(Struct_sss) }
--: ReattachImageAnswer = { changes_removed = List(Struct_sss), changes_updated = List(Struct_sss) }
--: ReattachImageWithExtensionsAnswer = { changes_removed = List(Struct_sss), changes_updated = List(Struct_sss) }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { PoolPath = Optional(String),
--:     PoolUsage = Optional(wire.Integer64),
--:     PoolLimit = Optional(wire.Integer64),
--:     Profiles = Optional(List(String)) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local reading = {}
local writing = {}

function reading.SssbtttsoE(from)
	--: is(from, wire.Reader)
	--: returns(Struct_ssbtttso)
	from:struct()
	local struct = { item1 = from:s(), item2 = from:s(), item3 = from:b(), item4 = from:t(), item5 = from:t(), item6 = from:t(), item7 = from:s(), item8 = from:o() }
	--: is(struct, Struct_ssbtttso)
	return struct
end

function reading.aSssbtttsoE(from)
	--: is(from, wire.Reader)
	--: returns(List(Struct_ssbtttso))
	local list = wire.items(from, 8, reading.SssbtttsoE)
	--: is(list, List(Struct_ssbtttso))
	return list
end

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

function reading.as(from)
	--: is(from, wire.Reader)
	--: returns(List(String))
	local list = wire.items(from, 4, calls.readers.s)
	--: is(list, List(String))
	return list
end

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.GetImage(object, image, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImage", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
	end }, "o", function(from)
		--: is(from, wire.Reader)
		local all = { object_ = from:o() }
		--: is(all, GetImageAnswer)
		return all
	end, done)
end

function call.ListImages(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListImagesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListImages", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "a(ssbtttso)", function(from)
		--: is(from, wire.Reader)
		local all = { images = reading.aSssbtttsoE(from) }
		--: is(all, ListImagesAnswer)
		return all
	end, done)
end

function call.GetImageOSRelease(object, image, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageOSReleaseAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageOSRelease", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
	end }, "a{ss}", function(from)
		--: is(from, wire.Reader)
		local all = { os_release = reading.aDssE(from) }
		--: is(all, GetImageOSReleaseAnswer)
		return all
	end, done)
end

function call.GetImageMetadata(object, image, matches, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(matches, List(String))
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageMetadataAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageMetadata", signature = "sas", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, matches)
	end }, "saya{say}", function(from)
		--: is(from, wire.Reader)
		local all = { image = from:s(), os_release = from:ay(), units = reading.aDsayE(from) }
		--: is(all, GetImageMetadataAnswer)
		return all
	end, done)
end

function call.GetImageMetadataWithExtensions(object, image, extensions, matches, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageMetadataWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageMetadataWithExtensions", signature = "sasast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:t(flags)
	end }, "saya{say}a{say}", function(from)
		--: is(from, wire.Reader)
		local all = { image = from:s(), os_release = from:ay(), extensions = reading.aDsayE(from), units = reading.aDsayE(from) }
		--: is(all, GetImageMetadataWithExtensionsAnswer)
		return all
	end, done)
end

function call.GetImageState(object, image, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageStateAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageState", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:s() }
		--: is(all, GetImageStateAnswer)
		return all
	end, done)
end

function call.GetImageStateWithExtensions(object, image, extensions, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(extensions, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetImageStateWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetImageStateWithExtensions", signature = "sast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, extensions)
		to:t(flags)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { state = from:s() }
		--: is(all, GetImageStateWithExtensionsAnswer)
		return all
	end, done)
end

function call.AttachImage(object, image, matches, profile, runtime, copy_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(runtime, Boolean)
	--: is(copy_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AttachImageAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachImage", signature = "sassbs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, matches)
		to:s(profile)
		to:b(runtime)
		to:s(copy_mode)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, AttachImageAnswer)
		return all
	end, done)
end

function call.AttachImageWithExtensions(object, image, extensions, matches, profile, copy_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(copy_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AttachImageWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "AttachImageWithExtensions", signature = "sasassst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:s(profile)
		to:s(copy_mode)
		to:t(flags)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, AttachImageWithExtensionsAnswer)
		return all
	end, done)
end

function call.DetachImage(object, image, runtime, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(runtime, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DetachImageAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DetachImage", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		to:b(runtime)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DetachImageAnswer)
		return all
	end, done)
end

function call.DetachImageWithExtensions(object, image, extensions, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(extensions, List(String))
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DetachImageWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DetachImageWithExtensions", signature = "sast", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, extensions)
		to:t(flags)
	end }, "a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes = reading.aSsssE(from) }
		--: is(all, DetachImageWithExtensionsAnswer)
		return all
	end, done)
end

function call.ReattachImage(object, image, matches, profile, runtime, copy_mode, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(runtime, Boolean)
	--: is(copy_mode, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReattachImageAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReattachImage", signature = "sassbs", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, matches)
		to:s(profile)
		to:b(runtime)
		to:s(copy_mode)
	end }, "a(sss)a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes_removed = reading.aSsssE(from), changes_updated = reading.aSsssE(from) }
		--: is(all, ReattachImageAnswer)
		return all
	end, done)
end

function call.ReattachImageWithExtensions(object, image, extensions, matches, profile, copy_mode, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(extensions, List(String))
	--: is(matches, List(String))
	--: is(profile, String)
	--: is(copy_mode, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ReattachImageWithExtensionsAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ReattachImageWithExtensions", signature = "sasassst", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		writing.as(to, extensions)
		writing.as(to, matches)
		to:s(profile)
		to:s(copy_mode)
		to:t(flags)
	end }, "a(sss)a(sss)", function(from)
		--: is(from, wire.Reader)
		local all = { changes_removed = reading.aSsssE(from), changes_updated = reading.aSsssE(from) }
		--: is(all, ReattachImageWithExtensionsAnswer)
		return all
	end, done)
end

function call.RemoveImage(object, image, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveImage", signature = "s", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
	end }, "", calls.read_empty_reply, done)
end

function call.MarkImageReadOnly(object, image, read_only, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(read_only, Boolean)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "MarkImageReadOnly", signature = "sb", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		to:b(read_only)
	end }, "", calls.read_empty_reply, done)
end

function call.SetImageLimit(object, image, limit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(image, String)
	--: is(limit, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetImageLimit", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(image)
		to:t(limit)
	end }, "", calls.read_empty_reply, done)
end

function call.SetPoolLimit(object, limit, options, done)
	--: is(object, services.ObjectProxy)
	--: is(limit, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetPoolLimit", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(limit)
	end }, "", calls.read_empty_reply, done)
end

function read.PoolPath(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolPath", "s", calls.readers.s, options, done)
end

function read.PoolUsage(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolUsage", "t", calls.readers.t, options, done)
end

function read.PoolLimit(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(wire.Integer64), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "PoolLimit", "t", calls.readers.t, options, done)
end

function read.Profiles(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(List(String)), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Profiles", "as", reading.as, options, done)
end

local ROWS = {
	["PoolPath"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolPath = from:s()
	end },
	["PoolUsage"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolUsage = from:t()
	end },
	["PoolLimit"] = { signature = "t", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.PoolLimit = from:t()
	end },
	["Profiles"] = { signature = "as", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Profiles = reading.as(from)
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
		PoolPath = calls.newer(all.PoolPath, old.PoolPath),
		PoolUsage = calls.newer(all.PoolUsage, old.PoolUsage),
		PoolLimit = calls.newer(all.PoolLimit, old.PoolLimit),
		Profiles = calls.newer(all.Profiles, old.Profiles)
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
