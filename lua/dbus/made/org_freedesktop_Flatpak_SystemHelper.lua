-- org.freedesktop.Flatpak.SystemHelper, made by lua/dbus/from_descriptions/write_modules.lua from data/dbus/org.freedesktop.Flatpak.SystemHelper.xml. Changes belong there.
-- lua/dbus/calls.lua says how it is used.
local calls = require("dbus.calls")
local libc = require("c.libc")
local live = require("dbus.mirrored_objects")
local problems = require("dbus.call_errors")
local services = require("dbus.service")
local wire = require("dbus.marshaling")

local NAME = "org.freedesktop.Flatpak.SystemHelper"

--: InstallBundleAnswer = { ref = String }
--: GetRevokefsFdAnswer = { fd_index = libc.Descriptor, src_dir = String }
-- Each may be missing: many programs leave out what they don't have, and what isn't of the type that was described is left out here.
--: Properties = { version = Optional(Number) }
--: Row = { signature = String, read = Function({ wire.Reader, Properties }, {}) }

local call = {}
local read = {}
local writing = {}

function writing.as(to, value)
	--: is(to, wire.Writer)
	--: is(value, List(String))
	--: returns()
	wire.write_items(to, 4, value, calls.writing.s)
end

function call.Deploy(object, repo_path, flags, ref, origin, subpaths, previous_ids, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(repo_path, String)
	--: is(flags, Number)
	--: is(ref, String)
	--: is(origin, String)
	--: is(subpaths, List(String))
	--: is(previous_ids, List(String))
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Deploy", signature = "ayussasass", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(repo_path)
		to:u(flags)
		to:s(ref)
		to:s(origin)
		writing.as(to, subpaths)
		writing.as(to, previous_ids)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.DeployAppstream(object, repo_path, flags, origin, arch, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(repo_path, String)
	--: is(flags, Number)
	--: is(origin, String)
	--: is(arch, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "DeployAppstream", signature = "ayusss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(repo_path)
		to:u(flags)
		to:s(origin)
		to:s(arch)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.Uninstall(object, flags, ref, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(ref, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Uninstall", signature = "uss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(ref)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.InstallBundle(object, bundle_path, flags, remote, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(bundle_path, String)
	--: is(flags, Number)
	--: is(remote, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(InstallBundleAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "InstallBundle", signature = "ayuss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:ay(bundle_path)
		to:u(flags)
		to:s(remote)
		to:s(installation)
	end }, "s", function(from)
		--: is(from, wire.Reader)
		local all = { ref = from:s() }
		--: is(all, InstallBundleAnswer)
		return all
	end, done)
end

function call.ConfigureRemote(object, flags, remote, config, gpg_key, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(remote, String)
	--: is(config, String)
	--: is(gpg_key, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "ConfigureRemote", signature = "ussays", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(remote)
		to:s(config)
		to:ay(gpg_key)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.Configure(object, flags, key, value, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(key, String)
	--: is(value, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "Configure", signature = "usss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(key)
		to:s(value)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateRemote(object, flags, remote, installation, summary_path, summary_sig_path, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(remote, String)
	--: is(installation, String)
	--: is(summary_path, String)
	--: is(summary_sig_path, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateRemote", signature = "ussayay", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(remote)
		to:s(installation)
		to:ay(summary_path)
		to:ay(summary_sig_path)
	end }, "", calls.read_empty_reply, done)
end

function call.RemoveLocalRef(object, flags, remote, ref, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(remote, String)
	--: is(ref, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RemoveLocalRef", signature = "usss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(remote)
		to:s(ref)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.PruneLocalRepo(object, flags, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "PruneLocalRepo", signature = "us", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.RunTriggers(object, flags, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "RunTriggers", signature = "us", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.EnsureRepo(object, flags, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "EnsureRepo", signature = "us", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.UpdateSummary(object, flags, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "UpdateSummary", signature = "us", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.GenerateOciSummary(object, flags, origin, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(origin, String)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GenerateOciSummary", signature = "uss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(origin)
		to:s(installation)
	end }, "", calls.read_empty_reply, done)
end

function call.CancelPull(object, flags, installation, src_dir, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(src_dir, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "CancelPull", signature = "uss", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
		to:s(src_dir)
	end }, "", calls.read_empty_reply, done)
end

function call.GetRevokefsFd(object, flags, installation, options, done)
	--: is(object, services.ObjectProxy)
	--: is(flags, Number)
	--: is(installation, String)
	--: is(options, services.CallOptions)
	--: is(done, Function({ Optional(GetRevokefsFdAnswer), Optional(problems.Problem) }, {}))
	--: returns(Function({}, {}))
	return calls.call(object, { interface = NAME, member = "GetRevokefsFd", signature = "us", timeout_ms = options.timeout_ms, no_start = options.no_start,
		may_ask = options.may_ask, write = function(to)
		--: is(to, wire.Writer)
		to:u(flags)
		to:s(installation)
	end }, "hs", function(from)
		--: is(from, wire.Reader)
		local all = { fd_index = from:h(), src_dir = from:s() }
		--: is(all, GetRevokefsFdAnswer)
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
