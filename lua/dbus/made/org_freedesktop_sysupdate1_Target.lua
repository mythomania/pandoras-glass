-- org.freedesktop.sysupdate1.Target, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.sysupdate1.Target.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.sysupdate1.Target"

--: ListAnswer = { versions = List(String) }
--: DescribeAnswer = { json = String }
--: CheckNewAnswer = { new_version = String }
--: AcquireAnswer = { new_version = String, job_id = wire.Integer64, job_path = String }
--: InstallAnswer = { new_version = String, job_id = wire.Integer64, job_path = String }
--: VacuumAnswer = { instances = Number, disabled_transfers = Number }
--: GetAppStreamAnswer = { appstream = List(String) }
--: GetVersionAnswer = { version = String }
--: ListFeaturesAnswer = { features = List(String) }
--: DescribeFeatureAnswer = { json = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { Class = Optional(String),
--:     Name = Optional(String),
--:     Path = Optional(String) }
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

function call.List(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "List", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { versions = reading.as(from) }
		--: is(all, ListAnswer)
		return all
	end, done)
end

function call.Describe(object, version, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(version, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DescribeAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Describe", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(version)
		to:t(flags)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { json = from:s() }
		--: is(all, DescribeAnswer)
		return all
	end, done)
end

function call.CheckNew(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(CheckNewAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CheckNew", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { new_version = from:s() }
		--: is(all, CheckNewAnswer)
		return all
	end, done)
end

function call.Acquire(object, new_version, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(new_version, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(AcquireAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Acquire", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(new_version)
		to:t(flags)
	end }, "sto", function(from)
		--: is(from, wire.Reader)
		local all = { new_version = from:s(), job_id = from:t(), job_path = from:o() }
		--: is(all, AcquireAnswer)
		return all
	end, done)
end

function call.Install(object, new_version, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(new_version, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InstallAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Install", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(new_version)
		to:t(flags)
	end }, "sto", function(from)
		--: is(from, wire.Reader)
		local all = { new_version = from:s(), job_id = from:t(), job_path = from:o() }
		--: is(all, InstallAnswer)
		return all
	end, done)
end

function call.Vacuum(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(VacuumAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Vacuum", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "uu", function(from)
		--: is(from, wire.Reader)
		local all = { instances = from:u(), disabled_transfers = from:u() }
		--: is(all, VacuumAnswer)
		return all
	end, done)
end

function call.GetAppStream(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetAppStreamAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetAppStream", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { appstream = reading.as(from) }
		--: is(all, GetAppStreamAnswer)
		return all
	end, done)
end

function call.GetVersion(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetVersionAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetVersion", signature = "", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = calls.write_nothing }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { version = from:s() }
		--: is(all, GetVersionAnswer)
		return all
	end, done)
end

function call.ListFeatures(object, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(ListFeaturesAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ListFeatures", signature = "t", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:t(flags)
	end }, "as", function(from)
		--: is(from, wire.Reader)
		local all = { features = reading.as(from) }
		--: is(all, ListFeaturesAnswer)
		return all
	end, done)
end

function call.DescribeFeature(object, feature, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(feature, String)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(DescribeFeatureAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DescribeFeature", signature = "st", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(feature)
		to:t(flags)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { json = from:s() }
		--: is(all, DescribeFeatureAnswer)
		return all
	end, done)
end

function call.SetFeatureEnabled(object, feature, enabled, flags, options, done)
	--: is(object, services.ObjectProxy)
	--: is(feature, String)
	--: is(enabled, Number)
	--: is(flags, wire.Integer64)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "SetFeatureEnabled", signature = "sit", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:s(feature)
		to:i(enabled)
		to:t(flags)
	end }, "", calls.read_empty_reply, done)
end

function read.Class(object, options, done)
	--: is(object, services.ObjectProxy)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(String), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.read(object, NAME, "Class", "s", calls.readers.s, options, done)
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

local ROWS = {
	["Class"] = { signature = "s", read = function(from, all)
		--: is(from, wire.Reader)
		--: is(all, Properties)
		all.Class = from:s()
	end },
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
		Class = calls.newer(all.Class, old.Class),
		Name = calls.newer(all.Name, old.Name),
		Path = calls.newer(all.Path, old.Path)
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
